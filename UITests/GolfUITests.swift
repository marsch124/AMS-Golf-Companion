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

    /// The real path, with no sample data: the app as it starts on a new phone without iCloud (a simulator has
    /// none). Type a course, play one hole, stop the app in the middle of the next hole — it must go on there,
    /// with the strokes already counted on that hole. Needs a fresh install (remove the app from the simulator
    /// first); skipped when the app already holds data.
    func testRealStartARoundSurvivesStoppingTheApp() throws {
        // Real mode writes where the app really keeps its data: only ever on a simulator, which has no iCloud.
        #if !targetEnvironment(simulator)
        throw XCTSkip("runs on a simulator only: on a real device or a Mac it would type into the real data")
        #else
        try realStart()
        #endif
    }

    /// Rules help opens in the middle of a hole and from the first screen. A situation shows its lines and the
    /// button to the official rule. Back on the hole the strokes typed there are still on the screen, and the hole
    /// was not saved by looking.
    func testRulesHelpOpensAndTheHoleKeepsItsNumbers() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-open", "hole"]
        app.launch()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 20))
        let facts = el(app, "hole-facts").label
        XCTAssertTrue(el(app, "hole-running").exists)
        let running = el(app, "hole-running").label
        el(app, "hole-strokes-plus").tap()
        let typed = el(app, "hole-strokes").label
        el(app, "hole-rules").tap()
        XCTAssertTrue(el(app, "rules-row-lost").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "rules-row-drop").exists, "all twelve are in the list")
        el(app, "rules-row-water").tap()
        XCTAssertTrue(el(app, "rule-line-0").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "rule-cost").label.contains("penalty stroke"))
        XCTAssertTrue(el(app, "rule-official").exists, "the button to the official rule")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(el(app, "rules-row-lost").waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-facts").label, facts, "back on the same hole")
        XCTAssertEqual(el(app, "hole-strokes").label, typed, "with the strokes typed before")
        XCTAssertEqual(el(app, "hole-running").label, running, "the hole was not saved by looking: the round's line is as before")
        // The first screen has it too.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(el(app, "home-rules").waitForExistence(timeout: 5))
        el(app, "home-rules").tap()
        XCTAssertTrue(el(app, "rules-row-lost").waitForExistence(timeout: 5))
    }

    /// A save that cannot be kept (a newer version of the app has saved the data) says "Not saved" on the very
    /// page with Save, and that page stays open with what was typed; "Next hole" stays on its hole.
    func testARefusedSaveSaysSoAndKeepsThePageOpen() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-needsUpdate", "-open", "card", "-sheet", "edit"]
        app.launch()
        XCTAssertTrue(el(app, "edit-save").waitForExistence(timeout: 20))
        el(app, "hole-strokes-plus").tap()
        el(app, "edit-save").tap()
        let alert = app.alerts["Not saved"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "the alert shows over the open page")
        alert.buttons["OK"].tap()
        XCTAssertTrue(el(app, "edit-save").waitForExistence(timeout: 3), "the page stays open")
        el(app, "edit-cancel").tap()

        el(app, "card-go-on").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        let facts = el(app, "hole-facts").label
        el(app, "hole-strokes-plus").tap()
        let typed = el(app, "hole-strokes").label
        el(app, "hole-next").tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "the alert shows on the hole screen too")
        alert.buttons["OK"].tap()
        XCTAssertEqual(el(app, "hole-facts").label, facts, "the screen stays on its hole")
        XCTAssertEqual(el(app, "hole-strokes").label, typed, "with the strokes typed")
    }

    private func realStart() throws {
        let app = XCUIApplication()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(el(app, "home-screen").waitForExistence(timeout: 30), "the first screen shows without iCloud")
        guard el(app, "home-add-course").waitForExistence(timeout: 20) else { throw XCTSkip("needs a fresh install: the app already holds data") }
        el(app, "home-add-course").tap()
        let name = el(app, "editor-name")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Test Nine")
        el(app, "editor-9").tap()
        for n in 1...9 { app.segmentedControls["editor-par-\(n)"].buttons["4"].tap() }
        el(app, "editor-save").tap()

        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 5), "a course with every par can be played")
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-go").waitForExistence(timeout: 5))
        el(app, "start-go").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        el(app, "hole-strokes-plus").tap()
        el(app, "hole-next").tap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        el(app, "hole-strokes-plus").tap(); el(app, "hole-strokes-plus").tap()
        XCTAssertEqual(el(app, "hole-strokes").label, "6 strokes")

        // Stopped in the middle of hole 2, without "Next hole".
        app.terminate()
        app.launch()
        XCTAssertTrue(el(app, "home-go-on").waitForExistence(timeout: 30), "the round in progress is still there")
        el(app, "home-go-on").tap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-strokes").label, "6 strokes", "the strokes counted on the hole in play are kept")
        XCTAssertTrue(el(app, "hole-running").label.contains("5 strokes"), "hole 1 was saved: \(el(app, "hole-running").label)")

        // The card shows the hole being typed (it is saved when the card opens) and names it on "Go on".
        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-hole-2").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "card-hole-2").label.contains("6 strokes"), el(app, "card-hole-2").label)
        XCTAssertTrue(el(app, "card-go-on").label.contains("hole 2"), el(app, "card-go-on").label)
        // A round started by mistake can be removed from its card.
        el(app, "card-remove").tap()
        let remove = app.buttons["Remove round"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 5), "back on the first screen, ready for a new round")
        XCTAssertFalse(el(app, "home-go-on").exists)
    }
}
