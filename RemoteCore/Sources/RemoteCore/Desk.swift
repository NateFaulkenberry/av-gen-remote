import RemoteContract

/// The commands on their way, and what is shown in place of the Mac's values until it has them (handoff section 7.1).
struct Desk {
    private struct Sent { let number: Int, request: Request, at: Pulse.Moment }
    /// So long the Mac knows whether it did a command.
    private static let remembered = Duration.seconds(120)

    private struct Shown {
        var value: Double
        /// The command that carries the last value. Nil while the finger is down.
        var last: String?
        /// The change of the Mac that has it in it.
        var change: Int?
    }

    /// At most this often: 30 a second, 10 over Bluetooth.
    var movesEvery = Duration.milliseconds(34)
    /// Buttons that are down.
    private(set) var held: Set<String> = []

    private let start = String(UInt64.random(in: 0 ... .max), radix: 36)
    private var count = 0
    private var waiting: [String: Sent] = [:]
    private var values: [String: Shown] = [:]
    private var place: Shown?
    /// Controls with a value that hasn't gone yet, the longest waiting first. True: the finger is up.
    private var moves: [(control: String, isLast: Bool)] = []
    /// Refused while the finger is still down.
    private var refused: Set<String> = []
    private var lastMove: Pulse.Moment?

    func value(of control: String) -> Double? { values[control]?.value }
    /// Seconds, where the finger has put the song.
    var song: Double? { place?.value }

    // MARK: Sending

    mutating func request(_ command: Command, seen: Int, at now: Pulse.Moment, quiet: Bool = false) -> JSON {
        count += 1
        let id = "\(start)-\(count)"
        let request = Request(id: id, command: command, seen: seen, quiet: quiet)
        waiting[id] = Sent(number: count, request: request, at: now)
        switch command {
        case .press(let control): held.insert(control)
        case .release(let control): held.remove(control)
        case .set(let control, _): if !quiet { values[control]?.last = id }
        case .seek: place?.last = id
        default: break
        }
        return request.json
    }

    /// The connection is gone. Commands without an answer stay, if they may be sent again.
    mutating func lose() {
        var new = Desk()
        new.count = count
        new.waiting = waiting.filter { $0.value.request.command.mayBeSentAgain }
        self = new
    }

    /// After the next login: the same commands with the same ids, so that each is done once (section 7.1).
    mutating func again(at now: Pulse.Moment) -> [JSON] {
        waiting = waiting.filter { now - $0.value.at < Self.remembered }
        return waiting.values.sorted { $0.number < $1.number }.map { sent in
            var request = sent.request
            request.age = Int((now - sent.at) / .milliseconds(1))
            return request.json
        }
    }

    mutating func move(_ control: String, to value: Double) {
        guard !refused.contains(control) else { return }
        values[control] = Shown(value: value)
        if let index = moves.firstIndex(where: { $0.control == control }) { moves[index].isLast = false } else { moves.append((control, false)) }
    }

    mutating func endMove(_ control: String) {
        guard refused.remove(control) == nil, let shown = values[control], shown.last == nil else { return }
        if let index = moves.firstIndex(where: { $0.control == control }) { moves[index].isLast = true } else { moves.append((control, true)) }
    }

    /// Until the next move may go. Nil when none waits.
    func wait(at now: Pulse.Moment) -> Duration? {
        guard !moves.isEmpty else { return nil }
        return lastMove.map { max(.zero, movesEvery - (now - $0)) } ?? .zero
    }

    mutating func nextMove(at now: Pulse.Moment, seen: Int) -> JSON? {
        guard wait(at: now) == .zero else { return nil }
        let next = moves.removeFirst()
        guard let value = values[next.control]?.value else { return nil }
        lastMove = now
        return request(.set(control: next.control, value: value), seen: seen, at: now, quiet: !next.isLast)
    }

    mutating func moveSong(to seconds: Double) { place = Shown(value: seconds) }
    /// Where to seek to.
    func endMoveSong() -> Double? { place?.last == nil ? place?.value : nil }

    mutating func endSong() { place = nil }

    // MARK: Hearing

    /// The command that an answer is about.
    func command(_ id: String) -> Command? { waiting[id]?.request.command }

    func isWaiting(for command: Command) -> Bool { waiting.values.contains { $0.request.command == command } }

    mutating func done(_ done: MacMessage.Done, joined seq: Int) {
        switch waiting.removeValue(forKey: done.id)?.request.command {
        case .set(let control, _):
            guard values[control]?.last == done.id else { return }
            values[control]?.change = done.seq
            forget(control)
        case .seek: if place?.last == done.id { place?.change = done.seq }
        default: return
        }
        joined(seq)
    }

    /// The Mac's sentence, if the person must read it. Otherwise the state shows why (section 8.1).
    mutating func no(_ no: MacMessage.Refusal) -> String? {
        switch waiting.removeValue(forKey: no.id)?.request.command {
        case .set(let control, _):
            let isLast = values[control]?.last == no.id
            // A move that came too late or too fast says nothing about the next one.
            if !isLast, [.expired, .tooFast, .busy].contains(no.reason) { return nil }
            drop(control, isDown: values[control]?.last == nil && values[control] != nil)
            if isLast, no.reason == .expired { return no.say }
        case .press(let control): held.remove(control)
        case .seek: if place?.last == no.id { place = nil }
        default: break
        }
        return switch no.reason {
        case nil, .busy, .failed, .expired: no.say
        default: nil
        }
    }

    /// This change of the Mac is on the screen now.
    mutating func joined(_ seq: Int) {
        values = values.filter { $0.value.change.map { $0 > seq } ?? true }
        if let change = place?.change, change <= seq { place = nil }
    }

    /// Somebody else has it, or it isn't there any more.
    mutating func keepOnly(_ free: Set<String>) {
        for control in values.keys where !free.contains(control) { drop(control, isDown: values[control]?.last == nil) }
    }

    /// Nothing that the finger does now counts.
    mutating func dropAll() {
        keepOnly([])
        endSong()
    }

    private mutating func drop(_ control: String, isDown: Bool) {
        // After `endMove` the finger is up, even if the last value hasn't gone.
        if isDown, moves.first(where: { $0.control == control })?.isLast != true { refused.insert(control) }
        values[control] = nil
        moves.removeAll { $0.control == control }
        forget(control)
    }

    private mutating func forget(_ control: String) {
        waiting = waiting.filter { if case .set(control, _) = $0.value.request.command { false } else { true } }
    }
}
