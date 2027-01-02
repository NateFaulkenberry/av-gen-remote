import Foundation
import Observation
import RemoteContract

/// What was written with the orchestrator (handoff section 6.3, `conversation`). It is there only while writing is open.
public struct Conversation: Equatable, Sendable {
    public enum Writer: String, Sendable { case you, orchestrator, agent, program }
    public struct Entry: Identifiable, Equatable, Sendable {
        public let id: String, writer: Writer, name: String?, text: String
        /// On the Mac's clock, in milliseconds.
        public let time: Int?
        /// The Mac left out the rest.
        public let isCut: Bool
        fileprivate let place: Int
    }

    public struct Question: Identifiable, Equatable, Sendable {
        public struct Option: Identifiable, Equatable, Sendable { public let id: String, text: String, isForTheMac: Bool }
        public let id: String, text: String, options: [Option]
        /// It may be answered in words of one's own.
        public let takesWords: Bool
        /// Only at the Mac.
        public let isForTheMac: Bool
    }

    public let isWorking: Bool, entries: [Entry], question: Question?

    init(_ part: JSON) {
        isWorking = part["working"]?.bool ?? false
        entries = (part["entries"]?.object ?? [:]).compactMap { id, one in
            // Somebody this version doesn't know is still shown, as a program.
            guard let place = one["n"]?.int, let text = one["text"]?.string, let who = one["who"]?.string else { return nil }
            return Entry(id: id, writer: Writer(rawValue: who) ?? .program, name: one["name"]?.string, text: text, time: one["time"]?.int, isCut: one["cut"]?.bool ?? false, place: place)
        }.sorted { ($0.place, $0.id) < ($1.place, $1.id) }
        question = part["question"].flatMap { one in
            guard let id = one["id"]?.string, let text = one["text"]?.string else { return nil }
            let options = (one["options"]?.array ?? []).compactMap { option in
                option["id"]?.string.flatMap { id in option["text"]?.string.map { Question.Option(id: id, text: $0, isForTheMac: option["mac_only"]?.bool ?? false) } }
            }
            return Question(id: id, text: text, options: options, takesWords: one["words"]?.bool ?? false, isForTheMac: one["mac_only"]?.bool ?? false)
        }
    }
}

/// Writing to the orchestrator (handoff section 7.6).
@MainActor @Observable public final class Writing {
    /// The Mac's limit. Counted in Unicode scalars, which are never fewer than the letters the person sees.
    public static let longest = 4000

    /// What stands in the field. It stays until the Mac has it.
    public var text = ""
    public private(set) var isUnlocking = false
    public private(set) var isSending = false
    /// The Mac's sentence, when it refused.
    public private(set) var why: String?
    /// The Face ID key is gone, or this device has none.
    public private(set) var needsPairing = false
    /// The Mac takes one message in five seconds.
    public private(set) var hasToWait = false
    /// The answer that is under way.
    public private(set) var answering: String?

    private unowned let line: any MacLine
    private let sleep: @Sendable (Duration) async throws -> Void
    private var pause: Task<Void, Never>?

    init(_ line: any MacLine, sleep: @escaping @Sendable (Duration) async throws -> Void) {
        self.line = line
        self.sleep = sleep
    }

    public var isTooLong: Bool { text.unicodeScalars.count > Self.longest }
    public var canSend: Bool { line.isLive && !isSending && answering == nil && !hasToWait && !isTooLong && text.contains { !$0.isWhitespace } }

    public func unlock() async {
        guard line.isLive, !isUnlocking else { return }
        isUnlocking = true
        why = nil
        defer { isUnlocking = false }
        switch await line.askForFace({ unlockBytes($0, challenge: $1, device: $2) }) {
        case .signed(let signature):
            guard case .no(let no) = await line.ask(.unlockWriting(signature: signature)) else { return }
            refused(no)
        case .no(let no): refused(no)
        case .lockedOut(let biometry): why = biometry.lockedOutWords
        case .needsPairing: needsPairing = true
        case .canceled, .lost: break
        }
    }

    public func lock() { line.hideWriting() }

    public func send() async {
        guard canSend else { return }
        let sent = text
        isSending = true
        why = nil
        defer { isSending = false }
        switch await line.ask(.write(sent)) {
        case .done: if text == sent { text = "" }
        case .no(let no): refused(no)
        case .lost: break
        }
    }

    public func stopTheOrchestrator() async {
        if case .no(let no) = await line.ask(.stopOrchestrator) { refused(no) }
    }

    /// With one of its options.
    public func answer(_ question: Conversation.Question, with option: Conversation.Question.Option) async {
        guard !question.isForTheMac, !option.isForTheMac else { return }
        await answer(question, .answer(question: question.id, option: option.id, text: nil))
    }

    /// With what stands in the field.
    public func answerInWords(_ question: Conversation.Question) async {
        guard !question.isForTheMac, question.takesWords, canSend else { return }
        let sent = text
        if await answer(question, .answer(question: question.id, option: nil, text: sent)), text == sent { text = "" }
    }

    /// Another Mac, or none. What was written there isn't for the next one.
    func forget() {
        text = ""
        why = nil
        needsPairing = false
        pause?.cancel()
        hasToWait = false
    }

    @discardableResult private func answer(_ question: Conversation.Question, _ command: Command) async -> Bool {
        guard line.isLive, answering == nil else { return false }
        answering = question.id
        why = nil
        defer { answering = nil }
        switch await line.ask(command) {
        case .done: return true
        case .no(let no): refused(no)
        case .lost: break
        }
        return false
    }

    private func refused(_ no: MacMessage.Refusal) {
        switch no.reason {
        case .noFaceKey, .badSignature: needsPairing = true
        // The state shows it.
        case .locked, .questionOver, .macOnly, .notAllowed: break
        default: why = no.say
        }
        guard no.reason == .tooSoon, let wait = no.retryAfter else { return }
        hasToWait = true
        pause?.cancel()
        pause = Task { [weak self, sleep] in
            try? await sleep(wait)
            guard !Task.isCancelled else { return }
            self?.hasToWait = false
            self?.why = nil
        }
    }
}
