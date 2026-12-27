import Foundation

// Everything AMS Golf stores. One file in iCloud (`golf.json`), merged record by record.
// 🚨 A new stored field anywhere in here: raise `GolfData.currentFormat` by one in the same version.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.

/// What every record carries.
public struct Meta: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    public init(now: Date = .stamp) { createdAt = now; modifiedAt = now; deletedAt = nil }
    enum CodingKeys: String, CodingKey { case createdAt, modifiedAt, deletedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        createdAt = try c.get(.createdAt, Date(timeIntervalSince1970: 0))
        modifiedAt = try c.get(.modifiedAt, createdAt)
        deletedAt = try c.opt(.deletedAt)
    }
    public mutating func touch(_ now: Date = .stamp) { modifiedAt = now }
}

// MARK: - A course

/// Where the tee shot ended on a hole that has a fairway.
public enum Fairway: String, CaseIterable, Identifiable, Sendable {
    case left, hit, right
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .left: "Left"
        case .hit: "Hit"
        case .right: "Right"
        }
    }
    /// SF Symbol.
    public var symbol: String {
        switch self {
        case .left: "arrow.up.left"
        case .hit: "checkmark"
        case .right: "arrow.up.right"
        }
    }
    /// A par 3 has no fairway to hit: the question is not asked there.
    public static func applies(par: Int) -> Bool { par >= 4 }
}

/// A place on the map: the middle of a tee or of a green, or a point where the way to the green turns.
public struct Spot: Codable, Equatable, Sendable {
    public var lat: Double
    public var lon: Double
    public init(lat: Double, lon: Double) { self.lat = lat; self.lon = lon }
    /// A place on Earth (and not the "nothing typed" point 0, 0).
    public var isValid: Bool { (-90...90).contains(lat) && (-180...180).contains(lon) && !(lat == 0 && lon == 0) }
}

/// One tee of a course ("Yellow"), with what the club's slope table says for men.
public struct Tee: Codable, Equatable, Identifiable, Sendable {
    /// On a 9-hole course: is this the rating of the nine itself (near its par), not of two rounds (near twice
    /// its par)? Par 35: 34.2 yes, 68.4 no. Par 27: 26.1 yes, 49.2 no.
    public static func isNineRating(_ rating: Double, par9: Int) -> Bool { rating < Double(par9) * 1.5 }
    public var id: String
    public var name: String
    /// Par for 18 holes from this tee (a 9-hole course: played twice). nil = the sum of the holes' pars.
    public var par: Int?
    /// Course rating and slope for 18 holes.
    public var courseRating: Double?
    public var slope: Int?
    /// The club's own rating of holes 1–9, when it publishes one.
    public var courseRating9: Double?
    public var slope9: Int?
    /// … and of holes 10–18.
    public var courseRating9Back: Double?
    public var slope9Back: Int?
    public var lengthMetres: Int?

    public init(id: String = newID("tee"), name: String = "", par: Int? = nil, courseRating: Double? = nil, slope: Int? = nil,
                courseRating9: Double? = nil, slope9: Int? = nil, courseRating9Back: Double? = nil, slope9Back: Int? = nil, lengthMetres: Int? = nil) {
        self.id = id; self.name = name; self.par = par; self.courseRating = courseRating; self.slope = slope
        self.courseRating9 = courseRating9; self.slope9 = slope9; self.courseRating9Back = courseRating9Back; self.slope9Back = slope9Back
        self.lengthMetres = lengthMetres
    }
    enum CodingKeys: String, CodingKey { case id, name, par, courseRating, slope, courseRating9, slope9, courseRating9Back, slope9Back, lengthMetres }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.get(.name, "")
        par = try c.opt(.par); courseRating = try c.opt(.courseRating); slope = try c.opt(.slope)
        courseRating9 = try c.opt(.courseRating9); slope9 = try c.opt(.slope9)
        courseRating9Back = try c.opt(.courseRating9Back); slope9Back = try c.opt(.slope9Back)
        lengthMetres = try c.opt(.lengthMetres)
    }
    /// Course rating and slope are both there: strokes can be worked out from a handicap.
    public var hasRating: Bool { courseRating != nil && slope != nil }
}

/// One hole of a course, as the club's card has it.
public struct Hole: Codable, Equatable, Identifiable, Sendable {
    public var number: Int
    /// 3, 4, 5 (or 6); 0 = not typed yet.
    public var par: Int
    /// The hole's index (how hard it is, 1 = hardest); 0 = not typed yet.
    public var index: Int
    /// Length in metres from each tee, by the tee's id.
    public var lengths: [String: Int]
    /// Where the hole lies on the map (since 0.3): the middle of the tee, the middle of the green, and the points
    /// where the way to the green turns (a dogleg), in playing order. nil / empty = not placed yet.
    public var tee: Spot?
    public var green: Spot?
    public var bends: [Spot]
    /// The edge of the green as OpenStreetMap draws it (since 0.5), point by point round it. Empty = not known:
    /// then only the metres to the middle are shown. It belongs to `green`: a green moved by hand loses it.
    public var greenShape: [Spot]
    /// The player's own note for this hole ("aim left of the bunker"), shown every time it is played (since 0.3).
    public var note: String
    public var id: Int { number }
    public init(number: Int, par: Int = 0, index: Int = 0, lengths: [String: Int] = [:], tee: Spot? = nil, green: Spot? = nil, bends: [Spot] = [], greenShape: [Spot] = [], note: String = "") {
        self.number = number; self.par = par; self.index = index; self.lengths = lengths
        self.tee = tee; self.green = green; self.bends = bends; self.greenShape = greenShape; self.note = note
    }
    enum CodingKeys: String, CodingKey { case number, par, index, lengths, tee, green, bends, greenShape, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        number = try c.decode(Int.self, forKey: .number)
        par = try c.get(.par, 0); index = try c.get(.index, 0); lengths = try c.get(.lengths, [:])
        tee = try c.opt(.tee); green = try c.opt(.green); bends = try c.get(.bends, []); note = try c.get(.note, "")
        greenShape = try c.get(.greenShape, [])
    }
    /// A file stays small: a hole without a place or a note is written as before 0.3.
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(number, forKey: .number); try c.encode(par, forKey: .par); try c.encode(index, forKey: .index)
        try c.encode(lengths, forKey: .lengths)
        try c.encodeIfPresent(tee, forKey: .tee); try c.encodeIfPresent(green, forKey: .green)
        if !bends.isEmpty { try c.encode(bends, forKey: .bends) }
        if !greenShape.isEmpty { try c.encode(greenShape, forKey: .greenShape) }
        if !note.isEmpty { try c.encode(note, forKey: .note) }
    }
}

public struct Course: Record, Sendable {
    public static let kindName = "Course"
    public static let pars = 3...6
    public var id: String
    public var meta: Meta
    public var name: String
    public var place: String
    /// 9 or 18.
    public var holeCount: Int
    public var tees: [Tee]
    public var holes: [Hole]
    /// Who the places of tee and green came from when they were not set by hand ("OpenStreetMap contributors");
    /// empty = set by hand. Shown under the hole's picture (since 0.3).
    public var layoutCredit: String
    /// Since 0.5 — the club's web page (where its scorecard and slope table are); empty = none.
    public var clubPage: String
    /// The course's id at the course service, once it was found or checked there; empty = never.
    public var serviceID: String
    /// Where the course lies, as the course service says. "Place the holes" opens there.
    public var spot: Spot?

    public init(id: String = newID("course"), name: String = "", place: String = "", holeCount: Int = 18, tees: [Tee] = [], holes: [Hole] = [], layoutCredit: String = "",
                clubPage: String = "", serviceID: String = "", spot: Spot? = nil, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.place = place; self.holeCount = holeCount; self.tees = tees; self.holes = holes
        self.layoutCredit = layoutCredit; self.clubPage = clubPage; self.serviceID = serviceID; self.spot = spot
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, place, holeCount, tees, holes, layoutCredit, clubPage, serviceID, spot }
    /// A file stays small: what a course does not have is not written.
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(meta, forKey: .meta); try c.encode(name, forKey: .name); try c.encode(place, forKey: .place)
        try c.encode(holeCount, forKey: .holeCount); try c.encode(tees, forKey: .tees); try c.encode(holes, forKey: .holes)
        try c.encode(layoutCredit, forKey: .layoutCredit)
        if !clubPage.isEmpty { try c.encode(clubPage, forKey: .clubPage) }
        if !serviceID.isEmpty { try c.encode(serviceID, forKey: .serviceID) }
        try c.encodeIfPresent(spot, forKey: .spot)
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, ""); place = try c.get(.place, "")
        holeCount = try c.get(.holeCount, 18)
        tees = try c.get(.tees, []); holes = try c.get(.holes, [])
        layoutCredit = try c.get(.layoutCredit, "")
        clubPage = try c.get(.clubPage, ""); serviceID = try c.get(.serviceID, ""); spot = try c.opt(.spot)
    }

    public var sortedHoles: [Hole] { holes.sorted { $0.number < $1.number } }
    public func hole(_ number: Int) -> Hole? { holes.first { $0.number == number } }
    public func tee(_ id: String) -> Tee? { tees.first { $0.id == id } }

    /// Every hole is there with its par, and there is a tee: a round can be played.
    public var canBePlayed: Bool {
        !tees.isEmpty && holes.count == holeCount && Set(holes.map(\.number)) == Set(1...max(1, holeCount))
            && holes.allSatisfy { Course.pars.contains($0.par) }
    }
    /// Every hole has an index of its own: strokes can be given hole by hole.
    public var indexesComplete: Bool {
        let all = holes.map(\.index)
        return holes.count == holeCount && all.allSatisfy { $0 > 0 } && Set(all).count == all.count
    }
    /// The sum of the holes' pars; nil while a par is missing.
    public var par: Int? { canBePlayed ? holes.reduce(0) { $0 + $1.par } : nil }
    /// Par for 18 holes from a tee: what the tee says, else the holes (a 9-hole course counts twice).
    public func par18(_ tee: Tee) -> Int? { tee.par ?? par.map { holeCount == 18 ? $0 : $0 * 2 } }
    /// What is still missing before a round can be played here, in plain words; nil when nothing is.
    public var missing: String? {
        if tees.isEmpty { return "No tee yet." }
        let typed = holes.filter { Course.pars.contains($0.par) }.count
        if typed < holeCount { return typed == 0 ? "No pars typed yet." : "\(holeCount - typed) of \(holeCount) holes have no par yet." }
        return canBePlayed ? nil : "The holes are not numbered 1 to \(holeCount)."
    }
    /// A line about the indexes when they cannot be used; nil when they can.
    public var indexProblem: String? {
        guard !indexesComplete else { return nil }
        let all = holes.map(\.index).filter { $0 > 0 }
        if all.count < holeCount { return all.isEmpty ? "No index typed yet." : "\(holeCount - all.count) holes have no index yet." }
        let twice = Dictionary(grouping: all, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
        return twice.isEmpty ? nil : "Index " + twice.map(String.init).joined(separator: ", ") + " is used more than once."
    }
}

// MARK: - A round

/// One hole of a round: the card as it was when the round started, and what was played.
public struct RoundHole: Codable, Equatable, Identifiable, Sendable {
    public var number: Int
    public var par: Int
    public var index: Int
    public var metres: Int?
    /// Strokes received on this hole (0 when no strokes are given).
    public var received: Int
    /// nil = not played yet.
    public var strokes: Int?
    public var putts: Int?
    /// A `Fairway` raw value; nil = not marked.
    public var fairway: String?
    /// The ball was picked up: the hole was not played out. Its strokes are then the number that gives no points
    /// (par + 2 + the strokes received) — what the handicap rules count for a hole not finished (since 0.3).
    public var pickedUp: Bool
    /// When this hole was last saved. Two devices' versions of one round keep the newest save of each hole.
    public var at: Date?
    public var id: Int { number }

    public init(number: Int, par: Int, index: Int = 0, metres: Int? = nil, received: Int = 0, strokes: Int? = nil, putts: Int? = nil, fairway: String? = nil, pickedUp: Bool = false, at: Date? = nil) {
        self.number = number; self.par = par; self.index = index; self.metres = metres; self.received = received
        self.strokes = strokes; self.putts = putts; self.fairway = fairway; self.pickedUp = pickedUp; self.at = at
    }
    enum CodingKeys: String, CodingKey { case number, par, index, metres, received, strokes, putts, fairway, pickedUp, at }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        number = try c.decode(Int.self, forKey: .number)
        par = try c.get(.par, 0); index = try c.get(.index, 0); metres = try c.opt(.metres); received = try c.get(.received, 0)
        strokes = try c.opt(.strokes); putts = try c.opt(.putts); fairway = try c.opt(.fairway); at = try c.opt(.at)
        pickedUp = try c.get(.pickedUp, false)
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(number, forKey: .number); try c.encode(par, forKey: .par); try c.encode(index, forKey: .index)
        try c.encodeIfPresent(metres, forKey: .metres); try c.encode(received, forKey: .received)
        try c.encodeIfPresent(strokes, forKey: .strokes); try c.encodeIfPresent(putts, forKey: .putts)
        try c.encodeIfPresent(fairway, forKey: .fairway)
        if pickedUp { try c.encode(true, forKey: .pickedUp) }
        try c.encodeIfPresent(at, forKey: .at)
    }
    public var isPlayed: Bool { strokes != nil }
    /// Stableford points for what was played; nil while not played.
    public var points: Int? { strokes.map { Stableford.points(par: par, received: received, strokes: $0) } }
    public var knownFairway: Fairway? { fairway.flatMap(Fairway.init(rawValue:)) }
}

/// One round of golf. Either played hole by hole in the app (`holes` filled), or brought in from older notes
/// with its totals only (`holes` empty, `totalStrokes` set).
public struct Round: Record, Sendable {
    public static let kindName = "Round"
    public var id: String
    public var meta: Meta
    /// The day of the round ("2026-12-27").
    public var day: String
    public var startedAt: Date
    public var courseID: String
    /// Kept in the round, so it still reads right when the course is renamed or removed later.
    public var courseName: String
    public var teeID: String
    public var teeName: String
    /// In playing order. Empty for a round with totals only.
    public var holes: [RoundHole]
    /// The handicap the round was played with; nil = none typed.
    public var handicapIndex: Double?
    /// Strokes received over the holes of this round; nil = no strokes given.
    public var playingHandicap: Int?
    /// Why no strokes are given: a `NoStrokes` raw value; empty when they are.
    public var noStrokes: String
    /// nil while the round is being played.
    public var finishedAt: Date?
    /// Totals only: how many holes were played, the strokes and the points as written down then.
    public var totalHoles: Int?
    public var totalStrokes: Int?
    public var totalPoints: Int?
    public var note: String

    public init(id: String = newID("round"), day: String, startedAt: Date = .stamp, courseID: String = "", courseName: String = "", teeID: String = "", teeName: String = "",
                holes: [RoundHole] = [], handicapIndex: Double? = nil, playingHandicap: Int? = nil, noStrokes: String = "", finishedAt: Date? = nil,
                totalHoles: Int? = nil, totalStrokes: Int? = nil, totalPoints: Int? = nil, note: String = "", now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.day = day; self.startedAt = startedAt
        self.courseID = courseID; self.courseName = courseName; self.teeID = teeID; self.teeName = teeName
        self.holes = holes; self.handicapIndex = handicapIndex; self.playingHandicap = playingHandicap; self.noStrokes = noStrokes
        self.finishedAt = finishedAt; self.totalHoles = totalHoles; self.totalStrokes = totalStrokes; self.totalPoints = totalPoints; self.note = note
    }
    enum CodingKeys: String, CodingKey {
        case id, meta, day, startedAt, courseID, courseName, teeID, teeName, holes, handicapIndex, playingHandicap, noStrokes, finishedAt, totalHoles, totalStrokes, totalPoints, note
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        day = try c.decode(String.self, forKey: .day)
        startedAt = try c.get(.startedAt, meta.createdAt)
        courseID = try c.get(.courseID, ""); courseName = try c.get(.courseName, "")
        teeID = try c.get(.teeID, ""); teeName = try c.get(.teeName, "")
        holes = try c.get(.holes, [])
        handicapIndex = try c.opt(.handicapIndex); playingHandicap = try c.opt(.playingHandicap); noStrokes = try c.get(.noStrokes, "")
        finishedAt = try c.opt(.finishedAt)
        totalHoles = try c.opt(.totalHoles); totalStrokes = try c.opt(.totalStrokes); totalPoints = try c.opt(.totalPoints)
        note = try c.get(.note, "")
    }

    /// Brought in from older notes: totals, no holes.
    public var isTotalsOnly: Bool { holes.isEmpty }
    public var inProgress: Bool { !isTotalsOnly && finishedAt == nil && !isRemoved }
    public var played: [RoundHole] { holes.filter(\.isPlayed) }
    /// Holes played so far (totals only: as written down).
    public var holesPlayed: Int { isTotalsOnly ? (totalHoles ?? 0) : played.count }
    /// Holes this round is over: 9 or 18.
    public var holesPlanned: Int { isTotalsOnly ? (totalHoles ?? 0) : holes.count }
    public var strokes: Int { isTotalsOnly ? (totalStrokes ?? 0) : played.reduce(0) { $0 + ($1.strokes ?? 0) } }
    /// Strokes are given in this round, so points mean something.
    public var givesStrokes: Bool { isTotalsOnly ? totalPoints != nil : playingHandicap != nil }
    /// Stableford points; nil when no strokes are given (then strokes count against par only).
    public var points: Int? {
        if isTotalsOnly { return totalPoints }
        guard playingHandicap != nil else { return nil }
        return played.reduce(0) { $0 + ($1.points ?? 0) }
    }
    /// Par of the holes played so far; nil for totals only.
    public var parPlayed: Int? { isTotalsOnly ? nil : played.reduce(0) { $0 + $1.par } }
    /// Strokes over (+) or under (−) par on the holes played; nil for totals only or before the first hole.
    public var toPar: Int? { parPlayed.flatMap { played.isEmpty ? nil : strokes - $0 } }
    /// Putts on the holes that have them; nil when no hole has.
    public var putts: Int? {
        let all = played.compactMap(\.putts)
        return all.isEmpty ? nil : all.reduce(0, +)
    }
    /// The holes whose putts were counted (a hole that was picked up has none): what "putts a hole" divides by.
    public var holesWithPutts: Int { played.filter { $0.putts != nil }.count }
    /// Fairways hit, of the holes with a fairway where it was marked; nil when none was marked.
    public var fairways: (hit: Int, of: Int)? {
        let marked = played.filter { Fairway.applies(par: $0.par) }.compactMap(\.knownFairway)
        return marked.isEmpty ? nil : (marked.filter { $0 == .hit }.count, marked.count)
    }
    /// Points better (+) or worse (−) than the handicap; nil when no strokes are given or nothing is played.
    public var againstHandicap: Int? {
        guard holesPlayed > 0, let points else { return nil }
        return Verdict.against(points: points, holes: holesPlayed)
    }
    /// The hole to play next: the first open one after the hole saved last — a round can begin on hole 10 — else
    /// the first open one; nil when every hole is played.
    public var nextHole: RoundHole? {
        let last = holes.indices.filter { holes[$0].isPlayed && holes[$0].at != nil }.max { (holes[$0].at!, $0) < (holes[$1].at!, $1) }
        return last.flatMap { holes[($0 + 1)...].first { !$0.isPlayed } } ?? holes.first { !$0.isPlayed }
    }
    public func hole(_ number: Int) -> RoundHole? { holes.first { $0.number == number } }
    public var whyNoStrokes: NoStrokes? { NoStrokes(rawValue: noStrokes) }

    /// Two versions of the same round become one: everything from the newer one, but each hole keeps its newest
    /// save — so a hole scored on the iPhone is never lost to an older copy opened on another device.
    public static func combined(_ winner: Round, _ other: Round) -> Round {
        guard !winner.isRemoved, !other.isRemoved else { return winner }
        var out = winner
        // Finished on one device stays finished: a device that still shows the round as in progress must not
        // open it again with its next save. (The earlier of two finishes is kept.)
        if !out.isTotalsOnly, let theirs = other.finishedAt { out.finishedAt = min(out.finishedAt ?? theirs, theirs) }
        for i in out.holes.indices {
            guard let theirs = other.hole(out.holes[i].number), let when = theirs.at else { continue }
            let mine = out.holes[i].at ?? .distantPast
            let newer = when > mine || (when == mine && theirs.playKey > out.holes[i].playKey)
            if newer {
                out.holes[i].strokes = theirs.strokes; out.holes[i].putts = theirs.putts; out.holes[i].fairway = theirs.fairway
                out.holes[i].pickedUp = theirs.pickedUp; out.holes[i].at = when
            }
        }
        // A picked-up hole from one copy, the strokes received from the other: it counts afresh.
        out.settlePickedUp()
        return out
    }
}
extension RoundHole {
    /// Settles two saves of one hole made in the very same millisecond the same way on every device.
    var playKey: String { "\(strokes ?? -1)|\(putts ?? -1)|\(fairway ?? "")|\(pickedUp ? 1 : 0)" }
}

// MARK: - The handicap

/// The handicap as typed from Min Golf, with the day it was read there. Earlier values are kept.
public struct HandicapEntry: Record, Sendable {
    public static let kindName = "Handicap"
    public static let range = 0.0...54.0
    public var id: String
    public var meta: Meta
    /// The day this value was right ("2026-12-27").
    public var day: String
    public var index: Double
    public init(id: String = newID("hcp"), day: String, index: Double, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.day = day; self.index = index
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, index }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        day = try c.decode(String.self, forKey: .day)
        index = try c.decode(Double.self, forKey: .index)
    }
}

// MARK: - The whole file

public struct GolfData: Codable, Equatable, Sendable {
    /// 2 since 0.3: the places of tee and green, a note per hole, "picked up".
    /// 3 since 0.5: the green's edge per hole; a course's club page, its id at the course service and its place.
    public static let currentFormat = 3
    /// The format 0.3 and 0.4 read. A file holding nothing that 0.5 added is still written with this number, so
    /// starting 0.5 on one device does not shut out a device that is still on 0.4 — only saving something 0.5
    /// added does (`neededFormat`).
    public static let baseFormat = 2
    /// The highest format seen in a file that was read (a new, empty store: `baseFormat`).
    public var format: Int
    public var courses: [Course]
    public var rounds: [Round]
    public var handicaps: [HandicapEntry]
    /// Records this version could not read, kept exactly as they were in the file and written back untouched.
    public var unreadableCourses: [JSONValue]
    public var unreadableRounds: [JSONValue]
    public var unreadableHandicaps: [JSONValue]

    public init(courses: [Course] = [], rounds: [Round] = [], handicaps: [HandicapEntry] = []) {
        format = GolfData.baseFormat
        self.courses = courses; self.rounds = rounds; self.handicaps = handicaps
        unreadableCourses = []; unreadableRounds = []; unreadableHandicaps = []
    }
    enum CodingKeys: String, CodingKey { case format, courses, rounds, handicaps }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        let a: (items: [Course], unreadable: [JSONValue]) = try c.lossy(.courses)
        let b: (items: [Round], unreadable: [JSONValue]) = try c.lossy(.rounds)
        let h: (items: [HandicapEntry], unreadable: [JSONValue]) = try c.lossy(.handicaps)
        courses = a.items; unreadableCourses = a.unreadable
        rounds = b.items; unreadableRounds = b.unreadable
        handicaps = h.items; unreadableHandicaps = h.unreadable
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(writtenFormat, forKey: .format)
        var a = c.nestedUnkeyedContainer(forKey: .courses)
        for x in courses { try a.encode(x) }; for x in unreadableCourses { try a.encode(x) }
        var b = c.nestedUnkeyedContainer(forKey: .rounds)
        for x in rounds { try b.encode(x) }; for x in unreadableRounds { try b.encode(x) }
        var h = c.nestedUnkeyedContainer(forKey: .handicaps)
        for x in handicaps { try h.encode(x) }; for x in unreadableHandicaps { try h.encode(x) }
    }

    /// The lowest format that can hold what is in here: 3 when a course has anything 0.5 added (a green's edge,
    /// the club's page, its id at the course service, its place), else the one 0.3 and 0.4 read.
    public var neededFormat: Int {
        let since05 = courses.contains { c in
            !c.clubPage.isEmpty || !c.serviceID.isEmpty || c.spot != nil || c.holes.contains { !$0.greenShape.isEmpty }
        }
        return since05 ? 3 : GolfData.baseFormat
    }

    /// The number a save writes: never lower than the file it came from, never lower than its content needs.
    public var writtenFormat: Int { max(format, neededFormat) }

    /// The same data — whatever number the file it was read from carried, as long as a save would write the same.
    public static func == (a: GolfData, b: GolfData) -> Bool {
        a.writtenFormat == b.writtenFormat && a.courses == b.courses && a.rounds == b.rounds && a.handicaps == b.handicaps
            && a.unreadableCourses == b.unreadableCourses && a.unreadableRounds == b.unreadableRounds
            && a.unreadableHandicaps == b.unreadableHandicaps
    }

    /// A file written by a newer version of the app: this version shows it but never writes over it.
    public var isFromNewerVersion: Bool { format > GolfData.currentFormat }

    /// By name.
    public var liveCourses: [Course] {
        courses.filter { !$0.isRemoved }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    /// Newest first.
    public var liveRounds: [Round] {
        rounds.filter { !$0.isRemoved }.sorted { ($0.day, $0.startedAt) > ($1.day, $1.startedAt) }
    }
    /// Newest day first.
    public var liveHandicaps: [HandicapEntry] {
        handicaps.filter { !$0.isRemoved }.sorted { ($0.day, $0.meta.modifiedAt) > ($1.day, $1.meta.modifiedAt) }
    }
    public func course(_ id: String) -> Course? { courses.first { $0.id == id && !$0.isRemoved } }
    public func round(_ id: String) -> Round? { rounds.first { $0.id == id && !$0.isRemoved } }
    /// The handicap in force on a day: the newest value read on or before it. nil = none typed.
    /// When the first value was only read after that day, that first value counts: a round played before any
    /// handicap was typed is still measured against the earliest one known.
    public func handicap(on day: String = Day.today) -> HandicapEntry? { liveHandicaps.first { $0.day <= day } ?? liveHandicaps.last }
    /// The round being played now (the newest, should there ever be two).
    public var roundInProgress: Round? { liveRounds.first(where: \.inProgress) }

    /// Two copies of the file become one: newest change per record wins; a round keeps the newest save of each hole.
    public static func merged(_ a: GolfData, _ b: GolfData) -> GolfData {
        var out = a
        out.format = max(a.format, b.format)
        out.courses = mergeRecords(a.courses, b.courses)
        out.rounds = mergeRecords(a.rounds, b.rounds, combine: Round.combined)
        out.handicaps = mergeRecords(a.handicaps, b.handicaps)
        out.unreadableCourses = keepOnce(a.unreadableCourses + b.unreadableCourses)
        out.unreadableRounds = keepOnce(a.unreadableRounds + b.unreadableRounds)
        out.unreadableHandicaps = keepOnce(a.unreadableHandicaps + b.unreadableHandicaps)
        return out
    }
    private static func keepOnce(_ list: [JSONValue]) -> [JSONValue] {
        var out: [JSONValue] = []
        for v in list where !out.contains(v) { out.append(v) }
        return out
    }
}
