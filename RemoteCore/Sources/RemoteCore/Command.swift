import RemoteContract

/// The commands of the first version (handoff section 7.2). The planned ones are added with their step.
public enum Command: Hashable, Sendable {
    public enum Sound: String, Sendable { case song, input }

    case play, pause, stop
    case seek(to: Double)
    case set(control: String, value: Double)
    case press(control: String), release(control: String)
    case goToState(String), recallPreset(String)
    case cue(project: String, saving: Bool = false), cueNext(saving: Bool = false), cuePrevious(saving: Bool = false), cancelOpening
    case prepareShow(sound: Sound? = nil), startShow(ticket: String, save: Bool? = nil), stopShow
    case startProjection, stopProjection

    public var name: String {
        switch self {
        case .play: "play"
        case .pause: "pause"
        case .stop: "stop"
        case .seek: "seek"
        case .set: "control.set"
        case .press: "control.press"
        case .release: "control.release"
        case .goToState: "scene_state.go"
        case .recallPreset: "preset.recall"
        case .cue: "cue"
        case .cueNext: "cue.next"
        case .cuePrevious: "cue.previous"
        case .cancelOpening: "open.cancel"
        case .prepareShow: "show.prepare"
        case .startShow: "show.start"
        case .stopShow: "show.stop"
        case .startProjection: "projection.start"
        case .stopProjection: "projection.stop"
        }
    }

    var arguments: [String: JSON] {
        switch self {
        case .seek(let position): ["at": .number(position)]
        case .set(let id, let value): ["id": .string(id), "value": .number(value)]
        case .press(let id), .release(let id), .goToState(let id), .recallPreset(let id): ["id": .string(id)]
        case .cue(let id, let saving): ["id": .string(id)].merging(Self.save(saving)) { $1 }
        case .cueNext(let saving), .cuePrevious(let saving): Self.save(saving)
        case .prepareShow(let sound): sound.map { ["sound": .string($0.rawValue)] } ?? [:]
        // Left out only when nothing is unsaved: the Mac never starts with unsaved work unless it was told to (section 7.5).
        case .startShow(let ticket, let save): ["ticket": .string(ticket)].merging(save.map { ["save": .bool($0)] } ?? [:]) { $1 }
        case .play, .pause, .stop, .cancelOpening, .stopShow, .startProjection, .stopProjection: [:]
        }
    }

    private static func save(_ saving: Bool) -> [String: JSON] { saving ? ["unsaved": "save"] : [:] }

    /// The Mac refuses it when somebody else changed that part since the `seq` that goes with it.
    public var needsSeen: Bool { commandRules[name]?.needsSeen ?? false }

    /// After a broken connection, with the same id (section 7.1). Sliders and presses never.
    public var mayBeSentAgain: Bool {
        switch self {
        case .set, .press: false
        default: true
        }
    }
}

/// One command on its way. The id stays the same when it is sent again.
public struct Request: Equatable, Sendable {
    public let id: String
    public let command: Command
    /// The last `seq` that was joined when the person decided.
    public let seen: Int
    /// Milliseconds since the person's touch. Only when it is sent again.
    public var age: Int?
    /// Answer only if refused.
    public var quiet: Bool

    public init(id: String, command: Command, seen: Int, age: Int? = nil, quiet: Bool = false) {
        self.id = id
        self.command = command
        self.seen = seen
        self.age = age
        self.quiet = quiet
    }

    public var json: JSON {
        var message: [String: JSON] = ["t": "cmd", "id": .string(id), "name": .string(command.name), "args": .object(command.arguments)]
        if command.needsSeen { message["seen"] = .number(Double(seen)) }
        if let age { message["age"] = .number(Double(age)) }
        if quiet { message["quiet"] = true }
        return .object(message)
    }
}
