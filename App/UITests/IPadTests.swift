import XCTest

/// Handoff section 12, step 9. On the iPhone there is nothing to see here.
@MainActor
final class IPadTests: AppTest {
    private func turn(_ orientation: UIDeviceOrientation) async {
        XCUIDevice.shared.orientation = orientation
        await fulfillment(of: [expectation(for: NSPredicate { _, _ in (self.app.frame.width > self.app.frame.height) == orientation.isLandscape }, evaluatedWith: nil)], timeout: 10)
    }

    private func left(_ name: String) -> CGFloat { app.staticTexts[name].firstMatch.frame.minX }

    private func theTilesAreInView(_ line: UInt = #line) {
        let top = app.buttons["Play"].firstMatch.frame.minY
        for name in ["GPU", "dropped", "even"] { XCTAssertLessThan(element(name).frame.maxY, top, "\(name) is behind the transport", line: line) }
    }

    func testTwoAndThreeColumns() async throws {
        try XCTSkipIf(this == "iPhone", "The iPhone has one column")
        let mac = try await StandIn("--allow", "--on", "show")
        pair(mac)
        XCTAssertTrue(element("Glow").waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        // Show and set list, then controls and read-out.
        XCTAssertEqual(left("Show"), left("Set list"), accuracy: 1)
        XCTAssertEqual(left("Controls"), left("Now"), accuracy: 1)
        XCTAssertGreaterThan(left("Controls"), left("Show") + 300)
        picture("Two columns")
        theTilesAreInView()

        // The sheet stays when the iPad is turned.
        app.buttons["Start show…"].tap()
        XCTAssertTrue(app.buttons["Hold to start"].waitForExistence(timeout: 10))
        await turn(.landscapeLeft)
        XCTAssertTrue(app.buttons["Hold to start"].waitForExistence(timeout: 5))
        picture("Start show, turned")
        app.buttons["Hold to start"].press(forDuration: 1.4)
        XCTAssertTrue(element("Show on").waitForExistence(timeout: 10))
        // Show and read-out, controls, set list.
        XCTAssertEqual(left("Show"), left("Now"), accuracy: 1)
        XCTAssertGreaterThan(left("Controls"), left("Show") + 280)
        XCTAssertGreaterThan(left("Set list"), left("Controls") + 300)
        XCTAssertTrue(app.otherElements["Left meter"].exists)
        picture("Three columns, the show is on")

        // Night Harbor fills the middle, so the tiles stand under the set list. Nothing is behind the transport.
        theTilesAreInView()
        XCTAssertGreaterThan(element("GPU").frame.minX, left("Set list"))

        try await mac.type("hold ctl_2")
        try await mac.type("loadtime 6")
        app.buttons["Cue Glass Garden"].tap()
        see("Glass Garden is loading")
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        try await Task.sleep(for: .seconds(1)) // until the light has gone
        picture("Three columns, loading, dark")
        see("Glass Garden is showing")
        // Here there is room in the middle.
        theTilesAreInView()
        XCTAssertLessThan(element("GPU").frame.maxX, left("Set list"))
        XCTAssertGreaterThan(element("dropped").frame.minX, left("Controls") - 20)
        picture("Three columns, few controls, dark")
        await turn(.portrait)
        picture("Two columns, the show is on, dark")
        theTilesAreInView()
        try await mac.type("permission control off")
        see("\"Control\" is off")
        XCTAssertFalse(app.buttons["Play"].exists)
        picture("Two columns, Control is off, dark")
        await turn(.landscapeLeft)
        picture("Three columns, Control is off, dark")
        await turn(.portrait)
        try await mac.stop()
    }

    func testTheLargestTextTurned() async throws {
        try XCTSkipIf(this == "iPhone", "The iPhone has one column")
        let mac = try await StandIn("--allow", "--on", "show")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        pair(mac)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "One column fewer: tabs")
        open("Controls")
        await turn(.landscapeLeft)
        XCTAssertTrue(app.tabBars.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(left("Show"), left("Set list"), accuracy: 1)
        picture("Two columns, largest text")
        await turn(.portrait)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(element("Glow").isHittable, "The page that was open is open again")
        try await mac.stop()
    }
}
