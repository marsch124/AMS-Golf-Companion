import XCTest
@testable import GolfCore

// One small test per rule. Every course, rating and round here is invented.
final class RulesTests: XCTestCase {
    private let data = GolfData.sample(now: Date(timeIntervalSince1970: 1_798_000_000), inProgress: true, calendar: Calendar(identifier: .gregorian))
    private var birch: Course { data.course("course-birch")! }
    private var yellow: Tee { birch.tee("birch-yellow")! }

    func testCourseHandicapForEighteenHoles() {
        // 18.4 × 128 ÷ 113 + (70.1 − 72) = 18.94 → 19
        XCTAssertEqual(Handicap.course18(index: 18.4, slope: 128, courseRating: 70.1, par: 72), 19)
        // A half goes up: 11.3 + 0.2 = 11.5 → 12
        XCTAssertEqual(Handicap.course18(index: 11.3, slope: 113, courseRating: 72.2, par: 72), 12)
    }

    func testPlayingHandicapForNineHoles() {
        // The club rates the nine itself: 9.2 × 126 ÷ 113 + (35.3 − 36) = 9.56 → 10
        XCTAssertEqual(Handicap.course9(index: 18.4, slope9: 126, courseRating9: 35.3, par9: 36), 10)
        // No rating for the nine: half of 18.94 = 9.47 → 9
        XCTAssertEqual(Handicap.course9FromEighteen(index: 18.4, slope: 128, courseRating: 70.1, par: 72), 9)
        // A round over nine holes uses the nine's own rating when the tee has one.
        var tee = yellow
        XCTAssertEqual(RoundMaker.playing(course: birch, tee: tee, numbers: Array(1...9), index: 18.4).strokes, 9)
        tee.courseRating9 = 35.3; tee.slope9 = 126
        XCTAssertEqual(RoundMaker.playing(course: birch, tee: tee, numbers: Array(1...9), index: 18.4).strokes, 10)
        XCTAssertEqual(RoundMaker.playing(course: birch, tee: tee, numbers: Array(10...18), index: 18.4).strokes, 9, "the back nine has no rating of its own")
    }

    func testANineHoleCourseAndAHandicapBelowZero() {
        // A 9-hole course, par 35, whose card gives the rating of the nine itself: 9.2 × 119 ÷ 113 + (34.2 − 35) = 8.89 → 9
        let holes = (1...9).map { Hole(number: $0, par: $0 == 3 ? 3 : 4, index: $0) }
        var tee = Tee(id: "t", name: "Yellow", courseRating: 34.2, slope: 119)
        let nine = Course(id: "nine", name: "Invented Nine", holeCount: 9, tees: [tee], holes: holes)
        XCTAssertEqual(nine.par, 35)
        XCTAssertEqual(RoundMaker.playing(course: nine, tee: tee, numbers: Array(1...9), index: 18.4).strokes, 9)
        // The same course rated for two rounds (68.4 against par 70): half of 17.78 = 8.89 → 9. The same answer.
        tee.courseRating = 68.4
        XCTAssertEqual(RoundMaker.playing(course: nine, tee: tee, numbers: Array(1...9), index: 18.4).strokes, 9)
        // A short 9-hole course, par 27, rated 49.2 for two rounds: 49.2 is NOT the nine's own rating —
        // half of 18.4 × 80 ÷ 113 + (49.2 − 54) = 8.23 → 4, not 29. Rated for the nine itself (24.6): 4 as well.
        let short = Course(id: "short", name: "Invented Short Nine", holeCount: 9, tees: [tee], holes: (1...9).map { Hole(number: $0, par: 3, index: $0) })
        var low = Tee(id: "t", name: "Yellow", courseRating: 49.2, slope: 80)
        XCTAssertEqual(RoundMaker.playing(course: short, tee: low, numbers: Array(1...9), index: 18.4).strokes, 4)
        low.courseRating = 24.6
        XCTAssertEqual(RoundMaker.playing(course: short, tee: low, numbers: Array(1...9), index: 18.4).strokes, 4)
        // A handicap that works out below zero gives no strokes — never "-3 strokes".
        tee.courseRating = 60.0
        XCTAssertEqual(RoundMaker.playing(course: nine, tee: tee, numbers: Array(1...9), index: 0.5).strokes, 0)
        XCTAssertEqual(RoundMaker.playing(course: birch, tee: Tee(id: "x", name: "Short", courseRating: 60.0, slope: 100), numbers: Array(1...18), index: 0.5).strokes, 0)
    }

    func testAFinishedRoundStaysFinishedOnEveryDevice() {
        // The iPhone finishes the round; the iPad, still showing it in progress, saves a hole later.
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let begun = RoundMaker.start(course: birch, tee: yellow, part: .first9, handicap: 18.4, day: "2026-07-01", now: start)!
        var phone = begun, pad = begun
        for n in 1...9 { phone.save(hole: n, strokes: 5, putts: 2, fairway: nil, now: start.addingTimeInterval(Double(n) * 600)) }
        phone.finish(now: start.addingTimeInterval(6000))
        pad.save(hole: 6, strokes: 4, putts: 2, fairway: nil, now: start.addingTimeInterval(9000))
        let merged = GolfData.merged(GolfData(rounds: [phone]), GolfData(rounds: [pad])).rounds[0]
        XCTAssertFalse(merged.inProgress, "finished on one device stays finished")
        XCTAssertEqual(merged.finishedAt, start.addingTimeInterval(6000))
        XCTAssertEqual(merged.hole(6)?.strokes, 4, "the newest save of a hole still wins")
        XCTAssertEqual(merged.hole(5)?.strokes, 5)
        XCTAssertEqual(GolfData.merged(GolfData(rounds: [pad]), GolfData(rounds: [phone])).rounds[0], merged, "the same on every device")
    }

    func testStrokesReceivedPerHole() {
        let indexes = birch.sortedHoles.map(\.index)
        // 19 strokes on 18 holes: one each, and one more on the hardest hole (index 1 = hole 4).
        let all = Strokes.spread(19, indexes: indexes)
        XCTAssertEqual(all.reduce(0, +), 19)
        XCTAssertEqual(all[3], 2)
        XCTAssertEqual(all.filter { $0 == 1 }.count, 17)
        // Nine holes are ranked among themselves: 5 strokes go to the five hardest of the nine.
        XCTAssertEqual(Strokes.spread(5, indexes: [7, 3, 15, 1, 11, 17, 5, 9, 13]), [1, 1, 0, 1, 0, 0, 1, 1, 0])
        XCTAssertEqual(Strokes.spread(10, indexes: [7, 3, 15, 1, 11, 17, 5, 9, 13]), [1, 1, 1, 2, 1, 1, 1, 1, 1])
        XCTAssertEqual(Strokes.spread(0, indexes: [1, 2, 3]), [0, 0, 0])
        XCTAssertEqual(Strokes.spread(-2, indexes: [1, 2, 3]), [0, 0, 0])
    }

    func testPointsPerHole() {
        XCTAssertEqual(Stableford.points(par: 4, received: 1, strokes: 5), 2)   // played to the handicap
        XCTAssertEqual(Stableford.points(par: 4, received: 1, strokes: 4), 3)
        XCTAssertEqual(Stableford.points(par: 3, received: 0, strokes: 2), 3)
        XCTAssertEqual(Stableford.points(par: 4, received: 1, strokes: 9), 0)   // never below 0
    }

    func testBetterOrWorseThanTheHandicap() {
        XCTAssertEqual(Verdict.against(points: 18, holes: 9), 0)      // nine holes: 18 points = the handicap
        XCTAssertEqual(Verdict.against(points: 36, holes: 18), 0)     // eighteen: 36
        XCTAssertEqual(Verdict.line(Verdict.against(points: 21, holes: 9)), "3 better than your handicap")
        XCTAssertEqual(Verdict.line(Verdict.against(points: 31, holes: 18)), "5 worse than your handicap")
        XCTAssertEqual(Verdict.line(0), "Right on your handicap")
    }

    func testTheSampleNineAddsUp() {
        let nine = data.liveRounds.first { $0.id == "round-sample-3-first9" }!
        XCTAssertEqual(nine.strokes, 42)
        XCTAssertEqual(nine.points, 21)
        XCTAssertEqual(nine.putts, 16)
        XCTAssertEqual(nine.againstHandicap, 3)
        XCTAssertEqual(nine.toPar, 6)
        XCTAssertEqual(nine.fairways?.hit, 4)
        XCTAssertEqual(nine.fairways?.of, 7)
        XCTAssertEqual(nine.playingHandicap, 9)
    }

    func testNoHandicapMeansNoStrokesAndSaysWhy() {
        var round = RoundMaker.start(course: birch, tee: yellow, part: .first9, handicap: nil, day: "2026-07-01")!
        XCTAssertNil(round.playingHandicap)
        XCTAssertEqual(round.whyNoStrokes, .noHandicap)
        XCTAssertTrue(round.holes.allSatisfy { $0.received == 0 })
        round.save(hole: 1, strokes: 5, putts: 2, fairway: .hit)
        XCTAssertNil(round.points, "no points without a handicap")
        XCTAssertNil(round.againstHandicap)
        XCTAssertEqual(round.toPar, 1, "strokes still count against par")
        XCTAssertFalse(NoStrokes.noHandicap.line.isEmpty)
        // A tee without a rating, and a course without indexes, say so too.
        var bare = yellow; bare.slope = nil
        XCTAssertEqual(RoundMaker.playing(course: birch, tee: bare, numbers: Array(1...9), index: 18.4).why, .noRating)
        var plain = birch; plain.holes[0].index = 0
        XCTAssertEqual(RoundMaker.playing(course: plain, tee: yellow, numbers: Array(1...9), index: 18.4).why, .noIndex)
        // The handicap typed later gives the strokes; what was played stays.
        round.give(handicap: 18.4, course: birch)
        XCTAssertEqual(round.playingHandicap, 9)
        XCTAssertEqual(round.hole(1)?.strokes, 5)
        XCTAssertEqual(round.points, 2)
    }

    func testFairwayIsNotAskedOnAPar3() {
        XCTAssertFalse(Fairway.applies(par: 3))
        XCTAssertTrue(Fairway.applies(par: 4))
        XCTAssertTrue(Fairway.applies(par: 5))
        var round = RoundMaker.start(course: birch, tee: yellow, part: .first9, handicap: 18.4, day: "2026-07-01")!
        round.save(hole: 3, strokes: 3, putts: 1, fairway: .left)     // hole 3 is a par 3
        XCTAssertNil(round.hole(3)?.fairway)
        round.save(hole: 1, strokes: 5, putts: 2, fairway: .left)
        XCTAssertEqual(round.hole(1)?.knownFairway, .left)
    }

    func testNextHoleSavesTheHole() {
        var round = RoundMaker.start(course: birch, tee: yellow, part: .second9, handicap: 18.4, day: "2026-07-01")!
        XCTAssertEqual(round.nextHole?.number, 10)
        XCTAssertEqual(round.holesPlayed, 0)
        round.save(hole: 10, strokes: 5, putts: 2, fairway: .hit, now: Date(timeIntervalSince1970: 1_790_000_000))
        XCTAssertEqual(round.hole(10)?.strokes, 5)
        XCTAssertEqual(round.hole(10)?.putts, 2)
        XCTAssertEqual(round.hole(10)?.at, Date(timeIntervalSince1970: 1_790_000_000))
        XCTAssertEqual(round.nextHole?.number, 11)
        XCTAssertEqual(round.runningLine, "After 1 hole: 5 strokes · 2 points")
        // The putts are fitted to the strokes, the strokes to 1…15.
        round.save(hole: 11, strokes: 1, putts: 2, fairway: nil)
        XCTAssertEqual(round.hole(11)?.putts, 0)
        round.save(hole: 12, strokes: 40, putts: 2, fairway: nil)
        XCTAssertEqual(round.hole(12)?.strokes, 15)
        XCTAssertEqual(Putts.fitting(3, strokes: 3), 2)
        // The last hole saved: nothing is left, and finishing closes the round.
        for n in 13...18 { round.save(hole: n, strokes: 5, putts: 2, fairway: nil) }
        XCTAssertNil(round.nextHole)
        XCTAssertTrue(round.inProgress)
        round.finish()
        XCTAssertFalse(round.inProgress)
    }

    func testARoundInProgressSurvivesClosingTheApp() throws {
        // What "closing the app" leaves behind is the file: written, read back, the round goes on.
        let before = data.roundInProgress
        XCTAssertNotNil(before)
        XCTAssertEqual(before?.holesPlayed, 4)
        let bytes = try JSONEncoder.app.encode(data)
        let back = try JSONDecoder.app.decode(GolfData.self, from: bytes)
        XCTAssertEqual(back, data)
        XCTAssertEqual(back.roundInProgress?.id, before?.id)
        XCTAssertEqual(back.roundInProgress?.nextHole?.number, 14)
        XCTAssertEqual(back.roundInProgress?.strokes, 19)
    }

    func testTheHandicapInForceAndItsAge() {
        var d = GolfData()
        XCTAssertNil(d.handicap(on: "2026-07-01"))
        d.handicaps = [HandicapEntry(id: "a", day: "2026-05-01", index: 20.4), HandicapEntry(id: "b", day: "2026-06-20", index: 19.1)]
        XCTAssertEqual(d.handicap(on: "2026-06-01")?.index, 20.4)
        XCTAssertEqual(d.handicap(on: "2026-06-20")?.index, 19.1)
        // A round from before the first value was read is measured against that first value.
        XCTAssertEqual(d.handicap(on: "2026-04-30")?.index, 20.4)
        let cal = Calendar(identifier: .gregorian)
        XCTAssertFalse(HandicapAge.isStale(readOn: "2026-06-20", today: "2026-07-20", calendar: cal))   // 30 days
        XCTAssertTrue(HandicapAge.isStale(readOn: "2026-06-20", today: "2026-07-21", calendar: cal))    // 31 days
    }

    func testACourseSaysWhatIsMissing() {
        var c = Course(name: "New", holeCount: 9)
        XCTAssertFalse(c.canBePlayed)
        XCTAssertEqual(c.missing, "No tee yet.")
        c.tees = [Tee(id: "t", name: "Yellow")]
        c.holes = (1...9).map { Hole(number: $0) }
        XCTAssertEqual(c.missing, "No pars typed yet.")
        for i in 0..<9 { c.holes[i].par = 4 }
        XCTAssertTrue(c.canBePlayed)
        XCTAssertNil(c.missing)
        XCTAssertEqual(c.par, 36)
        XCTAssertEqual(c.par18(c.tees[0]), 72)
        XCTAssertEqual(c.indexProblem, "No index typed yet.")
        for i in 0..<9 { c.holes[i].index = i + 1 }
        XCTAssertNil(c.indexProblem)
        c.holes[8].index = 1
        XCTAssertEqual(c.indexProblem, "Index 1 is used more than once.")
        XCTAssertNil(RoundMaker.start(course: Course(name: "Empty"), tee: Tee(name: "x"), part: .first9, handicap: nil))
        XCTAssertEqual(RoundPart.choices(for: c), [.first9])
        XCTAssertEqual(RoundPart.choices(for: birch).count, 3)
    }

    func testGolfWordsForAHole() {
        XCTAssertEqual(Verdict.name(strokes: 3, par: 4), "Birdie")
        XCTAssertEqual(Verdict.name(strokes: 4, par: 4), "Par")
        XCTAssertEqual(Verdict.name(strokes: 5, par: 4), "Bogey")
        XCTAssertEqual(Verdict.name(strokes: 6, par: 4), "Double bogey")
        XCTAssertEqual(Verdict.name(strokes: 1, par: 3), "Hole in one")
        XCTAssertEqual(Verdict.toPar(6), "+6 to par")
        XCTAssertEqual(Verdict.toPar(0), "Level par")
    }
}
