import XCTest

/// Handoff section 12, step 5.
@MainActor
final class ControlsTests: AppTest {
    private func openControls(_ mac: StandIn) {
        pair(mac)
        app.buttons["Controls"].firstMatch.tap()
        XCTAssertTrue(element("Glow").waitForExistence(timeout: 10))
    }

    private func drag(_ name: String, from start: Double, by part: Double) {
        let row = element(name)
        row.coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.5)).press(forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: start + part, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    func testEveryKindOfControl() async throws {
        let mac = try await StandIn("--allow")
        openControls(mac)
        picture("Controls")
        // It moves from where it is: a finger far from the knob makes it no jump.
        await see("Fog", is: "0.30")
        drag("Fog", from: 0.1, by: 0.4)
        let fog = try XCTUnwrap(Double(element("Fog").value as? String ?? ""))
        XCTAssertEqual(fog, 0.7, accuracy: 0.06)
        try await mac.type("move ctl_2 0.25")
        await see("Fog", is: "0.25")

        let rain = app.switches["Rain"].firstMatch
        rain.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        await see("Rain", is: "0")

        element("Look").tap()
        app.buttons["Neon"].firstMatch.tap()
        await see("Look", is: "Neon")
        // This button goes on to the next look, so the press has reached the Mac.
        app.buttons["Next look"].firstMatch.press(forDuration: 0.5)
        await see("Look", is: "Dusk")

        app.buttons["Hard light"].firstMatch.tap()
        await see("Glow", is: "0.90")
        app.buttons["Storm"].firstMatch.tap()
        app.buttons["Show"].firstMatch.tap()
        await see("Scene", is: "Storm")
        try await mac.stop()
    }

    func testWhyTheControlsAreGray() async throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let mac = try await StandIn("--allow")
        openControls(mac)
        try await mac.type("hold ctl_2")
        await see("Fog", is: "0.30, Held at the Mac")
        drag("Fog", from: 0.2, by: 0.4)
        await see("Fog", is: "0.30, Held at the Mac")
        picture("Held at the Mac, dark")
        try await mac.type("free ctl_2")
        await see("Fog", is: "0.30")

        try await mac.type("agent on")
        see("An agent is working. Controls are back when it finishes.")
        XCTAssertFalse(app.buttons["Play"].firstMatch.isEnabled || app.buttons["Flash"].firstMatch.isEnabled || app.buttons["Calm"].firstMatch.isEnabled)
        picture("An agent works, dark")
        try await mac.type("agent off")
        try await mac.type("take on")
        see("A take is playing. Stop it at the Mac to use the controls.")
        picture("A take plays, dark")
        try await mac.type("take off")
        await fulfillment(of: [expectation(for: NSPredicate { _, _ in self.app.buttons["Play"].firstMatch.isEnabled }, evaluatedWith: nil)], timeout: 10)

        try await mac.type("permission control off")
        see("\"Control\" is off")
        see("Turn it on for this \(this) at the Mac, in Settings, Remote access.")
        XCTAssertFalse(element("Position").exists)
        picture("Control is off, dark")
        try await mac.type("permission control on")
        XCTAssertTrue(element("Glow").waitForExistence(timeout: 10))
        try await mac.type("mac next")
        see("No controls in this project")
        picture("No controls, dark")
        try await mac.stop()
    }

    func testTheTransport() async throws {
        let mac = try await StandIn("--allow")
        openControls(mac)
        app.buttons["Play"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Pause"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["Pause"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Play"].firstMatch.waitForExistence(timeout: 10))
        let track = element("Position")
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).press(forDuration: 0.05, thenDragTo: track.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.2)
        await fulfillment(of: [expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") > "01:00" }, evaluatedWith: nil)], timeout: 10)
        picture("Moved in the song")
        app.buttons["Stop"].firstMatch.tap()
        await see("Position", is: "00:00 of 04:12")
        try await mac.stop()
    }

    func testControlsWithTheLargestText() async throws {
        let mac = try await StandIn("--allow")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        openControls(mac)
        picture("Controls, largest text")
        for name in ["Fog", "Camera speed", "Look", "Rain", "Flash", "Storm", "Soft"] {
            for _ in 0 ..< 8 where !element(name).isHittable { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(element(name).isHittable, "\(name) can't be reached")
        }
        picture("Controls, largest text, further down")
        try await mac.stop()
    }
}
