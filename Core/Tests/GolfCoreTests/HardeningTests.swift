import XCTest
@testable import GolfCore

/// The rules behind 0.6: nothing goes wrong on the course.
final class HardeningTests: XCTestCase {
    private func round(_ id: String, now: Date = .stamp) -> Round {
        Round(id: id, day: "2026-12-27", courseName: "Birch", holes: (1...9).map { RoundHole(number: $0, par: 4) }, now: now)
    }

    /// A round played while a newer version has the shared file: kept by itself, and joined hole by hole afterwards.
    func testRoundsWaitForTheUpdateAndComeBack() throws {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var data = GolfData(courses: [Course(id: "c", name: "Birch", now: start)], rounds: [round("old", now: start), round("mine", now: start)])
        data.format = GolfData.currentFormat + 1
        data.rounds[1].save(hole: 1, strokes: 5, putts: 2, fairway: nil, now: start + 60)

        let kept = DataGuard.waitingRounds(data, ids: ["mine"])
        XCTAssertEqual(kept.rounds.map(\.id), ["mine"])
        XCTAssertTrue(kept.courses.isEmpty, "only rounds are kept: a course could lose what the newer version added")
        XCTAssertFalse(kept.isFromNewerVersion, "this version reads its own file again")
        let back = try JSONDecoder.app.decode(GolfData.self, from: JSONEncoder.app.encode(kept))

        // Meanwhile hole 2 was scored on another device, and the course was changed there.
        var shared = GolfData(courses: [Course(id: "c", name: "Birch Park", now: start + 90)], rounds: [round("old", now: start), round("mine", now: start)])
        shared.rounds[1].save(hole: 2, strokes: 6, putts: 3, fairway: nil, now: start + 120)
        let joined = DataGuard.takingIn(waiting: back, shared)
        XCTAssertEqual(joined.round("mine")?.hole(1)?.strokes, 5)
        XCTAssertEqual(joined.round("mine")?.hole(2)?.strokes, 6)
        XCTAssertEqual(joined.course("c")?.name, "Birch Park")
        XCTAssertEqual(joined.rounds.count, 2)
    }

    /// A score taken away stays away when an older copy with the score comes in from another device.
    func testAScoreTakenAwayStaysAway() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var here = round("r", now: start)
        here.save(hole: 3, strokes: 4, putts: 2, fairway: nil, now: start + 10)
        let there = here
        here.clear(hole: 3, now: start + 20)
        XCTAssertNil(Round.combined(here, there).hole(3)?.strokes)
        XCTAssertNil(Round.combined(there, here).hole(3)?.strokes)
        XCTAssertEqual(here.nextHole?.number, 1)
    }

    /// The line follows a step of two metres and a position that became good, not every trembling of the phone.
    func testWhichPositionIsNews() {
        let a = Spot(lat: 58.0, lon: 15.0), step = Spot(lat: 58.00003, lon: 15.0), tremble = Spot(lat: 58.000005, lon: 15.0)
        XCTAssertTrue(GreenDistance.isNews(from: nil, to: a, accuracy: 60))
        XCTAssertFalse(GreenDistance.isNews(from: (a, 6), to: tremble, accuracy: 5))
        XCTAssertTrue(GreenDistance.isNews(from: (a, 6), to: step, accuracy: 5))
        XCTAssertTrue(GreenDistance.isNews(from: (a, 60), to: a, accuracy: 5), "standing still, the position became good")
    }

    /// An index typed during the round reaches the round's own card; one that was there is never changed.
    func testAMissingIndexIsFilledIn() {
        var course = Course(id: "c", name: "Birch", holeCount: 9, tees: [Tee(id: "t", name: "Yellow", courseRating: 70, slope: 120)],
                            holes: (1...9).map { Hole(number: $0, par: 4, index: 0) })
        var r = RoundMaker.start(course: course, tee: course.tees[0], part: .first9, handicap: 18)!
        XCTAssertNil(r.playingHandicap)
        for i in course.holes.indices { course.holes[i].index = i + 1 }
        r.give(handicap: 18, course: course)
        XCTAssertNotNil(r.playingHandicap)
        XCTAssertEqual(r.hole(4)?.index, 4)
        for i in course.holes.indices { course.holes[i].index = 9 - i }
        r.give(handicap: 18, course: course)
        XCTAssertEqual(r.hole(4)?.index, 4)
    }
}
