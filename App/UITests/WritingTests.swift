import XCTest

/// Handoff section 12, step 11.
@MainActor
final class WritingTests: AppTest {
    private func text(containing words: String) -> XCUIElement { app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func see(containing words: String, _ line: UInt = #line) { XCTAssertTrue(isThere(containing: words), "\(words) isn't there", line: line) }

    private func tap(_ name: String, _ line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "No \(name)", line: line)
        button.tap()
    }

    private func wait(for button: String, enabled: Bool, _ line: UInt = #line) async {
        let button = app.buttons[button].firstMatch
        let result = await XCTWaiter().fulfillment(of: [expectation(for: NSPredicate { _, _ in button.exists && button.isEnabled == enabled }, evaluatedWith: nil)], timeout: 10)
        XCTAssertEqual(result, .completed, "\(button) isn't \(enabled ? "enabled" : "disabled")", line: line)
    }

    func testWritingToTheOrchestrator() async throws {
        let mac = try await StandIn("--allow", "--on", "prompt")
        pair(mac)
        open("Orchestrator")
        see("Locked")
        picture("Orchestrator, locked")
        tap("Unlock with Face ID")
        XCTAssertTrue(isThere("Open for"))
        see(containing: "Spread it, and let the fog breathe")
        XCTAssertFalse(app.buttons["Send"].isEnabled, "There is nothing to send")
        picture("Orchestrator, open")

        let field = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue == 'Message the orchestrator'")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Can the far cranes stay readable?")
        picture("Orchestrator, writing")
        app.buttons["Send"].tap()
        picture("Orchestrator, working")
        see(containing: "Can the far cranes stay readable?")
        see(containing: "Done. This is the stand-in")
        picture("Orchestrator, answered")

        try await mac.type("question")
        see("The orchestrator asks")
        picture("Orchestrator, a question")
        tap("The open sea")
        XCTAssertTrue(app.staticTexts["The orchestrator asks"].waitForNonExistence(timeout: 10))
        try await mac.type("question mac")
        see(containing: "Answer this one at the Mac")
        XCTAssertFalse(app.buttons["Delete them"].exists)
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        try await Task.sleep(for: .seconds(1)) // until the light has gone
        picture("Orchestrator, a question for the Mac, dark")

        tap("Lock")
        see("Locked")
        tap("Unlock with Face ID")
        XCTAssertTrue(isThere("Open for"))
        // Whoever leaves the app locks it.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        see("Locked")
        try await mac.stop()
    }

    func testApproving() async throws {
        let mac = try await StandIn("--allow", "--on", "approve")
        pair(mac)
        open("Messages")
        see("No messages waiting")
        picture("Messages, none")
        open(this == "iPad" ? "Perform" : "Show")
        try await mac.type("message")
        await see("Messages", is: "Something waits")
        picture("Messages, the dot")
        open("Messages")
        see("Message from Claude Code")
        see("Signed by Anthropic")
        await wait(for: "Approve", enabled: true)
        picture("Messages, one")
        try await mac.type("message hidden")
        try await mac.type("message unknown")
        if app.buttons["Perform"].exists { see("Waiting") } else { see("1 of 3") }
        picture("Messages, three")
        tap("Approve")
        try await mac.wait("APPROVED Claude Code")
        see("2 hidden characters are marked in the text.")
        picture("Messages, hidden characters")
        tap("Decline")
        see("Message from \"build-helper\"")
        see("Unknown program")
        picture("Messages, unknown")
        tap("Block this program")
        see("Earlier")
        try await mac.type("message")
        see("Message from Claude Code")
        try await mac.type("expire")
        XCTAssertTrue(app.staticTexts["Message from Claude Code"].waitForNonExistence(timeout: 10))
        see(containing: "Expired after 24 hours")
        picture("Messages, earlier")
        try await mac.type("message hidden")
        see("Message from Claude Code")
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        if this == "iPad" { XCUIDevice.shared.orientation = .landscapeLeft }
        else { open("Show") }
        try await Task.sleep(for: .seconds(1))
        if this == "iPhone" { picture("Messages, the dot, dark") }
        open("Messages")
        try await Task.sleep(for: .seconds(1)) // until the light has gone
        picture("Messages, dark")
        XCUIDevice.shared.orientation = .portrait
        try await mac.stop()
    }

    /// With the largest text the end of a message isn't in view at first, and it can't be approved until it was.
    func testTheEndHasToBeSeen() async throws {
        let mac = try await StandIn("--allow", "--on", "approve", "--on", "prompt")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        pair(mac)
        try await mac.type("message")
        open("Messages")
        see("Message from Claude Code")
        // The iPad has room for all of it.
        if this == "iPhone" {
            see("Scroll to the end to approve.")
            XCTAssertFalse(app.buttons["Approve"].isEnabled)
            picture("Messages, largest text")
            let words = text(containing: "The render script")
            for _ in 0 ..< 12 where !app.buttons["Approve"].isEnabled {
                let from = words.coordinate(withNormalizedOffset: .zero).withOffset(.zero)
                let middle = app.coordinate(withNormalizedOffset: CGVector(dx: from.screenPoint.x / app.frame.width + 0.3, dy: 0.5))
                middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -150)))
            }
        }
        await wait(for: "Approve", enabled: true)
        picture("Messages, largest text, at the end")
        open("Orchestrator")
        tap("Unlock with Face ID")
        XCTAssertTrue(isThere("Open for"))
        try await mac.type("question")
        see("The orchestrator asks")
        picture("Orchestrator, largest text")
        // Turned, the iPad has columns instead of tabs. The page that takes the place of the other one still hears of news.
        // Last, because Apple's tab bar sometimes never says that it has come to rest after a turn, and then the tool waits a minute at every step.
        if this == "iPad" {
            open("Messages")
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(app.buttons["Perform"].waitForExistence(timeout: 10))
            try await mac.type("message unknown")
            see(containing: "build-helper")
            picture("Messages, largest text, turned")
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(app.buttons["Show"].waitForExistence(timeout: 10))
            see("1 of 2")
            try await mac.type("message unknown")
            see("1 of 3")
        }
        try await mac.stop()
    }

    func testWithoutFaceID() async throws {
        let mac = try await StandIn("--allow", "--on", "approve", "--on", "prompt")
        environment = ["AVGEN_FACE": "none"]
        pair(mac)
        open("Orchestrator")
        see("Face ID isn't available")
        picture("Orchestrator, no Face ID")
        try await mac.type("message")
        open("Messages")
        see("AV Gen can't use Face ID on this \(this). Approve at the Mac.")
        XCTAssertFalse(app.buttons["Approve"].isEnabled)
        picture("Messages, no Face ID")
        tap("Decline")
        see("Earlier")
        try await mac.stop()
    }

    /// A device with Touch ID says so everywhere, and can do the same.
    func testWithTouchID() async throws {
        let mac = try await StandIn("--allow", "--on", "approve", "--on", "prompt")
        environment = ["AVGEN_TOUCH": "1"]
        pair(mac)
        open("Orchestrator")
        see("Locked")
        picture("Orchestrator, Touch ID")
        tap("Unlock with Touch ID")
        XCTAssertTrue(isThere("Open for"))
        try await mac.type("message")
        open("Messages")
        await wait(for: "Approve", enabled: true)
        picture("Messages, Touch ID")
        tap("Approve")
        see("Earlier")
        try await mac.stop()
    }

    func testTouchIDHasChanged() async throws {
        let mac = try await StandIn("--allow", "--on", "prompt")
        environment = ["AVGEN_TOUCH": "1", "AVGEN_FACE": "changed"]
        pair(mac)
        open("Orchestrator")
        tap("Unlock with Touch ID")
        see("Pair this \(this) again")
        see(containing: "Touch ID has changed, or wasn't used when this \(this) was paired.")
        picture("Orchestrator, Touch ID, pair again")
        try await mac.stop()
    }

    func testTheKeyIsGone() async throws {
        let mac = try await StandIn("--allow", "--on", "prompt")
        environment = ["AVGEN_FACE": "changed"]
        pair(mac)
        open("Orchestrator")
        tap("Unlock with Face ID")
        see("Pair this \(this) again")
        picture("Orchestrator, pair again")
        tap("Scan a new code")
        see("Name this \(this)")
        try await mac.stop()
    }
}
