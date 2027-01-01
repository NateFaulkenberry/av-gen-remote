import Foundation
import RemoteContract
import RemoteCore
import Testing

@Suite("What the app sends") struct OutgoingTests {
    static let commands: [Command] = [
        .play, .pause, .stop, .seek(to: 61.5), .set(control: "ctl_1", value: 0.8), .press(control: "ctl_6"), .release(control: "ctl_6"),
        .goToState("sta_2"), .recallPreset("pre_1"), .cue(project: "prj_2"), .cue(project: "prj_2", saving: true), .cueNext(), .cueNext(saving: true),
        .cuePrevious(), .cuePrevious(saving: true), .cancelOpening, .prepareShow(), .prepareShow(sound: .song), .startShow(ticket: "tkt_lfMbLpaW", saving: true),
        .startShow(ticket: "tkt_lfMbLpaW"), .stopShow, .startProjection, .stopProjection,
    ]

    @Test(arguments: commands) func fitsTheSchema(_ command: Command) throws {
        let request = Request(id: "c1", command: command, seen: 24)
        #expect(try Schema().accepts(request.json, as: "to_mac"), "\(request.json.text)")
    }

    @Test func everyFirstVersionCommandIsThere() {
        let planned = commandRules.keys.filter { $0.hasPrefix("prompt.") || $0.hasPrefix("door.") || $0 == "picture.get" || $0 == "face.challenge" }
        #expect(Set(Self.commands.map(\.name)) == Set(commandRules.keys).subtracting(planned))
    }

    @Test(arguments: commands) func sendsSeenOnlyWhereItIsAsked(_ command: Command) {
        let sent = Request(id: "c1", command: command, seen: 24).json["seen"]
        #expect(sent == (commandRules[command.name]?.needsSeen == true ? 24 : nil))
    }

    @Test func optionalFieldsStayAwayUntilTheyAreNeeded() {
        #expect(Request(id: "c1", command: .pause, seen: 1).json == ["t": "cmd", "id": "c1", "name": "pause", "args": [:]])
        let again = Request(id: "c1", command: .set(control: "ctl_1", value: 1), seen: 1, age: 1500, quiet: true).json
        #expect(again["age"] == 1500)
        #expect(again["quiet"] == true)
    }

    @Test func aMillisecondIsNotLostInAPosition() {
        #expect(Request(id: "c1", command: .seek(to: 61.5), seen: 1).json["args"] == ["at": 61.5])
    }

    /// Handoff section 7.1: sliders and presses are never sent again after a broken connection.
    @Test(arguments: commands) func onlySafeCommandsAreRepeated(_ command: Command) {
        #expect(command.mayBeSentAgain == !["control.set", "control.press"].contains(command.name))
    }
}

@Suite("What the Mac sends") struct IncomingTests {
    static let right = try! Kit.cases("messages").filter { $0.ok && $0.text("from") == "mac" }

    @Test(arguments: right) func everyRightMessageIsRead(_ c: Kit.Case) throws {
        let message = try #require(c.value["message"])
        let read = try MacMessage(message)
        #expect(read.kind == message["t"]?.string)
    }

    @Test func aStateWithoutANumberIsRefused() throws {
        let c = try #require(try Kit.cases("messages").first { $0.name == "a state without a number" })
        #expect(throws: MacMessage.Fault.malformed("state")) { try MacMessage(try #require(c.value["message"])) }
    }

    @Test func aNewRefusalKeepsItsSentence() throws {
        guard case .no(let refusal) = try MacMessage(["t": "no", "id": "c3", "why": "because", "say": "Not today."]) else { Issue.record("not read as a refusal"); return }
        #expect(refusal.reason == nil)
        #expect(refusal.say == "Not today.")
    }

    @Test func aNewKindIsNamed() {
        #expect(throws: MacMessage.Fault.unknownKind("sparkle")) { try MacMessage(["t": "sparkle"]) }
    }

    @Test func aNonceMustBeThirtyTwoBytes() {
        #expect(throws: MacMessage.Fault.malformed("hello")) { try MacMessage(["t": "hello", "v": [1], "mac": "k2YP3NRzQgk", "nonce": "AAAA"]) }
    }

    @Test func aWaitIsNeverNegative() throws {
        guard case .no(let refusal) = try MacMessage(["t": "no", "id": "c3", "why": "too_fast", "say": "Too many commands.", "retry_ms": -5]) else { Issue.record("not read as a refusal"); return }
        #expect(refusal.retryAfter == nil)
    }

    @Test func everyReasonOfTheKitIsKnown() {
        #expect(Set(RefusalReason.allCases.map(\.rawValue)) == Set(refusalText.keys))
        #expect(Set(GoodbyeReason.allCases.map(\.rawValue)) == Set(goodbyeText.keys))
    }

    /// Handoff section 4.6.
    @Test func afterTheseGoodbyesTheAppWaitsForThePerson() {
        #expect(Set(GoodbyeReason.allCases.filter { !$0.allowsRetryByItself })
            .isSuperset(of: [.badSignature, .unknownDevice, .removed, .off]))
    }
}
