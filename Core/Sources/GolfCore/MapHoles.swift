import Foundation

// Where the holes of a course lie, from OpenStreetMap (since 0.5). The app asks the map's own question service
// ("Overpass") for every golf hole and green drawn near a place, picks the holes that belong to the course, and
// lays them onto it: the tee, the bends, the green and the green's edge — instead of tapping 18 holes by hand.
// Everything here is pure. What the service answers is read tolerantly and nothing unreasonable gets through.
// 🚨 The examples in here are invented, like everything in this repository.

public enum MapHoles {
    /// Who the places came from: shown under a hole's picture and on the course page.
    public static let credit = "OpenStreetMap contributors"
    public static let service = "OpenStreetMap"
    public static let host = "overpass-api.de"
    public static let address = "https://overpass-api.de/api/interpreter"
    /// Metres round the asked place that are looked at.
    public static let around = 2500

    // MARK: The question

    /// The question for the map service: every drawn golf hole and green within `around` metres of a place.
    /// The place is said to about a hundred metres — it is a course's place, never the player's.
    public static func question(near p: Spot) -> String? {
        guard p.isValid else { return nil }
        let at = String(format: "%.3f,%.3f", locale: Locale(identifier: "en_US_POSIX"), p.lat, p.lon)
        return "[out:json][timeout:25];(way[\"golf\"=\"hole\"](around:\(around),\(at));way[\"golf\"=\"green\"](around:\(around),\(at)););out geom;"
    }

    // MARK: What the service answers

    /// One hole as it is drawn: its number, the par the map gives (0 = none), and its way from tee to green.
    public struct Way: Equatable, Sendable {
        public var number: Int
        public var par: Int
        public var points: [Spot]
        public init(number: Int, par: Int = 0, points: [Spot]) { self.number = number; self.par = par; self.points = points }
    }
    public struct Answer: Equatable, Sendable {
        public var ways: [Way]
        /// Each green's edge, point by point round it (the first point is not repeated at the end).
        public var greens: [[Spot]]
        public init(ways: [Way] = [], greens: [[Spot]] = []) { self.ways = ways; self.greens = greens }
    }

    /// At most this many holes and greens are taken from one answer, and this many points of one green's edge.
    static let most = 400, edgePoints = 40

    /// Reads an answer: `{"elements": [{"type": "way", "tags": {…}, "geometry": [{"lat", "lon"}, …]}, …]}`.
    /// nil when it is not an answer of the map service at all — or when the service gave up half-way (`gaveUp`):
    /// what it found until then is not taken for the whole answer.
    public static func read(_ raw: Data) -> Answer? {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], let list = top["elements"] as? [Any],
              !said(top["remark"]) else { return nil }
        var out = Answer()
        for any in list {
            guard let e = any as? [String: Any], e["type"] as? String == "way", let tags = e["tags"] as? [String: Any],
                  let kind = tags["golf"] as? String else { continue }
            let points: [Spot] = ((e["geometry"] as? [Any]) ?? []).prefix(200).compactMap { p in
                guard let p = p as? [String: Any], let lat = number(p["lat"]), let lon = number(p["lon"]) else { return nil }
                let s = Spot(lat: lat, lon: lon)
                return s.isValid ? s : nil
            }
            if kind == "hole", out.ways.count < most {
                // "7", "Hole 7", or the name "Hoyo 7": the first number in it.
                guard let n = firstNumber(tags["ref"]) ?? firstNumber(tags["name"]), (1...18).contains(n), points.count >= 2 else { continue }
                let metres = zip(points, points.dropFirst()).reduce(0) { $0 + Geo.metres($1.0, $1.1) }
                // A hole is between a chip and a very long par 5.
                guard (30...900).contains(metres) else { continue }
                let par = firstNumber(tags["par"]) ?? 0
                out.ways.append(Way(number: n, par: Course.pars.contains(par) ? par : 0, points: points))
            } else if kind == "green", out.greens.count < most {
                // A closed line: its last point is its first again.
                guard points.count >= 4, let first = points.first, points.last == first else { continue }
                var edge = Array(points.dropLast())
                // A green is not a hundred metres across: anything bigger is something else.
                guard edge.allSatisfy({ Geo.metres($0, first) <= 150 }) else { continue }
                if edge.count > edgePoints {
                    // Thinned evenly: the shape stays, the file stays small.
                    let step = Double(edge.count) / Double(edgePoints)
                    edge = (0..<edgePoints).map { edge[Int(Double($0) * step)] }
                }
                out.greens.append(edge)
            }
        }
        return out
    }

    private static func number(_ any: Any?) -> Double? {
        guard let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        let d = n.doubleValue
        return d.isFinite ? d : nil
    }
    /// The first whole number in a text ("Hole 7" → 7); a number given as a number is taken too.
    private static func firstNumber(_ any: Any?) -> Int? {
        if let d = number(any) { return d == d.rounded() && abs(d) < 1000 ? Int(d) : nil }
        guard let s = any as? String else { return nil }
        var digits = ""
        for ch in s.unicodeScalars {
            if ("0"..."9").contains(ch) { digits.unicodeScalars.append(ch); if digits.count > 3 { return nil } }
            else if !digits.isEmpty { break }
        }
        return Int(digits)
    }

    /// The service answers "200, here is the list" also when it ran out of time or room — with an empty or a
    /// half list and a `remark` saying so. That is "busy, try again", never "nothing is drawn here".
    public static func gaveUp(_ raw: Data) -> Bool {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], top["elements"] is [Any] else { return false }
        return said(top["remark"])
    }
    private static func said(_ remark: Any?) -> Bool {
        guard let text = remark as? String else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: Which holes are this course's

    /// One hole ready to be laid onto a course.
    public struct Drawn: Equatable, Sendable {
        public var number: Int
        public var tee: Spot
        public var green: Spot
        public var bends: [Spot]
        public var greenShape: [Spot]
    }

    public enum Outcome: Equatable, Sendable {
        /// No hole is drawn near the place.
        case none
        /// Holes are drawn, but their pars do not fit this course's card: `fit` of `of` do. Nothing is placed.
        case misfit(fit: Int, of: Int)
        /// More than one course is drawn here, and the map has too few pars to tell which is this one. Nothing is placed.
        case unsure
        case found([Drawn])
    }

    /// A drawn hole with its green's edge found, the way turned tee-first.
    private struct Lined { var way: Way; var shape: [Spot] }

    /// The longest way from one hole's green to the next hole's tee that still counts as the same course; how far
    /// the middle of a green's edge may lie from where the hole's way ends and still be that hole's own green;
    /// and the most bends one hole keeps.
    static let farthestHop = 700.0, ownGreen = 40.0, mostBends = 6

    /// Picks the holes of one course out of everything drawn near a place.
    /// One hole of each number: they are the course. Where two courses lie side by side (two holes numbered 1),
    /// the holes are followed round — from every hole drawn, forwards and backwards: the next hole is the one
    /// whose tee lies nearest to the green before (a par that is not the card's counts as 300 metres more;
    /// farther than 700 metres is another course) — and never a hole that for sure follows another hole than the
    /// round's own. Of all the rounds this gives, the one with the most pars equal to the course's card is taken
    /// — and only when they do fit: at most one in six may differ (a card changes, a map lags). With two courses
    /// side by side and pars on fewer than half the holes, nothing can be told and nothing is placed; and a hole
    /// whose par is not the card's is then left out.
    /// - `pars`: the course's par by hole number (0 = not typed).
    public static func pick(_ answer: Answer, pars: [Int: Int], count: Int, near: Spot) -> Outcome {
        let lined = answer.ways.filter { $0.number <= count }.map { line($0, answer.greens) }
        guard !lined.isEmpty else { return .none }
        var byNumber: [Int: [Int]] = [:]
        for (i, l) in lined.enumerated() { byNumber[l.way.number, default: []].append(i) }
        let severalCourses = byNumber.values.contains { $0.count > 1 }

        /// true = its par is the card's, false = it is another, nil = one of the two is not known.
        func fits(_ i: Int) -> Bool? {
            let w = lined[i].way
            guard w.par > 0, let par = pars[w.number], par > 0 else { return nil }
            return par == w.par
        }
        func number(_ i: Int) -> Int { lined[i].way.number }
        func tee(_ i: Int) -> Spot { lined[i].way.points[0] }
        func green(_ i: Int) -> Spot { lined[i].way.points[lined[i].way.points.count - 1] }
        /// The walk from one hole's green to another hole's tee.
        func hop(_ a: Int, _ b: Int) -> Double { Geo.metres(green(a), tee(b)) }

        // Holes that follow each other for sure: hole 5 follows hole 4 when its tee is the nearest of all holes 5
        // to that green, that green is the nearest of all holes 4 to its tee, and the walk is within reach.
        var after: [Int: Int] = [:], before: [Int: Int] = [:]
        if severalCourses {
            for a in lined.indices {
                let nexts = byNumber[number(a) + 1] ?? [], same = byNumber[number(a)] ?? []
                guard let b = nexts.min(by: { hop(a, $0) < hop(a, $1) }), hop(a, b) <= farthestHop else { continue }
                guard same.min(by: { hop($0, b) < hop($1, b) }) == a else { continue }
                after[a] = b; before[b] = a
            }
        }
        /// The hole numbered `n` that goes with hole `from` of a round: the nearest within reach (numbers missing
        /// between the two give more room, three walks at most; a par that is not the card's counts as 300
        /// metres more). Never a hole that clearly follows — or is followed by — another hole than the round's
        /// own (that other hole lies less than half as far from it): it belongs to the course beside, also when
        /// this course's hole of that number is not drawn. Where two greens lie about as near to one tee (two
        /// courses meeting at the clubhouse, a hole drawn twice), nothing is clear and the hole is not refused.
        func neighbour(_ n: Int, of from: Int, in at: [Int: Int]) -> (hole: Int, metres: Double)? {
            let room = Double(min(abs(n - number(from)), 3))
            let all = (byNumber[n] ?? []).compactMap { i -> (hole: Int, metres: Double, cost: Double)? in
                if let b = before[i], let mine = at[n - 1], mine != b, hop(b, i) * 2 < hop(mine, i) { return nil }
                if let a = after[i], let mine = at[n + 1], mine != a, hop(i, a) * 2 < hop(i, mine) { return nil }
                let m = n > number(from) ? hop(from, i) : hop(i, from)
                return m <= farthestHop * room ? (i, m, m + (fits(i) == false ? 300 : 0)) : nil
            }
            return all.min { $0.cost < $1.cost }.map { ($0.hole, $0.metres) }
        }

        struct Round { var holes: [Int]; var fit = 0; var known = 0; var hops = 0.0; var away = 0.0 }
        var rounds: [Round] = [], seen: Set<[Int]> = []
        // One hole of each number: nothing to tell apart — they are the round, however far two holes lie apart.
        // Otherwise the holes are followed round from every hole drawn, forwards and backwards.
        let seeds = severalCourses ? Array(lined.indices) : [lined.indices.min { number($0) < number($1) } ?? 0]
        for seed in seeds {
            var at = [number(seed): seed], hops = 0.0
            if severalCourses {
                var last = seed
                for n in stride(from: number(seed) + 1, through: count, by: 1) {
                    guard let next = neighbour(n, of: last, in: at) else { continue }
                    at[n] = next.hole; hops += next.metres; last = next.hole
                }
                var first = seed
                for n in stride(from: number(seed) - 1, through: 1, by: -1) {
                    guard let earlier = neighbour(n, of: first, in: at) else { continue }
                    at[n] = earlier.hole; hops += earlier.metres; first = earlier.hole
                }
            } else {
                for i in lined.indices { at[number(i)] = i }
            }
            let holes = at.keys.sorted().compactMap { at[$0] }
            guard seen.insert(holes).inserted else { continue }
            var round = Round(holes: holes, hops: hops)
            for i in holes { if let f = fits(i) { round.known += 1; if f { round.fit += 1 } } }
            // How far the round lies from the place asked: from the middle of its tees.
            let lat = holes.map { tee($0).lat }.reduce(0, +) / Double(holes.count)
            let lon = holes.map { tee($0).lon }.reduce(0, +) / Double(holes.count)
            round.away = Geo.metres(near, Spot(lat: lat, lon: lon))
            rounds.append(round)
        }
        // Most pars that fit, then most holes, then fewest pars that differ, then the round that walks least
        // between its holes, then the one that lies nearest.
        func better(_ a: Round, _ b: Round) -> Bool {
            (-a.fit, -a.holes.count, a.known - a.fit, a.hops, a.away) < (-b.fit, -b.holes.count, b.known - b.fit, b.hops, b.away)
        }
        guard let top = rounds.min(by: better) else { return .none }
        // Taken is the best round whose pars do fit the card (at most one in six differs) — but never a smaller
        // round in place of a bigger one that does not fit.
        let fitting = rounds.filter { $0.known - $0.fit <= $0.known / 6 && $0.holes.count >= top.holes.count }
        guard let best = fitting.min(by: better) else { return .misfit(fit: top.fit, of: top.known) }
        if severalCourses, best.known * 2 < count { return .unsure }
        // With more than one course drawn, a hole whose par is not the card's may be the neighbour's: left out.
        let chosen = best.holes.filter { !(severalCourses && fits($0) == false) }
        guard !chosen.isEmpty else { return .misfit(fit: best.fit, of: best.known) }
        return .found(chosen.map { i in
            let l = lined[i], pts = l.way.points, end = pts[pts.count - 1]
            var shape = l.shape, middle = end
            // The middle of the green is the middle of its edge — when that is this hole's own green: it lies on
            // the green and near where the way ends. On a big green shared by two holes the way's end stays the
            // middle. An edge the way does not end on, and whose middle is far, is another green's: it is left.
            if let mid = Geo.middle(of: shape), Geo.inside(mid, shape), Geo.metres(mid, end) <= ownGreen { middle = mid }
            else if !Geo.inside(end, shape) { shape = [] }
            // More bends than a hole keeps: those spread evenly along the way, not the first few.
            let between = Array(pts.dropFirst().dropLast())
            let bends = between.count <= mostBends ? between : (0..<mostBends).map { between[($0 * 2 + 1) * between.count / (mostBends * 2)] }
            return Drawn(number: l.way.number, tee: pts[0], green: middle, bends: bends, greenShape: shape)
        })
    }

    /// Finds the green a way ends on. A way drawn the wrong way round (it starts on a green) is turned.
    private static func line(_ way: Way, _ greens: [[Spot]]) -> Lined {
        guard let first = way.points.first, let last = way.points.last else { return Lined(way: way, shape: []) }
        if let g = greens.first(where: { Geo.inside(last, $0) }) { return Lined(way: way, shape: g) }
        if let g = greens.first(where: { Geo.inside(first, $0) }) {
            var turned = way
            turned.points.reverse()
            return Lined(way: turned, shape: g)
        }
        // The way stops just short of the green: the nearest edge within 20 metres.
        let near = greens.map { ($0, Geo.metresToEdge(last, $0)) }.min { $0.1 < $1.1 }
        if let near, near.1 <= 20 { return Lined(way: way, shape: near.0) }
        return Lined(way: way, shape: [])
    }

    // MARK: Onto the course

    public struct Laid: Equatable, Sendable {
        public var holes: [Hole]
        /// Holes that were not on the map and are now.
        public var placed: Int
        /// Holes that were on the map already: they keep their places.
        public var kept: Int
        /// Of those, the holes whose green got its edge now.
        public var edged: Int
        /// Holes of the course the map does not have.
        public var missing: [Int]
        /// "From OpenStreetMap: 18 of 18 holes placed."
        public var line: String
        /// Something is other than before: there is something to save.
        public var changed: Bool { placed > 0 || edged > 0 }
    }

    /// Lays drawn holes onto a course's holes. A hole that is not whole on the map yet (no tee, or no green) gets
    /// its tee, bends, green and the green's edge. A hole that is on the map already (placed by hand) keeps its
    /// places; it only gets the green's edge when its own green lies inside that edge.
    public static func lay(_ drawn: [Drawn], on holes: [Hole]) -> Laid {
        var out = holes
        var placed = 0, kept = 0, edged = 0, missing: [Int] = []
        for i in out.indices {
            guard let d = drawn.first(where: { $0.number == out[i].number }) else {
                if out[i].tee == nil || out[i].green == nil { missing.append(out[i].number) }
                continue
            }
            // Not whole on the map (no tee, or no green — a hole half tapped): the hole as it is drawn there.
            if out[i].tee == nil || out[i].green == nil {
                out[i].tee = d.tee; out[i].green = d.green; out[i].bends = d.bends; out[i].greenShape = d.greenShape
                placed += 1
            } else {
                kept += 1
                if out[i].greenShape.isEmpty, let green = out[i].green, Geo.inside(green, d.greenShape) { out[i].greenShape = d.greenShape; edged += 1 }
            }
        }
        let count = out.count
        var line: String
        if placed > 0 {
            line = "From \(service): \(placed) of \(count) holes placed."
            if kept > 0 { line += " \(kept) \(kept == 1 ? "was" : "were") on the map already and \(kept == 1 ? "stays" : "stay")." }
            if !missing.isEmpty { line += " Not found there: \(CourseSearch.holesWord(missing))." }
        } else if kept > 0, edged > 0 {
            // Holes placed by hand stay; what they get is the edge of their green, for front and back.
            line = "The holes were on the map already and stay where they are. \(edged) \(edged == 1 ? "green" : "greens") got \(edged == 1 ? "its" : "their") edge from \(service), for front and back."
        } else if kept > 0 { line = "Every hole \(service) has was on the map already. Nothing was changed." }
        else { line = "\(service) has no hole of this course drawn." }
        return Laid(holes: out, placed: placed, kept: kept, edged: edged, missing: missing, line: line)
    }

    /// One plain line for an outcome that placed nothing.
    public static func line(_ outcome: Outcome) -> String? {
        switch outcome {
        case .none: "\(service) has no golf holes drawn here."
        case .misfit(let fit, let of): "\(service) has holes drawn here, but their pars do not fit this course's card (\(fit) of \(of) fit): nothing was placed."
        case .unsure: "\(service) has more than one course drawn here, and too few pars to tell which is this one: nothing was placed."
        case .found: nil
        }
    }

    // MARK: An invented answer (tests, and the app's own test runs — never the internet)

    public enum Sample {
        /// Where the invented course of the course search lies.
        public static let spot = Spot(lat: 58.0, lon: 15.0)
        /// The pars of the invented course of the course search ("Birch Hill Golf Club").
        public static let pars = [4, 5, 3, 4, 4, 3, 5, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5, 4]

        /// An invented answer: the 18 holes of one course laid out in two rows, each with a green, and — a few
        /// hundred metres east — a short course of nine par-3 holes that must not be picked.
        /// - `pars`: the pars the 18 holes are given (a test run passes the course's own, so they fit).
        public static func answer(near p: Spot = spot, pars: [Int] = Sample.pars) -> Data {
            let pars = (0..<18).map { $0 < pars.count && Course.pars.contains(pars[$0]) ? pars[$0] : 4 }
            var elements: [[String: Any]] = []
            func way(_ tags: [String: String], _ points: [Spot]) {
                elements.append(["type": "way", "id": 1000 + elements.count, "tags": tags,
                                 "geometry": points.map { ["lat": $0.lat, "lon": $0.lon] }])
            }
            func ring(_ centre: Spot, _ radius: Double) -> [Spot] {
                let pts = (0..<12).map { i -> Spot in
                    let a = Double(i) / 12 * 2 * .pi
                    return Geo.moved(centre, east: radius * 1.3 * cos(a), north: radius * sin(a))
                }
                return pts + [pts[0]]
            }
            for i in 0..<18 {
                // Holes 1–9 go east along one row, 10–18 come back west along the next.
                let row = i < 9 ? 0.0 : 160.0, step = Double(i < 9 ? i : 17 - i) * 120, length = Double(pars[i]) * 85
                let tee = Geo.moved(p, east: step - 500, north: row - 300)
                let green = Geo.moved(tee, east: 40, north: length)
                let bend = Geo.moved(tee, east: -25, north: length / 2)
                // One hole is drawn the wrong way round, one names itself in words, one has no bend.
                var points = pars[i] == 3 ? [tee, green] : [tee, bend, green]
                if i == 6 { points.reverse() }
                way(["golf": "hole", "ref": i == 2 ? "Hole 3" : "\(i + 1)", "par": "\(pars[i])"], points)
                way(["golf": "green"], ring(green, 11))
            }
            for i in 0..<9 {
                let tee = Geo.moved(p, east: 900 + Double(i) * 60, north: -200)
                let green = Geo.moved(tee, east: 0, north: 110)
                way(["golf": "hole", "ref": "\(i + 1)", "par": "3"], [tee, green])
                way(["golf": "green"], ring(green, 7))
            }
            return (try? JSONSerialization.data(withJSONObject: ["version": 0.6, "elements": elements])) ?? Data()
        }
    }
}
