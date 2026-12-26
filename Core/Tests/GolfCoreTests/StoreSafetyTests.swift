import XCTest
@testable import GolfCore

// Nothing is lost when two copies of the file meet, when a file is brought in, or when a copy is put back.
// All values invented.
final class StoreSafetyTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func sample() -> GolfData { GolfData.sample(now: Date(timeIntervalSince1970: 1_798_000_000), calendar: Calendar(identifier: .gregorian)) }

    func testARoundKeepsTheNewestSaveOfEachHole() {
        let data = sample()
        let course = data.course("course-birch")!, tee = course.tee("birch-yellow")!
        var phone = RoundMaker.start(course: course, tee: tee, part: .first9, handicap: 18.4, day: "2026-07-01", now: t0)!
        phone.save(hole: 1, strokes: 5, putts: 2, fairway: .hit, now: t0.addingTimeInterval(600))
        var pad = phone                                  // the iPad has the round after hole 1
        phone.save(hole: 2, strokes: 6, putts: 2, fairway: .left, now: t0.addingTimeInterval(1200))
        phone.save(hole: 3, strokes: 3, putts: 1, fairway: nil, now: t0.addingTimeInterval(1800))
        // Later, on the iPad's old copy, hole 1 is corrected. Its record is now the newest — but it lacks holes 2 and 3.
        pad.save(hole: 1, strokes: 4, putts: 1, fairway: .hit, now: t0.addingTimeInterval(3600))
        let a = GolfData.merged(GolfData(rounds: [phone]), GolfData(rounds: [pad]))
        let b = GolfData.merged(GolfData(rounds: [pad]), GolfData(rounds: [phone]))
        XCTAssertEqual(a, b, "the same on every device, whichever copy comes first")
        let merged = a.rounds[0]
        XCTAssertEqual(merged.hole(1)?.strokes, 4, "the correction holds")
        XCTAssertEqual(merged.hole(2)?.strokes, 6, "holes scored on the iPhone are not lost")
        XCTAssertEqual(merged.hole(3)?.strokes, 3)
        XCTAssertEqual(merged.holesPlayed, 3)
    }

    func testARemovedRoundStaysRemoved() {
        var r = Round(id: "r1", day: "2026-07-01", totalHoles: 9, totalStrokes: 45, now: t0)
        let old = r
        r.meta.deletedAt = t0.addingTimeInterval(60); r.meta.modifiedAt = t0.addingTimeInterval(60)
        let merged = GolfData.merged(GolfData(rounds: [old]), GolfData(rounds: [r]))
        XCTAssertTrue(merged.rounds[0].isRemoved)
        XCTAssertTrue(merged.liveRounds.isEmpty)
        XCTAssertFalse(merged.holdsNothing, "the tombstone is what carries the removal to the other devices")
    }

    func testAnUnreadableRecordIsKeptAsItIs() throws {
        let text = """
        {"format":1,"courses":[],"handicaps":[],"rounds":[{"id":"ok","day":"2026-07-01","totalStrokes":44,"totalHoles":9},
        {"id":"odd","day":20260701,"totalStrokes":"many"}]}
        """
        let d = try JSONDecoder.app.decode(GolfData.self, from: Data(text.utf8))
        XCTAssertEqual(d.rounds.count, 1)
        XCTAssertEqual(d.unreadableRounds.count, 1)
        let again = try JSONDecoder.app.decode(GolfData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(again.unreadableRounds, d.unreadableRounds, "written back untouched")
        XCTAssertEqual(again.rounds.count, 1)
    }

    func testAFileFromANewerVersionIsKnown() throws {
        let d = try JSONDecoder.app.decode(GolfData.self, from: Data(#"{"format":3,"rounds":[]}"#.utf8))
        XCTAssertTrue(d.isFromNewerVersion)
        XCTAssertFalse(GolfData().isFromNewerVersion)
        XCTAssertTrue(GolfData().holdsNothing)
    }

    func testPuttingACopyBackHoldsOnEveryDevice() {
        let copy = sample()
        var now = copy
        now.rounds[0].save(hole: 14, strokes: 9, putts: 3, fairway: nil, now: t0.addingTimeInterval(9_000_000))
        now.courses.append(Course(id: "extra", name: "Added later", now: t0.addingTimeInterval(9_000_000)))
        let stamp = t0.addingTimeInterval(9_500_000)
        let out = DataGuard.restored(copy: copy, current: now, now: stamp)
        XCTAssertEqual(out.removed, 1)
        XCTAssertTrue(out.data.courses.first { $0.id == "extra" }!.isRemoved)
        // Another device still has the unwanted newer round: the restored one wins the merge, hole 14 too.
        let merged = GolfData.merged(now, out.data)
        XCTAssertNil(merged.round(copy.rounds[0].id)?.hole(14)?.strokes)
        XCTAssertNil(merged.course("extra"))
        XCTAssertTrue(DataGuard.bytesHold(try! JSONEncoder.app.encode(out.data), out.data))
    }
}
