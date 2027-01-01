// One connection: hello, pairing or login, then commands in and state out.
import CoreGraphics
import Foundation
import ImageIO
import Network
import RemoteContract

final class Session {
    unowned let server: Server
    let connection: NWConnection
    var device: Device?, values: ConnectionValues?, ended = false
    var challenge: (value: Data, ends: Double)?
    private var nonce = Data.random(32), began = 0.0, heard = 0.0, pairing: (Device, Double)?
    private var parts: Set<String> = [], rate = 10.0, metersRate = 0.0, sentState = -1e9, sentMeters = -1e9
    private var shadow: [String: JSON] = [:]
    private var outbox = 0, overSince: Double?, lineFree = 0.0, pictures: [Data] = [], transfers = 0
    private var world: World { server.world }

    init(_ s: Server, _ c: NWConnection) { server = s; connection = c }

    func start() {
        began = world.now; heard = began
        connection.stateUpdateHandler = { [weak self] s in
            guard let self else { return }
            switch s {
            case .ready:
                let m = connection.metadata(definition: NWProtocolTLS.definition) as! NWProtocolTLS.Metadata
                guard let v = sec_protocol_metadata_create_secret(m.securityProtocolMetadata, exporterLabel.utf8.count, exporterLabel, 32) else { connection.cancel(); return }
                values = ConnectionValues(fingerprint: server.identity.fingerprint, session: Data(v as DispatchData))
                if server.sessions.filter({ $0.device == nil && !$0.ended }).count > 8 { bye("too_many_connected"); return }
                if world.now < server.pausedUntil { bye("too_many_tries", retry: Int((server.pausedUntil - world.now) * 1000)); return }
                send(["t": "hello", "v": [1], "mac": .string(server.identity.macID), "nonce": .string(nonce.base64url), "draft": .number(Double(contractDraft))])
                receive()
            case .failed, .cancelled: end()
            default: break
            }
        }
        connection.start(queue: server.queue)
    }
    /// The link is gone: nothing more is sent. The show goes on; held buttons go up.
    private func end() {
        if ended { return }; ended = true
        server.sessions.removeAll { $0 === self }
        if let d = device { server.release(d); world.touch("devices"); server.say("GONE \(d.name)") }
    }
    private func receive() {
        connection.receiveMessage { [weak self] d, c, _, e in
            guard let self, !ended else { return }
            let m = c?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            if e != nil || m?.opcode == .close || (d == nil && c == nil) { connection.cancel(); end(); return }
            heard = world.now
            if m?.opcode == .text, let d { take(d) } else if m?.opcode == .binary { bye("bad_message") }
            if !ended { receive() }
        }
    }
    private func take(_ d: Data) {
        if device == nil && d.count > 4096 { bye("too_big"); return }
        guard let m = JSON(data: d), let t = m["t"]?.string else { bye("bad_message"); return }
        if let d = device {
            switch t {
            case "cmd": server.receive(self, d, m)
            case "ping": send(.object(["t": "pong", "clock": .number(Double(world.clock)), "busy_ms": .number(server.busy ? ((world.now - world.busySince) * 1000).rounded() : 0)].merging(m["id"].map { ["id": $0] } ?? [:]) { $1 }))
            case "sub": subscribe(m)
            default: bye("bad_message")
            }
            return
        }
        guard t == "login" || t == "pair" else { bye("bad_message"); return }
        guard m["v"]?.int == 1 else { bye("version"); return }
        if t == "login" { login(m) } else if t == "pair", pairing == nil { pair(m) } else { bye("bad_message") }
    }

    // MARK: pairing
    private func pair(_ m: JSON) {
        guard let name = m["name"]?.string, (1...64).contains(name.unicodeScalars.count), let kind = m["kind"]?.string, ["iphone", "ipad"].contains(kind), let key = m["key"]?.string.flatMap({ Data(base64url: $0) }), fingerprint(publicKey: key) != nil,
              let proof = m["proof"]?.string.flatMap({ Data(base64url: $0) }) else { bye("bad_message"); return }
        let face = m["face_key"]?.string.flatMap { Data(base64url: $0) }
        if m["face_key"] != nil && (face.flatMap { fingerprint(publicKey: $0) } == nil || face == key) { bye("bad_message"); return }
        guard let c = server.code, c.ends > world.now else { server.code = nil; server.failed(); bye("code_over"); return }
        guard pairingProofIsRight(proof, secret: c.secret, pairingBytes(values!, nonce: nonce, key: key, faceKey: face, name: name, kind: kind)) else {
            server.code!.wrong += 1; if server.code!.wrong >= 5 { server.code = nil }
            bye("bad_proof"); return
        }
        server.code = nil // used
        if server.devices.count >= 8 { bye("devices_full"); return }
        pairing = (Device(name: name, kind: kind, key: key, faceKey: face), world.now + 120)
        send(["t": "pairing", "say": .string("Choose Allow on \(server.settings.macName)")])
        server.say("ASK \(name) wants to connect. Type: allow, or deny")
        if server.settings.allow { decide(true) }
    }
    var asks: Bool { pairing != nil && device == nil && !ended }
    func decide(_ yes: Bool) {
        guard let (d, _) = pairing, asks else { return }
        pairing = nil
        if !yes { bye("not_allowed"); return }
        d.can = server.partOrder.filter { ["watch", "control"].contains($0) && !server.settings.off.contains($0) || server.settings.on.contains($0) || $0 == "watch" }
        if d.can.contains("prompt") { d.promptEnds = (Date().timeIntervalSince1970 + 8 * 3600).rounded() }
        server.devices[d.id] = d; server.keep()
        nonce = Data.random(32); began = world.now
        send(["t": "paired", "device": .string(d.id), "mac_name": .string(server.settings.macName), "nonce": .string(nonce.base64url)])
        server.say("PAIRED \(d.name)")
    }

    // MARK: login
    private func login(_ m: JSON) {
        guard let id = m["device"]?.string, let sig = m["sig"]?.string.flatMap({ Data(base64url: $0) }) else { bye("bad_message"); return }
        let n = nonce; nonce = Data.random(32) // good once
        guard let d = server.devices[id] else { server.failed(); bye("unknown_device"); return }
        guard signatureIsRight(sig, loginBytes(values!, nonce: n, device: id), publicKey: d.key) else { server.failed(); bye("bad_signature"); return }
        let others = server.sessions.filter { $0.device != nil && !$0.ended && $0.device !== d }
        if others.count >= 4 { bye("too_many_connected"); return }
        for s in server.sessions where s.device === d && s !== self { s.bye("replaced") }
        device = d; parts = Set(partPermissions.keys)
        let r = m["resume"], from = r?["seq"]?.int ?? -1
        let resumed = r?["epoch"]?.string == world.epoch && from > 0 && from <= world.seq && from >= d.permissionSeq
        world.touch("devices")
        send(["t": "welcome", "v": 1, "app": "1.2.0", "mac_name": .string(server.settings.macName), "name": .string(d.name), "epoch": .string(world.epoch), "seq": .number(Double(world.seq)), "resumed": .bool(resumed),
              "can": .array(d.can.map { .string($0) }), "link": .string(server.settings.link), "clock": .number(Double(world.clock))])
        // The first state: everything, or only the parts that changed since the number the app had. Each part is whole.
        var out: [(String, JSON)] = []
        for p in partPermissions.keys.sorted() { if let v = view(p) { shadow[p] = v; if !resumed || world.changed[p]! > from { out.append((p, v)) } } else if resumed, d.can.contains(partPermissions[p]!) { out.append((p, .null)) } } // a part that is closed now, such as the conversation
        sendWhole(out, full: !resumed)
        server.say("LOGIN \(d.name)\(resumed ? " resumed" : "")")
    }
    private func view(_ p: String) -> JSON? {
        guard let d = device, parts.contains(p), d.can.contains(partPermissions[p]!) else { return nil }
        return world.part(p, for: d, writingOpen: d.openUntil > world.now && d.can.contains("prompt"), connected: server.sessions.compactMap { s in s.device.map { ($0, server.settings.link) } })
    }
    private func sendWhole(_ out: [(String, JSON)], full: Bool) {
        // Pieces of at most about 48 KB, a part never in two pieces here (the contract allows it).
        var pieces: [[(String, JSON)]] = [[]], size = 0
        for x in out { let n = x.1.data.count; if size + n > 48000, !pieces.last!.isEmpty { pieces.append([]); size = 0 }; pieces[pieces.count - 1].append(x); size += n }
        for (i, p) in pieces.enumerated() {
            var m: Obj = ["t": "state", "seq": .number(Double(world.seq)), "full": .bool(full && i == 0), "whole": .array(p.map { .string($0.0) }), "parts": .object(Dictionary(uniqueKeysWithValues: p))]
            if i < pieces.count - 1 { m["more"] = true }
            send(.object(m))
        }
    }
    private func subscribe(_ m: JSON) {
        guard let p = m["parts"]?.array else { bye("bad_message"); return }
        let new = Set(p.compactMap(\.string)).intersection(partPermissions.keys)
        for gone in parts.subtracting(new) { shadow[gone] = nil }
        let added = new.subtracting(parts); parts = new
        if let r = m["rate"]?.number { rate = min(max(r, 0.2), server.settings.link == "bluetooth" ? 5 : 20) }
        metersRate = min(max(m["meters"]?.number ?? 0, 0), server.settings.link == "bluetooth" ? 2 : 10)
        if let id = m["id"] { send(["t": "done", "id": id, "seq": .number(Double(world.seq))]) }
        var out: [(String, JSON)] = []
        for a in added.sorted() { if let v = view(a) { shadow[a] = v; out.append((a, v)) } }
        if !out.isEmpty { sendWhole(out, full: false) }
    }

    // MARK: twenty times a second
    func tick() {
        let n = world.now
        if let (_, e) = pairing { if n > e { bye("no_answer") }; return }
        if device == nil { if n - began > 5 { bye("too_slow") }; return }
        if n - heard > 3 { server.release(device!) }
        if n - heard > 10 { bye("quiet"); return }
        if outbox > 262_144 { overSince = overSince ?? n; if n - overSince! > 10 { bye("link_slow") }; return } else { overSince = nil }
        if server.busy { return }
        if n - sentState >= 1 / rate - 0.01 {
            var c: Obj = [:], gone = false
            for p in parts { let v = view(p); if v == nil, shadow[p] != nil { c[p] = .null; shadow[p] = nil; gone = true } else if let v, let x = change(from: shadow[p], to: v) {
                // While it plays, the running position alone is no news: it is not sent and not taken as sent.
                if p == "transport", let t = x.object, Set(t.keys).isSubset(of: ["at", "clock"]), world.changed[p]! <= sentSeq { continue }
                c[p] = x; shadow[p] = v
            } }
            if !c.isEmpty || gone { sentState = n; sentSeq = world.seq; send(["t": "state", "seq": .number(Double(world.seq)), "parts": .object(c)]) }
        }
        if metersRate > 0, n - sentMeters >= 1 / metersRate - 0.01, outbox < 65536 {
            sentMeters = n; let on = world.playing == "playing"
            let b = abs(sin(n * world.tempo / 60 * .pi)), l = on ? -24 + 16 * b : -90.0
            func r(_ x: Double) -> JSON { .number((x * 10).rounded() / 10) }
            send(["t": "meters", "channels": [["level": r(l), "peak": r(on ? l + 4 : -90)], ["level": r(on ? l - 1 : -90), "peak": r(on ? l + 3 : -90)]], "low": r(on ? b : 0), "mid": r(on ? 0.5 : 0), "high": r(on ? 1 - b : 0), "beat": .bool(on && b < 0.3)])
        }
        if let p = pictures.first, outbox < 20000 { pictures.removeFirst(); put(p, .binary) }
    }
    private var sentSeq = 0

    // MARK: sending
    static func refusal(_ id: String, _ why: String, name: String? = nil, retry: Int? = nil, say: String? = nil) -> JSON {
        var o: Obj = ["t": "no", "id": .string(id), "why": .string(why), "say": .string(say ?? refusalText[why]!)]
        if let name { o["name"] = .string(name) }; if let retry { o["retry_ms"] = .number(Double(retry)) }
        return .object(o)
    }
    func no(_ id: String, _ why: String, retry: Int? = nil) { send(Session.refusal(id, why, retry: retry)) }
    func send(_ m: JSON) { put(m.data, .text) }
    private func put(_ d: Data, _ op: NWProtocolWebSocket.Opcode) {
        if ended { return }
        outbox += d.count
        let go = { [weak self] in
            guard let self else { return }
            connection.send(content: d, contentContext: .init(identifier: "m", metadata: [NWProtocolWebSocket.Metadata(opcode: op)]), completion: .contentProcessed { [weak self] _ in self?.outbox -= d.count })
        }
        guard server.settings.slow else { go(); return }
        lineFree = max(lineFree, world.now) + Double(d.count) / 25000 // about 200 kbit/s
        server.queue.asyncAfter(deadline: .now() + (lineFree - world.now) + 0.06, execute: go)
    }
    func bye(_ why: String, retry: Int? = nil) {
        if ended { return }
        var o: Obj = ["t": "bye", "why": .string(why), "say": .string(goodbyeText[why]!)]; if let retry { o["retry_ms"] = .number(Double(retry)) }
        send(.object(o)); server.say("BYE \(why)")
        let c = connection, m = NWProtocolWebSocket.Metadata(opcode: .close); m.closeCode = .protocolCode(.normalClosure)
        end()
        server.queue.asyncAfter(deadline: .now() + (server.settings.slow ? 0.5 : 0.02)) { c.send(content: nil, contentContext: .init(identifier: "c", metadata: [m]), completion: .contentProcessed { _ in }) }
        server.queue.asyncAfter(deadline: .now() + 0.7) { c.cancel() }
    }
    func cut() { connection.forceCancel(); end() }
    /// Pieces of 16 KB, each after 8 bytes: the transfer's number and where the piece belongs, both most significant byte first.
    func sendPicture(_ d: Data) -> Int {
        transfers += 1; var at = 0
        while at < d.count {
            var p = Data(); for v in [UInt32(transfers), UInt32(at)] { withUnsafeBytes(of: v.bigEndian) { p.append(contentsOf: $0) } }
            p += d[at..<min(at + 16384, d.count)]; pictures.append(p); at += 16384
        }
        return transfers
    }
}

func madeUpPicture() -> Data {
    let c = CGContext(data: nil, width: 480, height: 270, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    for i in 0..<2600 { let x = Double(i % 65) * 7.4, y = Double(i / 65) * 6.8; c.setFillColor(red: 0.2 + x / 700, green: Double.random(in: 0.1...0.3), blue: 0.35 + y / 500, alpha: 1); c.fill(CGRect(x: x, y: y, width: 7.4, height: 6.8)) }
    let d = NSMutableData(), t = CGImageDestinationCreateWithData(d, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(t, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary); CGImageDestinationFinalize(t); return d as Data
}
