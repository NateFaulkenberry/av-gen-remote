// The exact bytes of the contract: text form of binary values, the strings that are signed, the fingerprint, the pairing code.
import CryptoKit
import Foundation

// MARK: binary values in JSON: base64url without padding (RFC 4648, section 5)

public extension Data {
    var base64url: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    /// Strict: nil for padding, for the other alphabet, and when the unused last bits are not zero.
    init?(base64url s: String) {
        guard s.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) || $0 == 45 || $0 == 95 }) else { return nil }
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b += String(repeating: "=", count: (4 - b.count % 4) % 4)
        guard let d = Data(base64Encoded: b), d.base64url == s else { return nil }
        self = d
    }
    init(hex: String) {
        var d = Data(), i = hex.startIndex
        while i < hex.endIndex { let j = hex.index(i, offsetBy: 2); d.append(UInt8(hex[i..<j], radix: 16)!); i = j }
        self = d
    }
    var hex: String { map { String(format: "%02x", $0) }.joined() }
    static func random(_ n: Int) -> Data { Data((0..<n).map { _ in UInt8.random(in: 0...255) }) } // the system's secure generator
}

// MARK: what is signed

/// Each field goes in as its length (4 bytes, most significant first) and then its bytes. So no two lists of fields give
/// the same bytes.
public func joined(_ fields: [Data]) -> Data {
    var out = Data()
    for f in fields { withUnsafeBytes(of: UInt32(f.count).bigEndian) { out.append(contentsOf: $0) }; out.append(f) }
    return out
}
private func utf8(_ s: String) -> Data { Data(s.utf8) }

/// The values of one connection. `session` is the TLS exporter value, 32 bytes, label "EXPORTER-avgen-remote", no context.
public struct ConnectionValues: Sendable {
    public var fingerprint: Data
    public var session: Data
    public init(fingerprint: Data, session: Data) { self.fingerprint = fingerprint; self.session = session }
}
public let exporterLabel = "EXPORTER-avgen-remote"
public let webSocketProtocol = "avgen.remote.v1"
public let bonjourType = "_avgen-remote._tcp"

public func pairingBytes(_ c: ConnectionValues, nonce: Data, key: Data, faceKey: Data?, name: String, kind: String) -> Data {
    joined([utf8("avgen-remote/1 pair"), c.fingerprint, c.session, nonce, key, faceKey ?? Data(), utf8(name), utf8(kind)])
}
public func pairingProof(secret: Data, _ bytes: Data) -> Data { Data(HMAC<SHA256>.authenticationCode(for: bytes, using: SymmetricKey(data: secret))) }
public func pairingProofIsRight(_ proof: Data, secret: Data, _ bytes: Data) -> Bool { HMAC<SHA256>.isValidAuthenticationCode(proof, authenticating: bytes, using: SymmetricKey(data: secret)) }

public func loginBytes(_ c: ConnectionValues, nonce: Data, device: String) -> Data {
    joined([utf8("avgen-remote/1 login"), c.fingerprint, c.session, nonce, utf8(device), utf8("1")])
}
public func unlockBytes(_ c: ConnectionValues, challenge: Data, device: String) -> Data {
    joined([utf8("avgen-remote/1 unlock"), c.fingerprint, c.session, challenge, utf8(device)])
}
public func approvalBytes(_ c: ConnectionValues, challenge: Data, device: String, message: String, textHash: Data) -> Data {
    joined([utf8("avgen-remote/1 approve"), c.fingerprint, c.session, challenge, utf8(device), utf8(message), textHash])
}
/// SHA-256 of the text's UTF-8 bytes exactly as they came: nothing trimmed, nothing normalised.
public func textHash(_ text: String) -> Data { Data(SHA256.hash(data: Data(text.utf8))) }

public func signatureIsRight(_ der: Data, _ bytes: Data, publicKey x963: Data) -> Bool {
    guard let k = try? P256.Signing.PublicKey(x963Representation: x963), let s = try? P256.Signing.ECDSASignature(derRepresentation: der) else { return false }
    return k.isValidSignature(s, for: bytes)
}

// MARK: the Mac's fingerprint

/// What stands before the 65 bytes of a P-256 key in its SubjectPublicKeyInfo.
public let spkiStart = Data(hex: "3059301306072a8648ce3d020106082a8648ce3d030107034200")
/// SHA-256 of the DER SubjectPublicKeyInfo (91 bytes) of the certificate's public key.
public func fingerprint(publicKey x963: Data) -> Data? {
    guard x963.count == 65, x963.first == 4 else { return nil }
    return Data(SHA256.hash(data: spkiStart + x963))
}

// MARK: the pairing code

/// avgen-remote:1?k=<fingerprint>&s=<secret>&i=<Mac's id>&m=<Mac's name>&p=<port>&h=<address>&h=<address>
public struct PairingCode: Equatable, Sendable {
    public var fingerprint: Data, secret: Data, mac: String, name: String, port: UInt16, hosts: [String]
    public init(fingerprint: Data, secret: Data, mac: String, name: String, port: UInt16, hosts: [String]) {
        self.fingerprint = fingerprint; self.secret = secret; self.mac = mac; self.name = name; self.port = port; self.hosts = hosts
    }
    public enum Fault: String, Error { case notACode, otherVersion, badValue }
    private static let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    public var text: String {
        let e = { (s: String) in s.addingPercentEncoding(withAllowedCharacters: Self.plain)! }
        return "avgen-remote:1?k=\(fingerprint.base64url)&s=\(secret.base64url)&i=\(mac)&m=\(e(name))&p=\(port)" + hosts.map { "&h=" + e($0) }.joined()
    }
    public init(text: String) throws {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.utf8.count <= 1024, t.hasPrefix("avgen-remote:"), let q = t.firstIndex(of: "?") else { throw Fault.notACode }
        guard t[t.index(t.startIndex, offsetBy: 13)..<q] == "1" else { throw Fault.otherVersion }
        var one: [String: String] = [:], hosts: [String] = []
        for pair in t[t.index(after: q)...].split(separator: "&") {
            guard let eq = pair.firstIndex(of: "="), let v = String(pair[pair.index(after: eq)...]).removingPercentEncoding else { throw Fault.badValue }
            let k = String(pair[..<eq])
            if k == "h" { hosts.append(v); continue }
            guard one[k] == nil else { throw Fault.badValue } // the same letter twice
            one[k] = v
        }
        guard let k = one["k"].flatMap({ Data(base64url: $0) }), k.count == 32, let s = one["s"].flatMap({ Data(base64url: $0) }), s.count == 16,
              let i = one["i"], Data(base64url: i)?.count == 8, let p = one["p"].flatMap({ UInt16($0) }), p > 0, hosts.count <= 8 else { throw Fault.badValue }
        self.init(fingerprint: k, secret: s, mac: i, name: String((one["m"] ?? "").prefix(64)), port: p, hosts: hosts)
    }
}
