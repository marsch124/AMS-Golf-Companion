import XCTest
@testable import GolfCore

// 0.3: where a hole lies on the map, the distance to the green, "picked up", a note per hole. All values invented.
final class HolePlacesTests: XCTestCase {
    private let tee = Spot(lat: 60.0, lon: 10.0)

    func testMetresAndDirectionBetweenTwoPlaces() {
        // One hundredth of a degree north is 1 112 m; east of it at 60° north half of that.
        XCTAssertEqual(Geo.metres(tee, Spot(lat: 60.01, lon: 10.0)), 1112, accuracy: 1)
        XCTAssertEqual(Geo.metres(tee, Spot(lat: 60.0, lon: 10.01)), 556, accuracy: 1)
        XCTAssertEqual(Geo.bearing(tee, Spot(lat: 60.01, lon: 10.0)), 0, accuracy: 0.01)
        XCTAssertEqual(Geo.bearing(tee, Spot(lat: 60.0, lon: 10.01)), 90, accuracy: 0.01)
        XCTAssertEqual(Geo.bearing(tee, Spot(lat: 59.99, lon: 10.0)), 180, accuracy: 0.01)
        XCTAssertEqual(Geo.text(metres: 147.6), "148 m")
    }

    func testAHoleNeedsTeeAndGreenAndPutsItsBendsInPlayingOrder() {
        var hole = Hole(number: 1, par: 4)
        XCTAssertNil(HoleLine(hole))
        hole.tee = tee
        XCTAssertNil(HoleLine(hole), "a tee alone is no line")
        hole.green = Geo.moved(tee, east: 0, north: 300)
        // Tapped far bend first, near bend second.
        let far = Geo.moved(tee, east: 30, north: 220), near = Geo.moved(tee, east: -20, north: 90)
        hole.bends = [far, near]
        let line = try! XCTUnwrap(HoleLine(hole))
        XCTAssertEqual(line.points, [tee, near, far, hole.green!])
        XCTAssertGreaterThan(line.metres, 300)
        XCTAssertLessThan(line.metres, 330)
    }

    func testTheCameraShowsTheWholeHoleBothWays() {
        // 300 m due east.
        let hole = Hole(number: 1, par: 4, tee: tee, green: Geo.moved(tee, east: 300, north: 0))
        let line = try! XCTUnwrap(HoleLine(hole))
        // The card: tee left, green right — east at the right means north at the top.
        let side = line.camera(.sideways, aspect: 2.2)
        XCTAssertEqual(Geo.turn(side.heading + 180), 180, accuracy: 0.1)      // 0, give or take, without the jump at 360
        XCTAssertEqual(Geo.metres(side.centre, Geo.moved(tee, east: 150, north: 0)), 0, accuracy: 1)
        // The picture is 300 ÷ 0.78 = 385 m wide, so 175 m high.
        XCTAssertEqual(side.distance * HoleLine.groundPerDistance * 2.2, 300 / 0.78, accuracy: 1)
        // The whole screen: tee at the bottom — east at the top.
        let up = line.camera(.up, aspect: 0.5)
        XCTAssertEqual(up.heading, 90, accuracy: 0.1)
        XCTAssertEqual(up.distance * HoleLine.groundPerDistance, 300 / 0.78, accuracy: 1)
        // A short hole on a very wide card still shows 90 m across.
        let short = try! XCTUnwrap(HoleLine(Hole(number: 2, par: 3, tee: tee, green: Geo.moved(tee, east: 100, north: 0))))
        XCTAssertEqual(short.camera(.sideways, aspect: 4).distance * HoleLine.groundPerDistance, 90, accuracy: 0.5)
    }

    /// Strokes given after the pick-up (a handicap typed later, or on another device) must not turn it into points.
    func testAPickedUpHoleNeverEarnsAPoint() {
        let course = GolfData.sample().courses[0]
        var round = RoundMaker.start(course: course, tee: course.tees[0], part: .first9, handicap: nil)!
        let n = round.holes[0].number, par = round.holes[0].par
        round.save(hole: n, strokes: 3, putts: nil, fairway: nil, pickedUp: true)
        XCTAssertEqual(round.holes[0].strokes, par + 2, "no strokes on the round yet")
        round.save(hole: round.holes[1].number, strokes: 5, putts: 2, fairway: nil)
        XCTAssertEqual(round.holesWithPutts, 1, "putts a hole divides by the holes that have putts")
        XCTAssertEqual(round.holesPlayed, 2)
        // The handicap is typed afterwards: every hole gets strokes.
        var given = round
        given.give(handicap: 36, course: course)
        let got = given.holes[0].received
        XCTAssertGreaterThan(got, 0)
        XCTAssertEqual(given.holes[0].strokes, par + 2 + got)
        XCTAssertEqual(given.holes[0].points, 0)
        XCTAssertEqual(given.holes[1].strokes, 5, "a hole played out keeps its strokes")
        // One device gave the strokes, the other picked up afterwards without them: together it still counts afresh.
        var other = round
        other.save(hole: n, strokes: 9, putts: nil, fairway: nil, pickedUp: true, now: Date().addingTimeInterval(60))
        let both = Round.combined(given, other)
        XCTAssertEqual(both.holes[0].received, got)
        XCTAssertEqual(both.holes[0].strokes, par + 2 + got)
        XCTAssertEqual(both.holes[0].points, 0)
    }

    func testPickedUpWritesTheStrokesThatGiveNoPoints() {
        let course = GolfData.sample().courses[0]
        var round = RoundMaker.start(course: course, tee: course.tees[0], part: .first9, handicap: 18.4)!
        let first = round.holes[0]
        round.save(hole: first.number, strokes: 3, putts: nil, fairway: nil, pickedUp: true)
        let saved = round.holes[0]
        XCTAssertTrue(saved.pickedUp)
        XCTAssertEqual(saved.strokes, first.par + 2 + first.received)
        XCTAssertEqual(saved.points, 0)
        // Played out after all: the mark goes.
        round.save(hole: first.number, strokes: 5, putts: 2, fairway: .hit)
        XCTAssertFalse(round.holes[0].pickedUp)
        XCTAssertEqual(round.holes[0].strokes, 5)
        // Without strokes received it is par + 2, and never more than the app's 15.
        XCTAssertEqual(PickedUp.strokes(par: 4, received: 0), 6)
        XCTAssertEqual(PickedUp.strokes(par: 6, received: 9), 15)
    }

    func testPickedUpTravelsBetweenTwoDevices() {
        let course = GolfData.sample().courses[0]
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var mine = RoundMaker.start(course: course, tee: course.tees[0], part: .first9, handicap: 18.4, now: start)!
        var theirs = mine
        mine.save(hole: 1, strokes: 5, putts: 2, fairway: .hit, now: start.addingTimeInterval(60))
        theirs.save(hole: 1, strokes: 1, putts: nil, fairway: nil, pickedUp: true, now: start.addingTimeInterval(120))
        let both = Round.combined(mine, theirs)
        XCTAssertTrue(both.hole(1)!.pickedUp)
        XCTAssertEqual(both.hole(1)!.points, 0)
    }

    func testAFileFromBeforeReadsAndANewOneKeepsPlacesNoteAndPickedUp() throws {
        // As 0.2 wrote a hole and a round's hole: no place, no note, no "picked up".
        let old = try JSONDecoder.app.decode(Hole.self, from: Data(#"{"number":3,"par":4,"index":7,"lengths":{"y":310}}"#.utf8))
        XCTAssertNil(old.tee); XCTAssertEqual(old.bends, []); XCTAssertEqual(old.note, "")
        XCTAssertFalse(try JSONDecoder.app.decode(RoundHole.self, from: Data(#"{"number":3,"par":4,"strokes":5}"#.utf8)).pickedUp)
        // A hole without anything new is written exactly as before.
        let plain = String(decoding: try JSONEncoder.app.encode(old), as: UTF8.self)
        XCTAssertFalse(plain.contains("tee")); XCTAssertFalse(plain.contains("note")); XCTAssertFalse(plain.contains("bends"))
        var hole = old
        hole.tee = tee; hole.green = Spot(lat: 60.002, lon: 10.001); hole.bends = [Spot(lat: 60.001, lon: 10.0)]; hole.note = "Left of the bunker."
        XCTAssertEqual(try JSONDecoder.app.decode(Hole.self, from: JSONEncoder.app.encode(hole)), hole)
        let picked = RoundHole(number: 3, par: 4, strokes: 7, pickedUp: true)
        XCTAssertEqual(try JSONDecoder.app.decode(RoundHole.self, from: JSONEncoder.app.encode(picked)), picked)
        // New stored fields: the format went up, so an app from before says "needs update" and never writes over it.
        XCTAssertEqual(GolfData.currentFormat, 2)
        XCTAssertFalse(Spot(lat: 0, lon: 0).isValid); XCTAssertFalse(Spot(lat: 95, lon: 10).isValid)
    }

    func testTheSampleCourseHasEveryHoleOnTheMap() {
        let birch = GolfData.sample().courses[0]
        XCTAssertEqual(birch.holesPlaced, 18)
        XCTAssertEqual(birch.placedLine, "On the map: 18 of 18 holes")
        XCTAssertEqual(birch.creditLine, "Tee and green: © OpenStreetMap contributors")
        XCTAssertNil(GolfData.sample().courses[1].placedLine)
        XCTAssertFalse(birch.hole(14)!.note.isEmpty)
    }

    func testTheDistanceLineSaysMetresToTheMiddleOfTheGreen() {
        let green = Geo.moved(tee, east: 0, north: 148)
        XCTAssertEqual(GreenDistance.line(here: tee, green: green), "148 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: tee, green: green, accuracy: 8), "148 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: tee, green: green, accuracy: 45), "About 150 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: tee, green: green, accuracy: 15), "148 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: tee, green: green, accuracy: 16), "About 150 m to the middle of the green")
        // Rougher than 100 m is no position at all: the screen goes on finding.
        XCTAssertTrue(GreenDistance.usable(accuracy: 100))
        XCTAssertFalse(GreenDistance.usable(accuracy: 101))
        XCTAssertFalse(GreenDistance.usable(accuracy: -1))
        XCTAssertEqual(GreenDistance.line(here: tee, green: Geo.moved(tee, east: 0, north: 2400)), "You are not at this hole")
    }
}
