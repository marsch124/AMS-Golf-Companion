import XCTest
@testable import GolfCore

/// The rules behind 0.7: go to any hole, ready for the round, a round left over from yesterday.
final class ReadyCheckTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testAfterHoleTenComesEleven() {
        var r = Round(day: "2026-12-27", holes: (1...18).map { RoundHole(number: $0, par: 4) }, now: start)
        XCTAssertEqual(r.nextHole?.number, 1)
        for n in 10...18 {
            r.save(hole: n, strokes: 5, putts: 2, fairway: nil, now: start + Double(n))
            XCTAssertEqual(r.nextHole?.number, n == 18 ? 1 : n + 1)
        }
        for n in 1...9 { r.save(hole: n, strokes: 5, putts: 2, fairway: nil, now: start + 100 + Double(n)) }
        XCTAssertNil(r.nextHole)
    }

    func testWhatACourseLacks() {
        let sample = GolfData.sample(now: start)
        XCTAssertEqual(ReadyCheck.lines(sample.courses[0]), [])
        XCTAssertEqual(ReadyCheck.lines(sample.courses[1]), ["No hole is on the map: no picture and no metres to the green."])
        var birch = sample.courses[0]
        birch.tees[0].slope = nil; birch.tees[1].courseRating = nil
        birch.holes[4].green = nil; birch.holes[6].index = 0; birch.holes[2].par = 0
        let lines = ReadyCheck.lines(birch)
        XCTAssertEqual(lines.count, 4, "\(lines)")
        XCTAssertTrue(lines[0].hasPrefix("You cannot start here yet."), "what stops a round comes first")
        XCTAssertTrue(lines[2].hasPrefix("Yellow and Red have no"))
        XCTAssertTrue(lines[3].hasPrefix("1 of 18 holes is not"))
        XCTAssertEqual(ReadyCheck.lines(Course(name: "Empty")).first, "You cannot start here yet. No tee yet.")
    }

    func testHandicapAndTheOrderOfCourses() {
        XCTAssertNotNil(ReadyCheck.line(handicap: nil))
        XCTAssertNil(ReadyCheck.line(handicap: HandicapEntry(day: "2026-12-20", index: 18), today: "2026-12-27"))
        XCTAssertNotNil(ReadyCheck.line(handicap: HandicapEntry(day: "2026-05-30", index: 18), today: "2026-12-27"))
        let sample = GolfData.sample(now: start)
        XCTAssertEqual(ReadyCheck.order(sample.courses.reversed(), rounds: sample.rounds).first?.id, "course-birch", "the course played last is on top")
    }

    func testTodayAndLeftOver() {
        var r = Round(day: "2026-12-26", holes: [RoundHole(number: 1, par: 4)], now: start)
        XCTAssertTrue(r.isPlayedToday("2026-12-26")); XCTAssertFalse(r.isLeftOver("2026-12-26"))
        XCTAssertFalse(r.isPlayedToday("2026-12-27")); XCTAssertTrue(r.isLeftOver("2026-12-27"))
        r.finish(now: start)
        XCTAssertFalse(r.isPlayedToday("2026-12-26")); XCTAssertFalse(r.isLeftOver("2026-12-27"))
    }
}
