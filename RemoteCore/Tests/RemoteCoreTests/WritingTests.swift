import Foundation
import RemoteContract
@testable import RemoteCore
import Testing

@Suite("What was written, and what waits (handoff 6.3 and 7.2)") struct ConversationTests {
    @Test func everyField() {
        let all = Conversation([
            "working": true,
            "entries": [
                "b": ["n": 1, "who": "orchestrator", "text": "Done.", "time": 5, "cut": true], "a": ["n": 0, "who": "you", "text": "Hi"],
                "c": ["n": 2, "who": "robot", "name": "R", "text": "New"], "d": ["n": 3, "who": "you"],
            ],
            "question": ["id": "q", "text": "Which?", "words": true, "options": [["id": "1", "text": "This"], ["id": "2", "text": "That", "mac_only": true], ["id": "3"]]],
        ])
        #expect(all.isWorking && all.entries.map(\.id) == ["a", "b", "c"] && all.entries.map(\.writer) == [.you, .orchestrator, .program])
        #expect(all.entries[1].time == 5 && all.entries[1].isCut && !all.entries[0].isCut && all.entries[2].name == "R")
        #expect(all.question?.options.map(\.isForTheMac) == [false, true] && all.question?.takesWords == true && all.question?.isForTheMac == false)
    }

    private func letter(_ text: String, _ hidden: JSON = []) -> Letter? {
        Letter(["id": "m", "text": .string(text), "received": 1, "from": ["name": "Claude Code", "known": true], "hidden": hidden])
    }

    /// Places count Unicode scalars, so a letter made of several doesn't shift them.
    @Test func hiddenCharactersAreMarked() {
        let one = letter("👩‍🚀 e\u{301}\u{200B}x\u{202E}")
        #expect(one?.pieces == [
            .text("👩"), .hidden(name: "zero width joiner", code: "U+200D"), .text("🚀 e\u{301}"), .hidden(name: "zero width space", code: "U+200B"), .text("x"),
            .hidden(name: "right to left", code: "U+202E"),
        ] && one?.hiddenCount == 3)
    }

    /// The app finds them by itself, and marks what a newer Mac finds as well.
    @Test func theMacMayKnowMore() {
        #expect(letter("a\u{200B}b")?.hiddenCount == 1)
        #expect(letter("abc", [["at": 1, "length": 1, "name": "odd", "code": "U+0062"]])?.pieces == [.text("a"), .hidden(name: "odd", code: "U+0062"), .text("c")])
    }

    /// They take no place or look like a space, and the kit's function doesn't know them (kit issue K43).
    @Test func invisibleOnesThatTheKitMisses() {
        #expect(letter("a\u{2800}b\u{1D159}\u{16FE4}")?.pieces == [
            .text("a"), .hidden(name: "braille blank", code: "U+2800"), .text("b"), .hidden(name: "musical null notehead", code: "U+1D159"), .hidden(name: "khitan filler", code: "U+16FE4"),
        ])
    }

    @Test func aRunThatTheMacMarks() {
        #expect(letter("abcd", [["at": 1, "length": 2, "name": "odd", "code": "U+0062"]])?.pieces == [.text("a"), .hidden(name: "odd", code: "U+0062"), .hidden(name: "odd", code: "U+0062"), .text("d")])
        #expect(letter("ab", [["at": 1, "length": 1_000_000_000, "name": "odd", "code": "U+0062"]])?.hiddenCount == 1)
        #expect(letter("ab", [["at": -1, "length": 0, "name": "odd", "code": "U+0062"]])?.hiddenCount == 0)
    }

    /// A program could send thousands of pieces. One inside the other would overflow the stack.
    @Test func manyPiecesAreJoinedInHalves() {
        let parts: [(words: [Int], depth: Int)] = (0 ..< 20000).map { ([$0], 0) }
        let joined = parts.joinedInHalves { ($0.words + $1.words, max($0.depth, $1.depth) + 1) }
        #expect(joined.map { $0.words.elementsEqual(0 ..< 20000) && $0.depth <= 15 } == true)
        #expect([String]().joinedInHalves { $0 + $1 } == nil && ["a", "b", "c"].joinedInHalves { $0 + $1 } == "abc")
    }

    @Test func textsThatOnlyLookTheSameAreNotTheSame() { #expect(letter("\u{E9}") != letter("e\u{301}") && letter("é") == letter("é")) }
}

#if os(macOS)
    /// Handoff section 12, step 11, against the kit's stand-in.
    @Suite("Writing and approving with the stand-in", .timeLimit(.minutes(1))) @MainActor struct WritingWithTheStandInTests {
        let face = SoftwareFace()

        private func until(_ condition: () -> Bool) async throws { while !condition() { try await Task.sleep(for: .milliseconds(5)) } }

        private func connected(_ mac: StandIn) async throws -> MacsModel {
            let text = try await mac.code().text
            let model = MacsModel(kind: .iphone, opener: Handshake(keys: SoftwareKeys(), patience: .seconds(5)), vault: MemoryVault(), camera: FakeCamera(), face: face, clipboard: { text })
            model.add(by: .clipboard)
            model.nameGiven()
            try await until { model.readOut.can != nil }
            return model
        }

        private func unlocked(_ mac: StandIn) async throws -> MacsModel {
            let model = try await connected(mac)
            await model.writing.unlock()
            try await until { model.writingTimeLeft(at: .now) != nil }
            return model
        }

        // MARK: Writing

        @Test func unlockWriteAndLock() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await connected(mac)
            defer { model.wentToBackground() }
            #expect(model.readOut.conversation == nil && model.writingTimeLeft(at: .now) == nil)
            await model.writing.unlock()
            try await until { model.readOut.conversation?.entries.isEmpty == false }
            #expect((590 ... 601).contains(model.writingTimeLeft(at: .now) ?? 0))

            let text = "Make the lamp a little warmer.\u{200B}"
            model.writing.text = text
            await model.writing.send()
            #expect(model.writing.text.isEmpty && model.writing.why == nil)
            try await until { model.readOut.conversation?.entries.contains { $0.writer == .you && $0.text.utf8.elementsEqual(text.utf8) } == true }

            // One in five seconds. The text stays.
            model.writing.text = "And softer."
            await model.writing.send()
            #expect(model.writing.text == "And softer." && model.writing.why == "One message every 5 seconds." && model.writing.hasToWait && !model.writing.canSend)

            model.writing.lock()
            try await until { model.readOut.conversation == nil }
            #expect(model.writingTimeLeft(at: .now) == nil && model.writing.text == "And softer.")
        }

        @Test func whoeverSaysNoStaysOutside() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await connected(mac)
            defer { model.wentToBackground() }
            face.mood.withLock { $0 = .no }
            await model.writing.unlock()
            #expect(model.readOut.conversation == nil && !model.writing.needsPairing && model.writing.why == nil && !model.writing.isUnlocking)
        }

        @Test(arguments: [SoftwareFace.Mood.wrongKey, .changed]) func anotherFace(_ mood: SoftwareFace.Mood) async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await connected(mac)
            defer { model.wentToBackground() }
            face.mood.withLock { $0 = mood }
            await model.writing.unlock()
            #expect(model.writing.needsPairing && model.readOut.conversation == nil)
        }

        /// Nothing of it is on the screen when the app comes back, and the Mac has locked it.
        @Test func leavingTheAppLocksIt() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            model.wentToBackground()
            #expect(model.writingTimeLeft(at: .now) == nil)
            model.becameActive()
            try await until { model.liveness == .live && model.current != nil && model.readOut.conversation == nil }
            #expect(model.writingTimeLeft(at: .now) == nil && model.readOut.writingEnds == nil)
        }

        /// The connection was lost before the app was left, so the Mac couldn't be told at that moment.
        @Test func leavingTheAppWithoutAConnectionLocksItLater() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            try await mac.type("cut")
            try await until { model.current == nil }
            model.wentToBackground()
            model.becameActive()
            try await until { model.liveness == .live && model.current != nil && model.readOut.conversation == nil }
            #expect(model.readOut.writingEnds == nil)
            await model.writing.unlock()
            try await until { model.writingTimeLeft(at: .now) != nil }
        }

        @Test func lockingWithoutAConnection() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            try await mac.type("cut")
            try await until { model.current == nil }
            model.writing.lock()
            #expect(model.writingTimeLeft(at: .now) == nil)
            try await until { model.liveness == .live && model.current != nil && model.readOut.conversation == nil }
            #expect(model.readOut.writingEnds == nil)
        }

        /// While a project loads, the Mac refuses every command. The page mustn't stay empty after it.
        @Test func openingThePageWhileAProjectLoads() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("message")
            try await mac.type("loadtime 1")
            try await mac.type("mac next")
            try await until { model.readOut.loading != nil }
            await model.door.show(true)
            #expect(model.door.letter == nil && model.door.why == nil)
            try await until { model.door.letter != nil }
            #expect(model.readOut.loading == nil)
        }

        @Test func openingThePageWhileTheMacIsBusy() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("message")
            try await until { model.readOut.messagesWaiting == 1 }
            try await mac.type("busy 2")
            try await until { model.liveness == .busy }
            await model.door.show(true)
            #expect(model.door.waiting == nil)
            try await until { model.door.letter != nil }
        }

        @Test func aQuestion() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            try await mac.type("question")
            try await until { model.readOut.conversation?.question != nil }
            let question = try #require(model.readOut.conversation?.question), option = try #require(question.options.first { !$0.isForTheMac })
            await model.writing.answer(question, with: option)
            try await until { model.readOut.conversation?.question == nil }
            #expect(model.writing.why == nil && model.writing.answering == nil)
        }

        /// The app doesn't even send it.
        @Test func aQuestionForTheMac() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            try await mac.type("question mac")
            try await until { model.readOut.conversation?.question?.isForTheMac == true }
            let question = try #require(model.readOut.conversation?.question)
            for option in question.options { await model.writing.answer(question, with: option) }
            model.writing.text = "Yes"
            await model.writing.answerInWords(question)
            #expect(model.writing.text == "Yes" && model.readOut.conversation?.question == question)
        }

        @Test func aTextThatIsTooLong() async throws {
            let mac = try StandIn("--allow", "--on", "prompt"), model = try await unlocked(mac)
            defer { model.wentToBackground() }
            model.writing.text = String(repeating: "a", count: 4001)
            #expect(model.writing.isTooLong && !model.writing.canSend)
            model.writing.text = " \n"
            #expect(!model.writing.canSend)
            model.writing.text = String(repeating: "a", count: 4000)
            await model.writing.send()
            #expect(model.writing.text.isEmpty)
        }

        // MARK: Approving

        private func withLetter(_ mac: StandIn, _ message: String = "message hidden") async throws -> MacsModel {
            let model = try await connected(mac)
            await model.door.show(true)
            #expect(model.door.waiting == [] && model.door.letter == nil)
            try await mac.type(message)
            try await until { model.door.letter != nil }
            return model
        }

        @Test func readAndApprove() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await withLetter(mac)
            defer { model.wentToBackground() }
            let letter = try #require(model.door.letter)
            #expect(letter.hiddenCount == 2 && letter.sender.isKnown && model.readOut.messagesWaiting == 1)
            // Not before the end was on the screen.
            #expect(!model.door.canApprove && model.door.canDecline)
            await model.door.approve()
            #expect(model.door.waiting?.count == 1)
            model.door.reachedTheEnd(of: letter)
            #expect(model.door.canApprove)
            await model.door.approve()
            #expect(model.door.waiting == [] && model.door.letter == nil && model.door.earlier.first?.id == letter.id && model.door.why == nil)
            #expect([.approved, .sent, .finished].contains(model.door.earlier.first?.state))
        }

        @Test func declineAndBlock() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await withLetter(mac)
            defer { model.wentToBackground() }
            await model.door.decline()
            #expect(model.door.waiting == [] && model.door.earlier.first?.state == .declined)
            // The Mac says only how many wait. One that goes while another comes isn't announced (K42).
            try await until { model.readOut.messagesWaiting == 0 }
            try await mac.type("message unknown")
            try await until { model.door.letter != nil }
            #expect(model.door.letter?.sender.isKnown == false)
            await model.door.block()
            #expect(model.door.waiting == [] && model.door.earlier.first?.state == .declined)
        }

        @Test(arguments: [SoftwareFace.Mood.no, .wrongKey, .changed]) func withoutTheRightFace(_ mood: SoftwareFace.Mood) async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await withLetter(mac)
            defer { model.wentToBackground() }
            model.door.reachedTheEnd(of: try #require(model.door.letter))
            face.mood.withLock { $0 = mood }
            await model.door.approve()
            #expect(model.door.waiting?.count == 1 && !model.door.isBusy && model.door.needsPairing == (mood != .no))
        }

        /// It expires while it is read.
        @Test func oneThatIsOver() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await withLetter(mac)
            defer { model.wentToBackground() }
            try await mac.type("expire")
            try await until { model.door.waiting == [] }
            #expect(model.door.letter == nil && model.door.earlier.first?.state == .expired)
        }

        /// One by one. What was read of one says nothing about the next.
        @Test func several() async throws {
            let mac = try StandIn("--allow", "--on", "approve"), model = try await withLetter(mac)
            defer { model.wentToBackground() }
            try await mac.type("message")
            try await until { model.door.waiting?.count == 2 }
            let first = try #require(model.door.letter)
            model.door.reachedTheEnd(of: first)
            await model.door.step(1)
            #expect(model.door.index == 1 && model.door.letter?.id != first.id && !model.door.isRead)
            // An end that comes late is the other one's.
            model.door.reachedTheEnd(of: first)
            #expect(!model.door.isRead)
            await model.door.step(1)
            #expect(model.door.index == 1)
        }
    }
#endif

/// What the stand-in can't do: a text that changes after it was read, and a connection that ends at a bad moment.
@Suite("Writing and approving with a scripted Mac") @MainActor struct WritingWithAScriptTests {
    final class Line: MacLine {
        var isLive = true, text = "One", faceAnswer = FaceAnswer.signed(Data([1]))
        var duringTheLook: () async -> Void = {}, duringTheAnswer: () async -> Void = {}, isHidden = false
        func hideWriting() { isHidden = true }
        var asked: [Command] = [], answers: [String: Answer] = [:], signed: [Data] = []
        func ask(_ command: Command) async -> Answer {
            asked.append(command)
            if command.name == "prompt.answer" { await duringTheAnswer() }
            if let answer = answers[command.name] { return answer }
            let from: JSON = ["name": "Claude Code", "known": true]
            return switch command {
            case .listMessages: .done(["waiting": [["id": "m", "from": from, "state": "waiting", "received": 1]], "earlier": []])
            case .readMessage: .done(["id": "m", "from": from, "text": .string(text), "received": 1, "hash": "AAAA"])
            default: .done(nil)
            }
        }

        func askForFace(_ bytes: @escaping (ConnectionValues, Data, String) -> Data) async -> FaceAnswer {
            signed.append(bytes(.init(fingerprint: Data(), session: Data()), Data(count: 32), "d"))
            await duringTheLook()
            return faceAnswer
        }

        func count(_ name: String) -> Int { asked.count { $0.name == name } }
    }

    private func no(_ reason: RefusalReason, retryAfter: Duration? = nil) -> Answer { .no(.init(id: "c", reason: reason, say: "No: \(reason.rawValue)", name: nil, retryAfter: retryAfter)) }

    /// It is read again, and never approved by itself.
    @Test func aTextThatChanged() async throws {
        let line = Line(), door = Door(line)
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        line.text = "Two"
        line.answers["door.approve"] = no(.hashMismatch)
        await door.approve()
        #expect(door.letter?.text == "Two" && !door.isRead && !door.canApprove && door.why == "No: hash_mismatch" && line.count("door.approve") == 1)
    }

    /// The app works the hash out from the text it showed, and doesn't take the Mac's.
    @Test func theHashIsTheAppsOwn() async throws {
        let line = Line(), door = Door(line)
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        await door.approve()
        #expect(line.asked.contains(.approve(message: "m", hash: textHash("One"), signature: Data([1]))))
        #expect(line.signed == [approvalBytes(.init(fingerprint: Data(), session: Data()), challenge: Data(count: 32), device: "d", message: "m", textHash: textHash("One"))])
    }

    /// Nobody knows whether it was approved. The next list says it.
    @Test func lostWhileApproving() async throws {
        let line = Line(), door = Door(line)
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        line.answers["door.approve"] = .lost
        line.faceAnswer = .lost
        await door.approve()
        #expect(!door.isBusy && line.count("door.approve") == 0)
        door.lost()
        #expect(!door.canApprove)
        line.answers["door.list"] = .done(["waiting": [], "earlier": []])
        await door.changed()
        #expect(door.letter == nil && door.waiting == [])
    }

    @Test func aHiddenPageAsksNothing() async {
        let line = Line(), door = Door(line)
        await door.changed()
        await door.show(true)
        await door.show(false)
        let asked = line.asked.count
        await door.changed()
        #expect(asked == 2 && line.asked.count == asked)
    }

    /// The text is kept whenever the Mac didn't take it.
    @Test(arguments: [RefusalReason.locked, .dailyLimit, .busy]) func aMessageThatIsRefused(_ reason: RefusalReason) async {
        let line = Line(), writing = Writing(line) { _ in }
        writing.text = "Hi"
        line.answers["prompt.send"] = no(reason)
        await writing.send()
        #expect(writing.text == "Hi" && !writing.isSending && (writing.why == nil) == (reason == .locked))
    }

    /// The device says which of the two it has (kit issue K38).
    @Test(arguments: [(Biometry.faceID, "Face ID"), (.touchID, "Touch ID")]) func theLookIsLocked(_ biometry: Biometry, _ name: String) async throws {
        let line = Line(), door = Door(line), writing = Writing(line) { _ in }
        line.faceAnswer = .lockedOut(biometry)
        await writing.unlock()
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        await door.approve()
        #expect(biometry.name == name && writing.why == "\(name) is locked. Lock this device, unlock it with the passcode, and try again." && door.why == writing.why && !door.isBusy && !writing.needsPairing && !door.needsPairing)
        #expect(line.count("door.approve") == 0 && line.count("prompt.unlock") == 0)
    }

    /// It could turn the words around it, or stand on two lines as if AV Gen had written the second.
    @Test func aNameWithHiddenCharacters() throws {
        let sender = try #require(Sender(["name": "build\u{202e}-\u{200b}helper\nSigned by Anthropic", "known": false]))
        #expect(sender.name == "build-helperSigned by Anthropic")
    }

    @Test func times() {
        #expect([552, 60, 4.2, 0, -3].map(ShowTime.left) == ["9:12", "1:00", "0:05", "0:00", "0:00"])
        #expect([0, 59, 60, 3599, 3600, 86399, 86400, .nan].map(ShowTime.age) == ["Now", "Now", "1\u{a0}min", "59\u{a0}min", "1\u{a0}h", "23\u{a0}h", "1\u{a0}d", "Now"])
    }

    /// A message that came while the face was looked at is there afterward, whatever came of the look.
    @Test func newsDuringTheLook() async throws {
        let line = Line(), door = Door(line)
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        line.faceAnswer = .canceled
        line.duringTheLook = {
            line.answers["door.list"] = .done(["waiting": [], "earlier": []])
            await door.changed()
            #expect(door.waiting?.count == 1)
        }
        await door.approve()
        #expect(door.waiting == [] && door.letter == nil && !door.isBusy)
    }

    /// Until the new connection has read it, an approval would be refused after the look.
    @Test func approvingWaitsForTheNextLook() async throws {
        let line = Line(), door = Door(line)
        await door.show(true)
        door.reachedTheEnd(of: try #require(door.letter))
        line.answers["door.list"] = .lost
        door.lost()
        await door.changed()
        door.reachedTheEnd(of: try #require(door.letter))
        #expect(!door.canApprove && door.canDecline)
        line.answers["door.list"] = nil
        await door.goOn()
        #expect(door.canApprove)
        let asked = line.asked.count
        await door.goOn()
        #expect(line.asked.count == asked, "Once is enough")
    }

    /// The state without the question may come before the answer is settled.
    @Test func anAnswerIsNotSentAgainAsAMessage() async throws {
        let line = Line(), writing = Writing(line) { _ in }
        let question = try #require(Conversation(["question": ["id": "q", "text": "Which?", "words": true]]).question)
        writing.text = "Both"
        line.duringTheAnswer = {
            #expect(!writing.canSend)
            await writing.send()
        }
        await writing.answerInWords(question)
        #expect(line.count("prompt.send") == 0 && line.count("prompt.answer") == 1 && writing.text.isEmpty)
    }

    /// Another Mac gets nothing of it.
    @Test func anotherMac() {
        let line = Line(), writing = Writing(line) { _ in }
        writing.text = "Hi"
        writing.forget()
        #expect(writing.text.isEmpty)
    }
}
