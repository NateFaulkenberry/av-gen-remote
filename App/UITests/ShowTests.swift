import XCTest

/// Handoff section 12, step 8.
@MainActor
final class ShowTests: AppTest {
    private func tap(_ name: String) { app.buttons[name].firstMatch.tap() }

    func testStartAndStop() async throws {
        let mac = try await StandIn("--allow", "--on", "show")
        pair(mac)
        XCTAssertTrue(app.buttons["Start show…"].waitForExistence(timeout: 10))
        picture("No show")
        app.buttons["Start show…"].tap()
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 10))
        XCTAssertEqual(element("Display").value as? String, "Studio Display, ready")
        picture("Everything is ready")
        tap("Start")
        XCTAssertTrue(element("Show on").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Studio Mac, show all Macs"].exists)

        await see("Projection", is: "Off")
        tap("Start projection")
        await see("Projection", is: "Studio Display")
        picture("The show is on")
        // Something moved during the show, so the Mac asks about it afterward.
        try await mac.type("minimize off")
        open("Controls")
        app.switches["Rain"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        await see("Rain", is: "0")
        open("Show")

        tap("Stop show")
        see("Keep the values? Answer at the Mac.")
        XCTAssertFalse(element("Show on").exists)
        await see("Projection", is: "Studio Display")
        picture("A question at the Mac")
        try await mac.type("answer")
        XCTAssertTrue(app.staticTexts["Keep the values? Answer at the Mac."].waitForNonExistence(timeout: 10))
        tap("Stop projection")
        await see("Projection", is: "Off")
        try await mac.stop()
    }

    func testNotReadyAndUnsaved() async throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let mac = try await StandIn("--allow", "--on", "show")
        pair(mac)
        for command in ["unsaved on", "display off", "agent on"] { try await mac.type(command) }
        await see("Projection", is: "Studio Display not found")
        XCTAssertFalse(app.buttons["Start projection"].isEnabled)
        app.buttons["Start show…"].tap()
        // One of the pages has the same name.
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Orchestrator' AND value == 'Working, not ready'")).firstMatch.waitForExistence(timeout: 10))
        // The page behind the sheet has the same name in its header.
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Night Harbor' AND value == 'Unsaved, warning'")).firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.switches["Save Night Harbor first"].exists)
        XCTAssertFalse(app.buttons["Start"].isEnabled)
        picture("Not ready, dark")

        // The sheet looks again by itself before the ticket is over.
        try await mac.type("agent off")
        try await mac.type("save-fails on")
        let ready = expectation(for: NSPredicate { _, _ in self.app.buttons["Start"].isEnabled }, evaluatedWith: nil)
        await fulfillment(of: [ready], timeout: 20)
        tap("Start")
        see("The project could not be saved.")
        picture("The save failed, dark")
        try await mac.type("save-fails off")
        try await mac.type("savetime 4")
        tap("Start")
        XCTAssertTrue(app.buttons["Saving"].waitForExistence(timeout: 3))
        picture("Saving, dark")
        XCTAssertTrue(element("Show on").waitForExistence(timeout: 15))
        picture("The show is on, dark")
        try await mac.type("unsaved on")
        open("Set list")
        see("Night Harbor has unsaved changes. It can't be saved during a show, so the set list waits.")
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        picture("The set list waits, dark")
        open("Show")

        try await mac.type("permission show off")
        see("\"Start and stop the show\" is off. Turn it on for this \(this) at the Mac, in Settings, Remote access.")
        XCTAssertFalse(app.buttons["Stop show"].exists)
        picture("Start and stop is off, dark")
        try await mac.type("permission show on")
        XCTAssertTrue(app.buttons["Stop show"].waitForExistence(timeout: 10))
        try await mac.stop()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH 'The show goes on.'")).firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Stop show"].isEnabled)
        picture("Lost during a show, dark")
    }

    /// A swipe that begins on the button scrolls and starts nothing.
    func testASwipeOverAButton() async throws {
        let mac = try await StandIn("--allow", "--on", "show")
        pair(mac)
        let button = app.buttons["Start projection"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        let finger = button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        finger.press(forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -60)), withVelocity: .fast, thenHoldForDuration: 0.5)
        XCTAssertFalse(app.buttons["Stop projection"].waitForExistence(timeout: 2))
        await see("Projection", is: "Off")
        try await mac.stop()
    }

    func testTheSheetWithTheLargestText() async throws {
        let mac = try await StandIn("--allow", "--on", "show")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        pair(mac)
        let start = app.buttons["Start show…"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        for _ in 0 ..< 6 where !start.isHittable { app.swipeUp(velocity: .slow) }
        picture("No show, largest text")
        start.tap()
        let begin = app.buttons["Start"]
        XCTAssertTrue(begin.waitForExistence(timeout: 10))
        picture("Start show, largest text")
        for _ in 0 ..< 6 where !begin.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(begin.isHittable)
        begin.tap()
        XCTAssertTrue(element("Show on").waitForExistence(timeout: 10))
        picture("The show is on, largest text")
        try await mac.stop()
    }
}
