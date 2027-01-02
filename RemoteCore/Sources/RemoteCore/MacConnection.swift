import Foundation
import Network
import os
import RemoteContract
import Security
import Synchronization

/// One connection to a Mac: TLS 1.3, the fingerprint check, WebSocket (handoff sections 3 and 4).
/// It knows nothing of logins and commands. Events come in order, on a queue of its own.
public final class MacConnection: Sendable {
    public enum Event: Sendable {
        /// The fingerprint was right. Before this nothing can be sent.
        case ready(ConnectionValues)
        /// It can't be made yet and goes on waiting. True: the system says that the app may not use the local network,
        /// which is also so while its question is still on the screen. May come more than once.
        case waiting(localNetwork: Bool)
        case message(JSON), binary(Data)
        /// The last event.
        case ended(End)
    }

    public enum End: Error, Equatable, Sendable {
        case notTheMac, localNetworkDenied, refused(String), closed
        /// Somebody was there, but the line was cut before it was open. The next try may go well.
        case cut
    }

    private struct State {
        var open = false, ended = false, wrongMac = false
        /// Why it would end if its patience were over now.
        var waitingFor: End?
        var limit: DispatchWorkItem?
    }

    /// States and reasons only. Never an address, a key or a message.
    private static let log = Logger(subsystem: "com.avgen.app", category: "connection")

    private let queue = DispatchQueue(label: "com.avgen.app.connection")
    private let connection: NWConnection
    private let state = Mutex(State())
    private let patience: Duration
    private let handler: @Sendable (Event) -> Void

    /// `patience`: how long it may wait before it is given up. Long for the first connection, so that the person can answer
    /// the Local Network question; about 5 seconds when coming back to a known Mac.
    public init(host: String, port: UInt16, fingerprint: Data, patience: Duration = .seconds(60), handler: @escaping @Sendable (Event) -> Void) {
        self.patience = patience
        self.handler = handler
        let wrongMac = WrongMac()
        connection = NWConnection(to: Self.endpoint(host: host, port: port), using: Self.parameters(fingerprint: fingerprint, queue: queue, wrongMac: wrongMac))
        connection.stateUpdateHandler = { [weak self] new in
            guard let self else { return }
            if wrongMac.found { state.withLock { $0.wrongMac = true } }
            take(new, reason: connection.currentPath?.unsatisfiedReason, fingerprint: fingerprint)
        }
    }

    deinit { connection.cancel() }

    public func start() { connection.start(queue: queue) }

    /// Tries again now if it is waiting. For when the app becomes active, as it does after the question was answered.
    public func retry() {
        queue.async { [self] in
            guard !state.withLock(\.ended), case .waiting = connection.state else { return }
            Self.log.info("trying again")
            connection.restart()
        }
    }

    public func send(_ message: JSON) { send(text: message.data) }

    public func close() { connection.cancel() }

    /// For tests: text as it stands, which may be no message at all.
    @_spi(Testing) public func send(text: Data) {
        guard state.withLock({ $0.open && !$0.ended }) else { return }
        let context = NWConnection.ContentContext(identifier: "message", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        connection.send(content: text, contentContext: context, completion: .contentProcessed { _ in })
    }

    /// For tests: as when the network goes away, without a goodbye.
    @_spi(Testing) public func cut() { connection.forceCancel() }

    /// For tests: as if the system had said this.
    @_spi(Testing) public func pretend(_ new: NWConnection.State, reason: NWPath.UnsatisfiedReason?) {
        queue.async { self.take(new, reason: reason, fingerprint: Data()) }
    }

    // MARK: What the system says

    private func take(_ new: NWConnection.State, reason: NWPath.UnsatisfiedReason?, fingerprint: Data) {
        let (ended, wrongMac) = state.withLock { ($0.ended, $0.wrongMac) }
        if ended { return }
        switch new {
        case .ready: opened(fingerprint)
        case .waiting(let error): if wrongMac { finish(.notTheMac) } else { wait(error, reason) }
        case .failed(let error): finish(wrongMac ? .notTheMac : Self.isCut(error) ? .cut : .refused("\(error)"))
        case .cancelled: finish(.closed)
        case .setup, .preparing: break
        @unknown default: break
        }
    }

    private func opened(_ fingerprint: Data) {
        guard let tls = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata,
              let secret = sec_protocol_metadata_create_secret(tls.securityProtocolMetadata, exporterLabel.utf8.count, exporterLabel, 32)
        else { finish(.refused("no session value")); return }
        state.withLock {
            $0.open = true
            $0.limit?.cancel()
            $0.limit = nil
        }
        Self.log.info("ready")
        handler(.ready(ConnectionValues(fingerprint: fingerprint, session: Data(secret as DispatchData))))
        receive()
    }

    /// Waiting is the end only when the other side itself said no. TN3179: the system may refuse at once, before the person
    /// has answered the Local Network question, and goes on by itself afterward.
    private func wait(_ error: NWError, _ reason: NWPath.UnsatisfiedReason?) {
        let localNetwork = reason == .localNetworkDenied
        if !localNetwork, Self.isCut(error) { finish(.cut); return }
        if !localNetwork, Self.isRefusal(error) { finish(.refused("\(error)")); return }
        state.withLock {
            $0.waitingFor = localNetwork ? .localNetworkDenied : .refused("\(error)")
            guard $0.limit == nil else { return }
            let limit = DispatchWorkItem { [weak self] in
                guard let self, let end = state.withLock({ $0.open ? nil : $0.waitingFor }) else { return }
                finish(end)
            }
            $0.limit = limit
            queue.asyncAfter(deadline: .now() + .milliseconds(Int(patience / .milliseconds(1))), execute: limit)
        }
        Self.log.info("waiting, local network denied: \(localNetwork, privacy: .public), \(Self.code(error), privacy: .public)")
        handler(.waiting(localNetwork: localNetwork))
    }

    /// The kind and number of an error, without its text, which may hold an address.
    private static func code(_ error: NWError) -> String {
        switch error {
        case .posix(let code): "posix \(code.rawValue)"
        case .dns(let code): "dns \(code)"
        case .tls(let code): "tls \(code)"
        default: "another error"
        }
    }

    /// The Mac gives up on a handshake that takes too long, as on a weak network.
    private static func isCut(_ error: NWError) -> Bool {
        switch error {
        case .posix(.ECONNRESET), .posix(.ECONNABORTED), .tls(errSSLClosedGraceful), .tls(errSSLClosedAbort), .tls(errSSLClosedNoNotify): true
        default: false
        }
    }

    private static func isRefusal(_ error: NWError) -> Bool {
        switch error {
        case .tls, .posix(.ECONNREFUSED): true
        default: false
        }
    }

    private func finish(_ end: End) {
        let first = state.withLock { state in
            defer { state.ended = true }
            state.limit?.cancel()
            return !state.ended
        }
        guard first else { return }
        connection.cancel()
        Self.log.info("ended: \(end.name, privacy: .public)")
        handler(.ended(end))
    }

    private func receive() {
        connection.receiveMessage { [weak self] data, context, _, error in
            guard let self, !state.withLock(\.ended) else { return }
            switch (context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata)?.opcode {
            // Text that isn't JSON is dropped here; the Mac's silence or its next message decides.
            case .text: if let message = data.flatMap(JSON.init(data:)) { handler(.message(message)) }
            case .binary: if let data { handler(.binary(data)) }
            case .close: finish(.closed); return
            default: break
            }
            if error != nil || (data == nil && context == nil) { finish(.closed); return }
            receive()
        }
    }

    // MARK: How it is opened

    /// Set by the TLS check, which runs before the connection's state changes.
    private final class WrongMac: Sendable {
        private let value = Mutex(false)
        var found: Bool { value.withLock { $0 } }
        func set() { value.withLock { $0 = true } }
    }

    private static func parameters(fingerprint: Data, queue: DispatchQueue, wrongMac: WrongMac) -> NWParameters {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv13)
        // The certificate's name, dates and issuer say nothing here. Only the fingerprint from the pairing code counts.
        sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { metadata, _, done in
            let right = publicKey(from: metadata).flatMap(RemoteContract.fingerprint(publicKey:)) == fingerprint
            if !right { wrongMac.set() }
            done(right)
        }, queue)
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 5
        let webSocket = NWProtocolWebSocket.Options()
        webSocket.autoReplyPing = true
        webSocket.maximumMessageSize = 65536
        webSocket.setSubprotocols([webSocketProtocol])
        let parameters = NWParameters(tls: tls, tcp: tcp)
        parameters.defaultProtocolStack.applicationProtocols.insert(webSocket, at: 0)
        return parameters
    }

    /// From the Mac's own certificate, the first that it sent. TLS has the Mac prove that it holds the key to it.
    /// Not from the trust object: to ask that for its chain makes the system judge the certificate, which means nothing here,
    /// goes through a service of the system, and may hold up the handshake until the Mac gives up.
    private static func publicKey(from metadata: sec_protocol_metadata_t) -> Data? {
        var leaf: SecCertificate?
        let isThere = sec_protocol_metadata_access_peer_certificate_chain(metadata) { if leaf == nil { leaf = sec_certificate_copy_ref($0).takeRetainedValue() } }
        guard isThere, let leaf, let key = SecCertificateCopyKey(leaf) else { return nil }
        return SecKeyCopyExternalRepresentation(key, nil) as Data?
    }

    /// The WebSocket needs a URL endpoint (section 3). An IPv6 address goes in brackets, with `%` as `%25`.
    static func endpoint(host: String, port: UInt16) -> NWEndpoint {
        let name = host.replacingOccurrences(of: "%", with: "%25")
        if let url = URL(string: "wss://\(name.contains(":") ? "[\(name)]" : name):\(port)/") { return .url(url) }
        return .hostPort(host: .init(host), port: .init(rawValue: port) ?? .any)
    }
}

private extension MacConnection.End {
    var name: String {
        switch self {
        case .notTheMac: "not the Mac"
        case .localNetworkDenied: "local network denied"
        case .refused: "refused"
        case .closed: "closed"
        case .cut: "cut before it was open"
        }
    }
}
