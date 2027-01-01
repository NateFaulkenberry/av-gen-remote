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

    init(host: NWEndpoint.Host, port: NWEndpoint.Port, fingerprint: Data, queue: DispatchQueue, patience: Double = 60) {
        self.queue = queue
        connection = MacConnection(host: "\(host)", port: port.rawValue, fingerprint: fingerprint, patience: .seconds(patience)) { [weak self] event in
            queue.async { self?.take(event) }
        }
    }

    private func take(_ event: MacConnection.Event) {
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
