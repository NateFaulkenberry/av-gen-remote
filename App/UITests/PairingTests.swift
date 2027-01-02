import XCTest

@MainActor
final class PairingTests: AppTest {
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
        see("Night Harbor")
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
        let scene = app.otherElements["Scene"].firstMatch, position = element("Position")
        XCTAssertTrue(scene.waitForExistence(timeout: 10))
        XCTAssertEqual(scene.value as? String, "Harbor")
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

        try await mac.type("minimize on")
        see("AV Gen is minimized on the Mac, so nothing moves.")
        picture("Minimized")
        try await mac.type("minimize off")

        // Busy for longer than the 5 seconds of silence would be a lost connection; the stand-in goes on answering.
        try await mac.type("busy 6")
        see("Studio Mac is busy")
        XCTAssertTrue(app.otherElements["GPU"].waitForExistence(timeout: 10))
        picture("Busy")
        try await mac.stop()
        let notice = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Reconnecting. Last seen'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertEqual(scene.value as? String, "Harbor, old")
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

    private func refuseTheCamera() {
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
    }

    func testTheCameraIsRefused() {
        refuseTheCamera()
        XCTAssertTrue(app.buttons["Open Settings"].exists && app.buttons["Paste the code"].exists)
        picture("Camera refused")
    }

    /// Inter and JetBrains Mono ask for it. The app itself has no page for it.
    func testTheFontLicensesInSettings() throws {
        // "Open Settings" leads straight to the app's own page.
        refuseTheCamera()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.terminate()
        defer { settings.terminate() }
        func row(_ name: String) -> XCUIElement { settings.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch }
        // Right after an install, Settings may open the app's page before it knows its entries. Without that page there is no use in trying again.
        var knowsTheApp = false, isThere = false
        for again in 1 ... 5 where !isThere && (again == 1 || knowsTheApp) {
            app.activate()
            app.buttons["Open Settings"].tap()
            // Once closed, Settings doesn't always come up again, and to look at it then counts as a failure.
            let isOpen = settings.wait(for: .runningForeground, timeout: 20)
            XCTAssertTrue(isOpen || again > 1, "Open Settings doesn't open it")
            isThere = isOpen && row("Licenses").waitForExistence(timeout: 10)
            knowsTheApp = knowsTheApp || isOpen && settings.navigationBars["AV Gen"].exists
            if !isThere {
                print("No licenses yet, \(again)")
                settings.terminate()
            }
        }
        // For minutes after a simulator has started, Settings knows no app at all and shows its first page. That says nothing about ours.
        try XCTSkipIf(!isThere && !knowsTheApp, "Settings doesn't know AV Gen yet. scripts/check-app-contents.sh has checked the files.")
        XCTAssertTrue(isThere, "Settings has no licenses of AV Gen")
        row("Licenses").tap()
        for (font, text) in [("Inter", "The Inter Project Authors"), ("JetBrains Mono", "The JetBrains Mono Project Authors")] {
            XCTAssertTrue(row(font).waitForExistence(timeout: 10))
            row(font).tap()
            XCTAssertTrue(settings.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.waitForExistence(timeout: 10), "\(font) has no license")
            picture("License of \(font)")
            settings.navigationBars.buttons["Licenses"].firstMatch.tap()
        }
    }

    func testScanningInTheDark() {
        isDark = true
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
