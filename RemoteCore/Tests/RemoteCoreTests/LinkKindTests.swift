import RemoteContract
import RemoteCore
import Testing

@Suite("How the Mac is reached") struct LinkKindTests {
    private func link(_ value: String) throws -> LinkKind? {
        let message = try MacMessage([
            "t": "welcome", "v": 1, "app": "1.2.0", "mac_name": "Studio Mac", "name": "iPhone", "epoch": "e_1", "seq": 1, "resumed": false,
            "can": ["watch"], "clock": 0, "link": .string(value),
        ])
        guard case .welcome(let welcome) = message else { return nil }
        return welcome.link
    }

    @Test func theOnesWeKnow() throws {
        #expect(try link("wifi") == .wifi && link("cable") == .cable && link("bluetooth") == .bluetooth && link("local") == .local)
    }

    /// The kit's protocol has "vpn", which this app doesn't support, and a newer Mac may have others. The login goes on without a name for it.
    @Test(arguments: ["vpn", "carrier_pigeon"]) func theOthersHaveNoName(_ value: String) throws { #expect(try link(value) == nil) }
}
