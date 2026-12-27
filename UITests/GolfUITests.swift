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
            sleep(1)        // a tap right after the hole appeared is taken for a double tap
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

    /// Settings has the switch for the Lock Screen card (iPhone and iPad only — a Mac has no Lock Screen card).
    /// The card itself lives on the Lock Screen, outside the app: this test does not wait for it.
    func testLockScreenCardSwitchIsInSettings() throws {
        #if os(macOS)
        throw XCTSkip("the Lock Screen card is for iPhone and iPad")
        #else
        let app = launch(["-open", "settings"])
        XCTAssertTrue(el(app, "settings-version").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "settings-lock-card").exists, "the row for the Lock Screen card")
        #endif
    }

    /// The Lock Screen card itself, on the real path (no sample data) — it lives on the Lock Screen, outside the
    /// app, so this test drives the simulator's Lock Screen. Run by hand on a simulator with a fresh install:
    ///   TEST_RUNNER_LOCK_CARD=1 xcodebuild test … -only-testing:AMSGolfCompanionUITests/GolfUITests/testLockScreenCardOnARealStart
    /// A round is started and the device locked: the card shows the hole. + on the card counts; with the app
    /// STOPPED a tap still counts (iOS starts the app in the background for it); the app then shows the same
    /// number as typed, the hole is saved only by "Next hole"; + with the card screen in front is saved by
    /// "Finish the round now"; and the finished round takes the card away.
    func testLockScreenCardOnARealStart() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("runs on a simulator only: on a real device or a Mac it would type into the real data")
        #else
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LOCK_CARD"] == "1", "run by hand: it locks the simulator")
        let app = XCUIApplication()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(el(app, "home-screen").waitForExistence(timeout: 30))
        guard el(app, "home-add-course").waitForExistence(timeout: 20) else { throw XCTSkip("needs a fresh install: the app already holds data") }
        el(app, "home-add-course").tap()
        let name = el(app, "editor-name")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Test Nine")
        el(app, "editor-9").tap()
        for n in 1...9 { app.segmentedControls["editor-par-\(n)"].buttons["4"].tap() }
        el(app, "editor-save").tap()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 5))
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-go").waitForExistence(timeout: 5))
        el(app, "start-go").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        el(app, "hole-strokes-plus").tap()
        XCTAssertEqual(el(app, "hole-strokes").label, "5 strokes")

        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func onCard(_ id: String, _ label: String) -> XCUIElement {
            board.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", id, label)).firstMatch
        }
        func cardSays(_ start: String, _ why: String) {
            let line = board.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
            XCTAssertTrue(line.waitForExistence(timeout: 20), why)
        }
        func picture(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        func lock() {
            XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2)
            XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")); sleep(2)   // the screen comes on, still locked
        }
        func unlock() {
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.995)).press(forDuration: 0.05, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)))
            sleep(2)
        }

        lock()
        let plus = onCard("lockcard-plus", "One stroke more"), minus = onCard("lockcard-minus", "One stroke fewer")
        XCTAssertTrue(plus.waitForExistence(timeout: 20), "the card is on the Lock Screen")
        cardSays("5 stroke", "the card shows what was typed in the app")
        picture("lock-1-card")
        plus.tap(); plus.tap()
        cardSays("7 stroke", "+ on the card counts")
        picture("lock-2-plus")

        // The app is not running: iOS starts it in the background for the tap.
        app.terminate()
        sleep(2)
        XCTAssertTrue(minus.waitForExistence(timeout: 10), "the card stays when the app is stopped")
        minus.tap()
        cardSays("6 stroke", "− counts with the app stopped")
        picture("lock-3-stopped")

        unlock()
        app.launch()
        XCTAssertTrue(el(app, "home-go-on").waitForExistence(timeout: 30), "the round in progress is still there")
        el(app, "home-go-on").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-strokes").label, "6 strokes", "the app shows what the card counted")
        // Nothing was saved by the card: the hole is saved by "Next hole".
        sleep(1)
        el(app, "hole-next").tap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "hole-running").label.contains("6 strokes"), el(app, "hole-running").label)

        // Hole 2 is in play. With the card screen in front, + on the Lock Screen counts for it …
        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-finish").waitForExistence(timeout: 5))
        lock()
        XCTAssertTrue(plus.waitForExistence(timeout: 20), "the card moved to hole 2")
        cardSays("4 stroke", "hole 2 starts at par")
        plus.tap()
        cardSays("5 stroke", "+ counts for hole 2")
        unlock()
        app.activate()
        // … and "Finish the round now" saves those strokes before it finishes: nothing counted is thrown away.
        XCTAssertTrue(el(app, "card-finish").waitForExistence(timeout: 10))
        el(app, "card-finish").tap()
        let finish = app.buttons["Finish round"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        let total = el(app, "round-strokes")
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertTrue(total.label.contains("11"), "6 on hole 1 and 5 on hole 2: \(total.label)")
        // The round is finished: the card is gone.
        lock()
        sleep(3)
        picture("lock-4-gone")
        XCTAssertFalse(plus.exists, "no round in play, no card")
        unlock()
        #endif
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
        XCTAssertTrue(el(app, "rules-row-drop").exists, "the whole list is there")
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

    /// The search field of Rules help leaves only the situations that hold what was typed, and says so in one line
    /// when there is none.
    func testRulesHelpSearchFindsASituation() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-open", "rules"]
        app.launch()
        XCTAssertTrue(el(app, "rules-row-lost").waitForExistence(timeout: 20))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("bunker")
        XCTAssertTrue(el(app, "rules-row-lost").waitForNonExistence(timeout: 5))
        XCTAssertTrue(el(app, "rules-row-bunker").exists)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "bunker".count) + "zzzz")
        XCTAssertTrue(el(app, "rules-none").waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "rules-row-bunker").exists)
    }

    /// A newer version of the app has saved the data: a round is still played — a hole is saved, no alert — while a
    /// course cannot be changed: that page says "Not saved" and stays open.
    func testARoundIsPlayedWhileTheAppNeedsAnUpdate() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-needsUpdate", "-open", "hole"]
        app.launch()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "notice-update").exists, "the screen says where the round is kept")
        let facts = el(app, "hole-facts").label
        sleep(1)
        el(app, "hole-next").tap()
        XCTAssertTrue(waits { self.el(app, "hole-facts").label != facts }, "the next hole shows")
        XCTAssertFalse(app.alerts["Not saved"].exists)
        app.terminate()

        app.launchArguments = ["-demo", "-needsUpdate", "-open", "hole", "-sheet", "holenote"]
        app.launch()
        XCTAssertTrue(el(app, "holenote-save").waitForExistence(timeout: 20))
        let box = app.textViews["holenote-text"]
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        box.tap(); box.typeText("Aim left")
        el(app, "holenote-save").tap()
        let alert = app.alerts["Not saved"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "a note belongs to the course: not saved, and said so")
        alert.buttons["OK"].tap()
        XCTAssertTrue(el(app, "holenote-save").waitForExistence(timeout: 3), "the page stays open")
    }

    /// The real path of a round on a device that needs an update (no sample data): `Tools/update-check.sh` puts a
    /// file "from a newer version" into the app on a simulator, runs this, then reads the app's files.
    func testRealRoundWhileTheAppNeedsAnUpdate() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("runs on a simulator only")
        #else
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEEDS_UPDATE"] == "1", "run by Tools/update-check.sh")
        let app = XCUIApplication()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 30))
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-go").waitForExistence(timeout: 5))
        el(app, "start-go").tap()
        XCTAssertTrue(el(app, "notice-update").waitForExistence(timeout: 5))
        sleep(1)
        el(app, "hole-strokes-plus").tap()
        el(app, "hole-next").tap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(el(app, "home-go-on").waitForExistence(timeout: 30), "the round is still there after the app was stopped")
        el(app, "home-go-on").tap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "hole-running").label.hasPrefix("After 1 hole: 5 strokes"), el(app, "hole-running").label)
        #endif
    }

    private func waits(_ seconds: Double = 5, _ what: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { if what() { return true }; usleep(200_000) }
        return what()
    }

    /// Wrong taps on the course: a double tap on "Next hole" saves one hole, not two; "Picked up" tapped twice
    /// brings the counted strokes back; a score saved by mistake can be taken away.
    func testWrongTapsDoNoHarm() {
        let app = launch()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 20))
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-go").waitForExistence(timeout: 5))
        el(app, "start-go").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        sleep(1)
        el(app, "hole-strokes-plus").tap()
        let counted = el(app, "hole-strokes").label
        el(app, "hole-picked-up").tap()
        XCTAssertNotEqual(el(app, "hole-strokes").label, counted)
        el(app, "hole-picked-up").tap()
        XCTAssertEqual(el(app, "hole-strokes").label, counted, "the counted strokes are back")

        el(app, "hole-next").doubleTap()
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(el(app, "hole-running").label.hasPrefix("After 1 hole:"), el(app, "hole-running").label)

        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-hole-1").waitForExistence(timeout: 5))
        el(app, "card-hole-1").tap()
        XCTAssertTrue(el(app, "edit-clear").waitForExistence(timeout: 5))
        el(app, "edit-clear").tap()
        let away = app.buttons["Take it away"]
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        away.tap()
        XCTAssertTrue(waits { self.el(app, "card-hole-1").label.contains("not played") }, "hole 1 counts as not played")
    }

    /// 0.7: an open hole on the card is played next (begin on hole 10); Ready for the round names what is missing;
    /// a round forgotten yesterday is finished from the first screen.
    func testAnyHoleReadyAndYesterdaysRound() {
        var app = launch(["-noPlaces", "-noHandicap"])
        XCTAssertTrue(el(app, "home-ready").waitForExistence(timeout: 20))
        el(app, "home-ready").tap()
        XCTAssertTrue(el(app, "ready-handicap-fix").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "ready-course-course-birch-fix").exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(el(app, "home-start").waitForExistence(timeout: 5))
        el(app, "home-start").tap()
        XCTAssertTrue(el(app, "start-part-all18").waitForExistence(timeout: 5))
        el(app, "start-part-all18").tap()
        el(app, "start-go").tap()
        XCTAssertTrue(app.navigationBars["Hole 1"].waitForExistence(timeout: 5))
        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-hole-10").waitForExistence(timeout: 5))
        el(app, "card-hole-10").tap()
        XCTAssertTrue(app.navigationBars["Hole 10"].waitForExistence(timeout: 5), "the open hole is played next")
        sleep(1)
        el(app, "hole-next").tap()
        XCTAssertTrue(app.navigationBars["Hole 11"].waitForExistence(timeout: 5))
        app.terminate()

        app = XCUIApplication()
        app.launchArguments = ["-demo", "-oldRound"]
        app.launch()
        XCTAssertTrue(el(app, "home-finish").waitForExistence(timeout: 20))
        el(app, "home-finish").tap()
        let finish = app.buttons["Finish round"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        XCTAssertTrue(el(app, "round-strokes").waitForExistence(timeout: 5))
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
        // Since 0.7 the app opens straight on the hole while a round is on.
        XCTAssertTrue(el(app, "hole-running").waitForExistence(timeout: 30), "the app opens on the hole being played")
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

    /// Reading a card fills the editor's rows and says what came in (an invented reading, no camera); nothing is saved.
    func testReadingACardFillsTheEditor() {
        let app = launch(["-open", "courses", "-readCard", "sample"])
        XCTAssertTrue(el(app, "courses-add").waitForExistence(timeout: 20))
        el(app, "courses-add").tap()
        let said = el(app, "editor-read-result")
        XCTAssertTrue(said.waitForExistence(timeout: 5))
        XCTAssertTrue(said.label.contains("par for 18 holes, index for 18, metres for 16"), said.label)
        XCTAssertTrue(el(app, "editor-read-card").exists)
        let metres = app.textFields["editor-metres-1"]
        XCTAssertTrue(metres.waitForExistence(timeout: 5))
        XCTAssertEqual(metres.value as? String, "333")
        XCTAssertTrue(app.segmentedControls["editor-par-2"].buttons["3"].isSelected)
        el(app, "editor-cancel").tap()
        XCTAssertTrue(el(app, "courses-add").waitForExistence(timeout: 5), "Cancel throws the reading away")
    }

    /// 0.4: a new course found on the internet (an invented answer, never the internet). Without a key the search
    /// says so and the key page takes one; then a search, a tap on a course, "Use this course" — the editor is
    /// filled, nothing is saved until Save, and after Save the course is in the list.
    func testFindingACourseOnTheInternet() {
        let app = launch(["-open", "courses"])
        XCTAssertTrue(el(app, "courses-add").waitForExistence(timeout: 20))
        el(app, "courses-add").tap()
        XCTAssertTrue(el(app, "editor-find").waitForExistence(timeout: 5))
        el(app, "editor-find").tap()
        // No key on this device yet: the page says so, and "Set the key" opens the key page (Cancel and Save).
        XCTAssertTrue(el(app, "find-needs-key").waitForExistence(timeout: 10))
        el(app, "find-set-key").tap()
        let keyField = app.textFields["key-field"]
        XCTAssertTrue(keyField.waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "key-cancel").exists)
        // The look for the key takes a moment: waited for, not read at once.
        let state = el(app, "key-state")
        let noKey = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'No key yet'"), object: state)
        XCTAssertEqual(XCTWaiter().wait(for: [noKey], timeout: 10), .completed, state.label)
        // Save without a key says so in words; a key is saved.
        el(app, "key-save").tap()
        XCTAssertTrue(el(app, "key-problem").waitForExistence(timeout: 5))
        keyField.tap(); keyField.typeText("SAMPLEKEY1234")
        el(app, "key-save").tap()
        // Back on the search, now with its key.
        let field = app.textFields["find-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "find-needs-key").waitForExistence(timeout: 2))
        field.tap(); field.typeText("b")
        el(app, "find-go").tap()
        XCTAssertTrue(el(app, "find-problem").waitForExistence(timeout: 5), "one letter is too little, and the page says so")
        field.tap(); field.typeText("irch")
        el(app, "find-go").tap()
        XCTAssertTrue(el(app, "find-row-b1rchh1l").waitForExistence(timeout: 10))
        XCTAssertTrue(el(app, "find-row-b1rchsh0").exists)
        el(app, "find-row-b1rchh1l").tap()
        // The course found, with its tees; "Use this course" fills the editor.
        XCTAssertTrue(el(app, "found-use").waitForExistence(timeout: 10))
        XCTAssertEqual(el(app, "found-name").label, "Birch Hill Golf Club")
        XCTAssertTrue(el(app, "found-ladies").exists)
        el(app, "found-use").tap()
        let said = el(app, "editor-find-result")
        XCTAssertTrue(said.waitForExistence(timeout: 5))
        XCTAssertTrue(said.label.contains("18 holes, 3 tees"), said.label)
        // 0.5: the holes come from OpenStreetMap by themselves (an invented answer here), the club's page and each
        // nine's rating are on the page.
        let map = el(app, "editor-map-result")
        XCTAssertTrue(map.waitForExistence(timeout: 10))
        XCTAssertEqual(map.label, "From OpenStreetMap: 18 of 18 holes placed. Look at them on \"Place the holes\" after Save.")
        XCTAssertEqual(app.textFields["editor-page"].value as? String, "https://www.birchhill.example/")
        XCTAssertTrue(app.textFields["editor-tee-rating9"].firstMatch.exists)
        XCTAssertEqual(app.textFields["editor-name"].value as? String, "Birch Hill Golf Club")
        XCTAssertEqual(app.textFields["editor-metres-1"].value as? String, "340")
        XCTAssertTrue(app.segmentedControls["editor-par-2"].buttons["5"].isSelected)
        el(app, "editor-save").tap()
        XCTAssertTrue(app.staticTexts["Birch Hill Golf Club"].waitForExistence(timeout: 5), "saved: the course is in the list")
        // The new course is on the map already, and its page has the button to the club's page.
        app.staticTexts["Birch Hill Golf Club"].tap()
        XCTAssertTrue(el(app, "course-placed").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "course-placed").label.contains("On the map: 18 of 18 holes"), el(app, "course-placed").label)
        XCTAssertTrue(el(app, "course-page").exists)
        XCTAssertTrue(el(app, "course-nines").label.contains("White"), el(app, "course-nines").label)
    }

    /// 0.5 — "Check against the internet": a course he has is laid beside the service's; what he switches on is
    /// taken into the editor, and saved with Save.
    func testCheckingACourseAgainstTheInternet() {
        let app = launch(["-open", "course", "-find", "results"])
        XCTAssertTrue(el(app, "course-change").waitForExistence(timeout: 20))
        XCTAssertFalse(el(app, "course-page").exists, "no club page yet")
        el(app, "course-change").tap()
        XCTAssertTrue(el(app, "editor-check").waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "editor-find").exists, "finding is for a new course; this one is checked")
        el(app, "editor-check").tap()
        XCTAssertTrue(el(app, "find-row-b1rchh1l").waitForExistence(timeout: 10))
        el(app, "find-row-b1rchh1l").tap()
        // What differs: the metres of both tees, a tee that is not here, and the club's page (a gap: on already).
        let take = el(app, "check-take")
        XCTAssertTrue(take.waitForExistence(timeout: 10))
        XCTAssertEqual(el(app, "check-headline").label, "4 things differ. Switch on what you want to take.")
        XCTAssertEqual(take.label, "Take 1 change")
        let tee = app.switches["check-change-tee-0-white"]
        XCTAssertTrue(tee.exists)
        XCTAssertTrue(tee.label.hasPrefix("A tee that is not here: White"), tee.label)
        // The switch itself sits at the right end of its line.
        tee.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(take.label, "Take 2 changes")
        take.tap()
        let said = el(app, "editor-check-result")
        XCTAssertTrue(said.waitForExistence(timeout: 5))
        XCTAssertEqual(said.label, "Taken from golfcourseapi.com: 2 changes. Check them, then press Save.")
        XCTAssertEqual(app.textFields["editor-page"].value as? String, "https://www.birchhill.example/")
        el(app, "editor-save").tap()
        XCTAssertTrue(el(app, "course-page").waitForExistence(timeout: 5), "saved: the course page has the club's page")
        XCTAssertTrue(app.staticTexts["White"].exists, "and the tee that was taken")
    }

    /// 0.3 on the hole screen: the hole's picture with the metres to the green, the player's note for the hole,
    /// and "Picked up" — which writes the strokes that give no points and shows on the card.
    func testTheHoleScreenHasItsPictureNoteAndPickedUp() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-open", "hole", "-here", "0.55"]
        app.launch()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "hole-map").exists, "the hole's picture")
        // The sample's greens have an edge: front, middle and back (0.5).
        XCTAssertTrue(el(app, "hole-distance").label.hasPrefix("Front "), el(app, "hole-distance").label)
        XCTAssertTrue(el(app, "hole-distance").label.contains(" · Middle "), el(app, "hole-distance").label)
        XCTAssertTrue(el(app, "hole-note").label.contains("Aim left"), "the note written for this hole")

        // Hole 14: par 4 with 1 stroke received, so picked up counts as 4 + 2 + 1 = 7 and gives no points.
        el(app, "hole-picked-up").tap()
        XCTAssertEqual(el(app, "hole-strokes").label, "7 strokes")
        XCTAssertEqual(el(app, "hole-name").label, "Picked up: counts as 7")
        XCTAssertEqual(el(app, "hole-points").label, "0 points")
        XCTAssertFalse(el(app, "hole-putts-minus").isEnabled, "no putts are counted for a hole that was picked up")
        // Counting strokes again means it is played out after all.
        el(app, "hole-strokes-minus").tap()
        XCTAssertEqual(el(app, "hole-name").label, "Double bogey")
        el(app, "hole-picked-up").tap()
        el(app, "hole-card").tap()
        XCTAssertTrue(el(app, "card-hole-14").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "card-hole-14").label.contains("picked up, counts as 7 strokes"), el(app, "card-hole-14").label)
        el(app, "card-go-on").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "hole-name").label, "Picked up: counts as 7", "still chosen on the way back")

        // A tap on the picture shows it bigger, with whose places these are.
        el(app, "hole-map").tap()
        XCTAssertTrue(el(app, "holemap-done").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "holemap-credit").label.contains("OpenStreetMap contributors"))
        el(app, "holemap-done").tap()

        // The note is changed with Cancel and Save.
        XCTAssertTrue(el(app, "hole-note").waitForExistence(timeout: 5))
        el(app, "hole-note").tap()
        let box = app.textViews["holenote-text"]
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        box.tap(); box.typeText(" Driver.")
        el(app, "holenote-save").tap()
        XCTAssertTrue(el(app, "hole-next").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "hole-note").label.contains("Driver."), el(app, "hole-note").label)
    }

    /// "Place the holes": each hole's tee and green are tapped on the picture; Undo takes the last tap back.
    func testPlacingTheHolesOfACourse() {
        let app = launch(["-open", "course"])
        XCTAssertTrue(el(app, "course-place").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "course-placed").label.contains("On the map: 18 of 18 holes"), el(app, "course-placed").label)
        el(app, "course-place").tap()
        let says = el(app, "place-instruction")
        XCTAssertTrue(says.waitForExistence(timeout: 5))
        XCTAssertTrue(says.label.hasPrefix("Hole 1 is on the map"), says.label)
        // The sample's first hole has one bend: Undo takes the bend, then the green.
        el(app, "place-undo").tap()
        el(app, "place-undo").tap()
        XCTAssertEqual(says.label, "Hole 1: now tap the middle of the green")
        XCTAssertEqual(el(app, "place-count").label, "On the map: 17 of 18 holes")
        // Something was changed: Cancel asks first, and "Go on placing" keeps the page with its taps.
        el(app, "place-cancel").tap()
        let stay = app.buttons["Go on placing"]
        XCTAssertTrue(stay.waitForExistence(timeout: 5), "Cancel asks before the taps are thrown away")
        XCTAssertTrue(app.buttons["Leave without saving"].exists)
        stay.tap()
        XCTAssertEqual(el(app, "place-count").label, "On the map: 17 of 18 holes")
        // A tap on open ground of the picture (not on a mark, not on the map's own "Legal" corner).
        app.maps.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)).tap()
        // A tap counts after a moment (two quick taps are the map's "look closer").
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", "Hole 1 is on the map"), evaluatedWith: says)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(el(app, "place-count").label, "On the map: 18 of 18 holes")
        el(app, "place-next").tap()
        XCTAssertTrue(says.label.hasPrefix("Hole 2 is on the map"), says.label)
        // 0.5 — a hole that is not on the map is fetched from OpenStreetMap (an invented answer here); the holes
        // that are on the map stay. The sample's second hole has two bends: four Undos take it off the map.
        XCTAssertTrue(el(app, "place-fetch").exists, "also with every hole on the map: holes placed by hand get their green's edge")
        for _ in 0..<4 { el(app, "place-undo").tap() }
        XCTAssertEqual(el(app, "place-count").label, "On the map: 17 of 18 holes")
        el(app, "place-fetch").tap()
        let fetched = el(app, "place-fetched")
        XCTAssertTrue(fetched.waitForExistence(timeout: 10))
        XCTAssertEqual(fetched.label, "From OpenStreetMap: 1 of 18 holes placed. 17 were on the map already and stay. Look at them, then press Save.")
        XCTAssertEqual(el(app, "place-count").label, "On the map: 18 of 18 holes")
        el(app, "place-save").tap()
        XCTAssertTrue(el(app, "course-place").waitForExistence(timeout: 5), "Save closes the page")
    }
}
