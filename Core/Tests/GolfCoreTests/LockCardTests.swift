import XCTest
@testable import GolfCore

// 0.3: the Lock Screen card. The course and the round are the invented sample ones.
final class LockCardTests: XCTestCase {
    func testTheLockScreenCardShowsTheHoleInPlayAndStepsItsStrokes() throws {
        let data = GolfData.sample(now: Date(timeIntervalSince1970: 1_798_000_000), inProgress: true, calendar: Calendar(identifier: .gregorian))
        // Being played: holes 10–18 of the invented course, four holes in. Hole 14 is a par 4 with one stroke received.
        let round = try XCTUnwrap(data.roundInProgress)
        let face = try XCTUnwrap(LockCardFace(round: round, hole: 14, strokes: 5))
        XCTAssertEqual([face.par, face.position, face.holes], [4, 5, 9], "Par 4 · hole 5 of 9")
        XCTAssertEqual(face.strokes, 5)
        XCTAssertEqual(face.word, "Bogey")
        XCTAssertEqual(face.points, 2, "a bogey with one stroke received is playing to the handicap")
        XCTAssertTrue(face.canMinus && face.canPlus)

        // − and +: one stroke at a time, the putts never above strokes − 1, and nothing past the ends.
        XCTAssertEqual(LockCardFace.stepped(strokes: 5, putts: 2, by: 1)?.strokes, 6)
        let fewer = try XCTUnwrap(LockCardFace.stepped(strokes: 3, putts: 2, by: -1))
        XCTAssertEqual(fewer.strokes, 2)
        XCTAssertEqual(fewer.putts, 1, "two strokes cannot hold two putts")
        XCTAssertNil(LockCardFace.stepped(strokes: StrokeCount.range.lowerBound, putts: 0, by: -1))
        XCTAssertNil(LockCardFace.stepped(strokes: StrokeCount.range.upperBound, putts: 2, by: 1))
        XCTAssertEqual(LockCardFace(round: round, hole: 14, strokes: 1)?.canMinus, false)
        XCTAssertEqual(LockCardFace(round: round, hole: 14, strokes: 15)?.canPlus, false)

        // Picked up: the number that gives no points, whatever was typed before.
        let picked = try XCTUnwrap(LockCardFace(round: round, hole: 14, strokes: 3, pickedUp: true))
        XCTAssertEqual(picked.strokes, 7)
        XCTAssertEqual(picked.word, "Picked up")
        XCTAssertEqual(picked.points, 0)

        // No strokes given: no points are counted. No card for a hole that is not in the round, a finished
        // round, or a round that was removed.
        var plain = round
        plain.playingHandicap = nil
        XCTAssertNil(LockCardFace(round: plain, hole: 14, strokes: 5)?.points)
        XCTAssertNil(LockCardFace(round: round, hole: 3, strokes: 4))
        var finished = round
        finished.finish()
        XCTAssertNil(LockCardFace(round: finished, hole: 14, strokes: 5))
        let old = try XCTUnwrap(data.liveRounds.first { !$0.inProgress })
        XCTAssertNil(LockCardFace(round: old, hole: 1, strokes: 4))
    }
}
