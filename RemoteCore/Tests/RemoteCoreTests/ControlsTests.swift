import Foundation
import RemoteContract
@testable import RemoteCore
import Testing

@Suite("The project's controls (handoff 6.3)") struct ControlReadingTests {
    private func readOut(_ parts: [String: JSON]) -> ReadOut {
        var state = RemoteState()
        state.join(["t": "state", "seq": 1, "full": true, "parts": .object(parts)])
        return ReadOut(state)
    }

    @Test func everyKindInTheMacsOrder() {
        let all = readOut(["controls": [
            "ctl_9": ["pos": 0, "label": "Glow", "kind": "slider", "value": 0.62, "min": 0, "max": 2, "digits": 1, "held": ["who": "mac"]],
            "ctl_2": ["pos": 1, "label": "Look", "kind": "choices", "value": 0.5, "choices": [["name": "Dusk", "value": 0], ["name": "Neon", "value": 0.5]], "held": ["who": "other", "name": "Studio iPad"]],
            "ctl_3": ["pos": 2, "label": "Rain", "kind": "switch", "value": 1, "held": ["who": "you"]],
            "ctl_1": ["pos": 3, "label": "Flash", "kind": "button", "value": 0],
        ]]).controls
        #expect(all.map(\.id) == ["ctl_9", "ctl_2", "ctl_3", "ctl_1"])
        #expect(all.map(\.kind) == [.slider(min: 0, max: 2, digits: 1), .choices([.init(name: "Dusk", value: 0), .init(name: "Neon", value: 0.5)]), .toggle, .button])
        #expect(all.map(\.holder) == [.mac, .other("Studio iPad"), .you, nil])
        #expect(all.map(\.isFree) == [false, false, true, true])
    }

    /// A newer Mac may have kinds that this app doesn't know, and a slider without a range can't be drawn.
    @Test func whatCannotBeDrawnIsLeftOut() {
        #expect(readOut(["controls": [
            "a": ["label": "?", "kind": "wheel", "value": 0], "b": ["label": "B", "kind": "slider", "value": 0, "min": 1, "max": 1], "c": ["kind": "switch", "value": 0],
            "d": ["label": "D", "kind": "slider", "value": 0], "e": ["label": "E", "kind": "slider", "value": 7, "min": 0, "max": 1, "digits": 99],
        ]]).controls == [Control(id: "e", label: "E", kind: .slider(min: 0, max: 1, digits: 6), value: 1, holder: nil)])
    }

    @Test func statesPresetsPermissionsAndWaiting() {
        let all = readOut([
            "project": ["states": [["id": "sta_1", "name": "Calm"]], "presets": [["id": "pre_1", "name": "Soft"]], "loading": ["id": "prj_2", "name": "Glass Garden"]],
            "access": ["can": ["watch", "control", "fly"]], "app": ["wait": "take_playing"],
        ])
        #expect(all.states == [.init(id: "sta_1", name: "Calm")] && all.presets == [.init(id: "pre_1", name: "Soft")])
        #expect(all.can == [.watch, .control] && all.wait == .takePlaying && all.loading == .init(id: "prj_2", name: "Glass Garden"))
        #expect(readOut([:]).can == nil)
    }

    @Test func theSetList() {
        let all = readOut([
            "project": ["id": "prj_1", "unsaved": true, "load_error": ["name": "Tidal", "say": "The file can't be read."]], "show": ["on": true],
            "set_list": ["items": [["id": "prj_1", "name": "Night Harbor", "state": "ready"], ["id": "prj_3", "name": "Tidal", "state": "missing"], ["name": "?"]], "current": "prj_1"],
        ])
        #expect(all.setList == [.init(id: "prj_1", name: "Night Harbor", isMissing: false), .init(id: "prj_3", name: "Tidal", isMissing: true)])
        #expect(all.openEntry == "prj_1" && all.isUnsaved && all.isShowOn && all.loadError == .init(name: "Tidal", say: "The file can't be read."))
    }
}

@Suite("What was sent and not yet shown by the Mac (handoff 7.1)") struct DeskTests {
    private let start = ContinuousClock.now
    private func id(_ message: JSON?) -> String { message?["id"]?.string ?? "" }
    private func done(_ message: JSON?, _ seq: Int, replaced: Bool = false) -> MacMessage.Done { .init(id: id(message), seq: seq, data: nil, replaced: replaced) }
    private func no(_ message: JSON?, _ reason: RefusalReason?) -> MacMessage.Refusal { .init(id: id(message), reason: reason, say: "No.", name: nil, retryAfter: nil) }

    @Test func everyCommandHasItsOwnId() {
        var desk = Desk(), other = Desk()
        let ids = [desk.request(.pause, seen: 1, at: start), desk.request(.pause, seen: 1, at: start), other.request(.pause, seen: 1, at: start)].map { id($0) }
        #expect(Set(ids).count == 3 && ids.allSatisfy { $0.wholeMatch(of: /[A-Za-z0-9_-]{1,40}/) != nil })
    }

    @Test func movesAreQuietAndAtMostThirtyASecond() {
        var desk = Desk()
        desk.move("ctl_1", to: 0.1)
        let first = desk.nextMove(at: start, seen: 0)
        #expect(first?["quiet"]?.bool == true && first?["args"]?["value"]?.number == 0.1)
        desk.move("ctl_1", to: 0.2)
        desk.move("ctl_1", to: 0.3)
        #expect(desk.nextMove(at: start + .milliseconds(20), seen: 0) == nil && desk.wait(at: start + .milliseconds(20)) == .milliseconds(14))
        // Only the newest goes.
        #expect(desk.nextMove(at: start + .milliseconds(34), seen: 0)?["args"]?["value"]?.number == 0.3)
        #expect(desk.wait(at: start + .seconds(1)) == nil)
        desk.endMove("ctl_1")
        let last = desk.nextMove(at: start + .milliseconds(68), seen: 0)
        #expect(last?["quiet"] == nil && last?["args"]?["value"]?.number == 0.3)
    }

    @Test func aSlowLinkTakesTen() {
        var desk = Desk()
        desk.movesEvery = .milliseconds(100)
        desk.move("ctl_1", to: 0.1)
        _ = desk.nextMove(at: start, seen: 0)
        desk.move("ctl_1", to: 0.2)
        #expect(desk.wait(at: start) == .milliseconds(100))
    }

    @Test func twoFingersTakeTurns() {
        var desk = Desk(), sent: [String] = []
        for n in 0 ..< 4 {
            desk.move("ctl_1", to: Double(n))
            desk.move("ctl_2", to: Double(n))
            if let message = desk.nextMove(at: start + .milliseconds(34 * n), seen: 0) { sent.append(message["args"]?["id"]?.string ?? "") }
        }
        #expect(sent == ["ctl_1", "ctl_2", "ctl_1", "ctl_2"])
    }

    /// The finger's value stays until the Mac's own has come, so that the slider doesn't jump back and forth.
    @Test func theFingersValueStaysUntilTheMacHasIt() {
        var desk = Desk()
        desk.move("ctl_1", to: 0.8)
        desk.endMove("ctl_1")
        let last = desk.nextMove(at: start, seen: 0)
        desk.joined(4)
        #expect(desk.value(of: "ctl_1") == 0.8)
        desk.done(done(last, 6), joined: 4)
        #expect(desk.value(of: "ctl_1") == 0.8)
        desk.joined(6)
        #expect(desk.value(of: "ctl_1") == nil)
    }

    @Test func theStateMayComeBeforeTheAnswer() {
        var desk = Desk()
        desk.move("ctl_1", to: 0.8)
        desk.endMove("ctl_1")
        let last = desk.nextMove(at: start, seen: 0)
        desk.done(done(last, 6), joined: 6)
        #expect(desk.value(of: "ctl_1") == nil)
    }

    /// Somebody at the Mac has it: the value is the Mac's again, and the rest of this drag goes nowhere.
    @Test func refusedInTheMiddleOfADrag() {
        var desk = Desk()
        desk.move("ctl_1", to: 0.8)
        let first = desk.nextMove(at: start, seen: 0)
        #expect(desk.no(no(first, .heldAtMac)) == nil && desk.value(of: "ctl_1") == nil)
        desk.move("ctl_1", to: 0.9)
        desk.endMove("ctl_1")
        #expect(desk.value(of: "ctl_1") == nil && desk.wait(at: start + .seconds(1)) == nil)
        desk.move("ctl_1", to: 0.4)
        #expect(desk.value(of: "ctl_1") == 0.4)
    }

    /// A move has only 250 ms. One that came too late says nothing about the next.
    @Test func oneLateMoveDoesNotEndTheDrag() {
        var desk = Desk()
        desk.move("ctl_1", to: 0.8)
        let first = desk.nextMove(at: start, seen: 0)
        desk.move("ctl_1", to: 0.9)
        #expect(desk.no(no(first, .expired)) == nil && desk.value(of: "ctl_1") == 0.9)
    }

    @Test func buttonsAreHeldUntilTheyAreLetGoOrRefused() {
        var desk = Desk()
        let press = desk.request(.press(control: "ctl_6"), seen: 0, at: start)
        #expect(desk.held == ["ctl_6"])
        _ = desk.no(no(press, .heldByDevice))
        #expect(desk.held.isEmpty)
        _ = desk.request(.press(control: "ctl_6"), seen: 0, at: start)
        _ = desk.request(.release(control: "ctl_6"), seen: 0, at: start)
        #expect(desk.held.isEmpty)
    }

    /// Where the state itself shows why, nothing more is said. Otherwise the Mac's own sentence.
    @Test func whatIsSaid() {
        for reason in RefusalReason.allCases {
            var desk = Desk()
            let message = desk.request(.pause, seen: 0, at: start)
            #expect(desk.no(no(message, reason)) == ([.busy, .failed, .expired].contains(reason) ? "No." : nil), "\(reason)")
        }
        var desk = Desk()
        let message = desk.request(.pause, seen: 0, at: start)
        #expect(desk.no(no(message, nil)) == "No.")
    }

    @Test func thePlaceInTheSongStaysToo() {
        var desk = Desk()
        desk.moveSong(to: 60)
        #expect(desk.song == 60)
        let seek = desk.endMoveSong().map { desk.request(.seek(to: $0), seen: 0, at: start) }
        #expect(seek?["args"]?["at"]?.number == 60 && desk.song == 60)
        desk.done(done(seek, 9), joined: 8)
        desk.joined(9)
        #expect(desk.song == nil)
    }
}

#if os(macOS)
    /// Handoff section 12, step 5: every command of this step, against the kit's stand-in.
    @Suite("Controls with the stand-in", .timeLimit(.minutes(1))) @MainActor struct ControlsWithTheStandInTests {
        private func until(_ condition: () -> Bool) async throws { while !condition() { try await Task.sleep(for: .milliseconds(5)) } }

        private func connected(_ mac: StandIn) async throws -> MacsModel {
            let text = try await mac.code().text
            let model = MacsModel(kind: .iphone, opener: Handshake(keys: SoftwareKeys(), patience: .seconds(5)), vault: MemoryVault(), camera: FakeCamera(), face: SoftwareFace(), clipboard: { text })
            model.add(by: .clipboard)
            model.nameGiven()
            try await until { model.isUsable }
            return model
        }

        private func control(_ id: String, _ model: MacsModel) throws -> Control { try #require(model.readOut.controls.first { $0.id == id }) }

        @Test func everyKind() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            for n in 1 ... 50 { model.move("ctl_1", to: Double(n) / 50) }
            model.move("ctl_1", to: 0.8)
            model.endMove("ctl_1")
            try await until { model.readOut.controls.first?.value == 0.8 && model.value(of: model.readOut.controls[0]) == 0.8 }
            model.set("ctl_5", to: 0)
            model.set("ctl_4", to: 1)
            try await until { (try? control("ctl_5", model).value) == 0 && (try? control("ctl_4", model).value) == 1 }
            model.press("ctl_6")
            try await until { (try? control("ctl_6", model).value) == 1 }
            #expect(try control("ctl_6", model).holder == .you)
            model.release("ctl_6")
            try await until { (try? control("ctl_6", model).value) == 0 }
            #expect(model.said == nil)
        }

        @Test func statesAndPresets() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.go(toState: "sta_2")
            model.recall(preset: "pre_1")
            try await until { model.readOut.scene == "Storm" && model.readOut.controls.first?.value == 0.25 }
        }

        @Test func transport() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.play()
            try await until { model.readOut.transport?.state == .playing }
            model.moveSong(to: 60)
            model.endMoveSong()
            try await until { (model.readOut.transport?.at ?? 0) >= 60 }
            model.pause()
            try await until { model.readOut.transport?.state == .paused }
            #expect((model.position(at: .now) ?? 0) >= 60)
            model.stop()
            try await until { model.readOut.transport?.state == .stopped && model.position(at: .now) == 0 }
            #expect(model.said == nil)
        }

        @Test func theSetList() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("loadtime 0.5")
            model.cueNext()
            try await until { model.readOut.loading?.name == "Glass Garden" }
            model.cancelOpening()
            try await until { model.readOut.loading == nil }
            #expect(model.readOut.project == "Night Harbor")
            try await mac.type("unsaved on")
            try await until { model.readOut.isUnsaved }
            model.cue("prj_4")
            try await until { model.unsavedQuestion != nil }
            model.saveAndSwitch()
            try await until { model.readOut.project == "Paper Birds" && model.readOut.openEntry == "prj_4" }
            #expect(model.readOut.controls.map(\.label) == ["Wind", "Flock"] && !model.readOut.isUnsaved)
            // Tidal, before it, has no file; Last Train is the end.
            #expect(!model.canCuePrevious && model.canCueNext)
            model.cueNext()
            try await until { model.readOut.project == "Last Train" }
            #expect(model.canCuePrevious && !model.canCueNext && model.said == nil)
        }

        /// Handoff section 12, step 7: `cut`, and back within 3 seconds.
        @Test func comingBack() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.moveSong(to: 42)
            model.endMoveSong()
            try await until { model.readOut.transport?.at == 42 }
            let start = ContinuousClock.now
            try await mac.type("cut")
            try await until { model.liveness == .lost }
            try await mac.type("move ctl_1 0.11")
            _ = try await mac.line("LOGIN iPhone resumed")
            try await until { model.isUsable }
            #expect(ContinuousClock.now - start < .seconds(3))
            #expect(model.page == .open && model.readOut.controls.first?.value == 0.11 && model.readOut.controls.count == 7 && model.readOut.transport?.at == 42)
        }

        @Test func aControlHeldAtTheMac() async throws {
            let mac = try StandIn("--allow"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("hold ctl_2")
            try await until { (try? control("ctl_2", model).holder) == .mac }
            model.move("ctl_2", to: 0.9)
            model.endMove("ctl_2")
            #expect(try model.value(of: control("ctl_2", model)) == 0.3)
            try await mac.type("agent on")
            try await until { !model.isUsable }
            #expect(model.readOut.wait == .agentWorking)
        }
    }
#endif
