import Foundation
import RemoteContract
@testable import RemoteCore
import Synchronization
import Testing

@MainActor @Suite("From the code to the Mac", .timeLimit(.minutes(1))) struct MacsModelTests {
    let time = Time()
    let opener = FakeOpener(), vault = MemoryVault(), camera = FakeCamera(), sleeper = Sleeper()
    let code = PairingCode(fingerprint: Data(count: 32), secret: Data(count: 16), mac: "k2YP3NRzQgk", name: "Studio Mac", port: 1, hosts: ["127.0.0.1"])

    private func model(_ kind: DeviceKind = .iphone, paste: String? = nil) -> MacsModel {
        let sleeper = sleeper, time = time
        return MacsModel(kind: kind, opener: opener, vault: vault, camera: camera, clipboard: { paste }, sleep: { try await sleeper.sleep($0) },
                         moment: { time.now.withLock { $0 } })
    }

    /// Waits until this is so. The time limit of the suite ends it if it never is.
    private func until(_ condition: () -> Bool) async { while !condition() { await Task.yield() } }

    private func connected() async -> MacsModel {
        vault.kept.withLock { $0 = Kept(name: "Ana", macs: [.test("one", "Studio Mac")]) }
        let model = model()
        model.start()
        await until { opener.waits }
        opener.answer(.success(opener.open(.test("one", "Studio Mac"))))
        await until { model.page == .open }
        return model
    }

    @Test func noMacYet() {
        let model = model()
        model.start()
        #expect(model.page == .start)
    }

    @Test func theNameIsAskedBeforeTheCamera() async {
        let model = model(.ipad)
        model.start()
        model.add(by: .camera)
        #expect(model.page == .naming && model.typedName == "iPad" && !camera.asked.withLock { $0 })
        model.typedName = " Stage \n"
        model.nameGiven()
        await until { model.page == .scanning }
        #expect(vault.kept.withLock { $0.name } == "Stage")
        // It is filled in for the next Mac.
        model.cancel()
        model.add(by: .camera)
        #expect(model.typedName == "Stage")
    }

    @Test func theNameIsAskedBeforePasting() async {
        let model = model(paste: code.text)
        model.add(by: .clipboard)
        #expect(model.page == .naming)
        model.nameGiven()
        #expect(model.page == .connecting("Studio Mac"))
        await until { opener.waits }
        #expect(opener.calls.withLock { $0 } == ["pair Studio Mac as iPhone"])
    }

    @Test func cameraRefusedAndAllowedLater() async {
        camera.set(.refused)
        let model = model()
        model.add(by: .camera)
        model.nameGiven()
        await until { model.failure != nil }
        #expect(model.failure?.button == .openSettings && model.failure?.extra == .pasteCode)
        camera.set(.allowed)
        model.becameActive()
        #expect(model.page == .scanning)
    }

    @Test(arguments: [("https://example.com", "This is not a code from AV Gen"), ("avgen-remote:2?k=a", "Update AV Gen on this iPhone"), ("avgen-remote:1?k=a", "This is not a code from AV Gen")])
    func otherCodes(_ text: String, _ sentence: String) {
        let model = model()
        model.read(text)
        #expect(model.failure?.sentence() == sentence)
        #expect(opener.calls.withLock { $0 }.isEmpty)
    }

    /// The person chose "Don't Allow Paste", or there is no text on the clipboard. The app can't tell which.
    @Test func nothingToPaste() {
        let model = model(paste: nil)
        model.paste()
        #expect(model.failure?.sentence() == "AV Gen couldn't read the code" && model.failure?.button == .scanAgain)
    }

    @Test func pairing() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waitingForAllow(macName: "Studio Mac"))
        await until { model.page == .waitingForAllow("Studio Mac") }
        let mac = PairedMac.test("one", "Studio Mac")
        try? await opener.store(mac)
        #expect(vault.kept.withLock { $0.macs.map(\.id) } == ["one"])
        opener.answer(.success(opener.open(mac)))
        await until { model.page == .open }
        #expect(model.macs.first?.lastUsed != nil)
    }

    @Test func afterStoringItLogsInAndDoesNotPairAgain() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        try? await opener.store(.test("one", "Studio Mac"))
        opener.answer(.failure(.unreachable))
        await until { model.failure != nil }
        model.press(.tryAgain)
        await until { opener.waits }
        #expect(opener.calls.withLock { $0 }.last == "connect Studio Mac")
    }

    @Test func tryAgainUsesTheSameCode() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.answer(.failure(.unreachable))
        await until { model.failure != nil }
        model.press(.tryAgain)
        await until { opener.waits }
        #expect(opener.calls.withLock { $0.count } == 2)
    }

    @Test func cancelWhilePairing() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        model.cancel()
        #expect(model.page == .start)
        await until { opener.canceled.withLock { $0 } }
        #expect(model.page == .start)
    }

    @Test func atTheNextStartItConnectsToTheLastMac() async {
        var old = PairedMac.test("old", "Tour Mac"), new = PairedMac.test("new", "Studio Mac")
        old.lastUsed = .init(timeIntervalSince1970: 1)
        new.lastUsed = .init(timeIntervalSince1970: 2)
        vault.kept.withLock { $0 = Kept(name: nil, macs: [old, new]) }
        let model = model()
        model.start()
        #expect(model.page == .connecting("Studio Mac") && model.macs.map(\.id) == ["new", "old"])
        model.cancel()
        #expect(model.page == .list)
    }

    @Test func removedAtTheMac() async {
        let model = await connected()
        opener.say(["t": "bye", "why": "removed", "say": "This device was removed at the Mac."])
        await until { model.failure != nil }
        #expect(model.failure?.mark == .notAllowed && model.macs.isEmpty && vault.kept.withLock { $0.macs.isEmpty })
    }

    @Test func closedOnTheMacKeepsItAndConnectIsAsked() async {
        let model = await connected()
        opener.say(["t": "bye", "why": "closing", "say": "AV Gen is closing on the Mac."])
        await until { model.failure != nil }
        #expect(model.macs.count == 1 && model.failure?.button == .connect)
        model.press(.connect)
        #expect(model.page == .connecting("Studio Mac"))
    }

    // MARK: coming back (handoff 9)

    /// The connection ends, and the first wait is over.
    private func loseIt() async {
        opener.end()
        await until { sleeper.last.withLock { $0 } == .milliseconds(500) && sleeper.sleeps }
        sleeper.wake()
        await until { opener.waits }
    }

    @Test func itTriesAgainOnTheSchedule() async {
        let model = await connected()
        await loseIt()
        for wait in [1, 2, 4, 5, 5, 5] {
            opener.answer(.failure(.unreachable))
            await until { sleeper.last.withLock { $0 } == .seconds(wait) && sleeper.sleeps }
            #expect(model.page == .open && model.liveness == .lost)
            sleeper.wake()
            await until { opener.waits }
        }
        opener.answer(.success(opener.open(model.macs[0])))
        opener.say(harbor())
        await until { model.liveness == .live }
        // From the beginning the next time.
        await loseIt()
    }

    /// The waits are from one try to the next, so a try that took long is followed by the next one at once.
    @Test func aLongTryIsPartOfTheWait() async {
        let model = await connected()
        await loseIt()
        time.now.withLock { $0 += .milliseconds(700) }
        opener.answer(.failure(.unreachable))
        await until { sleeper.last.withLock { $0 } == .milliseconds(300) && sleeper.sleeps }
        #expect(model.page == .open)
    }

    @Test func whatTheMacSaysEndsTheTrying() async {
        let model = await connected()
        await loseIt()
        opener.answer(.failure(.goodbye(.off, retryAfter: nil)))
        await until { model.failure != nil }
        #expect(model.failure?.sentence() == "Remote access was turned off on Studio Mac")
    }

    @Test func itResumesWhereItWas() async {
        let model = await withControls()
        await loseIt()
        #expect(opener.resumes.withLock { $0 } == [nil, .init(epoch: "e", seq: 24)])
        opener.answer(.success(opener.open(model.macs[0], resumed: true, seq: 30)))
        await until { model.current != nil }
        #expect(model.liveness == .lost)
        opener.say(["t": "state", "seq": 30, "whole": ["transport"], "parts": ["transport": ["state": "paused", "at": 7, "clock": 0]]])
        await until { model.liveness == .live }
        #expect(model.readOut.controls.count == 2 && model.readOut.transport?.at == 7)
    }

    /// Nothing has changed, so no state needs to come.
    @Test func itResumesWithNothingNew() async {
        let model = await withControls()
        await loseIt()
        opener.answer(.success(opener.open(model.macs[0], resumed: true, seq: 24)))
        await until { model.isUsable }
        #expect(model.readOut.controls.count == 2)
    }

    @Test func anotherMacIsNotResumed() async {
        let model = await withControls()
        vault.kept.withLock { $0.macs.append(.test("two", "Tour Mac")) }
        model.start()
        model.choose(.test("two", "Tour Mac"))
        await until { opener.calls.withLock { $0.last } == "connect Tour Mac" }
        #expect(opener.resumes.withLock { $0.last } == .some(nil))
    }

    /// With the same id, so that the Mac does it once. Sliders and presses never.
    @Test func commandsWithoutAnAnswerAreSentAgain() async {
        let model = await withControls()
        model.set("ctl_1", to: 0.9)
        model.press("ctl_6")
        model.pause()
        model.stop()
        let before = commands()
        opener.say(["t": "done", "id": before[2]["id"] ?? "", "seq": 25])
        time.now.withLock { $0 += .milliseconds(800) }
        await loseIt()
        opener.sent.withLock { $0 = [] }
        opener.answer(.success(opener.open(model.macs[0], resumed: true, seq: 24)))
        await until { !commands().isEmpty }
        #expect(commands().map { $0["name"]?.string } == ["stop"])
        #expect(commands()[0]["id"] == before[3]["id"] && commands()[0]["age"]?.int == 800)
    }

    /// After two minutes the Mac has forgotten whether it did it.
    @Test func oldCommandsAreNotSentAgain() async {
        let model = await withControls()
        model.pause()
        time.now.withLock { $0 += .seconds(110) }
        await loseIt()
        opener.sent.withLock { $0 = [] }
        time.now.withLock { $0 += .seconds(10) }
        opener.answer(.success(opener.open(model.macs[0], resumed: true, seq: 24)))
        await until { model.isUsable }
        #expect(commands().isEmpty)
    }

    @Test func aMacThatIsForgottenWhileItIsGoneStaysForgotten() async {
        let model = await connected()
        await loseIt()
        model.showList()
        let mac = model.macs[0]
        model.forget(mac)
        await until { opener.canceled.withLock { $0 } }
        #expect(model.page == .start && vault.kept.withLock { $0.macs.isEmpty })
    }

    @Test func inTheListItGoesOnTrying() async {
        let model = await connected()
        await loseIt()
        model.showList()
        opener.answer(.failure(.unreachable))
        await until { sleeper.last.withLock { $0 } == .seconds(1) && sleeper.sleeps }
        #expect(model.page == .list)
        model.choose(model.macs[0])
        #expect(model.page == .open && model.liveness == .lost)
    }

    @Test func addingAMacIsNotInterrupted() async {
        let model = await connected()
        await loseIt()
        model.showList()
        model.add(by: .camera)
        await until { opener.canceled.withLock { $0 } }
        #expect(model.page == .naming)
    }

    @Test func inTheBackgroundItRests() async {
        let model = await connected()
        await loseIt()
        model.wentToBackground()
        await until { opener.canceled.withLock { $0 } }
        #expect(!opener.waits)
        model.becameActive()
        await until { opener.waits }
        #expect(model.page == .open)
    }

    /// Otherwise a Mac that is gone for good shows the same screen at every start, and can't be forgotten (K26).
    @Test func everyFailureOfAPairedMacLeadsToTheList() async {
        vault.kept.withLock { $0 = Kept(name: nil, macs: [.test("one", "Studio Mac")]) }
        let model = model()
        for failure in [ConnectFailure.unreachable, .notTheMac, .localNetworkDenied, .macTooOld, .goodbye(.off, retryAfter: nil), .goodbye(.badSignature, retryAfter: nil), .goodbye(.tooManyConnected, retryAfter: nil)] {
            model.start()
            await until { opener.waits }
            opener.answer(.failure(failure))
            await until { model.failure != nil }
            #expect(model.failure?.extra == .otherMacs, "\(failure)")
            model.cancel()
            #expect(model.page == .list)
        }
    }

    @Test func whilePairingThereIsNoWayToTheList() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.answer(.failure(.unreachable))
        await until { model.failure != nil }
        #expect(model.failure?.extra == nil)
    }

    @Test func theListKeepsTheConnection() async {
        let model = await connected()
        model.showList()
        #expect(model.page == .list && model.current != nil && !opener.closed.withLock { $0 })
        model.choose(model.macs[0])
        #expect(model.page == .open && opener.calls.withLock { $0.count } == 1)
    }

    @Test func forgetClosesAndDeletes() async {
        let model = await connected()
        model.showList()
        model.forget(model.macs[0])
        #expect(model.page == .start && model.current == nil && opener.closed.withLock { $0 } && vault.kept.withLock { $0.macs.isEmpty })
        #expect(vault.kept.withLock { $0.name } == "Ana")
    }

    // MARK: what the Show page reads (handoff 6 and 9)

    private func harbor(_ scene: String = "Harbor", more: Bool = false) -> JSON {
        ["t": "state", "seq": 1, "full": true, "more": .bool(more), "parts": ["project": ["id": "prj_1", "name": "Night Harbor", "scene": .string(scene)]]]
    }

    @Test func theReadOutIsLiveAndStaysOldUntilTheMacIsBack() async {
        let model = await connected()
        opener.say(harbor())
        await until { model.readOut.scene == "Harbor" }
        #expect(model.liveness == .live && model.shown == .init(name: "Studio Mac", link: .wifi))
        await loseIt()
        #expect(model.page == .open && model.liveness == .lost && model.readOut.scene == "Harbor" && model.shown?.name == "Studio Mac")
        opener.answer(.success(opener.open(model.macs[0])))
        await until { model.current != nil }
        // Logged in, but what is on the screen is still old.
        opener.say(harbor("Storm", more: true))
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(model.liveness == .lost && model.readOut.scene == "Harbor")
        opener.say(harbor("Storm"))
        await until { model.liveness == .live }
        #expect(model.readOut.scene == "Storm" && model.page == .open)
    }

    @Test func fiveSecondsOfSilence() async {
        let model = await connected()
        opener.say(harbor())
        await until { model.readOut.scene != nil && sleeper.sleeps }
        time.now.withLock { $0 += .milliseconds(4900) }
        sleeper.wake()
        await until { sleeper.sleeps }
        #expect(model.liveness == .live)
        time.now.withLock { $0 += .milliseconds(200) }
        sleeper.wake()
        await until { model.liveness == .lost }
        #expect(model.page == .open && opener.closed.withLock { $0 } && model.silence(at: time.now.withLock { $0 }) == .milliseconds(5100))
    }

    @Test func busy() async {
        let model = await connected()
        opener.say(harbor())
        opener.say(["t": "pong", "clock": 1, "busy_ms": 2000])
        await until { model.liveness == .busy }
        opener.say(["t": "pong", "clock": 1, "busy_ms": 0])
        await until { model.liveness == .live }
    }

    @Test func metersOnlyWhileTheyAreShown() async {
        let model = await connected()
        model.showMeters(true)
        opener.say(["t": "meters", "channels": [["level": -6, "peak": -3], ["level": -12, "peak": -9]]])
        await until { model.meters.count == 2 }
        #expect(model.meters[0].level.part > model.meters[1].level.part && model.meters[0].peak > model.meters[0].level.part - 0.001)
        model.showMeters(false)
        let asked = opener.sent.withLock { $0.filter { $0["t"]?.string == "sub" } }
        #expect(asked.map { $0["meters"]?.number } == [10, 0] && asked.allSatisfy { $0["parts"]?.array?.contains("transport") == true })
        #expect(model.meters.isEmpty)
    }

    @Test func thePositionStandsStillWhenTheMacIsGone() async {
        let model = await connected()
        opener.say(["t": "state", "seq": 1, "full": true, "parts": ["transport": ["state": "playing", "at": 10, "clock": 0, "length": 252]]])
        await until { model.readOut.transport != nil }
        let start = time.now.withLock { $0 }
        #expect(model.position(at: start + .seconds(3)) == 13)
        await loseIt()
        #expect(model.position(at: start + .seconds(3)) == 10)
    }

    @Test func comingBackDoesNotPullThePersonOutOfTheList() async {
        let model = await connected()
        await loseIt()
        model.showList()
        opener.answer(.success(opener.open(model.macs[0])))
        await until { model.current != nil }
        #expect(model.page == .list)
    }

    // MARK: controls (handoff 7.1 and 9)

    private func commands() -> [JSON] { opener.sent.withLock { $0.filter { $0["t"]?.string == "cmd" } } }

    private func withControls(_ more: [String: JSON] = [:]) async -> MacsModel {
        let model = await connected()
        let parts: [String: JSON] = [
            "access": ["can": ["watch", "control"]], "transport": ["state": "stopped", "at": 0, "clock": 0, "length": 252],
            "controls": ["ctl_1": ["pos": 0, "label": "Glow", "kind": "slider", "value": 0.5, "min": 0, "max": 1], "ctl_6": ["pos": 1, "label": "Flash", "kind": "button", "value": 0]],
        ]
        opener.say(["t": "state", "seq": 24, "full": true, "parts": .object(parts.merging(more) { $1 })])
        await until { model.readOut.can != nil }
        return model
    }

    @Test func playSaysWhatWasSeen() async {
        let model = await withControls()
        model.play()
        #expect(commands().last?["name"]?.string == "play" && commands().last?["seen"]?.int == 24)
    }

    /// The Mac would refuse it anyway. What can't work isn't sent.
    @Test func nothingIsSentWhileItCannotWork() async {
        for parts: [String: JSON] in [["access": ["can": ["watch"]]], ["app": ["wait": "agent_working"]], ["app": ["wait": "take_playing"]], ["project": ["loading": ["id": "p", "name": "P"]]]] {
            let model = await withControls(parts)
            #expect(!model.isUsable && !model.transportIsUsable)
            model.play()
            model.press("ctl_6")
            model.move("ctl_1", to: 1)
            model.moveSong(to: 9)
            model.endMoveSong()
            #expect(commands().isEmpty && model.value(of: model.readOut.controls[0]) == 0.5)
            model.cancel()
            opener.sent.withLock { $0 = [] }
        }
    }

    @Test func minimizedStopsOnlyTheTransport() async {
        let model = await withControls(["app": ["window": "minimised"]])
        #expect(model.isUsable && !model.transportIsUsable)
    }

    @Test func aHeldButtonGoesUpWhenTheAppLeavesTheScreen() async {
        let model = await withControls()
        model.press("ctl_6")
        model.becameInactive()
        #expect(commands().compactMap { $0["name"]?.string } == ["control.press", "control.release"])
        // The finger lifts afterward; it is up already.
        model.release("ctl_6")
        #expect(commands().count == 2)
    }

    @Test func whileAButtonIsHeldItPingsEverySecond() async {
        let model = await withControls()
        let pings = { opener.sent.withLock { $0.count { $0["t"]?.string == "ping" } } }
        let before = pings()
        model.press("ctl_6")
        for n in 1 ... 2 {
            await until { sleeper.sleeps }
            sleeper.wake()
            await until { pings() == before + n }
        }
    }

    @Test func whatTheMacSaysGoesAwayAgain() async {
        let model = await withControls()
        model.pause()
        opener.say(["t": "no", "id": commands()[0]["id"] ?? "", "why": "failed", "say": "That did not work."])
        await until { model.said != nil }
        #expect(model.said == "That did not work.")
        await until { sleeper.last.withLock { $0 } == .seconds(4) }
        sleeper.wake()
        await until { model.said == nil }
    }

    @Test func aLostConnectionEndsTheDrag() async {
        let model = await withControls()
        model.move("ctl_1", to: 0.9)
        #expect(model.value(of: model.readOut.controls[0]) == 0.9)
        opener.end()
        await until { model.liveness == .lost }
        #expect(model.value(of: model.readOut.controls[0]) == 0.5 && !model.isUsable)
    }

    // MARK: the set list (handoff 7.4)

    private func withSetList(current: String = "b", _ project: [String: JSON] = [:], _ more: [String: JSON] = [:]) async -> MacsModel {
        let open: [String: JSON] = ["id": .string(current), "name": "Night Harbor", "unsaved": false]
        let items: JSON = [["id": "a", "name": "Tidal", "state": "missing"], ["id": "b", "name": "Night Harbor", "state": "ready"], ["id": "c", "name": "Glass Garden", "state": "ready"]]
        return await withControls(["project": .object(open.merging(project) { $1 }), "set_list": ["items": items, "current": .string(current)]].merging(more) { $1 })
    }

    private func refuse(_ why: String) { opener.say(["t": "no", "id": commands().last?["id"] ?? "", "why": .string(why), "say": "No."]) }

    @Test func aCueSaysWhatWasSeen() async {
        let model = await withSetList()
        model.cue("c")
        #expect(commands().last?["name"]?.string == "cue" && commands().last?["args"] == ["id": "c"] && commands().last?["seen"]?.int == 24)
        model.cueNext()
        #expect(commands().last?["name"]?.string == "cue.next" && commands().last?["args"] == [:])
    }

    /// What is open, what isn't found and what isn't there can't be cued.
    @Test func whatCannotBeCued() async {
        let model = await withSetList()
        #expect(!model.canCuePrevious && model.canCueNext)
        model.cuePrevious()
        model.cue("a")
        model.cue("b")
        #expect(commands().isEmpty)
        let last = await withSetList(current: "c")
        #expect(last.canCuePrevious && !last.canCueNext)
    }

    @Test func unsavedChangesAreAskedAbout() async {
        let model = await withSetList(["unsaved": true])
        model.cueNext()
        refuse("unsaved")
        await until { model.unsavedQuestion != nil }
        #expect(model.unsavedQuestion?.open == "Night Harbor" && model.unsavedQuestion?.next == "Glass Garden" && model.said == nil)
        let first = commands().last?["id"]
        model.saveAndSwitch()
        #expect(commands().last?["name"]?.string == "cue.next" && commands().last?["args"] == ["unsaved": "save"] && commands().last?["id"] != first)
        #expect(model.unsavedQuestion == nil)
    }

    @Test func cancelLeavesEverythingAsItWas() async {
        let model = await withSetList(["unsaved": true])
        model.cue("c")
        refuse("unsaved")
        await until { model.unsavedQuestion != nil }
        model.keepOpen()
        #expect(model.unsavedQuestion == nil && commands().count == 1)
    }

    /// Somebody at the Mac was faster: the question is about a project that isn't open any more.
    @Test func theQuestionGoesWithItsProject() async {
        let model = await withSetList(["unsaved": true])
        model.cue("c")
        refuse("unsaved")
        await until { model.unsavedQuestion != nil }
        opener.say(["t": "state", "seq": 30, "parts": ["project": ["id": "c", "name": "Glass Garden", "unsaved": false], "set_list": ["current": "c"]]])
        await until { model.unsavedQuestion == nil }
        model.saveAndSwitch()
        #expect(commands().count == 1)
    }

    @Test func aCueThatIsTooLateChangesNothing() async {
        let model = await withSetList()
        model.cue("c")
        refuse("changed")
        opener.say(["t": "state", "seq": 31, "parts": ["project": ["scene": "Later"]]])
        await until { model.readOut.scene == "Later" }
        #expect(commands().count == 1 && model.said == nil && model.unsavedQuestion == nil)
    }

    /// During a show nothing can be saved, and there is no way past it from here.
    @Test func unsavedDuringAShow() async {
        let model = await withSetList(["unsaved": true], ["show": ["on": true, "since": 1]])
        #expect(model.setListWaitsForTheShow && !model.canCueNext)
        model.cue("c")
        #expect(commands().isEmpty)
    }

    @Test func loadingCanBeCanceledAndNothingElse() async {
        let model = await withSetList(["loading": ["id": "c", "name": "Glass Garden"]])
        #expect(!model.canCueNext && model.canCancelOpening)
        model.cue("c")
        #expect(commands().isEmpty)
        model.cancelOpening()
        #expect(commands().map { $0["name"]?.string } == ["open.cancel"])
    }

    // MARK: the start of a show (handoff 7.5)

    private func withShowStart() async -> MacsModel {
        let model = await withControls(["access": ["can": ["watch", "control", "show"]], "show": ["on": false]])
        model.openShowStart()
        return model
    }

    private func answerTheLook(_ ticket: String) {
        opener.say(["t": "done", "id": commands().last?["id"] ?? "", "seq": 24, "data": ["ticket": .string(ticket), "ready": true, "ends_ms": 15000, "unsaved": false, "can_save": true]])
    }

    /// The sheet never shows a ticket that is over.
    @Test func theMacLooksAgainBeforeTheTicketIsOver() async {
        let model = await withShowStart()
        answerTheLook("one")
        await until { model.showStart?.check?.ticket == "one" && sleeper.last.withLock { $0 } == .milliseconds(12500) && sleeper.sleeps }
        sleeper.wake()
        await until { commands().count == 2 }
        answerTheLook("two")
        await until { model.showStart?.check?.ticket == "two" }
        #expect(commands().map { $0["name"]?.string } == ["show.prepare", "show.prepare"])
    }

    /// A new ticket needs a hold of its own, so it doesn't come while a finger is down.
    @Test(arguments: [true, false]) func itDoesntLookAgainDuringAHold(_ isHeldToTheEnd: Bool) async {
        let model = await withShowStart()
        answerTheLook("one")
        await until { model.showStart?.check?.ticket == "one" && sleeper.last.withLock { $0 } == .milliseconds(12500) && sleeper.sleeps }
        model.holdShowStart(true)
        sleeper.wake()
        await until { model.lookWaits }
        #expect(commands().count == 1 && model.showStart?.check?.ticket == "one")
        if isHeldToTheEnd { model.startShow() }
        model.holdShowStart(false)
        #expect(commands().last?["name"] == (isHeldToTheEnd ? "show.start" : "show.prepare") && commands().count == 2)
    }

    @Test func aTicketThatRanOut() async {
        let model = await withShowStart()
        answerTheLook("one")
        await until { model.showStart?.check != nil }
        model.startShow()
        #expect(commands().last?["args"] == ["ticket": "one"] && commands().last?["seen"]?.int == 24)
        refuse("ticket_over")
        await until { commands().count == 3 }
        #expect(model.showStart?.isStarting == false && model.showStart?.check == nil && model.showStart?.why == nil)
        model.startShow()
        #expect(commands().count == 3)
    }

    /// One hold is one start, however long the Mac takes to save.
    @Test func itWaitsForTheAnswer() async {
        let model = await withShowStart()
        answerTheLook("one")
        await until { model.showStart?.check != nil }
        model.startShow()
        model.startShow()
        model.look()
        time.now.withLock { $0 += .seconds(4) }
        #expect(commands().count == 2 && model.showStart?.isStarting == true)
    }

    @Test func thePhoneIsLostDuringAShow() async {
        let model = await withControls(["access": ["can": ["watch", "control", "show"]], "show": ["on": true, "since": 1000]])
        let start = time.now.withLock { $0 }
        #expect(model.canStopShow && model.showTime(at: start + .seconds(3)) == 2)
        await loseIt()
        #expect(model.readOut.isShowOn && !model.canStopShow && model.showTime(at: start + .seconds(9)) == 0)
    }

    // MARK: the Local Network question (handoff 3)

    @Test func allowedAfterTheQuestion() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waiting(localNetwork: true))
        await until { model.isWaiting }
        #expect(model.page == .connecting("Studio Mac"))
        model.becameActive()
        #expect(opener.retries.withLock { $0 } == 1)
        opener.step(.waitingForAllow(macName: "Studio Mac"))
        await until { model.page == .waitingForAllow("Studio Mac") }
        await until { sleeper.sleeps }
        sleeper.wake()
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(model.page == .waitingForAllow("Studio Mac"))
    }

    @Test func refused() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waiting(localNetwork: true))
        await until { model.isWaiting }
        model.becameActive()
        opener.step(.waiting(localNetwork: true))
        await until { model.failure != nil }
        #expect(model.failure?.button == .openSettings)
    }

    @Test func stillWaitingAfterTwoSeconds() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waiting(localNetwork: false))
        await until { model.isWaiting }
        model.becameActive()
        await until { sleeper.sleeps }
        #expect(model.failure == nil && sleeper.last.withLock { $0 } == .seconds(2))
        sleeper.wake()
        await until { model.failure != nil }
        #expect(model.failure?.sentence() == "AV Gen may not use the local network")
    }

    /// Refused earlier, so iOS asks nothing: the app stays active, and nobody would call `becameActive` (K28).
    @Test func refusedEarlierAndNothingIsAsked() async {
        let model = model()
        model.becameActive()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waiting(localNetwork: true))
        opener.step(.waiting(localNetwork: true))
        await until { sleeper.sleeps }
        #expect(model.page == .connecting("Studio Mac") && sleeper.last.withLock { $0 } == .seconds(5))
        sleeper.wake()
        await until { model.failure != nil }
        #expect(model.failure?.sentence() == "AV Gen may not use the local network")
    }

    /// While the question is on the screen the app isn't active, and the person may take their time.
    @Test func theQuestionIsNotHurried() async {
        let model = model()
        model.becameActive()
        model.read(code.text)
        await until { opener.waits }
        opener.step(.waiting(localNetwork: true))
        await until { sleeper.sleeps }
        model.becameInactive()
        sleeper.wake()
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(model.page == .connecting("Studio Mac"))
        // The question may also be there before the refusal is known.
        opener.step(.waiting(localNetwork: true))
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(!sleeper.sleeps && model.page == .connecting("Studio Mac"))
        model.becameActive()
        #expect(opener.retries.withLock { $0 } == 1)
    }

    @Test func itGoesOnByItselfAfterSettings() async {
        let model = model()
        model.read(code.text)
        await until { opener.waits }
        opener.answer(.failure(.localNetworkDenied))
        await until { model.failure != nil }
        model.becameActive()
        await until { opener.waits }
        #expect(model.failure != nil) // the screen stays until it is known that it works
        opener.step(.waitingForAllow(macName: "Studio Mac"))
        await until { model.page == .waitingForAllow("Studio Mac") }
    }
}

extension PairedMac {
    static func test(_ id: String, _ name: String) -> PairedMac {
        PairedMac(id: id, name: name, device: "d_1", fingerprint: Data(count: 32), hosts: [], port: 1, loginKey: Data(), faceKey: nil)
    }
}

final class MemoryVault: Vault {
    let kept = Mutex(Kept())
    func load() throws -> Kept { kept.withLock { $0 } }
    func save(_ new: Kept) throws { kept.withLock { $0 = new } }
}

final class FakeCamera: Camera {
    let asked = Mutex(false)
    private let now = Mutex(CameraAccess.notAsked)
    var access: CameraAccess { now.withLock { $0 } }
    func set(_ access: CameraAccess) { now.withLock { $0 = access } }
    func ask() async -> Bool {
        asked.withLock { $0 = true }
        now.withLock { if $0 == .notAsked { $0 = .allowed } }
        return access == .allowed
    }
}

/// A clock that the test moves.
final class Time: Sendable { let now = Mutex(ContinuousClock.now) }

/// A sleep that ends when the test says so.
final class Sleeper: Sendable {
    let last = Mutex<Duration?>(nil)
    private let waiting = Mutex<[CheckedContinuation<Void, Never>]>([])
    var sleeps: Bool { waiting.withLock { !$0.isEmpty } }
    func sleep(_ time: Duration) async throws {
        // The ping of an open connection never comes due in these tests.
        last.withLock { $0 = time }
        await withCheckedContinuation { next in waiting.withLock { $0.append(next) } }
        try Task.checkCancellation()
    }

    func wake() { for one in waiting.withLock({ all in defer { all = [] }; return all }) { one.resume() } }
    deinit { wake() }
}

final class FakeOpener: Opener {
    typealias Answer = Result<OpenMac, ConnectFailure>
    let resumes = Mutex<[Handshake.Resume?]>([])
    let calls = Mutex<[String]>([]), retries = Mutex(0), canceled = Mutex(false), closed = Mutex(false), sent = Mutex<[JSON]>([])
    private let waiting = Mutex<CheckedContinuation<Answer, Never>?>(nil)
    private let steps = Mutex<(@Sendable (Handshake.Step) -> Void)?>(nil), stores = Mutex<(@Sendable (PairedMac) async throws -> Void)?>(nil)
    private let feed = Mutex<AsyncStream<MacConnection.Event>.Continuation?>(nil)

    var waits: Bool { waiting.withLock { $0 != nil } }
    func step(_ step: Handshake.Step) { steps.withLock { $0 }?(step) }
    func store(_ mac: PairedMac) async throws { try await stores.withLock { $0 }?(mac) }
    func answer(_ answer: Answer) { waiting.withLock { next in defer { next = nil }; return next }?.resume(returning: answer) }
    func say(_ message: JSON) { _ = feed.withLock { $0 }?.yield(.message(message)) }
    func end() {
        _ = feed.withLock { $0 }?.yield(.ended(.closed))
        feed.withLock { $0 }?.finish()
    }

    func open(_ mac: PairedMac, resumed: Bool = false, seq: Int = 0) -> OpenMac {
        let (events, new) = AsyncStream.makeStream(of: MacConnection.Event.self)
        feed.withLock { $0 = new }
        let welcome = MacMessage.Welcome(appVersion: "1", macName: mac.name, deviceName: "Ana", epoch: "e", seq: seq, resumed: resumed, permissions: [.watch], link: .wifi, clock: 0)
        return OpenMac(mac: mac, welcome: welcome, values: .init(fingerprint: Data(), session: Data()), events: events, send: { [self] message in sent.withLock { $0.append(message) } }, close: { [self] in closed.withLock { $0 = true } })
    }

    func retry() { retries.withLock { $0 += 1 } }

    func pair(code: PairingCode, name: String, kind: DeviceKind, step: @escaping @Sendable (Handshake.Step) -> Void,
              store: @escaping @Sendable (PairedMac) async throws -> Void) async throws(ConnectFailure) -> OpenMac {
        stores.withLock { $0 = store }
        return try await wait("pair \(code.name) as \(name)", step)
    }

    func connect(to mac: PairedMac, resume: Handshake.Resume?, step: @escaping @Sendable (Handshake.Step) -> Void) async throws(ConnectFailure) -> OpenMac {
        resumes.withLock { $0.append(resume) }
        return try await wait("connect \(mac.name)", step)
    }

    private func wait(_ call: String, _ step: @escaping @Sendable (Handshake.Step) -> Void) async throws(ConnectFailure) -> OpenMac {
        calls.withLock { $0.append(call) }
        steps.withLock { $0 = step }
        let answer = await withTaskCancellationHandler {
            await withCheckedContinuation { next in waiting.withLock { $0 = next } }
        } onCancel: {
            canceled.withLock { $0 = true }
            self.answer(.failure(.canceled))
        }
        return try answer.get()
    }
}
