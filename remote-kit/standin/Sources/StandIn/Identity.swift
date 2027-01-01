// The stand-in's own key and certificate. In memory; the Keychain is never used.
import CryptoKit
import Foundation
import RemoteContract
import Security

struct Identity {
    let key: P256.Signing.PrivateKey
    let secIdentity: SecIdentity
    let fingerprint: Data
    let macID: String

    init(key: P256.Signing.PrivateKey = .init(), macID: String = Data.random(8).base64url) {
        self.key = key; self.macID = macID
        fingerprint = RemoteContract.fingerprint(publicKey: key.publicKey.x963Representation)!
        let der = Identity.certificate(key)
        var e: Unmanaged<CFError>?
        let a = [kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeyClass: kSecAttrKeyClassPrivate, kSecAttrKeySizeInBits: 256, kSecAttrIsPermanent: false] as [CFString: Any]
        let sk = SecKeyCreateWithData(key.x963Representation as CFData, a as CFDictionary, &e)!
        secIdentity = SecIdentityCreate(nil, SecCertificateCreateWithData(nil, der as CFData)!, sk)!
    }
    // A self-made X.509 certificate. Nobody checks its name or dates; only its public key counts.
    static func certificate(_ key: P256.Signing.PrivateKey) -> Data {
        func tlv(_ t: UInt8, _ v: Data) -> Data {
            var o = Data([t])
            if v.count < 128 { o.append(UInt8(v.count)) } else if v.count < 256 { o.append(contentsOf: [0x81, UInt8(v.count)]) } else { o.append(contentsOf: [0x82, UInt8(v.count >> 8), UInt8(v.count & 255)]) }
            return o + v
        }
        let alg = tlv(0x30, tlv(6, Data(hex: "2a8648ce3d040302")))
        let name = tlv(0x30, tlv(0x31, tlv(0x30, tlv(6, Data(hex: "550403")) + tlv(0x0C, Data("AV Gen".utf8)))))
        let dates = tlv(0x30, tlv(0x17, Data("200101000000Z".utf8)) + tlv(0x18, Data("20560101000000Z".utf8)))
        var serial = Data.random(16); serial[0] = serial[0] & 0x7F | 1
        let body = tlv(0x30, tlv(0xA0, tlv(2, Data([2]))) + tlv(2, serial) + alg + name + dates + name + spkiStart + key.publicKey.x963Representation)
        let sig = try! key.signature(for: body).derRepresentation
        return tlv(0x30, body + alg + tlv(3, Data([0]) + sig))
    }
}
