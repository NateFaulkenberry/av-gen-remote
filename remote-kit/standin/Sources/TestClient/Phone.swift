// A phone in a few lines: software keys in memory, one connection, a joined state, and a record of every message.
import CryptoKit
import Foundation
import Network
import RemoteContract

final class Phone {
    let name: String, key = P256.Signing.PrivateKey(), face: P256.Signing.PrivateKey?
    var device: String?, epoch: String?, state = RemoteState()
    var code: PairingCode
    private(set) var link: Link!, values: ConnectionValues!, nonce = Data(), end: Link.End?
    private let c = NSCondition(), q = DispatchQueue(label: "phone")
    private var inbox: [JSON] = [], binary: [Data] = [], n = 0, pinger: DispatchSourceTimer?
    var ping = true
    init(_ name: String, _ code: PairingCode, face: Bool = true) { self.name = name; self.code = code; self.face = face ? P256.Signing.PrivateKey() : nil }

    /// Opens a connection and waits for hello. Nil when it did not come.
    @discardableResult func connect(fingerprint: Data? = nil) -> JSON? {
        pinger?.cancel()
        c.lock(); inbox = []; binary = []; end = nil; c.unlock()
        let l = Link(host: .init(code.hosts[0]), port: .init(rawValue: code.port)!, fingerprint: fingerprint ?? code.fingerprint, queue: q)
        link = l
        l.onReady = { [unowned self] v in values = v }
        l.onMessage = { [weak self, weak l] m in
            guard let self, l === link else { return }
            record("mac", m)
            c.lock(); if m["t"] == "state" { state.join(m) }; inbox.append(m); c.broadcast(); c.unlock()
        }
        l.onBinary = { [unowned self] d in c.lock(); binary.append(d); c.broadcast(); c.unlock() }
        l.onEnd = { [weak self, weak l] e in guard let self, l === link else { return }; c.lock(); end = e; c.broadcast(); c.unlock() }
        l.start()
        let h = wait("hello"); if let x = h?["nonce"]?.string { nonce = Data(base64url: x)! }
        let t = DispatchSource.makeTimerSource(queue: q); t.schedule(deadline: .now() + 2, repeating: 2)
        t.setEventHandler { [weak self] in if let self, ping, device != nil, end == nil { link.send(["t": "ping"]) } }; t.resume(); pinger = t
        return h
    }
    func send(_ m: JSON) { record("app", m); link.send(m) }

    /// The next message that fits; earlier ones are dropped from the list, never from the state.
    func wait(_ t: String? = nil, _ seconds: Double = 5, where f: (JSON) -> Bool = { _ in true }) -> JSON? {
        let until = Date().addingTimeInterval(seconds)
        c.lock(); defer { c.unlock() }
        while true {
            if let i = inbox.firstIndex(where: { (t == nil || $0["t"]?.string == t) && f($0) }) { return inbox.remove(at: i) }
            if end != nil || !c.wait(until: until) { return nil }
        }
    }
    func until(_ seconds: Double = 5, _ f: (RemoteState) -> Bool) -> Bool {
        let until = Date().addingTimeInterval(seconds)
        c.lock(); defer { c.unlock() }
        while !f(state) { if end != nil || !c.wait(until: until) { return f(state) } }
        return true
    }
    func ended(_ seconds: Double = 3) -> Bool { let u = Date().addingTimeInterval(seconds); c.lock(); defer { c.unlock() }; while end == nil { if !c.wait(until: u) { return false } }; return true }
    func pieces(_ bytes: Int, _ seconds: Double = 5) -> [Data] { let u = Date().addingTimeInterval(seconds); c.lock(); defer { c.unlock() }; while binary.reduce(0, { $0 + $1.count - 8 }) < bytes { if !c.wait(until: u) { break } }; return binary }
    func look<T>(_ f: (RemoteState) -> T) -> T { c.lock(); defer { c.unlock() }; return f(state) }
    func forget() { c.lock(); inbox = []; c.unlock() }

    func pairMessage(secret: Data? = nil) -> JSON {
        let k = key.publicKey.x963Representation, f = face?.publicKey.x963Representation
        var m: [String: JSON] = ["t": "pair", "v": 1, "name": .string(name), "kind": "iphone", "key": .string(k.base64url),
            "proof": .string(pairingProof(secret: secret ?? code.secret, pairingBytes(values, nonce: nonce, key: k, faceKey: f, name: name, kind: "iphone")).base64url)]
        if let f { m["face_key"] = .string(f.base64url) }
        return .object(m)
    }
    func loginMessage(device d: String? = nil, resume: Bool = false, with v: ConnectionValues? = nil) -> JSON {
        let id = d ?? device!
        var m: [String: JSON] = ["t": "login", "v": 1, "device": .string(id), "sig": .string(sign(key, loginBytes(v ?? values, nonce: nonce, device: id)))]
        if resume, let epoch { m["resume"] = ["epoch": .string(epoch), "seq": .number(Double(state.seq))] }
        return .object(m)
    }
    func sign(_ k: P256.Signing.PrivateKey, _ d: Data) -> String { try! k.signature(for: d).derRepresentation.base64url }

    func paired(_ m: JSON?) { if let m { device = m["device"]?.string; nonce = Data(base64url: m["nonce"]!.string!)! } }
    @discardableResult func login(resume: Bool = false) -> JSON? {
        send(loginMessage(resume: resume))
        let w = wait("welcome"); if let w { epoch = w["epoch"]?.string }; return w
    }
    /// Sends a command and waits for its answer.
    @discardableResult func cmd(_ name: String, _ args: JSON = [:], id: String? = nil, seen: Int? = nil, more: [String: JSON] = [:], seconds: Double = 5) -> JSON? {
        let id = post(name, args, id: id, seen: seen, more: more)
        return wait(nil, seconds) { ($0["t"] == "done" || $0["t"] == "no") && $0["id"]?.string == id }
    }
    @discardableResult func post(_ name: String, _ args: JSON = [:], id: String? = nil, seen: Int? = nil, more: [String: JSON] = [:]) -> String {
        n += 1; let id = id ?? "c\(n)"
        var m: [String: JSON] = ["t": "cmd", "id": .string(id), "name": .string(name), "args": args]
        if let s = seen ?? (commandRules[name]?.needsSeen == true ? look(\.seq) : nil) { m["seen"] = .number(Double(s)) }
        m.merge(more) { $1 }; send(.object(m)); return id
    }
    func challenge() -> Data? { cmd("face.challenge")?["data"]?["challenge"]?.string.flatMap { Data(base64url: $0) } }

    // MARK: the record
    private var lines: [String] = [], began = Date(), recording = false
    private func record(_ dir: String, _ m: JSON) {
        c.lock(); defer { c.unlock() }
        let l = "{\"dir\":\"\(dir)\",\"ms\":\(Int(Date().timeIntervalSince(began) * 1000)),\"msg\":\(m.text)}"
        everythingLock.lock(); everything.append(l); everythingLock.unlock(); if recording { lines.append(l) }
    }
    func startRecord() { c.lock(); recording = true; lines = []; began = Date(); c.unlock() }
    func stopRecord(_ file: String) {
        c.lock(); let l = lines; recording = false; c.unlock()
        if let dir = recordings { try! (l.joined(separator: "\n") + "\n").write(to: dir.appendingPathComponent(file + ".jsonl"), atomically: true, encoding: .utf8) }
    }
}
var recordings: URL?, everything: [String] = []
let everythingLock = NSLock()

/// A stand-in of our own, driven by its console.
final class StandIn {
    private let p = Process(), i = Pipe(), o = Pipe(), c = NSCondition()
    private var lines: [String] = [], rest = ""
    var pid: Int32 { p.processIdentifier }
    init(_ args: String...) {
        p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().deletingLastPathComponent().appendingPathComponent("standin")
        p.arguments = args; p.standardInput = i; p.standardOutput = o
        o.fileHandleForReading.readabilityHandler = { [unowned self] h in
            let s = String(decoding: h.availableData, as: UTF8.self); if s.isEmpty { h.readabilityHandler = nil; return }
            c.lock(); rest += s; while let k = rest.firstIndex(of: "\n") { lines.append(String(rest[..<k])); rest = String(rest[rest.index(after: k)...]) }; c.broadcast(); c.unlock()
        }
        try! p.run()
    }
    func line(_ start: String, _ seconds: Double = 10) -> String? {
        let u = Date().addingTimeInterval(seconds); c.lock(); defer { c.unlock() }
        while true { if let k = lines.firstIndex(where: { $0.hasPrefix(start) }) { return lines.remove(at: k) }; if !c.wait(until: u) { return nil } }
    }
    func type(_ s: String) { i.fileHandleForWriting.write(Data((s + "\n").utf8)); _ = line("OK \(s)") }
    func code() -> PairingCode { try! PairingCode(text: String(line("CODE ")!.dropFirst(5))) }
    func newCode() -> PairingCode { while line("CODE ", 0.05) != nil {}; type("code"); return code() }
    func quit() { i.fileHandleForWriting.write(Data("quit\n".utf8)); p.waitUntilExit() }
}
var failures = 0, passed = 0
func check(_ what: String, _ ok: Bool) { if ok { passed += 1 } else { failures += 1 }; print((ok ? "ok    " : "WRONG ") + what); fflush(stdout) }
func why(_ m: JSON?) -> String { m.map { $0["t"] == "done" ? "done" : $0["why"]?.string ?? "?" } ?? "nothing" }
func expect(_ what: String, _ m: JSON?, _ want: String) { let w = why(m); check(what + " → " + want + (w == want ? "" : " (got \(w))"), w == want) }
func heading(_ s: String) { print("\n" + s) }
