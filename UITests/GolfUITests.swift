import XCTest

// One screen test, by identifier: a nine-hole round from Start to "Your round", on invented data in a temporary
// folder (never iCloud). Run on iPhone:  xcodebuild test -scheme AMSGolfCompanion -destination 'platform=iOS Simulator,…'
final class GolfUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-noRound"] + extra
        app.launch()
        return app
    }
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    func testARoundFromStartToYourRound() {
        let app = launch()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 20))
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-go").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "start-strokes").exists, "the strokes the handicap gives are said before the start")
        el(app, "start-part-second9").tap()
        el(app, "start-go").tap()

        // Hole 10: par 4. The strokes start at par; plus makes 5; a par 4 asks for the fairway.
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-strokes").label, "4 strokes")
        el(app, "hole-strokes-plus").tap()
        XCTAssertEqual(el(app, "hole-strokes").label, "5 strokes")
        XCTAssertTrue(el(app, "hole-points").exists)
        XCTAssertTrue(el(app, "hole-fairway-hit").exists)
        el(app, "hole-fairway-hit").tap()
        el(app, "hole-next").tap()

        // Hole 11: a par 3 has no fairway to ask for.
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-strokes").label, "3 strokes")
        XCTAssertFalse(el(app, "hole-fairway-hit").exists)

        // The card shows the saved hole; a tap opens it to change, with Cancel and Save.
        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-hole-10").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "card-hole-10").label.contains("5 strokes"))
        el(app, "card-hole-10").tap()
        XCTAssertTrue(el(app, "edit-save").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "edit-cancel").exists)
        el(app, "hole-strokes-minus").tap()
        el(app, "edit-save").tap()
        XCTAssertTrue(el(app, "card-go-on").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "card-hole-10").label.contains("4 strokes"))
        el(app, "card-go-on").tap()

        // The other eight holes at par, then the round is finished and "Your round" shows.
        for _ in 0..<8 {
            XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
            el(app, "hole-next").tap()
        }
        XCTAssertTrue(el(app, "round-strokes").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "round-verdict").exists)
        XCTAssertTrue(el(app, "round-points").exists)
        XCTAssertTrue(el(app, "round-putts").exists)
        XCTAssertTrue(el(app, "round-fairways").exists)
    }

    func testSettingsHasGuideSignsAndWhatsNew() {
        let app = launch(["-open", "settings"])
        XCTAssertTrue(el(app, "settings-version").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "settings-version").label.contains("AMS Golf Companion 0."))
        el(app, "settings-guide").tap()
        XCTAssertTrue(el(app, "guide-screen").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "guide-part-hole").exists)
    }
}
