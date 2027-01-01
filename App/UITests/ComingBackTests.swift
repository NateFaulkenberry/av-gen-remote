import XCTest

/// Handoff section 12, step 7. `busy`, `quit` and `remove` are in `PairingTests`.
@MainActor
final class ComingBackTests: AppTest {
    private var notice: XCUIElement { app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Reconnecting. Last seen'")).firstMatch }

    /// The Mac goes away for a while and starts again with the same identity: no new code, and the page was there all the time.
    func testTheMacStartsAgain() async throws {
        let kept = FileManager.default.temporaryDirectory.appending(path: "standin-\(UUID().uuidString)").path
        let arguments = ["--allow", "--keep", kept, "--port", "\(Int.random(in: 49500 ... 61000))"]
        let first = try await StandIn(arguments)
        pair(first)
        app.buttons["Controls"].firstMatch.tap()
        await see("Glow", is: "0.62")
        try await first.stop()
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Play"].firstMatch.isEnabled || app.buttons["Flash"].firstMatch.isEnabled)
        picture("Reconnecting, controls")
        // Longer than the one try of before.
        try await Task.sleep(for: .seconds(8))
        XCTAssertTrue(notice.exists)

        let second = try await StandIn(arguments)
        XCTAssertTrue(notice.waitForNonExistence(timeout: 15))
        await see("Glow", is: "0.62")
        XCTAssertTrue(app.buttons["Play"].firstMatch.isEnabled)
        try await second.stop()
    }

    func testTheConnectionIsCutAndTheAppIsLeft() async throws {
        let mac = try await StandIn("--allow")
        pair(mac)
        app.buttons["Controls"].firstMatch.tap()
        await see("Glow", is: "0.62")
        try await mac.type("cut")
        try await mac.wait("LOGIN \(this) resumed")
        try await mac.type("move ctl_1 0.2")
        await see("Glow", is: "0.20")

        XCUIDevice.shared.press(.home)
        try await mac.wait("GONE")
        try await mac.type("move ctl_1 0.4")
        app.activate()
        try await mac.wait("LOGIN \(this) resumed")
        await see("Glow", is: "0.40")
        try await mac.stop()
    }
}
