import Foundation
import RemoteContract

/// Whether the Mac is still there, whether it is busy, and what its clock shows (handoff sections 6.4 and 9).
public struct Pulse: Sendable {
    public typealias Moment = ContinuousClock.Instant

    /// Ping this often.
    public static let interval = Duration.seconds(2)
    /// Nothing heard for so long: the connection is lost, and no value may look live.
    public static let limit = Duration.seconds(5)

    public private(set) var lastHeard: Moment
    /// The Mac's clock, in milliseconds, at a moment of ours.
    private var clock: (shown: Double, at: Moment)
    private var pings: [String: Moment] = [:], count = 0
    public private(set) var isBusy = false

    /// `clock`: from `welcome`. The first pong makes it better.
    public init(clock: Int, at now: Moment) {
        lastHeard = now
        self.clock = (Double(clock), now)
    }

    /// The message to send.
    public mutating func ping(at now: Moment) -> JSON {
        count += 1
        pings = pings.filter { now - $0.value < Self.limit }
        pings["p\(count)"] = now
        return ["t": "ping", "id": .string("p\(count)")]
    }

    /// For everything that comes from the Mac. Nil: something that isn't a known message.
    public mutating func heard(_ message: MacMessage?, at now: Moment) {
        lastHeard = now
        guard case .pong(let id, let shown, let busy) = message else { return }
        isBusy = busy > .seconds(1)
        if let id, let sent = pings.removeValue(forKey: id) { clock = (Double(shown), now - (now - sent) / 2) }
    }

    public func silence(at now: Moment) -> Duration { now - lastHeard }
    public func isLost(at now: Moment) -> Bool { silence(at: now) >= Self.limit }
    public func macClock(at now: Moment) -> Double { clock.shown + (now - clock.at) / .milliseconds(1) }
}
