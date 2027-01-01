import RemoteCore
import Testing

@Suite("Every failure, its words and its button (handoff 2.3)") struct FailureTests {
    private func screen(_ problem: Problem, _ kind: DeviceKind = .iphone) -> Failure { Failure(problem, mac: "Studio Mac", kind: kind) }
    private func bye(_ reason: GoodbyeReason) -> Problem { .connecting(.goodbye(reason, retryAfter: nil)) }

    @Test func theTable() {
        let table: [(Problem, Failure.Mark, String, Failure.Button, Failure.Extra?)] = [
            (bye(.codeOver), .clock, "This code has expired", .scanNew, nil),
            (bye(.badProof), .clock, "This code has expired", .scanNew, nil),
            (.connecting(.notTheMac), .warning, "This is not the Mac from the code", .scanAgain, nil),
            (bye(.notAllowed), .bad, "Studio Mac didn't allow this iPhone", .scanAgain, nil),
            (bye(.removed), .notAllowed, "This iPhone was removed at the Mac", .scanNew, .otherMacs),
            (bye(.unknownDevice), .notAllowed, "This iPhone was removed at the Mac", .scanNew, .otherMacs),
            (bye(.closing), .unplugged, "AV Gen was closed on the Mac", .connect, .otherMacs),
            (bye(.noAnswer), .clock, "Nobody chose Allow on Studio Mac", .scanNew, nil),
            (bye(.devicesFull), .warning, "Studio Mac has 8 devices already, so one must be removed there first", .scanNew, nil),
            (bye(.tooManyConnected), .warning, "Four devices are connected to Studio Mac already", .tryAgain, nil),
            (bye(.off), .unplugged, "Remote access was turned off on Studio Mac", .connect, nil),
            (.connecting(.appTooOld), .warning, "Update AV Gen on this iPhone", .tryAgain, nil),
            (.connecting(.macTooOld), .warning, "Update AV Gen on Studio Mac", .tryAgain, nil),
            (bye(.badSignature), .bad, "Studio Mac didn't accept this iPhone", .scanNew, nil),
            (.connecting(.localNetworkDenied), .notAllowed, "AV Gen may not use the local network", .openSettings, nil),
            (.cameraRefused, .notAllowed, "AV Gen may not use the camera", .openSettings, .pasteCode),
            (.connecting(.unreachable), .warning, "Studio Mac doesn't answer", .tryAgain, nil),
            (.notOurCode, .warning, "This is not a code from AV Gen", .scanAgain, nil),
            (.pasteRefused, .warning, "AV Gen couldn't read the code", .scanAgain, nil),
            (.codeOfAnotherVersion, .warning, "Update AV Gen on this iPhone", .scanAgain, nil),
            (bye(.badMessage), .warning, "Something went wrong in AV Gen on this iPhone", .tryAgain, nil),
            (bye(.tooBig), .warning, "Something went wrong in AV Gen on this iPhone", .tryAgain, nil),
        ]
        for (problem, mark, sentence, button, extra) in table {
            let failure = screen(problem)
            #expect(failure.mark == mark && failure.sentence() == sentence && failure.button == button && failure.extra == extra, "\(problem)")
        }
    }

    @Test func nothingWasSent() { #expect(screen(.connecting(.notTheMac)).detail == "Nothing was sent to it.") }

    @Test func onAnIPad() {
        #expect(screen(bye(.notAllowed), .ipad).sentence() == "Studio Mac didn't allow this iPad")
        #expect(screen(bye(.removed), .ipad).sentence() == "This iPad was removed at the Mac")
    }

    @Test func theSecondsCountDown() {
        let failure = screen(.connecting(.goodbye(.tooManyTries, retryAfter: .milliseconds(11200))))
        #expect(failure.mark == .clock && failure.button == .tryAgain && failure.wait == .milliseconds(11200))
        #expect(failure.sentence(secondsLeft: 12) == "Too many tries, so wait 12 seconds")
        #expect(failure.sentence(secondsLeft: 1) == "Too many tries, so wait 1 second")
        #expect(failure.sentence(secondsLeft: 0) == "Too many tries")
    }

    @Test func aReasonFromANewerMac() { #expect(screen(.connecting(.unknownGoodbye(say: "The moon is full."))).sentence() == "The moon is full.") }

    @Test func aMacWithoutAName() { #expect(Failure(.connecting(.unreachable), mac: "", kind: .iphone).sentence() == "The Mac doesn't answer") }
}
