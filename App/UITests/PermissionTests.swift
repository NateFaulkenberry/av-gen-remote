import XCTest

/// Handoff section 12, step 10: every page with its words, nothing empty.
@MainActor
final class PermissionTests: AppTest {
    private var turnItOn: String { "Turn it on for this \(this) at the Mac, in Settings, Remote access." }

    /// The first three are one page on the iPad.
    private func openFirst(_ page: String) { open(app.buttons["Perform"].exists ? "Perform" : page) }

    func testEachPermissionOff() async throws {
        let mac = try await StandIn("--allow")
        pair(mac)
        // As it is right after pairing: three are off.
        see("\"Start and stop the show\" is off. \(turnItOn)")
        for (page, name) in [("Orchestrator", "Write to the orchestrator"), ("Messages", "Approve messages")] {
            open(page)
            see("\"\(name)\" is off")
            see(turnItOn)
            XCTAssertFalse(app.buttons["Play"].exists, "The transport is only on the first three pages")
            picture("\(name) is off")
        }
        try await mac.type("permission control off")
        for page in ["Controls", "Set list"] {
            openFirst(page)
            see("\"Control\" is off")
            see(turnItOn)
            XCTAssertFalse(app.buttons["Play"].exists)
        }
        openFirst("Show")
        // The read-out stays.
        await see("Scene", is: "Harbor")
        await see("Projection", is: "Off")
        picture("Only Watch is on")

        // Turned on while the page is open.
        open("Orchestrator")
        try await mac.type("permission prompt on")
        see("Not in this version yet")
        picture("Write to the orchestrator is on")
        try await mac.type("permission approve on")
        open("Messages")
        see("Approve messages at the Mac.")
        try await mac.type("permission approve off")
        see("\"Approve messages\" is off")
        try await mac.type("permission control on")
        openFirst("Controls")
        XCTAssertTrue(element("Glow").waitForExistence(timeout: 10) && app.buttons["Play"].exists)
        try await mac.stop()
    }

    func testThePlannedPagesWithTheLargestTextInTheDark() async throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let mac = try await StandIn("--allow")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer { app.launchArguments = [] }
        pair(mac)
        open("Orchestrator")
        see("\"Write to the orchestrator\" is off")
        picture("Orchestrator, largest text, dark")
        if this == "iPad" {
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(app.buttons["Perform"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["Orchestrator"].isSelected, "The page that was open stays open")
            picture("Orchestrator, largest text, turned, dark")
            XCUIDevice.shared.orientation = .portrait
        }
        try await mac.stop()
    }
}
