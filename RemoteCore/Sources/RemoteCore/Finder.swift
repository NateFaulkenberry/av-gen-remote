import Foundation
import Network
import RemoteContract
import Synchronization

/// Where a Mac may be reached.
public struct Place: Hashable, Sendable {
    public let host: String, port: UInt16

    public init(host: String, port: UInt16) {
        self.host = host
        self.port = port
    }
}

/// Looks for a paired Mac by its id. What it finds is a hint and no proof: anybody on the network can announce any id.
public protocol MacFinder: Sendable {
    /// Goes on looking until nobody reads it any more.
    func places(of mac: String) -> AsyncStream<Place>
}

public struct NoFinder: MacFinder {
    public init() {}
    public func places(of mac: String) -> AsyncStream<Place> { AsyncStream { $0.finish() } }
}

/// Bonjour (handoff section 3). The name of the announced service is the Mac's id.
public struct BonjourFinder: MacFinder {
    public init() {}

    public func places(of mac: String) -> AsyncStream<Place> {
        AsyncStream { feed in
            let search = Search(mac: mac, feed: feed)
            feed.onTermination = { _ in search.stop() }
            search.start()
        }
    }

    /// The WebSocket needs an address and Bonjour gives a name, so a plain connection is opened to the name, asked where it
    /// went, and closed. Nothing is sent on it.
    private final class Search: Sendable {
        private let mac: String, feed: AsyncStream<Place>.Continuation
        private let queue = DispatchQueue(label: "com.avgen.app.finder")
        private let browser = NWBrowser(for: .bonjour(type: bonjourType, domain: nil), using: .tcp)
        private let asked = Mutex<[NWEndpoint: NWConnection]>([:])

        init(mac: String, feed: AsyncStream<Place>.Continuation) {
            self.mac = mac
            self.feed = feed
        }

        func start() {
            browser.stateUpdateHandler = { [feed] in if case .failed = $0 { feed.finish() } }
            browser.browseResultsChangedHandler = { [weak self] results, _ in self?.take(Set(results.map(\.endpoint))) }
            browser.start(queue: queue)
        }

        func stop() {
            browser.cancel()
            for connection in asked.withLock({ $0.values.map(\.self) }) { connection.cancel() }
        }

        private func take(_ announced: Set<NWEndpoint>) {
            let ours = announced.filter { if case .service(let name, _, _, _) = $0 { name == mac } else { false } }
            let (gone, new) = asked.withLock { asked in
                let gone = asked.filter { !ours.contains($0.key) }, new = ours.filter { asked[$0] == nil }.map { ($0, NWConnection(to: $0, using: .tcp)) }
                for one in gone.keys { asked[one] = nil }
                for (endpoint, connection) in new { asked[endpoint] = connection }
                return (gone.values.map(\.self), new.map(\.1))
            }
            for connection in gone { connection.cancel() }
            for connection in new {
                connection.stateUpdateHandler = { [weak connection, feed] state in
                    guard case .ready = state, let connection else { return }
                    if case .hostPort(let host, let port) = connection.currentPath?.remoteEndpoint { feed.yield(Place(host: Self.text(host), port: port.rawValue)) }
                    connection.cancel()
                }
                connection.start(queue: queue)
            }
        }

        /// The interface after "%" belongs to a link-local IPv6 address and to no IPv4 address.
        private static func text(_ host: NWEndpoint.Host) -> String {
            let text = "\(host)"
            if case .ipv4 = host { return String(text.prefix { $0 != "%" }) }
            return text
        }
    }
}
