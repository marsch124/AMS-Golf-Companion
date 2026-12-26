import Foundation

// The rules of golf scoring the app uses. Pure: no disk, no screen, each one tested.
// Source for the handicap sums: the World Handicap System's Rules of Handicapping (2024), as the Nordic
// federations publish them. The app never works out a handicap INDEX of its own — that one is typed from Min Golf.

// MARK: - From handicap to strokes

public enum Handicap {
    /// Rounds the way the handicap rules do: to the nearest whole number, a half goes up.
    static func rounded(_ value: Double) -> Int { Int((value + 0.5 + 1e-9).rounded(.down)) }

    /// Course handicap for 18 holes: index × slope ÷ 113 + (course rating − par), rounded at the end.
    public static func course18(index: Double, slope: Int, courseRating: Double, par: Int) -> Int {
        rounded(index * Double(slope) / 113 + (courseRating - Double(par)))
    }
    /// Course handicap for nine holes the club has rated on their own:
    /// half the index × the nine's slope ÷ 113 + (the nine's rating − the nine's par).
    public static func course9(index: Double, slope9: Int, courseRating9: Double, par9: Int) -> Int {
        rounded(index / 2 * Double(slope9) / 113 + (courseRating9 - Double(par9)))
    }
    /// Course handicap for nine holes when the club publishes no rating for the nine:
    /// half of the 18-hole figure (halved before rounding).
    public static func course9FromEighteen(index: Double, slope: Int, courseRating: Double, par: Int) -> Int {
        rounded((index * Double(slope) / 113 + (courseRating - Double(par))) / 2)
    }
}

public enum Strokes {
    /// Strokes received on each of the holes played, given in the order of `indexes`.
    /// Every hole gets the whole part of (strokes ÷ holes); the holes left over go to the hardest holes first
    /// (lowest index). On 18 holes that is the card's rule "index ≤ what is left over"; on nine holes the nine
    /// are ranked among themselves. A handicap below zero gives no strokes (the app does not take strokes away).
    public static func spread(_ strokes: Int, indexes: [Int]) -> [Int] {
        let n = indexes.count
        guard n > 0, strokes > 0 else { return Array(repeating: 0, count: n) }
        let base = strokes / n, extra = strokes % n
        // Hardest first; two holes can never share an index here (checked before strokes are given).
        let order = indexes.indices.sorted { (indexes[$0], $0) < (indexes[$1], $1) }
        var out = Array(repeating: base, count: n)
        for position in order.prefix(extra) { out[position] += 1 }
        return out
    }
}

/// Why a round gives no strokes. Then strokes count against par only, and the screen says why.
public enum NoStrokes: String, CaseIterable, Sendable {
    case noHandicap, noRating, noIndex
    /// One plain line for the screen.
    public var line: String {
        switch self {
        case .noHandicap: "No handicap typed yet, so you get no strokes: your strokes count against par only."
        case .noRating: "This tee has no course rating and slope, so you get no strokes: your strokes count against par only."
        case .noIndex: "Not every hole here has its own index, so you get no strokes: your strokes count against par only."
        }
    }
    /// What to do about it.
    public var fix: String {
        switch self {
        case .noHandicap: "Type your handicap in Settings."
        case .noRating: "Type the tee's course rating and slope in Courses."
        case .noIndex: "Type every hole's index in Courses."
        }
    }
}

// MARK: - Points

public enum Stableford {
    /// Points on one hole: 2 for playing it to your handicap, one more for each stroke better, one fewer for each
    /// stroke worse, never below 0.
    public static func points(par: Int, received: Int, strokes: Int) -> Int { max(0, 2 + par + received - strokes) }
}

public enum Verdict {
    /// Points better (+) or worse (−) than the handicap: 2 points a hole is playing to it —
    /// 18 points on nine holes, 36 on eighteen.
    public static func against(points: Int, holes: Int) -> Int { points - 2 * holes }
    /// "3 better than your handicap", "5 worse than your handicap", "Right on your handicap".
    public static func line(_ difference: Int) -> String {
        if difference == 0 { return "Right on your handicap" }
        return "\(abs(difference)) \(difference > 0 ? "better" : "worse") than your handicap"
    }
    /// A hole's result in a golfer's word, against par: "Birdie", "Par", "Bogey" …
    public static func name(strokes: Int, par: Int) -> String {
        if strokes == 1 { return "Hole in one" }
        switch strokes - par {
        case ...(-3): return "Albatross"
        case -2: return "Eagle"
        case -1: return "Birdie"
        case 0: return "Par"
        case 1: return "Bogey"
        case 2: return "Double bogey"
        case 3: return "Triple bogey"
        default: return "\(strokes - par) over"
        }
    }
    /// "+6", "−2", "Level" against par.
    public static func toPar(_ difference: Int) -> String {
        difference == 0 ? "Level par" : (difference > 0 ? "+\(difference)" : "−\(abs(difference))") + " to par"
    }
}

public enum PickedUp {
    /// The strokes written down for a hole that was not played out: the number that gives no points —
    /// par + 2 + the strokes received (the handicap rules call it a net double bogey).
    public static func strokes(par: Int, received: Int) -> Int { StrokeCount.fitting(par + 2 + received) }
}

public enum Putts {
    /// What the putts counter starts at on a new hole.
    public static let start = 2
    /// Putts can never be more than the strokes minus the one that reached the green.
    public static func fitting(_ putts: Int, strokes: Int) -> Int { max(0, min(putts, strokes - 1)) }
}

public enum StrokeCount {
    public static let range = 1...15
    public static func fitting(_ strokes: Int) -> Int { min(range.upperBound, max(range.lowerBound, strokes)) }
}

public enum HandicapAge {
    /// After this many days the app reminds to look in Min Golf again.
    public static let staleAfterDays = 30
    /// True when the value was read more than 30 days before `today`.
    public static func isStale(readOn day: String, today: String = Day.today, calendar: Calendar = .current) -> Bool {
        guard let from = Day.date(day, calendar: calendar), let to = Day.date(today, calendar: calendar) else { return false }
        return (calendar.dateComponents([.day], from: from, to: to).day ?? 0) > staleAfterDays
    }
}

// MARK: - Starting and playing a round

/// Which holes a round is over.
public enum RoundPart: String, CaseIterable, Identifiable, Sendable {
    case first9, second9, all18
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .first9: "Holes 1–9"
        case .second9: "Holes 10–18"
        case .all18: "18 holes"
        }
    }
    public var numbers: [Int] {
        switch self {
        case .first9: Array(1...9)
        case .second9: Array(10...18)
        case .all18: Array(1...18)
        }
    }
    /// What can be played on a course: a 9-hole course is played once round.
    public static func choices(for course: Course) -> [RoundPart] { course.holeCount == 18 ? [.first9, .second9, .all18] : [.first9] }
}

public enum RoundMaker {
    /// The strokes received over the holes played, or why none are given.
    public static func playing(course: Course, tee: Tee, numbers: [Int], index: Double?) -> (strokes: Int?, why: NoStrokes?) {
        guard let index else { return (nil, .noHandicap) }
        guard let slope = tee.slope, let rating = tee.courseRating, let par18 = course.par18(tee) else { return (nil, .noRating) }
        let holes = numbers.compactMap(course.hole)
        let indexes = holes.map(\.index)
        guard holes.count == numbers.count, indexes.allSatisfy({ $0 > 0 }), Set(indexes).count == indexes.count else { return (nil, .noIndex) }
        // A handicap below zero gives no strokes: the app never takes strokes away, and never shows "-3 strokes".
        func given(_ strokes: Int) -> (strokes: Int?, why: NoStrokes?) { (max(0, strokes), nil) }
        if numbers.count >= 18 { return given(Handicap.course18(index: index, slope: slope, courseRating: rating, par: par18)) }
        let par9 = holes.reduce(0) { $0 + $1.par }
        // A 9-hole course whose card gives the rating of the nine itself (34.2 against par 35, not 68.4): a
        // rating for two rounds lies near twice the nine's par, so anything under one and a half times the par
        // is the nine's own. (Also right on a short course: par 27, two rounds rated 49.2.)
        if course.holeCount == 9, Tee.isNineRating(rating, par9: par9) {
            return given(Handicap.course9(index: index, slope9: slope, courseRating9: rating, par9: par9))
        }
        // Nine holes: the club's own rating of that nine when it publishes one, else half the 18-hole figure.
        let front = (numbers.first ?? 1) <= 9
        if let slope9 = front ? tee.slope9 : tee.slope9Back, let rating9 = front ? tee.courseRating9 : tee.courseRating9Back {
            return given(Handicap.course9(index: index, slope9: slope9, courseRating9: rating9, par9: par9))
        }
        return given(Handicap.course9FromEighteen(index: index, slope: slope, courseRating: rating, par: par18))
    }

    /// The card of a round: each hole with its par, index, length and the strokes received on it.
    public static func card(course: Course, tee: Tee, numbers: [Int], playing: Int?) -> [RoundHole] {
        let holes = numbers.compactMap(course.hole)
        let received = playing.map { Strokes.spread($0, indexes: holes.map(\.index)) } ?? Array(repeating: 0, count: holes.count)
        return holes.enumerated().map { i, h in
            RoundHole(number: h.number, par: h.par, index: h.index, metres: h.lengths[tee.id], received: received[i])
        }
    }

    /// A new round, ready for its first hole. nil when the course cannot be played yet (a par is missing).
    public static func start(course: Course, tee: Tee, part: RoundPart, handicap: Double?, day: String = Day.today, now: Date = .stamp) -> Round? {
        guard course.canBePlayed, RoundPart.choices(for: course).contains(part) else { return nil }
        let numbers = part.numbers
        let (strokes, why) = playing(course: course, tee: tee, numbers: numbers, index: handicap)
        return Round(day: day, startedAt: now, courseID: course.id, courseName: course.name, teeID: tee.id, teeName: tee.name,
                     holes: card(course: course, tee: tee, numbers: numbers, playing: strokes),
                     handicapIndex: handicap, playingHandicap: strokes, noStrokes: why?.rawValue ?? "", now: now)
    }
}

public extension Round {
    /// "Next hole" saves the hole: the strokes, putts and fairway of one hole, stamped now.
    /// The fairway is dropped on a par 3, and the putts are fitted to the strokes.
    /// `pickedUp`: the hole was not played out; its strokes are then always the number that gives no points.
    mutating func save(hole number: Int, strokes: Int, putts: Int?, fairway: Fairway?, pickedUp: Bool = false, now: Date = .stamp) {
        guard let i = holes.firstIndex(where: { $0.number == number }) else { return }
        let s = pickedUp ? PickedUp.strokes(par: holes[i].par, received: holes[i].received) : StrokeCount.fitting(strokes)
        holes[i].strokes = s
        holes[i].pickedUp = pickedUp
        holes[i].putts = putts.map { Putts.fitting($0, strokes: s) }
        holes[i].fairway = Fairway.applies(par: holes[i].par) ? fairway?.rawValue : nil
        holes[i].at = now
        meta.touch(now)
    }
    /// Takes a hole's score away again (it counts as not played).
    mutating func clear(hole number: Int, now: Date = .stamp) {
        guard let i = holes.firstIndex(where: { $0.number == number }) else { return }
        holes[i].strokes = nil; holes[i].putts = nil; holes[i].fairway = nil; holes[i].pickedUp = false; holes[i].at = now
        meta.touch(now)
    }
    mutating func finish(now: Date = .stamp) {
        guard !isTotalsOnly, finishedAt == nil else { return }
        finishedAt = now
        meta.touch(now)
    }
    /// Gives the round's strokes afresh from a handicap (typed after the round began) — what was played stays.
    mutating func give(handicap: Double?, course: Course, now: Date = .stamp) {
        guard !isTotalsOnly, let tee = course.tee(teeID) else { return }
        let numbers = holes.map(\.number)
        let (strokes, why) = RoundMaker.playing(course: course, tee: tee, numbers: numbers, index: handicap)
        let card = RoundMaker.card(course: course, tee: tee, numbers: numbers, playing: strokes)
        guard card.count == holes.count else { return }
        for i in holes.indices {
            holes[i].received = card[i].received
            // An index or a length that was missing when the round started is filled in; one that was there stays.
            if holes[i].index == 0 { holes[i].index = card[i].index }
            if holes[i].metres == nil { holes[i].metres = card[i].metres }
        }
        handicapIndex = handicap; playingHandicap = strokes; noStrokes = why?.rawValue ?? ""
        settlePickedUp()
        meta.touch(now)
    }
    /// A hole that was picked up counts par + 2 + the strokes received on it — also when the round's strokes were
    /// given after it (a handicap or a rating typed later), or when one device picked up and another gave the
    /// strokes. So a picked-up hole never earns a point.
    mutating func settlePickedUp() {
        for i in holes.indices where holes[i].pickedUp && holes[i].strokes != nil {
            holes[i].strokes = PickedUp.strokes(par: holes[i].par, received: holes[i].received)
        }
    }
    /// "After 4 holes: 19 strokes · 8 points" — the running line; nil before the first hole.
    var runningLine: String? {
        guard !isTotalsOnly, holesPlayed > 0 else { return nil }
        var text = "After \(holesPlayed) \(holesPlayed == 1 ? "hole" : "holes"): \(strokes) strokes"
        if let points { text += " · \(points) \(points == 1 ? "point" : "points")" }
        return text
    }
}
