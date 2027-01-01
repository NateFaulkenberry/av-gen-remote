import XCTest

@MainActor
final class PairingTests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var this: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

    override func setUp() async throws { continueAfterFailure = false }

    // MARK: Steps

    /// As on the first day, with this on the clipboard.
    private func launch(clipboard: String = "") {
        app.terminate()
        app.launchEnvironment = ["AVGEN_FORGET_ALL": "1", "AVGEN_CLIPBOARD": clipboard]
        app.launch()
        see("No Mac yet")
    }

    private func see(_ text: String, _ line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 20), "\(text) isn't there", line: line)
    }

    private func picture(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func paste(_ code: String) {
        launch(clipboard: code)
        app.buttons["Paste the code"].tap()
        see("Name this \(this)")
        app.buttons["Continue"].tap()
    }

    private func pair(_ mac: StandIn) {
        paste(mac.code)
        XCTAssertTrue(app.buttons["Studio Mac, show all Macs"].waitForExistence(timeout: 20))
    }

    // MARK: The first page

    /// After the opening only the letters stay on the first page, without the bars (K27). With them the logo is 2.2 times as wide as high.
    func testTheFirstPageHasOnlyTheLetters() {
        launch()
        let logo = app.images["AV Gen"]
        let onlyLetters = NSPredicate { _, _ in logo.exists && logo.frame.width > 3.5 * logo.frame.height }
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: onlyLetters, evaluatedWith: nil)], timeout: 8), .completed, "\(logo.frame)")
        picture("No Mac yet, letters only")
    }

    // MARK: Handoff section 12, step 3

    func testPairingFromTheNameToForgetting() async throws {
        let mac = try await StandIn()
        launch(clipboard: mac.code)
        picture("No Mac yet")
        app.buttons["Paste the code"].tap()
        see("Name this \(this)")
        see("The Mac shows this name.")
        XCTAssertEqual(app.textFields["Name"].value as? String, this)
        picture("Name")
        app.buttons["Continue"].tap()
        see("Choose Allow on Studio Mac")
        picture("Waiting for Allow")
        try await mac.wait("ASK \(this)")
        try await mac.type("allow")
        let list = app.buttons["Studio Mac, show all Macs"]
        XCTAssertTrue(list.waitForExistence(timeout: 20))
        see("Night Harbour")
        picture("Connected")

        list.tap()
        see("Macs")
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Studio Mac'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        picture("The list of Macs")
        row.swipeLeft()
        app.buttons["Forget"].tap()
        let question = app.alerts["Forget Studio Mac?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        XCTAssertTrue(question.staticTexts["This \(this) must also be removed at the Mac, in Settings, Remote access."].exists)
        picture("Forget")
        question.buttons["Forget"].tap()
        see("No Mac yet")
        try await mac.stop()
    }

    func testItComesBackAfterARestartUntilItIsRemovedAtTheMac() async throws {
        let mac = try await StandIn("--allow")
        pair(mac)
        app.terminate()
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["Studio Mac, show all Macs"].waitForExistence(timeout: 20))
        try await mac.type("remove")
        see("This \(this) was removed at the Mac")
        XCTAssertTrue(app.buttons["Scan a new code"].exists)
        picture("Removed")
        app.buttons["Other Macs"].tap()
        see("No Mac yet")
        try await mac.stop()
    }

    // MARK: Handoff section 12, step 4

    func testTheReadOut() async throws {
        let mac = try await StandIn("--allow")
        pair(mac)
        let scene = app.otherElements["Scene"].firstMatch, position = app.otherElements["Position"].firstMatch
        XCTAssertTrue(scene.waitForExistence(timeout: 10))
        XCTAssertEqual(scene.value as? String, "Harbour")
        XCTAssertEqual(app.otherElements["Tempo"].value as? String, "118.0")
        XCTAssertEqual(app.otherElements["GPU"].value as? String, "6.2 ms")
        XCTAssertEqual(position.value as? String, "00:00 of 04:12")
        try await mac.type("mac play")
        await fulfillment(of: [expectation(for: NSPredicate { _, _ in (position.value as? String ?? "") > "00:03" }, evaluatedWith: nil)], timeout: 15)
        XCTAssertTrue(app.otherElements["Left meter"].exists && app.otherElements["Right meter"].exists)
        picture("The read-out")
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        if this == "iPad" {
            XCUIDevice.shared.orientation = .landscapeLeft
            await fulfillment(of: [expectation(for: NSPredicate { _, _ in self.app.frame.width > self.app.frame.height }, evaluatedWith: nil)], timeout: 10)
            XCTAssertTrue(scene.isHittable && position.isHittable)
            XCUIDevice.shared.orientation = .portrait
        }

        try await mac.type("minimise on")
        see("AV Gen is minimized on the Mac, so nothing moves.")
        picture("Minimized")
        try await mac.type("minimise off")

        // Busy for longer than the 5 seconds of silence would be a lost connection; the stand-in goes on answering.
        try await mac.type("busy 6")
        see("Studio Mac is busy")
        XCTAssertTrue(app.otherElements["GPU"].waitForExistence(timeout: 10))
        picture("Busy")
        try await mac.stop()
        let notice = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Reconnecting. Last seen'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertEqual(scene.value as? String, "Harbour, old")
        picture("Reconnecting")
    }

    func testTheReadOutWithTheLargestText() async throws {
        let mac = try await StandIn("--allow")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        pair(mac)
        XCTAssertTrue(app.otherElements["Scene"].firstMatch.waitForExistence(timeout: 10))
        picture("The read-out, largest text")
        for name in ["Tempo", "GPU", "dropped", "even"] {
            let value = app.otherElements[name].firstMatch
            for _ in 0 ..< 6 where !value.isHittable { app.swipeUp() }
            XCTAssertTrue(value.isHittable, "\(name) can't be reached")
        }
        picture("The read-out, largest text, further down")
        try await mac.stop()
    }

    func testClosedOnTheMac() async throws {
        let mac = try await StandIn("--allow")
        pair(mac)
        try await mac.type("quit")
        see("AV Gen was closed on the Mac")
        picture("Closed")
        app.buttons["Connect"].tap()
        see("Studio Mac doesn't answer")
        XCTAssertTrue(app.buttons["Try again"].exists)
        picture("A paired Mac doesn't answer")
        app.buttons["Other Macs"].tap()
        see("Macs")
    }

    func testFailuresWhilePairing() async throws {
        let mac = try await StandIn()
        paste("https://example.com")
        see("This is not a code from AV Gen")
        XCTAssertTrue(app.buttons["Scan again"].exists)

        // The same address with the fingerprint of another Mac.
        let start = try XCTUnwrap(mac.code.range(of: "k=")).upperBound
        let end = mac.code.index(start, offsetBy: 42)
        paste(mac.code.replacingCharacters(in: start ..< end, with: String(repeating: "B", count: 42)))
        see("This is not the Mac from the code")
        see("Nothing was sent to it.")
        picture("Another Mac answers")

        paste(mac.code)
        see("Choose Allow on Studio Mac")
        try await mac.type("deny")
        see("Studio Mac didn't allow this \(this)")
        picture("Not allowed")

        // The code was used up by that.
        paste(mac.code)
        see("This code has expired")
        XCTAssertTrue(app.buttons["Scan a new code"].exists)
        picture("Expired")
        try await mac.stop()
    }

    func testTheCameraIsRefused() {
        app.resetAuthorizationStatus(for: .camera)
        launch()
        app.buttons["Scan the code"].tap()
        see("Name this \(this)")
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "The name is asked for before the camera")
        app.buttons["Continue"].tap()
        let refuse = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
        XCTAssertTrue(refuse.waitForExistence(timeout: 10))
        refuse.tap()
        see("AV Gen may not use the camera")
        XCTAssertTrue(app.buttons["Open Settings"].exists && app.buttons["Paste the code"].exists)
        picture("Camera refused")
    }

    func testScanningInTheDark() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        app.resetAuthorizationStatus(for: .camera)
        launch()
        picture("No Mac yet, dark")
        app.buttons["Scan the code"].tap()
        see("Name this \(this)")
        picture("Name, dark")
        app.buttons["Continue"].tap()
        let allow = springboard.buttons["Allow"].firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        see("Scan the code on the Mac")
        XCTAssertTrue(app.buttons["Paste the code"].exists)
        picture("Scanning, dark")
        app.buttons["Cancel"].tap()
        see("No Mac yet")
    }

    func testLargestTextAndNames() throws {
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        launch()
        picture("Largest text")
        XCTAssertTrue(app.buttons["Scan the code"].isHittable)
        // Contrast is checked by the kit's own values; the system's check also marks the logo.
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .textClipped, .trait])
        app.buttons["Scan the code"].tap()
        see("Name this \(this)")
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait])
        picture("Largest text, name")
    }
}
