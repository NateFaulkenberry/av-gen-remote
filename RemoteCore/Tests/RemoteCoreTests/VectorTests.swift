import Foundation
import RemoteContract
import Testing

/// Every file in `remote-kit/vectors/`, the wrong cases too (handoff section 12, step 2).
@Suite("The kit's vectors") struct VectorTests {
    @Test func everyFileHasATest() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Kit.folder.appending(path: "vectors").path).filter { $0.hasSuffix(".json") }
        #expect(Set(files) == ["approval-signature.json", "fingerprint.json", "login-signature.json", "messages.json", "pairing-code.json",
                               "pairing-proof.json", "state-join.json", "text-hash.json", "unlock-signature.json"])
    }

    @Test(arguments: try Kit.cases("fingerprint")) func fingerprint(_ c: Kit.Case) {
        #expect((RemoteContract.fingerprint(publicKey: c.data("public")) == c.data("fingerprint")) == c.ok)
    }

    @Test(arguments: try Kit.cases("pairing-code")) func pairingCode(_ c: Kit.Case) {
        do {
            let code = try PairingCode(text: c.text("text")), gives = c.value["gives"]
            #expect(c.ok)
            #expect(code.fingerprint.base64url == gives?["fingerprint"]?.string)
            #expect(code.secret.base64url == gives?["secret"]?.string)
            #expect(code.mac == gives?["mac"]?.string)
            #expect(code.name == gives?["name"]?.string)
            #expect(Int(code.port) == gives?["port"]?.int)
            #expect(code.hosts == gives?["hosts"]?.array?.compactMap(\.string))
        } catch {
            #expect(!c.ok)
            #expect((error as? PairingCode.Fault)?.rawValue == c.text("fault"))
        }
    }

    @Test(arguments: try Kit.cases("pairing-proof")) func pairingProof(_ c: Kit.Case) {
        let bytes = pairingBytes(c.values, nonce: c.data("nonce"), key: c.data("key"), faceKey: c.value["face_key"] == nil ? nil : c.data("face_key"),
                                 name: c.text("device_name"), kind: c.text("kind"))
        #expect((bytes.hex == c.text("bytes_hex") && pairingProofIsRight(c.data("proof"), secret: c.data("secret"), bytes)) == c.ok)
    }

    private func signature(_ c: Kit.Case, _ bytes: Data) {
        #expect((bytes.hex == c.text("bytes_hex") && signatureIsRight(c.data("sig"), bytes, publicKey: c.data("public"))) == c.ok)
    }

    @Test(arguments: try Kit.cases("login-signature")) func loginSignature(_ c: Kit.Case) {
        signature(c, loginBytes(c.values, nonce: c.data("nonce"), device: c.text("device")))
    }

    @Test(arguments: try Kit.cases("unlock-signature")) func unlockSignature(_ c: Kit.Case) {
        signature(c, unlockBytes(c.values, challenge: c.data("challenge"), device: c.text("device")))
    }

    @Test(arguments: try Kit.cases("approval-signature")) func approvalSignature(_ c: Kit.Case) {
        signature(c, approvalBytes(c.values, challenge: c.data("challenge"), device: c.text("device"), message: c.text("message"), textHash: textHash(c.text("text"))))
    }

    @Test(arguments: try Kit.cases("text-hash")) func hash(_ c: Kit.Case) {
        #expect((textHash(c.text("text")) == c.data("hash")) == c.ok)
        if c.ok { #expect(hiddenCharacters(in: c.text("text")).map(\.at) == c.value["hidden"]?.array?.compactMap { $0["at"]?.int }) }
    }

    @Test(arguments: try Kit.cases("state-join")) func stateJoin(_ c: Kit.Case) {
        var state = RemoteState()
        for message in c.value["messages"]?.array ?? [] { state.join(message) }
        #expect((.object(state.parts) == c.value["parts"] && state.seq == c.value["seq"]?.int) == c.ok)
    }

    @Test(arguments: try Kit.cases("messages")) func message(_ c: Kit.Case) throws {
        let message = try #require(c.value["message"])
        #expect(try Schema().accepts(message, as: c.text("from") == "app" ? "to_mac" : "from_mac") == c.ok)
    }
}
