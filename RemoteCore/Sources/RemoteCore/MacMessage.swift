import Foundation
import RemoteContract

/// One message from the Mac, checked (handoff section 5.2). Fields that are not known are ignored.
public enum MacMessage: Equatable, Sendable {
    public enum Fault: Error, Equatable { case unknownKind(String), malformed(String) }

    case hello(Hello), pairing(say: String), paired(Paired), welcome(Welcome)
    /// A change for `RemoteState`, which joins it as it stands.
    case state(JSON)
    case meters(Meters), pong(id: String?, clock: Int, busyFor: Duration)
    case done(Done), no(Refusal), bye(Goodbye)

    public struct Hello: Equatable, Sendable { public let versions: [Int], mac: String, nonce: Data, draft: Int? }
    public struct Paired: Equatable, Sendable { public let device: String, macName: String, nonce: Data }
    public struct Welcome: Equatable, Sendable {
        public let appVersion: String, macName: String, deviceName: String, epoch: String, seq: Int, resumed: Bool, permissions: Set<Permission>, link: LinkKind?, clock: Int
    }
    public struct Meters: Equatable, Sendable {
        public struct Channel: Equatable, Sendable { public let level: Double, peak: Double }
        public let channels: [Channel], low: Double?, mid: Double?, high: Double?, beat: Bool
    }
    public struct Done: Equatable, Sendable { public let id: String, seq: Int, data: JSON?, replaced: Bool }
    /// `reason` is nil when a newer Mac says something this app doesn't know. Then `say` is shown.
    public struct Refusal: Equatable, Sendable { public let id: String, reason: RefusalReason?, say: String, name: String?, retryAfter: Duration? }
    public struct Goodbye: Equatable, Sendable { public let reason: GoodbyeReason?, say: String, retryAfter: Duration? }

    public init(_ message: JSON) throws(Fault) {
        guard let kind = message["t"]?.string else { throw .malformed("t") }
        let fields = Fields(message: message, kind: kind)
        switch kind {
        case "hello":
            self = .hello(Hello(versions: try fields.array("v").compactMap(\.int), mac: try fields.text("mac"), nonce: try fields.bytes("nonce", 32), draft: message["draft"]?.int))
        case "pairing": self = .pairing(say: try fields.text("say"))
        case "paired": self = .paired(Paired(device: try fields.text("device"), macName: try fields.text("mac_name"), nonce: try fields.bytes("nonce", 32)))
        case "welcome":
            guard let resumed = message["resumed"]?.bool else { throw .malformed(kind) }
            self = .welcome(Welcome(
                appVersion: try fields.text("app"), macName: try fields.text("mac_name"), deviceName: try fields.text("name"), epoch: try fields.text("epoch"),
                seq: try fields.whole("seq"), resumed: resumed, permissions: Set(try fields.array("can").compactMap { $0.string.flatMap(Permission.init) }),
                link: LinkKind(rawValue: try fields.text("link")), clock: try fields.whole("clock")
            ))
        case "state":
            _ = try fields.whole("seq")
            guard message["parts"]?.object != nil else { throw .malformed(kind) }
            self = .state(message)
        case "meters":
            let channels = try fields.array("channels").compactMap { c in
                c["level"]?.number.flatMap { level in c["peak"]?.number.map { Meters.Channel(level: level, peak: $0) } }
            }
            self = .meters(Meters(channels: channels, low: message["low"]?.number, mid: message["mid"]?.number, high: message["high"]?.number, beat: message["beat"]?.bool ?? false))
        case "pong": self = .pong(id: message["id"]?.string, clock: try fields.whole("clock"), busyFor: .milliseconds(max(0, try fields.whole("busy_ms"))))
        case "done": self = .done(Done(id: try fields.text("id"), seq: try fields.whole("seq"), data: message["data"], replaced: message["replaced"]?.bool ?? false))
        case "no":
            self = .no(Refusal(id: try fields.text("id"), reason: RefusalReason(rawValue: try fields.text("why")), say: try fields.text("say"),
                               name: message["name"]?.string, retryAfter: fields.wait))
        case "bye": self = .bye(Goodbye(reason: GoodbyeReason(rawValue: try fields.text("why")), say: try fields.text("say"), retryAfter: fields.wait))
        default: throw .unknownKind(kind)
        }
    }

    public var kind: String {
        switch self {
        case .hello: "hello"
        case .pairing: "pairing"
        case .paired: "paired"
        case .welcome: "welcome"
        case .state: "state"
        case .meters: "meters"
        case .pong: "pong"
        case .done: "done"
        case .no: "no"
        case .bye: "bye"
        }
    }

    private struct Fields {
        let message: JSON, kind: String
        func text(_ key: String) throws(Fault) -> String { guard let v = message[key]?.string else { throw .malformed(kind) }; return v }
        func whole(_ key: String) throws(Fault) -> Int { guard let v = message[key]?.int else { throw .malformed(kind) }; return v }
        func array(_ key: String) throws(Fault) -> [JSON] { guard let v = message[key]?.array else { throw .malformed(kind) }; return v }
        func bytes(_ key: String, _ count: Int) throws(Fault) -> Data {
            guard let v = Data(base64url: try text(key)), v.count == count else { throw .malformed(kind) }
            return v
        }
        var wait: Duration? { message["retry_ms"]?.int.flatMap { $0 > 0 ? .milliseconds($0) : nil } }
    }
}

/// What the Mac lets this device do (handoff section 1).
public enum Permission: String, CaseIterable, Sendable { case watch, control, show, prompt, approve }

/// How the Mac sees the connection. Nil in `Welcome` for one that this app has no name for.
public enum LinkKind: String, CaseIterable, Sendable { case wifi, cable, bluetooth, local }
