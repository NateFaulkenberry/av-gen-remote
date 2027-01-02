import XCTest

/// What the tests of every page do.
@MainActor
class AppTest: XCTestCase {
    let app = XCUIApplication()
    /// What the next start is told besides.
    var environment: [String: String] = [:]
    /// The app alone. In the dark the whole simulator makes its wallpapers anew, and GitHub's small machines stand still meanwhile.
    var isDark = false
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    var this: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

    override func setUp() async throws {
        continueAfterFailure = false
        // First, because on the iPad Apple's tab bar sometimes never comes to rest after a turn, and the tool would wait for it.
        app.terminate()
        // A test that failed in the dark never got to turn the light on again.
        XCUIDevice.shared.appearance = .light
        XCUIDevice.shared.orientation = .portrait
    }

    /// Whatever kind the system takes it for.
    func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }

    /// Until its value is so. On GitHub's machines one look at the page can take half a minute.
    func see(_ name: String, is value: String, _ line: UInt = #line) async {
        let element = element(name)
        let result = await XCTWaiter().fulfillment(of: [expectation(for: NSPredicate { _, _ in element.exists && element.value as? String == value }, evaluatedWith: nil)], timeout: 60)
        XCTAssertEqual(result, .completed, "\(name) is \(element.exists ? element.value ?? "nothing" : "not there"), not \(value)", line: line)
    }

    // MARK: Steps

    /// As on the first day, with this on the clipboard.
    func launch(clipboard: String = "") {
        app.terminate()
        app.launchEnvironment = ["AVGEN_FORGET_ALL": "1", "AVGEN_CLIPBOARD": clipboard].merging(environment) { $1 }
        if isDark { app.launchEnvironment["AVGEN_DARK"] = "1" }
        app.launch()
        see("No Mac yet")
    }

    func see(_ text: String, _ line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 60), "\(text) isn't there", line: line)
    }

    /// In a wide window everything is there at once, without tabs.
    func open(_ page: String) {
        let tab = app.buttons[page].firstMatch
        if tab.exists { tab.tap() }
    }

    func picture(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    func paste(_ code: String) {
        launch(clipboard: code)
        app.buttons["Paste the code"].tap()
        see("Name this \(this)")
        app.buttons["Continue"].tap()
    }

    func pair(_ mac: StandIn) {
        paste(mac.code)
        XCTAssertTrue(app.buttons["Studio Mac, show all Macs"].waitForExistence(timeout: 60)) // GitHub's machines are slow at times
    }
}
