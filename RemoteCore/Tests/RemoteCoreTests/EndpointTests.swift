import Network
@testable import RemoteCore
import Testing

@Suite("An address becomes a URL") struct EndpointTests {
    @Test(arguments: [
        ("192.0.2.10", "wss://192.0.2.10:47117/"),
        ("fe80::1%en0", "wss://[fe80::1%25en0]:47117/"),
        ("studio-mac.local", "wss://studio-mac.local:47117/"),
    ]) func url(_ host: String, _ expected: String) {
        guard case .url(let url) = MacConnection.endpoint(host: host, port: 47117) else { Issue.record("no URL for \(host)"); return }
        #expect(url.absoluteString == expected)
    }
}
