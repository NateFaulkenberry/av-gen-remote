import Synchronization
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

    /// Until a part with this name has this value. The page is fetched whole and searched here: to look for a name among parts of any kind,
    /// the tool asks the app about each part by itself, thousands of times, and GitHub's machines are too slow for that.
    func see(_ name: String, is value: String, _ line: UInt = #line) async {
        var found: [String] = []
        let isSo = soon {
            found = self.parts(name).map { $0.value as? String ?? "nothing" }
            return found.contains(value)
        }
        XCTAssertTrue(isSo, "\(name) is \(found.isEmpty ? "not there" : found.joined(separator: " and ")), not \(value)", line: line)
    }

    /// Whether a part of any kind with this name comes.
    func isThere(_ name: String) -> Bool { soon { !self.parts(name).isEmpty } }
    func isThere(containing words: String) -> Bool { soon { self.parts().contains { $0.label.contains(words) } } }

    private func soon(_ isSo: () -> Bool) -> Bool {
        let end = ContinuousClock.now + .seconds(60)
        repeat {
            if isSo() { return true }
            RunLoop.current.run(until: .now + 0.25)
        } while ContinuousClock.now < end
        return false
    }

    private func parts(_ name: String) -> [any XCUIElementSnapshot] { parts().filter { $0.label == name || $0.identifier == name } }

    /// Everything on the page, in the order of the page. Empty while the app doesn't answer.
    private func parts() -> [any XCUIElementSnapshot] {
        func all(_ part: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] { [part] + part.children.flatMap(all) }
        return (try? app.snapshot()).map(all) ?? []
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
        let open = app.buttons["Studio Mac, show all Macs"]
        if open.waitForExistence(timeout: 40) { return }
        // On GitHub the stand-in sometimes says nothing for a minute. What it is doing meanwhile goes with the result.
        let seen = Mutex<String?>(nil)
        Task.detached {
            let text = await (try? mac.look()) ?? "The helper didn't answer"
            seen.withLock { $0 = text }
        }
        // The app itself gives up after 70 seconds.
        if open.waitForExistence(timeout: 40) { return }
        picture("No connection")
        // Here and not in a teardown block: XCTest waits for that one for ever when the test was ended by a failure.
        let end = ContinuousClock.now + .seconds(70)
        while seen.withLock({ $0 }) == nil, ContinuousClock.now < end { RunLoop.current.run(until: .now + 0.25) }
        let text = XCTAttachment(string: seen.withLock { $0 } ?? "The helper didn't answer in time")
        text.name = "The stand-in while pairing"
        text.lifetime = .keepAlways
        add(text)
        XCTFail("No connection")
    }
}
