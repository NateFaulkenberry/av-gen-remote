import Foundation
import Network
import RemoteContract
@_spi(Testing) import RemoteCore

/// Takes the place of the kit's `Link` in this program: the same calls, made with `MacConnection`.
final class Link: @unchecked Sendable {
    typealias End = MacConnection.End
    let queue: DispatchQueue
    var onReady: ((ConnectionValues) -> Void)?
    var onMessage: ((JSON) -> Void)?
    var onBinary: ((Data) -> Void)?
    var onWaiting: ((Bool) -> Void)?
    var onEnd: ((End) -> Void)?
    private var connection: MacConnection!

    /// The last one of each phone; a phone has a queue of its own. `Phone.connect` forgets the old connection's end before it
    /// makes the new one, and takes an end that comes in between for the new one's (kit issue K24). So an old one is silent
    /// as soon as there is a newer one.
    nonisolated(unsafe) private static var newest: [ObjectIdentifier: ObjectIdentifier] = [:]
    private static let lock = NSLock()

    init(host: NWEndpoint.Host, port: NWEndpoint.Port, fingerprint: Data, queue: DispatchQueue, patience: Double = 60) {
        self.queue = queue
        Self.lock.withLock { Self.newest[ObjectIdentifier(queue)] = ObjectIdentifier(self) }
        connection = MacConnection(host: "\(host)", port: port.rawValue, fingerprint: fingerprint, patience: .seconds(patience)) { [weak self] event in
            queue.async { self?.take(event) }
        }
    }

    private func take(_ event: MacConnection.Event) {
        guard Self.lock.withLock({ Self.newest[ObjectIdentifier(queue)] == ObjectIdentifier(self) }) else { return }
        switch event {
        case .ready(let values): onReady?(values)
        case .waiting(let localNetwork): onWaiting?(localNetwork)
        case .message(let message): onMessage?(message)
        case .binary(let data): onBinary?(data)
        case .ended(let end): onEnd?(end)
        }
    }

    func start() { connection.start() }
    func retry() { connection.retry() }
    func send(_ message: JSON) { connection.send(message) }
    func sendText(_ data: Data) { connection.send(text: data) }
    func close() { connection.close() }
    func cut() { connection.cut() }
    func pretend(_ state: NWConnection.State, reason: NWPath.UnsatisfiedReason?) { connection.pretend(state, reason: reason) }
}
