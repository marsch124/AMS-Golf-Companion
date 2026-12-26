import XCTest
@testable import GolfCore

// Since 0.5: the holes from OpenStreetMap, the green's edge with front and back, the club's page, and the check of
// a course against the course service. Every answer in here is invented — no test asks the internet.
final class MapHolesTests: XCTestCase {
    private var birchPars: [Int: Int] { Dictionary(uniqueKeysWithValues: MapHoles.Sample.pars.enumerated().map { ($0.offset + 1, $0.element) }) }

    func testTheQuestionNamesAPlaceToAHundredMetres() {
        XCTAssertEqual(MapHoles.question(near: Spot(lat: 58.01234, lon: 15.04567)),
                       "[out:json][timeout:25];(way[\"golf\"=\"hole\"](around:2500,58.012,15.046);way[\"golf\"=\"green\"](around:2500,58.012,15.046););out geom;")
        XCTAssertNil(MapHoles.question(near: Spot(lat: 0, lon: 0)))
    }

    func testTheHolesOfOneCourseArePickedAndLaidOn() throws {
        let answer = try XCTUnwrap(MapHoles.read(MapHoles.Sample.answer()))
        XCTAssertEqual(answer.ways.count, 27, "18 holes of the course and 9 of the short course beside it")
        XCTAssertEqual(answer.greens.count, 27)
        XCTAssertEqual(answer.ways[2].number, 3, "\"Hole 3\" is hole 3")
        guard case .found(let drawn) = MapHoles.pick(answer, pars: birchPars, count: 18, near: MapHoles.Sample.spot) else { return XCTFail("not found") }
        XCTAssertEqual(drawn.map(\.number), Array(1...18))
        XCTAssertTrue(drawn.allSatisfy { $0.greenShape.count == 12 }, "every hole has its green's edge")
        // The middle of the green is the middle of its edge; the tee lies south of it on every hole — also on
        // hole 7, which is drawn the wrong way round.
        for d in drawn {
            XCTAssertTrue(Geo.inside(d.green, d.greenShape))
            XCTAssertLessThan(d.tee.lat, d.green.lat, "hole \(d.number): tee first")
        }
        XCTAssertEqual(drawn[0].bends.count, 1); XCTAssertEqual(drawn[2].bends.count, 0, "a par 3 goes straight")
        // The short course beside it has nine par 3s: its holes are not this course's, and for a course with other
        // pars nothing is placed at all.
        XCTAssertEqual(Geo.metres(drawn[0].tee, drawn[0].green), 340, accuracy: 15)
        let other = Dictionary(uniqueKeysWithValues: (1...18).map { ($0, 6) })
        XCTAssertEqual(MapHoles.pick(answer, pars: other, count: 18, near: MapHoles.Sample.spot), .misfit(fit: 0, of: 18))
        XCTAssertEqual(MapHoles.line(.misfit(fit: 0, of: 18)), "OpenStreetMap has holes drawn here, but their pars do not fit this course's card (0 of 18 fit): nothing was placed.")
        XCTAssertEqual(MapHoles.pick(MapHoles.Answer(), pars: birchPars, count: 18, near: MapHoles.Sample.spot), .none)
        // A nine-hole course of par 3s gets the short course, not the first nine of the big one.
        let short = Dictionary(uniqueKeysWithValues: (1...9).map { ($0, 3) })
        guard case .found(let nine) = MapHoles.pick(answer, pars: short, count: 9, near: MapHoles.Sample.spot) else { return XCTFail("short course not found") }
        XCTAssertEqual(nine.count, 9)
        XCTAssertEqual(Geo.metres(nine[0].tee, nine[0].green), 110, accuracy: 3)

        // Laid onto a course: a hole that is not on the map gets everything; one placed by hand keeps its places.
        var holes = (1...18).map { Hole(number: $0, par: MapHoles.Sample.pars[$0 - 1]) }
        let byHand = Spot(lat: 57.9, lon: 14.9)
        holes[4].tee = byHand; holes[4].green = Spot(lat: 57.901, lon: 14.9)
        // Hole 6 was placed by hand on the very green the map draws: it keeps its places and gets the edge.
        holes[5].tee = drawn[5].tee; holes[5].green = drawn[5].green
        let laid = MapHoles.lay(drawn, on: holes)
        XCTAssertEqual(laid.placed, 16); XCTAssertEqual(laid.kept, 2); XCTAssertEqual(laid.missing, [])
        XCTAssertEqual(laid.holes[4].tee, byHand); XCTAssertTrue(laid.holes[4].greenShape.isEmpty)
        XCTAssertEqual(laid.holes[5].greenShape.count, 12)
        XCTAssertEqual(laid.holes[0].green, drawn[0].green); XCTAssertEqual(laid.holes[0].bends, drawn[0].bends)
        XCTAssertEqual(laid.line, "From OpenStreetMap: 16 of 18 holes placed. 2 were on the map already and stay.")
        XCTAssertEqual(MapHoles.lay(drawn, on: laid.holes).line, "Every hole OpenStreetMap has was on the map already. Nothing was changed.")
        XCTAssertEqual(MapHoles.lay(Array(drawn.prefix(16)), on: (1...18).map { Hole(number: $0) }).line,
                       "From OpenStreetMap: 16 of 18 holes placed. Not found there: holes 17 and 18.")
    }

    /// Not part of a normal run: reads a REAL answer of the map service from a file outside the repository
    /// (`MAP_FILE=/path/answer.json swift test --filter testARealMapAnswerIsRead`) and prints what comes of it.
    func testARealMapAnswerIsRead() throws {
        guard let path = ProcessInfo.processInfo.environment["MAP_FILE"] else { throw XCTSkip("no file named") }
        let answer = try XCTUnwrap(MapHoles.read(Data(contentsOf: URL(fileURLWithPath: path))))
        print("MAP: \(answer.ways.count) holes, \(answer.greens.count) greens drawn")
        // The pars the map itself gives for the first hole of each number stand in for a card …
        var pars: [Int: Int] = [:]
        for w in answer.ways where pars[w.number] == nil { pars[w.number] = w.par }
        var count = (pars.keys.max() ?? 0) > 9 ? 18 : 9
        var near = try XCTUnwrap(answer.ways.first?.points.first)
        // … or, with `COURSE_FILE` naming a real answer of the course service, that course's own pars and place:
        // the two services laid side by side, as the app does it.
        if let other = ProcessInfo.processInfo.environment["COURSE_FILE"] {
            let detail = try CourseSearch.readCourse(Data(contentsOf: URL(fileURLWithPath: other)))
            let filled = try XCTUnwrap(CourseSearch.fill(detail, who: .men) ?? CourseSearch.fill(detail, who: .ladies))
            pars = Dictionary(filled.holes.map { ($0.number, $0.par) }, uniquingKeysWith: { a, _ in a })
            count = filled.holeCount
            near = try XCTUnwrap(filled.spot, "the course service names no place")
            print("MAP: the course service's card: \(count) holes, pars \(filled.holes.map(\.par)), the map's question: \(MapHoles.question(near: near) != nil)")
        }
        switch MapHoles.pick(answer, pars: pars, count: count, near: near) {
        case .found(let drawn):
            print("MAP: found \(drawn.count) of \(count): \(drawn.map(\.number)) · with an edge \(drawn.filter { !$0.greenShape.isEmpty }.count) · bends \(drawn.map(\.bends.count))")
            for d in drawn where !d.greenShape.isEmpty {
                XCTAssertTrue(Geo.inside(d.green, d.greenShape), "hole \(d.number)")
                let ends = GreenEnds.frontBack(here: d.tee, green: d.green, shape: d.greenShape)
                print("MAP: hole \(d.number): \(GreenDistance.line(here: d.tee, green: d.green, accuracy: 5, shape: d.greenShape)) · edge points \(d.greenShape.count)\(ends == nil ? " · NO FRONT/BACK" : "")")
            }
        case let other: print("MAP: \(other)")
        }
    }

    /// The invented answer, changed: its elements are the 18 holes of the course (a way and a green each, from 0)
    /// and then the nine of the short course (from 36).
    /// What the review of the fixes found: a course close beside this one, and this one not drawn whole.
    func testAHoleOfTheCourseBesideIsNeverTaken() throws {
        let here = MapHoles.Sample.spot
        func moved(_ e: [String: Any], lat: Double, lon: Double) -> [String: Any] {
            var out = e
            var g = e["geometry"] as? [[String: Double]] ?? []
            for k in g.indices {
                g[k]["lat"] = (g[k]["lat"] ?? 0) + lat
                g[k]["lon"] = (g[k]["lon"] ?? 0) + lon
            }
            out["geometry"] = g
            return out
        }
        func par(_ e: [String: Any], _ par: Int?) -> [String: Any] {
            var out = e
            var tags = e["tags"] as? [String: String] ?? [:]
            tags["par"] = par.map { "\($0)" }
            out["tags"] = tags
            return out
        }
        // The short course lies 600 metres nearer, right beside holes 7 to 9, and its hole 9 has this course's
        // par. Hole 9 of this course is not drawn: it is not taken from the course beside.
        let close = try sample { all in
            for i in 36..<all.count { all[i] = moved(all[i], lat: 0, lon: -0.0102) }
            all[52] = par(all[52], 4)
            all.removeSubrange(16..<18)
        }
        let first = MapHoles.pick(close, pars: birchPars, count: 18, near: here)
        guard case .found(let a) = first else { return XCTFail("not found: \(MapHoles.line(first) ?? "")") }
        XCTAssertEqual(a.map(\.number), Array(1...8) + Array(10...18))
        XCTAssertEqual(MapHoles.lay(a, on: (1...18).map { Hole(number: $0, par: 4) }).line,
                       "From OpenStreetMap: 17 of 18 holes placed. Not found there: hole 9.")

        // Two courses meet at the clubhouse: the short course's 9th green lies nearer to this course's 10th tee
        // than its own 9th green does. Hole 10 is still this course's, and all 18 are taken.
        let tee10 = Geo.moved(here, east: 460, north: -140)
        let house = try sample { all in
            for i in 36..<all.count { all[i] = moved(all[i], lat: 0, lon: -0.0102) }
            all[52] = par(all[52], 4)
            var g = all[52]["geometry"] as? [[String: Double]] ?? []
            let green = Geo.moved(tee10, east: 104, north: -78)
            if g.count == 2 { g[1] = ["lat": green.lat, "lon": green.lon] }
            all[52]["geometry"] = g
        }
        guard case .found(let h) = MapHoles.pick(house, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(h.map(\.number), Array(1...18))
        XCTAssertLessThan(Geo.metres(h[9].tee, tee10), 5, "hole 10 is this course's own")
        XCTAssertLessThan(Geo.metres(h[8].tee, Geo.moved(here, east: 460, north: -300)), 5, "and so is hole 9")

        // One course alone whose second nine lies three kilometres away: nothing to tell apart, all 18 are taken.
        let apart = try sample { all in
            all.removeSubrange(36...)
            for i in 18..<36 { all[i] = moved(all[i], lat: 0.03, lon: 0) }
        }
        guard case .found(let b) = MapHoles.pick(apart, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(b.count, 18)

        // This course has pars on its first nine only; a whole course two kilometres north has ten pars that
        // happen to fit and eight that do not. The one that does not fit is not taken — and this one still is.
        let other = [4, 5, 3, 4, 4, 3, 5, 4, 4, 4, 4, 4, 5, 5, 4, 5, 4, 5]
        let two = try sample { all in
            all.removeSubrange(36...)
            for i in 0..<36 {
                var copy = moved(all[i], lat: 0.018, lon: 0)
                copy["id"] = 5000 + i
                if i % 2 == 0 { copy = par(copy, other[i / 2]) }
                all.append(copy)
            }
            for i in stride(from: 18, to: 36, by: 2) { all[i] = par(all[i], nil) }
        }
        guard case .found(let c) = MapHoles.pick(two, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(c.count, 18)
        XCTAssertLessThan(Geo.metres(c[0].tee, here), 1000, "the course round the place asked, not the one two kilometres north")

        // A hole with only its tee tapped is not on the map yet: it gets the hole as it is drawn.
        guard case .found(let drawn) = MapHoles.pick(try sample { _ in }, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        var holes = drawn.map { Hole(number: $0.number, par: 4, tee: $0.tee, green: $0.green) }
        holes[0].green = nil
        let laid = MapHoles.lay(drawn, on: holes)
        XCTAssertEqual(laid.placed, 1); XCTAssertEqual(laid.kept, 17)
        XCTAssertEqual(laid.holes[0].green, drawn[0].green)
    }

    private func sample(_ change: (inout [[String: Any]]) -> Void) throws -> MapHoles.Answer {
        var top = try XCTUnwrap(JSONSerialization.jsonObject(with: MapHoles.Sample.answer()) as? [String: Any])
        var elements = try XCTUnwrap(top["elements"] as? [[String: Any]])
        change(&elements)
        top["elements"] = elements
        return try XCTUnwrap(MapHoles.read(JSONSerialization.data(withJSONObject: top)))
    }

    /// What the second reviewer of 0.5 found: a thin map must not lead to the wrong course.
    func testTheRightCourseIsPickedWhenTheMapIsThin() throws {
        func tags(_ e: [String: Any]) -> [String: String] { e["tags"] as? [String: String] ?? [:] }
        func noPar(_ all: inout [[String: Any]], from: Int) {
            for i in from..<all.count where tags(all[i])["golf"] == "hole" { all[i]["tags"] = ["golf": "hole", "ref": tags(all[i])["ref"] ?? ""] }
        }
        let here = MapHoles.Sample.spot
        // The short course beside it has no pars on the map: its holes still are not this course's.
        guard case .found(let a) = MapHoles.pick(try sample { noPar(&$0, from: 36) }, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(a.count, 18); XCTAssertEqual(Geo.metres(a[0].tee, a[0].green), 340, accuracy: 15)
        // Hole 1 of the course is not drawn, the short course's hole 1 is: holes 2 to 18 are placed, and hole 1
        // is not taken from the neighbour.
        guard case .found(let b) = MapHoles.pick(try sample { $0.removeSubrange(0..<2) }, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(b.map(\.number), Array(2...18))
        // Two courses and no par anywhere on the map: nothing can be told, so nothing is placed.
        XCTAssertEqual(MapHoles.pick(try sample { noPar(&$0, from: 0) }, pars: birchPars, count: 18, near: here), .unsure)
        XCTAssertEqual(MapHoles.line(.unsure), "OpenStreetMap has more than one course drawn here, and too few pars to tell which is this one: nothing was placed.")
        // One course alone, without pars, is placed as it is drawn.
        guard case .found(let c) = MapHoles.pick(try sample { $0.removeSubrange(36...); noPar(&$0, from: 0) }, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(c.count, 18)
        // A hole drawn with nine points between tee and green keeps six, spread along it: the last near the green.
        let wiggly = try sample { all in
            let g = all[0]["geometry"] as? [[String: Double]] ?? []
            guard let tee = g.first, let green = g.last, let a = tee["lat"], let b = green["lat"], let lon = tee["lon"] else { return }
            var points: [[String: Double]] = [tee]
            for k in 1...9 {
                let lat: Double = a + (b - a) * Double(k) / 10
                points.append(["lat": lat, "lon": lon])
            }
            points.append(green)
            all[0]["geometry"] = points
        }
        guard case .found(let d) = MapHoles.pick(wiggly, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        XCTAssertEqual(d[0].bends.count, 6)
        XCTAssertGreaterThan(Geo.metres(d[0].tee, d[0].bends[5]), 250, "the last bend lies near the green")
        // The service gave up half-way: that is "busy", and its half list is not read as the answer.
        let gaveUp = Data(#"{"elements": [], "remark": "runtime error: Query timed out in \"query\" at line 1 after 26 seconds."}"#.utf8)
        XCTAssertTrue(MapHoles.gaveUp(gaveUp)); XCTAssertNil(MapHoles.read(gaveUp))
        XCTAssertFalse(MapHoles.gaveUp(MapHoles.Sample.answer()))
        // Holes placed by hand on the very greens the map draws: only the edges come, and the line says so.
        guard case .found(let drawn) = MapHoles.pick(try sample { _ in }, pars: birchPars, count: 18, near: here) else { return XCTFail("not found") }
        let byHand = drawn.map { Hole(number: $0.number, par: 4, tee: $0.tee, green: $0.green) }
        let laid = MapHoles.lay(drawn, on: byHand)
        XCTAssertEqual(laid.placed, 0); XCTAssertEqual(laid.edged, 18); XCTAssertTrue(laid.changed)
        XCTAssertEqual(laid.line, "The holes were on the map already and stay where they are. 18 greens got their edge from OpenStreetMap, for front and back.")
        XCTAssertFalse(MapHoles.lay(drawn, on: laid.holes).changed)
    }

    func testAnAnswerThatIsNotOneIsNotRead() {
        XCTAssertNil(MapHoles.read(Data("<html>busy</html>".utf8)))
        XCTAssertNil(MapHoles.read(Data(#"{"remark": "runtime error"}"#.utf8)))
        // Nothing unreasonable gets through: a hole of three kilometres, a hole 40, a "green" as big as a field,
        // a way without places, a place that is none.
        let odd = #"""
        {"elements": [
          {"type": "way", "tags": {"golf": "hole", "ref": "1"}, "geometry": [{"lat": 58.0, "lon": 15.0}, {"lat": 58.03, "lon": 15.0}]},
          {"type": "way", "tags": {"golf": "hole", "ref": "40"}, "geometry": [{"lat": 58.0, "lon": 15.0}, {"lat": 58.002, "lon": 15.0}]},
          {"type": "way", "tags": {"golf": "hole", "ref": "2"}},
          {"type": "way", "tags": {"golf": "hole", "ref": "3"}, "geometry": [{"lat": true, "lon": 15.0}, {"lat": 958.0, "lon": 15.0}]},
          {"type": "way", "tags": {"golf": "green"}, "geometry": [{"lat": 58.0, "lon": 15.0}, {"lat": 58.01, "lon": 15.0}, {"lat": 58.01, "lon": 15.01}, {"lat": 58.0, "lon": 15.0}]},
          {"type": "node", "tags": {"golf": "hole", "ref": "4"}, "lat": 58.0, "lon": 15.0},
          {"type": "way", "tags": {"golf": "hole", "ref": "5", "par": "9"}, "geometry": [{"lat": 58.0, "lon": 15.0}, {"lat": 58.002, "lon": 15.0}]}
        ]}
        """#
        let read = MapHoles.read(Data(odd.utf8))
        XCTAssertEqual(read?.ways.map(\.number), [5]); XCTAssertEqual(read?.ways.first?.par, 0, "a par of 9 is no par")
        XCTAssertEqual(read?.greens.count, 0)
    }

    func testFrontAndBackOfTheGreen() {
        let green = Spot(lat: 58.0, lon: 15.0)
        // A round green of 10 metres' radius, and the player 150 metres south of its middle.
        let edge = (0..<24).map { i -> Spot in
            let a = Double(i) / 24 * 2 * .pi
            return Geo.moved(green, east: 10 * cos(a), north: 10 * sin(a))
        }
        let here = Geo.moved(green, east: 0, north: -150)
        let ends = GreenEnds.frontBack(here: here, green: green, shape: edge)
        XCTAssertEqual(ends?.front ?? 0, 140, accuracy: 0.5); XCTAssertEqual(ends?.back ?? 0, 160, accuracy: 0.5)
        XCTAssertEqual(GreenDistance.line(here: here, green: green, accuracy: 5, shape: edge), "Front 140 · Middle 150 · Back 160 m")
        // Without the edge, with a rough position, or standing on the green: the middle only, as before.
        XCTAssertEqual(GreenDistance.line(here: here, green: green, accuracy: 5), "150 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: here, green: green, accuracy: 40, shape: edge), "About 150 m to the middle of the green")
        XCTAssertEqual(GreenDistance.line(here: Geo.moved(green, east: 3, north: 0), green: green, accuracy: 5, shape: edge), "3 m to the middle of the green")
        XCTAssertTrue(Geo.inside(green, edge)); XCTAssertFalse(Geo.inside(here, edge))
        XCTAssertEqual(Geo.metres(Geo.middle(of: edge) ?? here, green), 0, accuracy: 0.1)
        XCTAssertNil(Geo.middle(of: [green, here]))
        // The edge belongs to the green: a hole whose green was moved off it shows the middle only.
        var hole = Hole(number: 1, par: 4, tee: here, green: green, greenShape: edge)
        XCTAssertEqual(HoleLine(hole)?.greenShape.count, 24)
        hole.green = Geo.moved(green, east: 60, north: 0)
        XCTAssertEqual(HoleLine(hole)?.greenShape.count, 0)
        // Stored and read back; a hole without an edge is written as before.
        hole.green = green
        XCTAssertEqual(try JSONDecoder.app.decode(Hole.self, from: JSONEncoder.app.encode(hole)), hole)
        XCTAssertFalse(String(decoding: (try? JSONEncoder.app.encode(Hole(number: 2, par: 4))) ?? Data(), as: UTF8.self).contains("greenShape"))
    }

    func testAClubsPageIsAWebAddressOrNothing() throws {
        XCTAssertEqual(CourseSearch.page(" https://www.birchhill.example/card "), "https://www.birchhill.example/card")
        XCTAssertEqual(CourseSearch.page("www.birchhill.example"), "https://www.birchhill.example")
        XCTAssertEqual(CourseSearch.page("http://birchhill.example"), "http://birchhill.example")
        for bad in ["", "birchhill", "ftp://birchhill.example", "javascript:alert(1)", "https://user:word@birchhill.example", "https://birch hill.example",
                    "tel:+4612345", "https://", "file:///etc/hosts", String(repeating: "a", count: 300) + ".example"] {
            XCTAssertNil(CourseSearch.page(bad), bad)
        }
        XCTAssertEqual(CourseSearch.pageHost("https://www.birchhill.example/card"), "birchhill.example")
        // A search line brings the page and the place; a course without them has none.
        let found = try CourseSearch.readSearch(CourseSearch.Sample.search("birch"))
        XCTAssertEqual(found[0].page, "https://www.birchhill.example/"); XCTAssertEqual(found[0].spot, Spot(lat: 58.0, lon: 15.0))
        XCTAssertEqual(found[1].page, ""); XCTAssertNil(found[1].spot)
        // Stored with the course and read back; a course without them is written as before.
        var course = Course(name: "Invented", holeCount: 9)
        XCTAssertFalse(String(decoding: try JSONEncoder.app.encode(course), as: UTF8.self).contains("clubPage"))
        course.clubPage = "https://www.birchhill.example/"; course.serviceID = "b1rchh1l"; course.spot = Spot(lat: 58.0, lon: 15.0)
        XCTAssertEqual(try JSONDecoder.app.decode(Course.self, from: JSONEncoder.app.encode(course)), course)
    }

    func testACourseIsCheckedAgainstTheService() throws {
        let d = try CourseSearch.readCourse(XCTUnwrap(CourseSearch.Sample.course("b1rchh1l")))
        var theirs = try XCTUnwrap(CourseSearch.fill(d, who: .men))
        theirs.page = "https://www.birchhill.example/"
        // The course as it came from the service: nothing differs but the page it does not have yet.
        var mine = Course(name: theirs.name, holeCount: 18, tees: theirs.tees, holes: theirs.holes)
        XCTAssertEqual(CourseCheck.compare(mine, with: theirs).changes.map(\.id), ["page"])
        mine.clubPage = theirs.page
        XCTAssertEqual(CourseCheck.compare(mine, with: theirs).headline, "Nothing differs: every number the service has is the same as here.")
        // Then: an old slope table here, another par on hole 3, one hole shorter, no nine ratings, a tee renamed,
        // a tee the service does not have — and the service's third tee is not here at all.
        let white = mine.tees[0].id, yellow = mine.tees[1].id
        mine.tees[0].courseRating = 71.9; mine.tees[0].slope = 131
        mine.tees[0].courseRating9 = nil; mine.tees[0].slope9 = nil
        mine.tees[1].name = "Gul"
        mine.tees.remove(at: 2)
        mine.tees.append(Tee(id: "mine-only", name: "Orange", courseRating: 60.0, slope: 100))
        mine.holes[2].par = 4
        mine.holes[3].lengths[white] = 370
        let report = CourseCheck.compare(mine, with: theirs)
        let n = CourseCheck.number
        XCTAssertEqual(report.changes.map(\.text), [
            "Par: hole 3 from 4 to 3",
            "White: course rating and slope \(n(71.9)) / 131 → \(n(72.3)) / 133",
            "White, holes 1–9: rating and slope none → \(n(36.0)) / 131",
            "White: metres, hole 4 from 370 to 385",
            "A tee that is not here: Red (4995 m)",
        ])
        XCTAssertEqual(report.changes.map(\.fillsGap), [false, false, true, false, false])
        XCTAssertEqual(report.notThere, ["Orange"], "\"Gul\" is the service's Yellow: the same rating and slope")
        XCTAssertEqual(report.headline, "5 things differ. Switch on what you want to take.")
        // Taking two of them changes those two and nothing else; the course remembers its id at the service.
        let taken = CourseCheck.take(["par", "rating-\(white)"], of: theirs, into: mine)
        XCTAssertEqual(taken.holes[2].par, 3); XCTAssertEqual(taken.tees[0].courseRating, 72.3); XCTAssertEqual(taken.tees[0].slope, 133)
        XCTAssertNil(taken.tees[0].courseRating9); XCTAssertEqual(taken.holes[3].lengths[white], 370); XCTAssertEqual(taken.tees.count, 3)
        XCTAssertEqual(taken.serviceID, "b1rchh1l"); XCTAssertEqual(taken.spot, Spot(lat: 58.0, lon: 15.0))
        XCTAssertEqual(taken.tees[1].name, "Gul", "his own name for a tee stays")
        // Taking everything: the numbers are the service's, the new tee has its metres, his own tee is still there.
        let all = CourseCheck.take(Set(report.changes.map(\.id)), of: theirs, into: mine)
        XCTAssertEqual(all.tees.map(\.name), ["White", "Gul", "Orange", "Red"])
        XCTAssertEqual(all.holes[0].lengths[all.tees[3].id], 285)
        XCTAssertEqual(all.holes[3].lengths[white], 385); XCTAssertEqual(all.tees[0].lengthMetres, 5985)
        XCTAssertEqual(all.holes[0].lengths[yellow], 320)
        XCTAssertEqual(CourseCheck.compare(all, with: theirs).changes.count, 0)
        XCTAssertEqual(CourseCheck.sentence(taken: 2), "Taken from golfcourseapi.com: 2 changes. Check them, then press Save.")
        XCTAssertEqual(CourseCheck.sentence(taken: 0), "Nothing was taken from golfcourseapi.com.")
        // Men's or ladies': the list that has the course's own tees in it.
        XCTAssertEqual(CourseCheck.side(of: d, for: mine), .men)
        let ladies = try XCTUnwrap(CourseSearch.fill(d, who: .ladies))
        XCTAssertEqual(CourseCheck.side(of: d, for: Course(name: "L", holeCount: 18, tees: ladies.tees, holes: ladies.holes)), .ladies)
        // A course of nine holes cannot be laid beside one of eighteen.
        XCTAssertEqual(CourseCheck.compare(Course(name: "Nine", holeCount: 9), with: theirs).changes.count, 0)
        XCTAssertEqual(CourseCheck.take(["par"], of: theirs, into: Course(name: "Nine", holeCount: 9)).holes.count, 0)
        // A look that takes nothing leaves no trace: the course does not remember a course of the service that
        // may be the wrong one — nor one with another number of holes.
        let looked = CourseCheck.take([], of: theirs, into: mine)
        XCTAssertEqual(looked.serviceID, mine.serviceID); XCTAssertEqual(looked.spot, mine.spot); XCTAssertEqual(looked, mine)
        XCTAssertEqual(CourseCheck.take(["par"], of: theirs, into: Course(name: "Nine", holeCount: 9)).serviceID, "")
    }
}
