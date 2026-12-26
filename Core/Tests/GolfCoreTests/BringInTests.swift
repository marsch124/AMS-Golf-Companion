import XCTest
@testable import GolfCore

// Bringing older courses and rounds in from a file. All values invented.
final class BringInTests: XCTestCase {
    private let file = """
    { "format": 1, "madeAt": "2026-01-15T10:00:00Z",
      "courses": [
        { "id": "c-oak", "name": "Oak Park", "place": "Riverside", "holeCount": 9,
          "tees": [ { "id": "c-oak-yellow", "name": "Yellow", "par18": 70, "courseRating": 67.9, "slope": 121, "lengthMetres": 2480 } ],
          "holes": [ {"number":1,"par":4,"index":3,"lengths":{"Yellow":301}}, {"number":2,"par":3,"index":9,"lengths":{"Yellow":140}},
                     {"number":3,"par":4,"index":5,"lengths":{"Yellow":322}}, {"number":4,"par":5,"index":1,"lengths":{"Yellow":446}},
                     {"number":5,"par":4,"index":7,"lengths":{"Yellow":288}}, {"number":6,"par":3,"index":8,"lengths":{"Yellow":152}},
                     {"number":7,"par":4,"index":2,"lengths":{"Yellow":339}}, {"number":8,"par":4,"index":6,"lengths":{"Yellow":270}},
                     {"number":9,"par":4,"index":4,"lengths":{"Yellow":222}} ] },
        { "id": "c-bare", "name": "Bare Links", "holeCount": 18, "tees": [ { "name": "Red", "courseRating": 66.2, "slope": 112 } ], "holes": [] },
        { "id": "c-odd", "name": "Odd Card", "holeCount": 9, "tees": [ { "name": "Red" } ], "holes": [ {"number":1,"par":9} ] },
        { "name": "No id" }
      ],
      "rounds": [
        { "id": "r-1", "date": "2025-08-02", "courseID": "c-oak", "teeID": "c-oak-yellow", "holesPlayed": 9, "totalStrokes": 47, "totalPoints": 15, "note": "Sunny." },
        { "id": "r-2", "date": "2025-08-09", "courseID": "c-bare", "holesPlayed": 18, "totalStrokes": 96, "totalPoints": 29, "handicapIndex": 21.3 },
        { "id": "r-3", "date": "not a day", "holesPlayed": 9, "totalStrokes": 40 }
      ],
      "handicaps": [ { "date": "2025-08-01", "index": 21.3 }, { "date": "2025-08-01", "index": 99 } ] }
    """

    func testAFileComesInWithWhatCanBeRead() throws {
        let out = try BringIn.read(Data(file.utf8))
        XCTAssertEqual(out.courses, 3)
        XCTAssertEqual(out.rounds, 2)
        XCTAssertEqual(out.handicaps, 1)
        XCTAssertEqual(out.skipped.count, 4, "the course without an id, the odd card's holes, the round without a day, the handicap of 99")
        XCTAssertEqual(out.line, "3 courses, 2 rounds and 1 handicap value came in from your notes. 4 entries could not be read.")
        let oak = out.data.course("c-oak")!
        XCTAssertTrue(oak.canBePlayed)
        XCTAssertEqual(oak.par, 35)
        XCTAssertEqual(oak.hole(4)?.lengths["c-oak-yellow"], 446, "lengths are kept by the tee's id")
        XCTAssertTrue(out.data.course("c-bare")!.holes.isEmpty, "a course without hole data stays without: nothing is guessed")
        XCTAssertTrue(out.data.course("c-odd")!.holes.isEmpty)
        let r = out.data.round("r-1")!
        XCTAssertTrue(r.isTotalsOnly)
        XCTAssertFalse(r.inProgress)
        XCTAssertEqual(r.courseName, "Oak Park")
        XCTAssertEqual(r.teeName, "Yellow")
        XCTAssertEqual(r.strokes, 47)
        XCTAssertEqual(r.points, 15)
        XCTAssertEqual(r.holesPlayed, 9)
        XCTAssertEqual(r.againstHandicap, -3)
        XCTAssertEqual(out.data.handicap(on: "2025-08-05")?.index, 21.3)
    }

    func testTwiceIsOnceAndLaterChangesStay() throws {
        let first = try BringIn.read(Data(file.utf8))
        var mine = GolfData.merged(GolfData(), first.data)
        // Changed in the app afterwards: the course gets a better name.
        let i = mine.courses.firstIndex { $0.id == "c-oak" }!
        mine.courses[i].name = "Oak Park GC"; mine.courses[i].meta.touch()
        let again = GolfData.merged(mine, try BringIn.read(Data(file.utf8)).data)
        XCTAssertEqual(again, mine, "bringing the same file in again changes nothing")
        XCTAssertEqual(again.course("c-oak")?.name, "Oak Park GC")
        XCTAssertEqual(again.liveRounds.count, 2)
        // A round removed in the app does not come back with the file either.
        var gone = mine
        let r = gone.rounds.firstIndex { $0.id == "r-1" }!
        gone.rounds[r].meta.deletedAt = .stamp; gone.rounds[r].meta.touch()
        XCTAssertNil(GolfData.merged(gone, first.data).round("r-1"))
    }

    func testAFileThatIsNotOneIsRefused() {
        XCTAssertThrowsError(try BringIn.read(Data("hello".utf8))) { XCTAssertEqual($0 as? BringIn.Problem, .notReadable) }
        XCTAssertThrowsError(try BringIn.read(Data(#"{"something":"else"}"#.utf8))) { XCTAssertEqual($0 as? BringIn.Problem, .notReadable) }
        XCTAssertThrowsError(try BringIn.read(Data(#"{"format":3,"rounds":[]}"#.utf8))) { XCTAssertEqual($0 as? BringIn.Problem, .newer(3)) }
        XCTAssertEqual(BringIn.doneName(day: "2026-12-26"), "Brought in 2026-12-26.json")
    }

    /// A real file is checked with the app's own reader before it goes into iCloud (the file itself is never in
    /// this repository):   BRING_IN_FILE=/path/to/file swift test --package-path Core --filter BringInTests
    func testTheFileNamedInTheEnvironment() throws {
        guard let path = ProcessInfo.processInfo.environment["BRING_IN_FILE"] else { throw XCTSkip("no file named") }
        let out = try BringIn.read(Data(contentsOf: URL(fileURLWithPath: path)))
        print("BRING IN:", out.line)
        XCTAssertTrue(out.skipped.isEmpty, "\(out.skipped)")
        // A file with hole places must say "format": 2 — only then a device still on 0.2 leaves it alone.
        if !out.layouts.isEmpty {
            let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as? [String: Any]
            XCTAssertEqual(raw?["format"] as? Int, 2, "a file with hole places says format 2")
            XCTAssertNotNil(raw?["courses"], "and carries \"courses\" (may be empty), so 0.2 reads its format first")
        }
        // Hole places are laid onto the data they are meant for (a copy of the real file, named the same way):
        //   GOLF_FILE=/path/to/a/copy/of/golf.json BRING_IN_FILE=… swift test --package-path Core --filter BringInTests
        if let golf = ProcessInfo.processInfo.environment["GOLF_FILE"] {
            let data = try JSONDecoder.app.decode(GolfData.self, from: Data(contentsOf: URL(fileURLWithPath: golf)))
            let placed = BringIn.place(out.layouts, in: GolfData.merged(data, out.data))
            print("BRING IN:", placed.line ?? "no places in the file")
            XCTAssertTrue(placed.unmatched.isEmpty, "\(placed.unmatched)")
            XCTAssertEqual(placed.holes, out.layouts.reduce(0) { $0 + $1.holes.count }, "every hole of the file found its hole")
            XCTAssertEqual(BringIn.place(out.layouts, in: placed.data).holes, 0, "twice is once")
        }
        for c in out.data.courses {
            XCTAssertTrue(c.canBePlayed, c.name)
            XCTAssertNil(c.indexProblem, c.name)
            for t in c.tees where t.hasRating {
                let nine = RoundMaker.playing(course: c, tee: t, numbers: Array(1...9), index: 20.0)
                let all = RoundMaker.playing(course: c, tee: t, numbers: c.sortedHoles.map(\.number), index: 20.0)
                print("BRING IN:", c.name, t.name, "par", c.par ?? 0, "· at handicap 20.0:", nine.strokes ?? -1, "strokes on nine,", all.strokes ?? -1, "on all")
            }
        }
        for r in out.data.liveRounds { print("BRING IN:", r.day, r.courseName, r.teeName, r.holesPlayed, "holes", r.strokes, "strokes", r.points ?? -1, "points →", r.againstHandicap.map(Verdict.line) ?? "-") }
    }

    // 0.3: where the holes lie on the map comes in for a course that is already there.
    func testHolePlacesAreLaidOntoTheirCourseOnceAndNeverOverHandPlacedOnes() throws {
        var data = GolfData.merged(GolfData(), try BringIn.read(Data(file.utf8)).data)
        // Hole 2 was placed by hand before the file came.
        let i = data.courses.firstIndex { $0.id == "c-oak" }!
        let byHand = Spot(lat: 61.5, lon: 11.5)
        data.courses[i].holes[1].tee = byHand; data.courses[i].holes[1].green = Spot(lat: 61.501, lon: 11.5)
        let places = """
        { "format": 2, "courses": [],
          "layouts": [
            { "course": "c-oak", "credit": "OpenStreetMap contributors",
              "holes": [ {"number":1,"tee":[61.0,11.0],"green":[61.002,11.001],"bends":[[61.001,11.0]]},
                         {"number":2,"tee":[61.01,11.0],"green":[61.012,11.0]},
                         {"number":3,"tee":[0,0],"green":[61.02,11.0]},
                         {"number":4,"green":[61.03,11.0]},
                         {"number":44,"tee":[61.0,11.0],"green":[61.002,11.001]} ] },
            { "courseName": "  bare LINKS ", "holes": [ {"number":1,"tee":[62.0,12.0],"green":[62.002,12.0]} ] },
            { "courseName": "Nowhere Park", "holes": [ {"number":1,"tee":[62.0,12.0],"green":[62.002,12.0]} ] } ] }
        """
        let out = try BringIn.read(Data(places.utf8))
        XCTAssertFalse(out.hasRecords)
        XCTAssertEqual(out.layouts.count, 3)
        XCTAssertEqual(out.layouts[0].holes.map(\.number), [1, 2], "a place at 0, 0, a hole without a tee and a hole 44 are left out; the others still come in")
        let later = Date(timeIntervalSince1970: 1_900_000_000)
        let placed = BringIn.place(out.layouts, in: data, now: later)
        let oak = placed.data.course("c-oak")!
        XCTAssertEqual(oak.hole(1)!.tee, Spot(lat: 61.0, lon: 11.0))
        XCTAssertEqual(oak.hole(1)!.bends.count, 1)
        XCTAssertEqual(oak.hole(2)!.tee, byHand, "what was placed by hand stays")
        XCTAssertEqual(oak.layoutCredit, "OpenStreetMap contributors")
        XCTAssertEqual(oak.meta.modifiedAt, later)
        // "Bare Links" has no holes typed yet, so nothing can be placed there; "Nowhere Park" is not in the app.
        XCTAssertEqual(placed.holes, 1)
        XCTAssertEqual(placed.unmatched, ["Nowhere Park"])
        XCTAssertEqual(placed.noHoles, ["Bare Links"], "said, not silent")
        XCTAssertEqual(placed.line, "The places of tee and green came in for 1 hole at Oak Park. Places for Nowhere Park fit no course here and were left out. Places for Bare Links were left out: its holes are not typed yet.")
        // Twice is once: nothing changes, nothing is stamped again.
        let again = BringIn.place(out.layouts, in: placed.data, now: later.addingTimeInterval(60))
        XCTAssertEqual(again.data, placed.data)
        XCTAssertEqual(again.holes, 0)
        // Holes that are all placed already: nothing to say.
        let oakOnly = BringIn.place([out.layouts[0]], in: placed.data, now: later)
        XCTAssertNil(oakOnly.line)
        XCTAssertFalse(oakOnly.leftOut)
    }
}
