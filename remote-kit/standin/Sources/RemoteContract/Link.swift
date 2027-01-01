// One connection to a Mac: TLS 1.3, the fingerprint check, WebSocket. The app can use this file as it is.
// It knows nothing of logins and commands. All calls and callbacks are on `queue`.
import CryptoKit
import Foundation
import Network
import Security

public final class Link: @unchecked Sendable {
    public enum End: Error, Equatable { case notTheMac, refused(String), closed }
    public let queue: DispatchQueue
    public var onReady: ((ConnectionValues) -> Void)?
    public var onMessage: ((JSON) -> Void)?
    public var onBinary: ((Data) -> Void)?
    /// Called once.
    public var onEnd: ((End) -> Void)?
    private let connection: NWConnection
    private let pin: Data
    private var wrongMac = false, ended = false

    public init(host: NWEndpoint.Host, port: NWEndpoint.Port, fingerprint pin: Data, queue: DispatchQueue) {
        self.queue = queue; self.pin = pin
        let tls = NWProtocolTLS.Options()
        let wrong = Box()
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv13)
        sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { _, trust, done in
            let t = sec_trust_copy_ref(trust).takeRetainedValue()
            guard let chain = SecTrustCopyCertificateChain(t) as? [SecCertificate], let leaf = chain.first, let k = SecCertificateCopyKey(leaf),
                  let raw = SecKeyCopyExternalRepresentation(k, nil) as Data?, fingerprint(publicKey: raw) == pin else { wrong.value = true; done(false); return }
            done(true)
        }, queue)
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true; tcp.connectionTimeout = 5
        let p = NWParameters(tls: tls, tcp: tcp)
        let ws = NWProtocolWebSocket.Options(); ws.autoReplyPing = true; ws.maximumMessageSize = 65536; ws.setSubprotocols([webSocketProtocol])
        p.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        // A WebSocket wants a URL. The host's name in it is never checked, only the fingerprint is.
        connection = NWConnection(to: Link.endpoint(host, port), using: p)
        connection.stateUpdateHandler = { [weak self] s in
            guard let self else { return }
            switch s {
            case .ready:
                let m = self.connection.metadata(definition: NWProtocolTLS.definition) as! NWProtocolTLS.Metadata
                guard let v = sec_protocol_metadata_create_secret(m.securityProtocolMetadata, exporterLabel.utf8.count, exporterLabel, 32) else { self.finish(.refused("no session value")); return }
                self.receive()
                self.onReady?(ConnectionValues(fingerprint: pin, session: Data(v as DispatchData)))
            case .waiting(let e), .failed(let e): self.finish(wrong.value ? .notTheMac : .refused("\(e)"))
            case .cancelled: self.finish(.closed)
            default: break
            }
        }
    }
    static func endpoint(_ host: NWEndpoint.Host, _ port: NWEndpoint.Port) -> NWEndpoint {
        let h = "\(host)".replacingOccurrences(of: "%", with: "%25")
        return URL(string: "wss://\(h.contains(":") ? "[\(h)]" : h):\(port)/").map { .url($0) } ?? .hostPort(host: host, port: port)
    }
    private final class Box: @unchecked Sendable { var value = false }
    public func start() { connection.start(queue: queue) }
    public func send(_ m: JSON) { sendText(m.data) }
    public func sendText(_ d: Data) {
        let c = NWConnection.ContentContext(identifier: "message", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        connection.send(content: d, contentContext: c, completion: .contentProcessed { _ in })
    }
    public func close() { connection.cancel() }
    /// As when the network goes away: no goodbye.
    public func cut() { connection.forceCancel() }
    private func finish(_ e: End) { if ended { return }; ended = true; connection.cancel(); onEnd?(e) }
    private func receive() {
        connection.receiveMessage { [weak self] d, c, _, e in
            guard let self else { return }
            if let m = c?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata {
                switch m.opcode {
                case .text: if let d, let j = JSON(data: d) { self.onMessage?(j) }
                case .binary: if let d { self.onBinary?(d) }
                case .close: self.finish(.closed); return
                default: break
                }
            }
            if e != nil || (d == nil && c == nil) { self.finish(.closed); return }
            self.receive()
        }
    }
}
