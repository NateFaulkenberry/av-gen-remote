import Foundation
import Observation
import RemoteContract

/// Who wants to send a message to the orchestrator.
public struct Sender: Equatable, Sendable {
    public let name: String, signer: String?
    /// The Mac knows who made the program. Otherwise the name is only what it calls itself.
    public let isKnown: Bool

    init?(_ part: JSON?) {
        guard let name = part?["name"]?.string else { return nil }
        // A program chooses its own name, so nothing hidden in it may turn the words around it.
        let hidden = Set(hiddenCharacters(in: name).map(\.at))
        self.name = String(String.UnicodeScalarView(name.unicodeScalars.enumerated().filter { !hidden.contains($0.offset) && !$0.element.properties.isWhitespace || $0.element == " " }.map(\.element)))
        signer = part?["signer"]?.string
        isKnown = part?["known"]?.bool ?? false
    }
}

/// One message of another program, in the list (handoff section 7.2, `door.list`).
public struct DoorEntry: Identifiable, Equatable, Sendable {
    public enum State: String, Sendable { case waiting, approved, sent, finished, declined, expired, closed }
    public let id: String, sender: Sender, state: State?
    /// On the Mac's clock, in milliseconds.
    public let received: Int

    init?(_ part: JSON) {
        guard let id = part["id"]?.string, let sender = Sender(part["from"]), let received = part["received"]?.int else { return nil }
        self.id = id
        self.sender = sender
        self.received = received
        state = part["state"]?.string.flatMap(State.init)
    }
}

/// The whole text of one, as it will be approved.
public struct Letter: Identifiable, Equatable, Sendable {
    public enum Piece: Equatable, Sendable { case text(String), hidden(name: String, code: String) }

    public let id: String, sender: Sender, text: String, received: Int
    /// The text with every hidden character marked.
    public let pieces: [Piece]
    public var hiddenCount: Int { pieces.count { if case .hidden = $0 { true } else { false } } }

    /// Strings count as equal if they look it, but the Mac compares the bytes.
    public static func == (a: Letter, b: Letter) -> Bool { a.id == b.id && a.sender == b.sender && a.received == b.received && a.text.utf8.elementsEqual(b.text.utf8) }

    init?(_ part: JSON?) {
        guard let part, let id = part["id"]?.string, let text = part["text"]?.string, let sender = Sender(part["from"]), let received = part["received"]?.int else { return nil }
        self.id = id
        self.sender = sender
        self.text = text
        self.received = received
        pieces = Self.pieces(of: text, marked: part["hidden"]?.array ?? [])
    }

    private static let unseen: [UInt32: String] = [0x2800: "braille blank", 0x1D159: "musical null notehead", 0x16FE4: "khitan filler"]

    /// The app looks for hidden characters itself and marks the Mac's as well. Places count Unicode scalars.
    private static func pieces(of text: String, marked: [JSON]) -> [Piece] {
        var marks: [Int: (name: String, code: String)] = [:]
        for one in marked {
            guard let at = one["at"]?.int, let name = one["name"]?.string, let code = one["code"]?.string else { continue }
            // A run, but never past the end of the text.
            let end = text.unicodeScalars.count
            guard at >= 0, at < end else { continue }
            for place in at ..< at + min(max(one["length"]?.int ?? 1, 0), end - at) { marks[place] = (name, code) }
        }
        for one in hiddenCharacters(in: text) { marks[one.at] = (one.name, one.code) }
        // Not in the kit's function (issue K43): they look like a space, or like nothing.
        for (at, scalar) in text.unicodeScalars.enumerated() {
            if let name = unseen[scalar.value] { marks[at] = (name, String(format: "U+%04X", scalar.value)) }
        }
        var pieces: [Piece] = [], plain = String.UnicodeScalarView()
        func endPlain() {
            if !plain.isEmpty { pieces.append(.text(String(plain))) }
            plain = .init()
        }
        for (at, scalar) in text.unicodeScalars.enumerated() {
            if let mark = marks[at] {
                endPlain()
                pieces.append(.hidden(name: mark.name, code: mark.code))
            } else { plain.append(scalar) }
        }
        endPlain()
        return pieces
    }
}

extension Array {
    /// All of them in one, in their order. Joined two by two and not one after the other, so that thousands don't lie inside each other.
    public func joinedInHalves(_ join: (Element, Element) -> Element) -> Element? { self[...].joinedInHalves(join) }
}

private extension ArraySlice {
    func joinedInHalves(_ join: (Element, Element) -> Element) -> Element? {
        guard count > 1 else { return first }
        let middle = startIndex + count / 2
        guard let one = self[..<middle].joinedInHalves(join), let other = self[middle...].joinedInHalves(join) else { return nil }
        return join(one, other)
    }
}

/// Messages of other programs that wait for the person's yes, one by one (handoff section 7.7).
@MainActor @Observable public final class Door {
    /// Nil until the Mac has said it.
    public private(set) var waiting: [DoorEntry]?
    /// What became of the last ones, the newest first.
    public private(set) var earlier: [DoorEntry] = []
    /// The one on the screen. Nil until its whole text is there.
    public private(set) var letter: Letter?
    /// Whether the end of its text was on the screen.
    public private(set) var isRead = false
    /// The approval, decline or block that is under way.
    public private(set) var isBusy = false
    public private(set) var why: String?
    public private(set) var needsPairing = false

    private unowned let line: any MacLine
    private var chosen: String?
    private var isShown = false
    private var looking: Task<Void, Never>?
    private var looksAgain = false
    /// What is on the screen isn't known to be the newest, or this connection hasn't read it yet.
    private var needsLook = false

    init(_ line: any MacLine) { self.line = line }

    /// From 0. Of `waiting`.
    public var index: Int { waiting?.firstIndex { $0.id == chosen } ?? 0 }
    public var canApprove: Bool { line.isLive && !isBusy && !needsLook && letter != nil && isRead }
    /// Decline and block need no reading.
    public var canDecline: Bool { line.isLive && !isBusy && letter != nil }

    /// The page is on the screen or isn't any more.
    public func show(_ shows: Bool) async {
        isShown = shows
        if shows { await look() }
    }

    /// The Mac's count has changed, or the connection is new.
    func changed() async {
        needsLook = true
        await goOn()
    }

    /// Makes up for a look that couldn't be: the Mac was busy, a project was loading, or a face was being looked at.
    func goOn() async { if needsLook, isShown, !isBusy, line.isLive { await look() } }

    public func step(_ by: Int) async {
        guard let waiting, !isBusy, waiting.indices.contains(index + by) else { return }
        why = nil
        await read(waiting[index + by].id)
    }

    /// The end of this text is on the screen.
    public func reachedTheEnd(of letter: Letter) { if letter == self.letter { isRead = true } }

    public func approve() async {
        guard canApprove, let letter else { return }
        isBusy = true
        why = nil
        // The hash of the text that was shown, never the Mac's own.
        let hash = textHash(letter.text)
        switch await line.askForFace({ approvalBytes($0, challenge: $1, device: $2, message: letter.id, textHash: hash) }) {
        case .signed(let signature): await settle(await line.ask(.approve(message: letter.id, hash: hash, signature: signature)))
        case .no(let no): await settle(.no(no))
        case .lockedOut(let biometry): why = biometry.lockedOutWords
        case .needsPairing: needsPairing = true
        case .canceled, .lost: break
        }
        isBusy = false
        await goOn()
    }

    public func decline() async { await close { .decline(message: $0) } }
    /// Everything of this program is declined, now and later. Only the Mac can take it back.
    public func block() async { await close { .block(message: $0) } }

    /// The connection is over. What was read counts only for that connection.
    func lost() { isRead = false }

    func forget() {
        lost()
        (waiting, earlier, letter, chosen, why, needsPairing) = (nil, [], nil, nil, nil, false)
    }

    private func close(_ command: (String) -> Command) async {
        guard canDecline, let letter else { return }
        isBusy = true
        why = nil
        await settle(await line.ask(command(letter.id)))
    }

    private func settle(_ answer: Answer) async {
        isBusy = false
        if case .no(let no) = answer {
            switch no.reason {
            case .noFaceKey, .badSignature: needsPairing = true
            // It is read again, and the person decides again.
            case .hashMismatch, .notRead:
                letter = nil
                why = no.say
            // The new list shows it.
            case .messageOver, .unknownID, .notAllowed: break
            default: why = no.say
            }
        }
        if line.isLive { await look() }
    }

    /// One at a time. Whoever asks meanwhile gets what is so after that.
    private func look() async {
        if let looking {
            looksAgain = true
            return await looking.value
        }
        let task = Task {
            repeat {
                looksAgain = false
                await lookOnce()
            } while looksAgain
            looking = nil
        }
        looking = task
        await task.value
    }

    private func lookOnce() async {
        needsLook = true
        guard line.isLive else { return }
        let data: JSON?
        switch await line.ask(.listMessages) {
        case .done(let list): data = list
        case .no(let no):
            needsLook = no.passes
            return
        case .lost: return
        }
        let waiting = (data?["waiting"]?.array ?? []).compactMap(DoorEntry.init)
        self.waiting = waiting
        // By time: the kit doesn't say in which order they come.
        earlier = (data?["earlier"]?.array ?? []).compactMap(DoorEntry.init).enumerated().sorted { ($0.element.received, $0.offset) > ($1.element.received, $1.offset) }.map(\.element)
        // The next one takes the place of one that is gone.
        guard let next = waiting.first(where: { $0.id == chosen }) ?? waiting.first else {
            (letter, chosen, isRead, needsLook) = (nil, nil, false, false)
            return
        }
        await read(next.id)
    }

    /// Every time it is shown anew: the Mac only takes an approval on the connection where it was read.
    private func read(_ id: String) async {
        if chosen != id { (letter, isRead) = (nil, false) }
        chosen = id
        switch await line.ask(.readMessage(id)) {
        case .done(let data):
            guard chosen == id else { return }
            needsLook = false
            let new = Letter(data)
            guard new?.id == id else { return }
            if new != letter { isRead = false }
            letter = new
        case .no(let no):
            guard chosen == id else { return }
            // What passes by itself is tried again and needs no words.
            needsLook = no.passes
            if !no.passes, no.reason != .unknownID { why = no.say }
        case .lost: needsLook = true
        }
    }
}

private extension MacMessage.Refusal {
    /// The same question will be answered a little later.
    var passes: Bool { [.loading, .busy, .expired].contains(reason) }
}
