import Foundation
import RemoteContract

/// What the Show page reads, as typed values (handoff section 6.3). What the Mac didn't say is nil and never made up.
public struct ReadOut: Equatable, Sendable {
    public struct Performance: Equatable, Sendable {
        /// Times in milliseconds, `even` in percent.
        public let framesPerSecond: Double?, frameTime: Double?, gpuTime: Double?, dropped: Int?, even: Double?

        public init(framesPerSecond: Double?, frameTime: Double?, gpuTime: Double?, dropped: Int?, even: Double?) {
            self.framesPerSecond = framesPerSecond
            self.frameTime = frameTime
            self.gpuTime = gpuTime
            self.dropped = dropped
            self.even = even
        }

        /// The owner's limits (K29). Nil when the Mac didn't say.
        public var droppedIsGood: Bool? { dropped.map { $0 == 0 } }
        public var evenIsGood: Bool? { even.map { $0 >= 95 } }
    }

    public private(set) var project: String?, scene: String?, tempo: Double?
    /// The window on the Mac. Nothing moves then, and no show can start.
    public private(set) var isMinimized = false
    public private(set) var performance: Performance?
    public private(set) var transport: Transport?

    /// What this device may do. Nil until the Mac has said it.
    public private(set) var can: Set<Permission>?
    public private(set) var wait: Wait?
    /// The project that is being opened.
    public private(set) var loading: String?
    public private(set) var controls: [Control] = []
    public private(set) var states: [Named] = []
    public private(set) var presets: [Named] = []

    /// Why nothing can be moved for now.
    public enum Wait: String, Sendable { case agentWorking = "agent_working", takePlaying = "take_playing" }
    public struct Named: Identifiable, Equatable, Sendable {
        public let id: String, name: String

        static func all(_ part: JSON?) -> [Named] {
            (part?.array ?? []).compactMap { one in one["id"]?.string.flatMap { id in one["name"]?.string.map { Named(id: id, name: $0) } } }
        }
    }

    public init() {}

    public init(_ state: RemoteState) {
        let parts = state.parts
        project = parts["project"]?["name"]?.string
        scene = parts["project"]?["scene"]?.string
        tempo = parts["audio"]?["tempo"]?.number
        isMinimized = parts["app"]?["window"]?.string == "minimised"
        if let all = parts["performance"]?.object, !all.isEmpty {
            performance = Performance(
                framesPerSecond: all["fps"]?.number, frameTime: all["frame_ms"]?.number, gpuTime: all["gpu_ms"]?.number, dropped: all["dropped"]?.int, even: all["even"]?.number
            )
        }
        can = parts["access"]?["can"]?.array.map { Set($0.compactMap { $0.string.flatMap(Permission.init) }) }
        wait = parts["app"]?["wait"]?.string.flatMap(Wait.init)
        loading = parts["project"]?["loading"]?["name"]?.string
        controls = Control.all(parts["controls"])
        states = Named.all(parts["project"]?["states"])
        presets = Named.all(parts["project"]?["presets"])
        transport = parts["transport"].flatMap(Transport.init)
    }
}

/// Play state and position. While it plays, the Mac sends where it was at a moment, and the app works out where it is.
public struct Transport: Equatable, Sendable {
    public enum State: String, Sendable { case stopped, playing, paused }

    public let state: State
    /// Seconds into the song when the Mac's clock showed `clock` milliseconds.
    public let at: Double, clock: Int
    public let length: Double?, loops: Bool

    public init(state: State, at: Double, clock: Int, length: Double?, loops: Bool) {
        self.state = state
        self.at = at
        self.clock = clock
        self.length = length
        self.loops = loops
    }

    init?(_ part: JSON) {
        guard let state = part["state"]?.string.flatMap(State.init), let at = part["at"]?.number, let clock = part["clock"]?.int else { return nil }
        self.init(state: state, at: at, clock: clock, length: part["length"]?.number, loops: part["loop"]?.bool ?? false)
    }

    /// Seconds into the song (section 6.4). `macClock`: the Mac's clock now, from `Pulse`.
    public func position(macClock: Double) -> Double {
        let now = max(0, state == .playing ? at + max(0, macClock - Double(clock)) / 1000 : at)
        guard let length, length > 0 else { return now }
        return loops && now >= length ? now.truncatingRemainder(dividingBy: length) : min(now, length)
    }

    /// 01:23. Minutes go on past 59, as on the Mac's own position.
    public static func text(_ seconds: Double) -> String {
        let all = seconds.isFinite ? Int(min(max(0, seconds), 359_999)) : 0
        return String(format: "%02d:%02d", all / 60, all % 60)
    }
}
