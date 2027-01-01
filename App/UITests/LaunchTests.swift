import XCTest

@MainActor
final class LaunchTests: XCTestCase {
    func testTheAppStartsWithNoMac() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["No Mac yet"].waitForExistence(timeout: 20))
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.lifetime = .keepAlways
        add(picture)
    }
}
