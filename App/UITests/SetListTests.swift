import XCTest

/// Handoff section 12, step 6.
@MainActor
final class SetListTests: AppTest {
    private func openSetList(_ mac: StandIn) {
        pair(mac)
        app.buttons["Set list"].firstMatch.tap()
        see("1, Night Harbour")
    }

    func testFromOneProjectToTheNext() async throws {
        let mac = try await StandIn("--allow")
        openSetList(mac)
        XCTAssertTrue(app.staticTexts["File not found"].exists && !app.buttons["Cue Tidal"].exists)
        XCTAssertFalse(app.buttons["Previous"].isEnabled)
        picture("The set list")

        try await mac.type("loadtime 60")
        app.buttons["Cue Glass Garden"].tap()
        see("Glass Garden is loading")
        XCTAssertFalse(app.buttons["Cue Paper Birds"].isEnabled || app.buttons["Next"].isEnabled || app.buttons["Play"].isEnabled)
        picture("Loading")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Cue Glass Garden"].waitForExistence(timeout: 10))
        see("Night Harbour is open")

        try await mac.type("loadtime 1")
        app.buttons["Next"].tap()
        see("Glass Garden is open")
        // The next one has no file.
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        app.buttons["Cue Last Train"].tap()
        see("Last Train is open")
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        XCTAssertTrue(app.buttons["Previous"].isEnabled)
        try await mac.stop()
    }

    func testUnsavedChanges() async throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let mac = try await StandIn("--allow")
        openSetList(mac)
        try await mac.type("unsaved on")
        see("Night Harbour, unsaved changes")
        app.buttons["Cue Glass Garden"].tap()
        see("Night Harbour has unsaved changes")
        see("Glass Garden opens next.")
        picture("Unsaved changes, dark")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["Glass Garden opens next."].waitForNonExistence(timeout: 5))
        see("Night Harbour is open")
        app.buttons["Cue Glass Garden"].tap()
        see("Night Harbour has unsaved changes")
        app.buttons["Save and switch"].tap()
        see("Glass Garden is open")
        try await mac.stop()
    }

    func testTheSetListWithTheLargestText() async throws {
        let mac = try await StandIn("--allow")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        openSetList(mac)
        picture("The set list, largest text")
        try await mac.type("unsaved on")
        let cue = app.buttons["Cue Glass Garden"]
        for _ in 0 ..< 6 where !cue.isHittable { app.swipeUp(velocity: .slow) }
        cue.tap()
        XCTAssertTrue(app.buttons["Save and switch"].waitForExistence(timeout: 10))
        picture("Unsaved changes, largest text")
        for _ in 0 ..< 4 where !app.buttons["Cancel"].isHittable { app.swipeUp(velocity: .slow) }
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Save and switch"].waitForNonExistence(timeout: 5))
        let next = app.buttons["Next"]
        for _ in 0 ..< 8 where !next.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(next.isHittable)
        try await mac.stop()
    }
}
