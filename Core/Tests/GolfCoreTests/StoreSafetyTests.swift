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

    /// An update from an older version loses nothing: every value of a file written by 0.1 to 0.4 is still in
    /// what 0.5 writes back. The first half uses an invented file; the second reads a real one from outside the
    /// repository when `GOLF_FILE` names it (skipped otherwise) and prints counts only.
    func testAnOlderFileKeepsEverything() throws {
        func lost(_ old: Any, _ new: Any?, _ path: String) -> [String] {
            if let o = old as? [String: Any] {
                guard let n = new as? [String: Any] else { return [path] }
                return o.flatMap { key, value in path.isEmpty && key == "format" ? [] : lost(value, n[key], path + "/" + key) }
            }
            if let o = old as? [Any] {
                guard let n = new as? [Any], n.count == o.count else { return [path + " (count)"] }
                return zip(o, n).enumerated().flatMap { i, pair in lost(pair.0, pair.1, path + "[\(i)]") }
            }
            if let o = old as? NSNumber, let n = new as? NSNumber { return abs(o.doubleValue - n.doubleValue) < 1e-9 ? [] : [path] }
            if let o = old as? String, let n = new as? String { return o == n ? [] : [path] }
            return old is NSNull && (new == nil || new is NSNull) ? [] : [path]
        }
        func check(_ raw: Data, _ what: String) throws {
            let d = try JSONDecoder.app.decode(GolfData.self, from: raw)
            let back = try JSONEncoder.app.encode(d)
            let gone = lost(try JSONSerialization.jsonObject(with: raw), try JSONSerialization.jsonObject(with: back), "")
            XCTAssertEqual(gone, [], what)
            print("OLDER FILE (\(what)): \(d.courses.count) courses, \(d.rounds.count) rounds, lost \(gone.count)")
        }
        let old = #"""
        {"format":2,"courses":[{"id":"c1","name":"Birch Hill","place":"Lakeside","holeCount":9,"layoutCredit":"A file",
          "tees":[{"id":"t1","name":"Yellow","courseRating":34.9,"slope":124,"courseRating9":34.9,"slope9":124,"lengthMetres":2700}],
          "holes":[{"number":1,"par":4,"index":3,"lengths":{"t1":310},"tee":{"lat":58.0,"lon":15.0},"green":{"lat":58.002,"lon":15.0},
                    "bends":[{"lat":58.001,"lon":15.001}],"note":"Aim left."},
                   {"number":2,"par":3,"index":9,"lengths":{"t1":140}}]}],
         "handicaps":[],"rounds":[]}
        """#
        try check(Data(old.utf8), "invented, format 2")
        guard let path = ProcessInfo.processInfo.environment["GOLF_FILE"] else { return }
        try check(Data(contentsOf: URL(fileURLWithPath: path)), "a real file")
    }

    /// Starting 0.5 alone must not shut out a device still on 0.4: the file keeps the older format number until
    /// something 0.5 added is saved in it.
    func testTheFileKeepsTheOlderFormatUntilSomethingNewerIsSaved() throws {
        func written(_ d: GolfData) throws -> Int { try JSONDecoder.app.decode(GolfData.self, from: JSONEncoder.app.encode(d)).format }
        var d = GolfData(courses: [Course(name: "Birch Hill", holes: [Hole(number: 1, par: 4, tee: Spot(lat: 58.0, lon: 15.0), green: Spot(lat: 58.002, lon: 15.0))])])
        XCTAssertEqual(try written(GolfData()), GolfData.baseFormat)
        XCTAssertEqual(try written(d), 2, "holes placed by hand are what 0.3 and 0.4 know")
        d.courses[0].clubPage = "https://www.birchhill.example/"
        XCTAssertEqual(try written(d), 3)
        d.courses[0].clubPage = ""; d.courses[0].holes[0].greenShape = [Spot(lat: 58.002, lon: 15.0), Spot(lat: 58.0021, lon: 15.0), Spot(lat: 58.002, lon: 15.0001)]
        XCTAssertEqual(try written(d), 3)
        // A file read as format 1 or 3 is never written lower than it was, and a merge takes the higher.
        let old = try JSONDecoder.app.decode(GolfData.self, from: Data(#"{"format":1,"courses":[],"handicaps":[],"rounds":[]}"#.utf8))
        XCTAssertEqual(try written(old), 2)
        let newer = try JSONDecoder.app.decode(GolfData.self, from: Data(#"{"format":3,"courses":[],"handicaps":[],"rounds":[]}"#.utf8))
        XCTAssertEqual(try written(GolfData.merged(old, newer)), 3)
        XCTAssertFalse(newer.isFromNewerVersion)
    }

    func testAFileFromANewerVersionIsKnown() throws {
        let d = try JSONDecoder.app.decode(GolfData.self, from: Data(#"{"format":\#(GolfData.currentFormat + 1),"rounds":[]}"#.utf8))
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
