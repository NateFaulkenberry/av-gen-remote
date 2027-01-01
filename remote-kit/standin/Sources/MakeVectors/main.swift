// swift run make-vectors <folder>         writes the vectors that have signatures or hashes in them
// swift run make-vectors --check <folder> checks every vector file against the code the stand-in runs
// Every key and secret here is a TEST key, made from a printed seed. Never use one for anything else.
import CryptoKit
import Foundation
import RemoteContract

typealias O = [String: JSON]
let note: JSON = "TEST KEYS. Made for these vectors only; the private keys are public."
func testKey(_ seed: String) -> P256.Signing.PrivateKey { try! P256.Signing.PrivateKey(rawRepresentation: Data(SHA256.hash(data: Data(seed.utf8)))) }
func b(_ d: Data) -> JSON { .string(d.base64url) }
func sig(_ k: P256.Signing.PrivateKey, _ d: Data) -> Data { try! k.signature(for: d).derRepresentation }
let mac = testKey("TEST KEY Mac"), login = testKey("TEST KEY login"), face = testKey("TEST KEY face"), other = testKey("TEST KEY other")
func fill(_ s: String, _ n: Int = 32) -> Data { Data(SHA256.hash(data: Data(("TEST " + s).utf8))).prefix(n) }
let fp = fingerprint(publicKey: mac.publicKey.x963Representation)!
let here = ConnectionValues(fingerprint: fp, session: fill("session")), there = ConnectionValues(fingerprint: fp, session: fill("session of another connection"))
let secret = fill("secret", 16), nonce = fill("nonce"), challenge = fill("challenge"), device = "d_" + fill("device", 16).base64url, message = "msg_" + fill("message", 16).base64url

func conn(_ c: ConnectionValues) -> O { ["fingerprint": b(c.fingerprint), "session": b(c.session)] }
var files: [String: JSON] = [:]
func file(_ n: String, _ about: String, _ cases: [O], _ more: O = [:]) { files[n] = .object(["about": .string(about), "note": note, "cases": .array(cases.map { .object($0) })].merging(more) { $1 }) }
func key(_ s: String, _ k: P256.Signing.PrivateKey) -> JSON { ["test_seed": .string(s), "test_private": b(k.rawRepresentation), "public": b(k.publicKey.x963Representation)] }

func make() {
    file("fingerprint", "The Mac's fingerprint: SHA-256 of the 91-byte DER SubjectPublicKeyInfo of its P-256 key.", [
        ["name": "a right key", "public": b(mac.publicKey.x963Representation), "spki_hex": .string((spkiStart + mac.publicKey.x963Representation).hex), "fingerprint": b(fp), "ok": true],
        ["name": "another key gives another fingerprint", "public": b(other.publicKey.x963Representation), "fingerprint": b(fp), "ok": false],
        ["name": "a compressed key is not accepted", "public": b(mac.publicKey.compressedRepresentation), "fingerprint": b(fp), "ok": false]], ["keys": ["mac": key("TEST KEY Mac", mac)]])
    let good = PairingCode(fingerprint: fp, secret: secret, mac: fill("mac id", 8).base64url, name: "Studio Mac", port: 47117, hosts: ["192.0.2.10", "fe80::1%en0", "studio-mac.local"]).text
    func code(_ n: String, _ t: String, _ fault: String?) -> O { var o: O = ["name": .string(n), "text": .string(t), "ok": .bool(fault == nil)]; if let fault { o["fault"] = .string(fault) } else if let c = try? PairingCode(text: t) { o["gives"] = ["fingerprint": b(c.fingerprint), "secret": b(c.secret), "mac": .string(c.mac), "name": .string(c.name), "port": .number(Double(c.port)), "hosts": .array(c.hosts.map { .string($0) })] }; return o }
    file("pairing-code", "The text in the QR code. Faults: notACode, otherVersion, badValue.", [
        code("right", good, nil), code("spaces and line ends around it", "  \(good)\n", nil), code("a field nobody knows is ignored", good + "&z=1", nil), code("a name with an emoji", good.replacingOccurrences(of: "Studio%20Mac", with: "Ana%E2%80%99s%20Mac%20%F0%9F%8E%B9"), nil),
        code("version 2", good.replacingOccurrences(of: ":1?", with: ":2?"), "otherVersion"), code("a web address", "https://example.com/?k=1", "notACode"),
        code("a short secret", good.replacingOccurrences(of: "s=" + secret.base64url, with: "s=AAAA"), "badValue"), code("padding in the secret", good.replacingOccurrences(of: secret.base64url, with: secret.base64url + "%3D%3D"), "badValue"),
        code("no secret", good.replacingOccurrences(of: "&s=" + secret.base64url, with: ""), "badValue"), code("the secret twice", good + "&s=" + secret.base64url, "badValue"), code("port 0", good.replacingOccurrences(of: "p=47117", with: "p=0"), "badValue")])
    func proof(_ n: String, _ c: ConnectionValues = here, name: String = "Ana's iPhone", faceKey: Data? = face.publicKey.x963Representation, with s: Data = secret, sent: String? = nil, ok: Bool = true, over: ConnectionValues? = nil, nonceUsed: Data = nonce) -> O {
        let k = login.publicKey.x963Representation, bytes = pairingBytes(c, nonce: nonce, key: k, faceKey: faceKey, name: sent ?? name, kind: "iphone")
        let p = pairingProof(secret: s, pairingBytes(over ?? c, nonce: nonceUsed, key: k, faceKey: faceKey, name: name, kind: "iphone"))
        var o: O = ["name": .string(n), "secret": b(secret), "nonce": b(nonce), "key": b(k), "device_name": .string(sent ?? name), "kind": "iphone", "bytes_hex": .string(bytes.hex), "proof": b(p), "ok": .bool(ok)]
        if let faceKey { o["face_key"] = b(faceKey) }; return o.merging(conn(c)) { $1 }
    }
    file("pairing-proof", "HMAC-SHA256 with the code's secret (16 bytes) over bytes_hex. bytes_hex is what the receiver builds from the other values.", [
        proof("right"), proof("without a Face ID key: an empty field", faceKey: nil), proof("a name with more than ASCII, in UTF-8", name: "Zoë’s iPhone 🎹"),
        proof("made with another secret", with: Data(count: 16), ok: false), proof("made for another connection", ok: false, over: there), proof("made with an old nonce", ok: false, nonceUsed: fill("old nonce")), proof("the name was changed on the way", sent: "Eve's iPhone", ok: false)])
    func signed(_ n: String, _ right: Data, _ signed: Data, _ k: P256.Signing.PrivateKey, _ pub: P256.Signing.PrivateKey, _ more: O, ok: Bool, raw: Bool = false) -> O {
        let s = raw ? try! k.signature(for: signed).rawRepresentation : sig(k, signed)
        return ["name": .string(n), "public": b(pub.publicKey.x963Representation), "bytes_hex": .string(right.hex), "sig": b(s), "ok": .bool(ok)].merging(more) { $1 }
    }
    let l = loginBytes(here, nonce: nonce, device: device), lm = conn(here).merging(["nonce": b(nonce), "device": .string(device)]) { $1 }
    file("login-signature", "ECDSA P-256 with SHA-256 over bytes_hex, signature in DER. Your own signature will differ each time: check it with the public key, don't compare it.", [
        signed("right", l, l, login, login, lm, ok: true), signed("signed with another key", l, l, other, login, lm, ok: false), signed("signed for another connection", l, loginBytes(there, nonce: nonce, device: device), login, login, lm, ok: false),
        signed("an old nonce", l, loginBytes(here, nonce: fill("old nonce"), device: device), login, login, lm, ok: false), signed("another device's id", l, loginBytes(here, nonce: nonce, device: "d_AAAAAAAAAAAAAAAAAAAAAA"), login, login, lm, ok: false), signed("64 plain bytes, not DER", l, l, login, login, lm, ok: false, raw: true)], ["keys": ["login": key("TEST KEY login", login)]])
    let u = unlockBytes(here, challenge: challenge, device: device), um = conn(here).merging(["challenge": b(challenge), "device": .string(device)]) { $1 }
    file("unlock-signature", "For prompt.unlock: signed with the Face ID key.", [signed("right", u, u, face, face, um, ok: true), signed("signed with the login key", u, u, login, face, um, ok: false), signed("a login signature used here", u, l, face, face, um, ok: false)], ["keys": ["face": key("TEST KEY face", face)]])
    let text = "Please keep the lamp warm.\u{200B} Thanks.\n", a = approvalBytes(here, challenge: challenge, device: device, message: message, textHash: textHash(text)), am = um.merging(["message": .string(message), "text": .string(text), "hash": b(textHash(text))]) { $1 }
    file("approval-signature", "For door.approve: signed with the Face ID key, for one text only.", [signed("right", a, a, face, face, am, ok: true),
        signed("the text was trimmed before it was hashed", a, approvalBytes(here, challenge: challenge, device: device, message: message, textHash: textHash("Please keep the lamp warm.\u{200B} Thanks.")), face, face, am, ok: false),
        signed("signed for another message", a, approvalBytes(here, challenge: challenge, device: device, message: "msg_other", textHash: textHash(text)), face, face, am, ok: false), signed("an unlock signature used here", a, u, face, face, am, ok: false)], ["keys": ["face": key("TEST KEY face", face)]])
    func t(_ n: String, _ s: String) -> O { ["name": .string(n), "text": .string(s), "utf8_hex": .string(Data(s.utf8).hex), "hash": b(textHash(s)), "hidden": .array(hiddenCharacters(in: s).map { ["at": .number(Double($0.at)), "length": 1, "name": .string($0.name), "code": .string($0.code)] }), "ok": true] }
    var wrong = t("the two ways to write é are two texts", "caf\u{e9}"); wrong["text"] = "cafe\u{301}"; wrong["ok"] = false
    file("text-hash", "SHA-256 of the text's UTF-8 bytes as they came, and the characters a person can't see. `at` counts Unicode scalars, not letters as Swift counts them.", [t("plain", "The fog can stay as it is."), t("one kind of é", "caf\u{e9}"), t("the other kind", "cafe\u{301}"), wrong, t("line ends stay", "One\r\nTwo\n"), t("an emoji before a hidden character", "👩🏽‍🎤 sings\u{200B}!"), t("text that runs backwards", "a\u{202E}b"), t("empty", "")])
}

func check(_ dir: URL) -> Bool {
    var right = 0, wrong = 0
    func c(_ f: String, _ x: JSON, _ got: Bool) { if got == (x["ok"]?.bool ?? true) { right += 1 } else { wrong += 1; print("WRONG \(f): \(x["name"]?.string ?? "?")") } }
    func d(_ x: JSON, _ k: String) -> Data { x[k]?.string.flatMap { Data(base64url: $0) } ?? Data() }
    for u in try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter({ $0.pathExtension == "json" }).sorted(by: { $0.path < $1.path }) {
        let j = JSON(data: try! Data(contentsOf: u))!, f = u.deletingPathExtension().lastPathComponent
        for x in j["cases"]!.array! {
            let v = ConnectionValues(fingerprint: d(x, "fingerprint"), session: d(x, "session"))
            func signature(_ b: Data) { c(f, x, b.hex == x["bytes_hex"]!.string! && signatureIsRight(d(x, "sig"), b, publicKey: d(x, "public"))) }
            switch f {
            case "fingerprint": c(f, x, fingerprint(publicKey: d(x, "public")) == d(x, "fingerprint"))
            case "pairing-code":
                do { let p = try PairingCode(text: x["text"]!.string!); c(f, x, b(p.fingerprint) == x["gives"]?["fingerprint"] && p.hosts.map { .string($0) } == x["gives"]?["hosts"]?.array && .string(p.name) == x["gives"]?["name"]) } catch { c(f, x, "\(error)" != x["fault"]?.string) }
            case "pairing-proof":
                let p = pairingBytes(v, nonce: d(x, "nonce"), key: d(x, "key"), faceKey: x["face_key"] == nil ? nil : d(x, "face_key"), name: x["device_name"]!.string!, kind: x["kind"]!.string!)
                c(f, x, p.hex == x["bytes_hex"]!.string! && pairingProofIsRight(d(x, "proof"), secret: d(x, "secret"), p))
            case "login-signature": signature(loginBytes(v, nonce: d(x, "nonce"), device: x["device"]!.string!))
            case "unlock-signature": signature(unlockBytes(v, challenge: d(x, "challenge"), device: x["device"]!.string!))
            case "approval-signature": signature(approvalBytes(v, challenge: d(x, "challenge"), device: x["device"]!.string!, message: x["message"]!.string!, textHash: textHash(x["text"]!.string!)))
            case "text-hash": c(f, x, textHash(x["text"]!.string!) == d(x, "hash") && hiddenCharacters(in: x["text"]!.string!).map { .number(Double($0.at)) } == x["hidden"]!.array!.map { $0["at"]! })
            case "state-join":
                var s = RemoteState(); for m in x["messages"]!.array! { s.join(m) }; c(f, x, .object(s.parts) == x["parts"]! && s.seq == x["seq"]!.int!)
            default: break // messages.json is checked against the schema
            }
        }
    }
    print("\(right) right, \(wrong) wrong"); return wrong == 0
}

let a = CommandLine.arguments
if a.count == 3, a[1] == "--check" { exit(check(URL(fileURLWithPath: a[2])) ? 0 : 1) }
guard a.count == 2 else { print("make-vectors <folder>, or make-vectors --check <folder>"); exit(2) }
make()
let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
for (n, v) in files { try! (e.encode(v) + Data("\n".utf8)).write(to: URL(fileURLWithPath: a[1]).appendingPathComponent(n + ".json")) }
print("\(files.count) files")
