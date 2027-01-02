import Foundation
import RemoteContract
@testable import RemoteCore
import Testing

@Suite("What is ready for a show (handoff 7.5)") struct ShowCheckTests {
    @Test func everyField() throws {
        let check = try #require(ShowCheck([
            "ticket": "tkt_1", "ready": false, "ends_ms": 15000, "sound": "input", "can_use_song": true, "unsaved": true, "can_save": false,
            "checks": [["what": "project", "state": "warning", "say": "Never saved", "name": "Night Harbor"], ["what": "smoke", "state": "odd", "say": "No smoke"]],
        ]))
        #expect(check.ticket == "tkt_1" && !check.isReady && check.goodFor == .seconds(15) && check.offersSong && check.isUnsaved && !check.canSave)
        #expect(check.lines == [.init(what: .project, state: .warning, say: "Never saved", name: "Night Harbor"), .init(what: nil, state: .warning, say: "No smoke", name: nil)])
    }

    @Test func withoutATicketThereIsNoStart() { #expect(ShowCheck(["ready": true, "ends_ms": 15000]) == nil && ShowCheck(nil) == nil) }

    @Test(arguments: [(0.0, "0:00:00"), (2530.9, "0:42:10"), (36061, "10:01:01"), (-3, "0:00:00"), (.nan, "0:00:00")])
    func time(_ seconds: Double, _ text: String) { #expect(ShowTime.text(seconds) == text) }

    /// Never broken over two lines.
    @Test(arguments: [(-1.0, "0s"), (17.9, "17s"), (59.9, "59s"), (60, "1m\u{a0}0s"), (65, "1m\u{a0}5s"), (3599, "59m\u{a0}59s"), (3720, "1h\u{a0}2m"), (.infinity, "0s")])
    func ago(_ seconds: Double, _ text: String) { #expect(ShowTime.short(seconds) == text) }

    /// "save" is left out only when nothing is unsaved.
    @Test func whatIsSaidAboutSaving() {
        #expect([nil, true, false].map { Request(id: "c", command: .startShow(ticket: "t", save: $0), seen: 1).json["args"] }
            == [["ticket": "t"], ["ticket": "t", "save": true], ["ticket": "t", "save": false]])
    }
}

#if os(macOS)
    /// Handoff section 12, step 8, against the kit's stand-in.
    @Suite("Show and projection with the stand-in", .timeLimit(.minutes(1))) @MainActor struct ShowWithTheStandInTests {
        private func until(_ condition: () -> Bool) async throws { while !condition() { try await Task.sleep(for: .milliseconds(5)) } }

        private func connected(_ mac: StandIn) async throws -> MacsModel {
            let text = try await mac.code().text
            let model = MacsModel(kind: .iphone, opener: Handshake(keys: SoftwareKeys(), patience: .seconds(5)), vault: MemoryVault(), camera: FakeCamera(), face: SoftwareFace(), clipboard: { text })
            model.add(by: .clipboard)
            model.nameGiven()
            try await until { model.isUsable }
            return model
        }

        @Test func startAndStop() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.openShowStart()
            try await until { model.showStart?.check != nil }
            #expect(model.showStart?.check?.isReady == true && model.showStart?.offersSaving == false)
            model.startShow()
            try await until { model.readOut.isShowOn }
            #expect(model.showStart == nil && (model.showTime(at: .now) ?? 99) < 2)
            model.set("ctl_1", to: 0.1)
            try await until { model.readOut.controls.first?.value == 0.1 }
            model.stopShow()
            try await until { !model.readOut.isShowOn && model.readOut.macAsks == "Keep the values?" }
            #expect(model.showTime(at: .now) == nil)
            try await mac.type("answer")
            try await until { model.readOut.macAsks == nil }
        }

        @Test(arguments: [true, false]) func unsaved(_ savesFirst: Bool) async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("unsaved on")
            try await mac.type("savetime 1")
            try await until { model.readOut.isUnsaved }
            model.openShowStart()
            try await until { model.showStart?.offersSaving == true }
            model.showStart?.savesFirst = savesFirst
            model.startShow()
            #expect(model.showStart?.isSaving == savesFirst)
            try await until { model.readOut.isShowOn }
            #expect(model.readOut.isUnsaved == !savesFirst && model.showStart == nil)
        }

        @Test func neverSaved() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("never-saved on")
            model.openShowStart()
            try await until { model.showStart?.check?.isUnsaved == true }
            #expect(model.showStart?.offersSaving == false)
            model.startShow()
            try await until { model.readOut.isShowOn }
        }

        /// The sheet stays, says why, and has a new ticket.
        @Test func theSaveFails() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("unsaved on")
            try await mac.type("save-fails on")
            try await until { model.readOut.isUnsaved }
            model.openShowStart()
            try await until { model.showStart?.check != nil }
            let old = model.showStart?.check?.ticket
            model.startShow()
            try await until { model.showStart?.why != nil && model.showStart?.check != nil }
            #expect(model.showStart?.why == "The project could not be saved." && model.showStart?.isStarting == false && model.showStart?.check?.ticket != old && !model.readOut.isShowOn)
            #expect(model.said == nil)
        }

        /// Something changed between the answer and the hold: what is missing is there to read, and nothing starts.
        @Test func notReadyAnyMore() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.openShowStart()
            try await until { model.showStart?.check?.isReady == true }
            try await mac.type("agent on")
            try await until { model.readOut.wait == .agentWorking }
            model.startShow()
            try await until { model.showStart?.check?.isReady == false }
            #expect(model.showStart?.check?.lines.contains { $0.what == .agent && $0.state == .blocker } == true && model.showStart?.why == nil)
            model.startShow()
            #expect(model.showStart?.isStarting == false)
        }

        @Test func useTheSongInsteadOfAnInput() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            try await mac.type("input on")
            model.openShowStart()
            try await until { model.showStart?.check != nil }
            model.useTheSong()
            try await until { model.showStart?.check?.offersSong == false }
        }

        @Test func thePermissionIsTurnedOffInTheMiddle() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            model.openShowStart()
            try await until { model.showStart?.check != nil }
            try await mac.type("permission show off")
            try await until { model.showStart == nil }
            #expect(!model.canOpenShowStart && !model.canStartProjection)
        }

        @Test func theProjectionWithoutAShow() async throws {
            let mac = try StandIn("--allow", "--on", "show"), model = try await connected(mac)
            defer { model.wentToBackground() }
            #expect(model.readOut.projection == .init(isOn: false, display: "Studio Display", isFound: true))
            model.startProjection()
            try await until { model.canStopProjection }
            model.stopProjection()
            try await until { model.canStartProjection }
            try await mac.type("display off")
            try await until { model.readOut.projection?.isFound == false }
            #expect(!model.canStartProjection && model.canOpenShowStart)
        }
    }
#endif
