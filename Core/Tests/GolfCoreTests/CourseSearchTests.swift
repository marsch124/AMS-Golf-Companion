import XCTest
@testable import GolfCore

// A course from the internet: what the service answers is read tolerantly and turned into a course for the editor.
// Every answer in here is invented (CourseSearch.Sample) — no test asks the internet.
final class CourseSearchTests: XCTestCase {
    func testWhatIsTypedIsCleaned() {
        XCTAssertNil(CourseSearch.query(" b "))
        XCTAssertEqual(CourseSearch.query("  birch \n  hill "), "birch hill")
        XCTAssertEqual(CourseSearch.query(String(repeating: "a", count: 90))?.count, 60)
        // A key is one word of plain letters and digits; the whole key is never shown, only its end.
        XCTAssertEqual(CourseSearch.key("  SAMPLEKEY1234\n"), "SAMPLEKEY1234")
        XCTAssertNil(CourseSearch.key(""))
        XCTAssertNil(CourseSearch.key("short"))
        XCTAssertNil(CourseSearch.key("my key 1234"))
        XCTAssertNil(CourseSearch.key("Bearer:SAMPLEKEY1234"))
        XCTAssertNil(CourseSearch.key(String(repeating: "k", count: 201)))
        XCTAssertEqual(CourseSearch.keyEnd("SAMPLEKEY1234"), "1234")
        // An id becomes part of an address: letters and digits only.
        XCTAssertTrue(CourseSearch.isID("7k2m9qb4"))
        XCTAssertFalse(CourseSearch.isID("../v1/x"))
        XCTAssertFalse(CourseSearch.isID(""))
    }

    func testASearchAnswerIsRead() throws {
        let found = try CourseSearch.readSearch(CourseSearch.Sample.search("birch"))
        XCTAssertEqual(found.map(\.id), ["b1rchh1l", "b1rchsh0", "lakes1de"])
        XCTAssertEqual(found[0].title, "Birch Hill Golf Club")
        XCTAssertEqual(found[0].place, "Northfield, Sweden")
        XCTAssertEqual(found[0].teesLine, "4 men's tees · 2 ladies' tees")
        XCTAssertEqual(found[1].title, "Birch Hill Golf Club – Short Course")
        XCTAssertEqual(found[2].teesLine, "2 men's tees")
        XCTAssertEqual(try CourseSearch.readSearch(CourseSearch.Sample.search("nowhere")), [])
        // Not an answer of this kind, and lines that cannot be used.
        XCTAssertThrowsError(try CourseSearch.readSearch(Data("<html>".utf8)))
        XCTAssertThrowsError(try CourseSearch.readSearch(Data("{\"error\":\"no\"}".utf8)))
        let odd = Data(#"{"courses":[{"id":"NOT/OK","club_name":"X"},{"id":"abc12345"},7,{"id":"ABC12345","course_name":"Named"}]}"#.utf8)
        XCTAssertEqual(try CourseSearch.readSearch(odd).map(\.id), ["ABC12345"], "kept as the service wrote it")
        XCTAssertEqual(try CourseSearch.readSearch(odd).first?.title, "Named")
        // An id that comes as a number is read as its digits.
        XCTAssertEqual(try CourseSearch.readSearch(Data(#"{"courses":[{"id":4711,"club_name":"Numbered"}]}"#.utf8)).map(\.id), ["4711"])
    }

    func testACourseFillsTheEditor() throws {
        let d = try CourseSearch.readCourse(XCTUnwrap(CourseSearch.Sample.course("b1rchh1l")))
        XCTAssertEqual(d.men.count, 4); XCTAssertEqual(d.ladies.count, 2); XCTAssertEqual(d.first, .men)
        let f = try XCTUnwrap(CourseSearch.fill(d, who: .men))
        XCTAssertEqual(f.name, "Birch Hill Golf Club"); XCTAssertEqual(f.place, "Northfield, Sweden")
        XCTAssertEqual(f.holeCount, 18)
        XCTAssertEqual(f.tees.map(\.name), ["White", "Yellow", "Red"])
        XCTAssertEqual(f.leftOut, 1, "the nine-hole tee of an 18-hole course is not taken")
        // White: rating and slope, and (since 0.5, the editor shows them) the service's ratings of each nine.
        // Nothing the editor cannot show is taken: not the tee's own 18-hole par.
        XCTAssertEqual(f.tees[0].courseRating, 72.3); XCTAssertEqual(f.tees[0].slope, 133)
        XCTAssertEqual(f.tees[0].courseRating9, 36.0); XCTAssertEqual(f.tees[0].slope9, 131)
        XCTAssertEqual(f.tees[0].courseRating9Back, 36.3); XCTAssertEqual(f.tees[0].slope9Back, 135)
        XCTAssertNil(f.tees[1].courseRating9, "a tee the service gives no nine ratings for has none")
        // The club's web page, the course's id at the service and its place come along.
        XCTAssertEqual(f.serviceID, "b1rchh1l"); XCTAssertEqual(f.spot, Spot(lat: 58.0, lon: 15.0)); XCTAssertEqual(f.page, "")
        XCTAssertNil(f.tees[0].par, "the holes say the par; nothing unseen gives strokes")
        XCTAssertEqual(f.tees[0].lengthMetres, 5985)
        // Red: a slope of 0 is no slope — the tee comes in without its rating, and the line says so.
        XCTAssertFalse(f.tees[2].hasRating)
        // Holes: par and index once, metres for every tee; yards are turned into metres.
        XCTAssertEqual(f.holes.map(\.par).reduce(0, +), 72)
        XCTAssertEqual(Set(f.holes.map(\.index)), Set(1...18))
        XCTAssertEqual(f.holes[0].lengths[f.tees[0].id], 340)
        XCTAssertEqual(f.holes[0].lengths[f.tees[1].id], 320, "350 yards are 320 m")
        // A tee's length is the sum of its holes — the figure the course page shows after Save.
        XCTAssertEqual(f.tees[1].lengthMetres, f.holes.compactMap { $0.lengths[f.tees[1].id] }.reduce(0, +))
        XCTAssertEqual(f.sentence(replaced: true), "Filled in from golfcourseapi.com: 18 holes, 3 tees. 1 tee without course rating and slope. 1 tee with the rating of each nine. 1 tee with another number of holes left out. It replaced what was on the page. Check it against the card, then press Save.")
        XCTAssertEqual(f.sentence, "Filled in from golfcourseapi.com: 18 holes, 3 tees. 1 tee without course rating and slope. 1 tee with the rating of each nine. 1 tee with another number of holes left out. Check it against the card, then press Save.")
        // What comes out can be played, and gives the strokes the rules give: handicap 18.4 from White
        // (72.3 / 133, par 72) is 18.4 × 133 ÷ 113 + 0.3 = 21.96 → 22 strokes. Nine holes are worked out from the
        // nine's own rating: holes 1–9 (36.0 / 131, par 36) 9.2 × 131 ÷ 113 + 0 = 10.67 → 11; holes 10–18
        // (36.3 / 135, par 36) 9.2 × 135 ÷ 113 + 0.3 = 11.29 → 11. Yellow has none: half of its 18-hole figure.
        let course = Course(name: f.name, place: f.place, holeCount: f.holeCount, tees: f.tees, holes: f.holes)
        XCTAssertTrue(course.canBePlayed); XCTAssertTrue(course.indexesComplete)
        let round = try XCTUnwrap(RoundMaker.start(course: course, tee: f.tees[0], part: .all18, handicap: 18.4))
        XCTAssertEqual(round.playingHandicap, 22)
        XCTAssertEqual(round.holes.map(\.received).reduce(0, +), 22)
        XCTAssertEqual(round.holes[3].received, 2, "hole 4 has index 1: two strokes")
        XCTAssertEqual(round.holes[0].received, 1, "hole 1 has index 7: one stroke")
        XCTAssertEqual(RoundMaker.start(course: course, tee: f.tees[0], part: .first9, handicap: 18.4)?.playingHandicap, 11)
        XCTAssertEqual(RoundMaker.start(course: course, tee: f.tees[0], part: .second9, handicap: 18.4)?.playingHandicap, 11)
        // 18.4 × 128 ÷ 113 + (70.1 − 72) = 18.94, halved 9.47 → 9.
        XCTAssertEqual(RoundMaker.start(course: course, tee: f.tees[1], part: .first9, handicap: 18.4)?.playingHandicap, 9)
        // The tee that came in without its rating gives no strokes, and says why.
        XCTAssertEqual(RoundMaker.playing(course: course, tee: f.tees[2], numbers: Array(1...18), index: 18.4).why, .noRating)
        // The ladies' list is its own course to fill.
        XCTAssertEqual(CourseSearch.fill(d, who: .ladies)?.tees.map(\.name), ["Red", "Orange"])
    }

    func testANineHoleCourseAndAWrappedAnswerWithGaps() throws {
        let nine = try XCTUnwrap(CourseSearch.fill(CourseSearch.readCourse(XCTUnwrap(CourseSearch.Sample.course("b1rchsh0"))), who: .men))
        XCTAssertEqual(nine.holeCount, 9); XCTAssertEqual(nine.holes.count, 9)
        XCTAssertEqual(nine.name, "Birch Hill Golf Club – Short Course")
        XCTAssertEqual(nine.tees[0].courseRating, 33.4)
        XCTAssertNil(nine.tees[0].courseRating9)
        // A nine-hole tee whose only rating is that of its nine: that is the tee's rating (the editor shows it).
        let onlyFront = Data(#"{"id":"abc12345","club_name":"Nine","tees":{"male":[{"tee_name":"Yellow","number_of_holes":9,"front_course_rating":34.2,"front_slope_rating":118,"holes":[]}]}}"#.utf8)
        let front = try XCTUnwrap(CourseSearch.fill(CourseSearch.readCourse(onlyFront), who: .men))
        XCTAssertEqual(front.tees[0].courseRating, 34.2); XCTAssertEqual(front.tees[0].slope, 118)
        // Wrapped as {"course": …}; numbers as text ("71,5"); no index; a six-hole tee; no ladies' tees.
        let d = try CourseSearch.readCourse(XCTUnwrap(CourseSearch.Sample.course("lakes1de")))
        XCTAssertEqual(d.found.title, "Lakeside Links"); XCTAssertEqual(d.found.place, "Westbay, Spain")
        let f = try XCTUnwrap(CourseSearch.fill(d, who: .men))
        XCTAssertEqual(f.tees.map(\.name), ["Blue"])
        XCTAssertEqual(f.tees[0].courseRating, 71.5); XCTAssertEqual(f.tees[0].slope, 130)
        XCTAssertTrue(f.sentence.contains("No hole has an index."), f.sentence)
        XCTAssertTrue(f.sentence.contains("1 tee with another number of holes left out."), f.sentence)
        XCTAssertNil(CourseSearch.fill(d, who: .ladies), "no tee of 9 or 18 holes: nothing to fill")
        XCTAssertNil(CourseSearch.Sample.course("unknown1"))
        XCTAssertThrowsError(try CourseSearch.readCourse(Data("[]".utf8)))
        // Numbers no hole can have are left empty, never taken.
        let odd = Data(#"{"id":"abc12345","club_name":"Odd","tees":{"male":[{"tee_name":"","number_of_holes":9,"course_rating":140,"slope_rating":113,"holes":[{"par":9,"yardage":-5,"handicap":40},{"par":"4","yardage":"400","handicap":"3"}]}]}}"#.utf8)
        let o = try XCTUnwrap(CourseSearch.fill(CourseSearch.readCourse(odd), who: .men))
        XCTAssertEqual(o.tees[0].name, "Tee 1"); XCTAssertFalse(o.tees[0].hasRating)
        XCTAssertEqual(o.holes[0].par, 0); XCTAssertEqual(o.holes[0].index, 0); XCTAssertTrue(o.holes[0].lengths.isEmpty)
        XCTAssertEqual(o.holes[1].par, 4); XCTAssertEqual(o.holes[1].index, 3); XCTAssertEqual(o.holes[1].lengths[o.tees[0].id], 366)
        XCTAssertTrue(o.sentence.contains("8 holes have no par."), o.sentence)
        // A number far too big, or "inf", is left empty — it must never stop the app.
        let huge = Data(#"{"id":"abc12345","club_name":"Odd","tees":{"male":[{"number_of_holes":9,"total_yards":1e300,"holes":[{"par":4,"yardage":1e300},{"par":4,"yardage":"inf"},{"par":4,"yardage":"nan","meters":1e300}]}]}}"#.utf8)
        let h = try CourseSearch.readCourse(huge).men[0]
        XCTAssertNil(h.metres); XCTAssertEqual(h.holes.map(\.metres), [0, 0, 0])
        // Tees that do not agree on a hole's par or index: the first tee's are taken, and the line says so.
        let two = Data(#"{"id":"abc12345","club_name":"Two","tees":{"male":[{"tee_name":"A","number_of_holes":9,"holes":[{"par":4,"handicap":1},{"par":5,"handicap":2}]},{"tee_name":"B","number_of_holes":9,"holes":[{"par":5,"handicap":1},{"par":5,"handicap":3}]}]}}"#.utf8)
        let t = try XCTUnwrap(CourseSearch.fill(CourseSearch.readCourse(two), who: .men))
        XCTAssertEqual(t.differ, [1, 2]); XCTAssertEqual(t.holes[0].par, 4); XCTAssertEqual(t.holes[1].index, 2)
        XCTAssertTrue(t.sentence.contains("On holes 1 and 2 the tees differ in par or index: the first tee's are taken."), t.sentence)
        XCTAssertEqual(CourseSearch.holesWord([4]), "hole 4"); XCTAssertEqual(CourseSearch.holesWord([3, 7, 12]), "holes 3, 7 and 12")
        XCTAssertEqual(CourseSearch.holesWord([1, 2, 3, 4, 5, 6, 7]), "7 holes"); XCTAssertEqual(CourseSearch.holesWord([]), "no hole")
        XCTAssertFalse(CourseSearch.isID("b\u{301}1"), "a letter with a mark on it is not a plain letter")
        // An id is kept as the service wrote it (capitals too), and a numbered course of any size is understood.
        let ids = Data(#"{"courses":[{"id":"Ab12Cd34","club_name":"One"},{"id":12345678,"club_name":"Two"},{"id":1.5,"club_name":"Three"}]}"#.utf8)
        XCTAssertEqual(try CourseSearch.readSearch(ids).map(\.id), ["Ab12Cd34", "12345678"])
        // true is not the number 1.
        let yes = Data(#"{"id":"abc12345","club_name":"Odd","tees":{"male":[{"number_of_holes":9,"holes":[{"par":true,"handicap":true}]}]}}"#.utf8)
        XCTAssertEqual(try CourseSearch.readCourse(yes).men[0].holes[0], CourseSearch.HoleBox(par: 0, index: 0, metres: 0))
    }

    /// A real answer of the service, saved to a file OUTSIDE this repository, is read and fills a course (printed):
    /// COURSE_SEARCH_FILE=<a search answer> COURSE_FILE=<a course answer> swift test --package-path Core --filter CourseSearchTests
    func testARealAnswerOfTheServiceIsRead() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["COURSE_SEARCH_FILE"] != nil || env["COURSE_FILE"] != nil else { throw XCTSkip("no real answer given") }
        if let path = env["COURSE_SEARCH_FILE"] {
            let found = try CourseSearch.readSearch(Data(contentsOf: URL(fileURLWithPath: path)))
            print("SEARCH: \(found.count) courses")
            for f in found.prefix(40) { print("  \(f.id)  \(f.title)  |  \(f.place)  |  \(f.teesLine)") }
        }
        if let path = env["COURSE_FILE"] {
            let d = try CourseSearch.readCourse(Data(contentsOf: URL(fileURLWithPath: path)))
            func n(_ v: Double?) -> String { v.map { "\($0)" } ?? "–" }
            func n(_ v: Int?) -> String { v.map { "\($0)" } ?? "–" }
            for who in CourseSearch.Who.allCases {
                guard let f = CourseSearch.fill(d, who: who) else { print("\(who): nothing to fill"); continue }
                print("\(who): \(f.name) | \(f.place) | \(f.sentence)")
                for t in f.tees {
                    print("  \(t.name): CR \(n(t.courseRating)) slope \(n(t.slope)) · front \(n(t.courseRating9))/\(n(t.slope9)) back \(n(t.courseRating9Back))/\(n(t.slope9Back)) · \(n(t.lengthMetres)) m")
                }
                print("  par " + f.holes.map { "\($0.par)" }.joined(separator: " "))
                print("  idx " + f.holes.map { "\($0.index)" }.joined(separator: " "))
                if let t = f.tees.first { print("  m   " + f.holes.map { "\($0.lengths[t.id] ?? 0)" }.joined(separator: " ")) }
                // What comes out is a course the editor can hold.
                XCTAssertTrue([9, 18].contains(f.holeCount)); XCTAssertEqual(f.holes.count, f.holeCount); XCTAssertFalse(f.tees.isEmpty)
            }
        }
    }
}
