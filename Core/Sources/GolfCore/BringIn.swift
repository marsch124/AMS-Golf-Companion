import Foundation

// Bringing older rounds and courses in, once. A file named "Bring in.json" in the app's iCloud folder is read,
// its courses, rounds and handicap values are merged in, and the file is renamed "Brought in <day>.json".
// Every record keeps the id and the moment the file gives it, so bringing the same file in twice — or on two
// devices — is the same as once, and anything changed in the app afterwards stays (it is newer).
//
// The file (format 1):
// { "format": 1, "madeAt": "2026-01-15T10:00:00Z",
//   "courses":   [{ "id", "name", "place", "holeCount": 9|18,
//                   "tees":  [{ "id", "name", "par18", "courseRating", "slope", "courseRating9", "slope9",
//                               "courseRating9Back", "slope9Back", "lengthMetres" }],
//                   "holes": [{ "number", "par", "index", "lengths": { "<tee name>": metres } }] }],
//   "rounds":    [{ "id", "date": "2026-05-01", "courseID", "teeID", "holesPlayed", "totalStrokes", "totalPoints",
//                   "handicapIndex", "note" }],
//   "handicaps": [{ "id", "date": "2026-05-01", "index": 20.4 }] }
// Rounds come with their totals only (no hole scores).

public enum BringIn {
    public static let fileName = "Bring in.json"
    public static let format = 1
    /// Records from a file without "madeAt" count as very old: they never replace anything.
    static let longAgo = Date(timeIntervalSince1970: 946_684_800)

    public struct Outcome: Equatable, Sendable {
        /// The records to merge into the app's data.
        public var data: GolfData
        public var courses: Int
        public var rounds: Int
        public var handicaps: Int
        /// What could not be taken, one plain line each.
        public var skipped: [String]
        /// "3 courses, 7 rounds and 1 handicap value came in from your notes."
        public var line: String {
            func n(_ count: Int, _ one: String, _ many: String) -> String? { count == 0 ? nil : "\(count) \(count == 1 ? one : many)" }
            let parts = [n(courses, "course", "courses"), n(rounds, "round", "rounds"), n(handicaps, "handicap value", "handicap values")].compactMap { $0 }
            let what: String
            switch parts.count {
            case 0: what = "Nothing"
            case 1: what = parts[0]
            default: what = parts.dropLast().joined(separator: ", ") + " and " + parts.last!
            }
            let tail = skipped.isEmpty ? "" : " \(skipped.count) \(skipped.count == 1 ? "entry" : "entries") could not be read."
            return what + " came in from your notes." + tail
        }
    }

    public enum Problem: Error, Equatable {
        /// Not JSON, or not this kind of file.
        case notReadable
        /// Written for a newer version of the app.
        case newer(Int)
    }

    /// The name the file gets once it is in ("Brought in 2026-12-25.json").
    public static func doneName(day: String = Day.today) -> String { "Brought in \(day).json" }

    private struct File: Decodable {
        var format: Int?
        var madeAt: Date?
        var courses: [JSONValue]?
        var rounds: [JSONValue]?
        var handicaps: [JSONValue]?
    }
    private struct FileTee: Decodable {
        var id: String?
        var name: String
        var par18: Int?
        var courseRating: Double?
        var slope: Int?
        var courseRating9: Double?
        var slope9: Int?
        var courseRating9Back: Double?
        var slope9Back: Int?
        var lengthMetres: Int?
    }
    private struct FileHole: Decodable {
        var number: Int
        var par: Int?
        var index: Int?
        var lengths: [String: Int]?
    }
    private struct FileCourse: Decodable {
        var id: String
        var name: String
        var place: String?
        var holeCount: Int?
        var tees: [FileTee]?
        var holes: [FileHole]?
    }
    private struct FileRound: Decodable {
        var id: String
        var date: String
        var courseID: String?
        var courseName: String?
        var teeID: String?
        var teeName: String?
        var holesPlayed: Int
        var totalStrokes: Int
        var totalPoints: Int?
        var handicapIndex: Double?
        var note: String?
    }
    private struct FileHandicap: Decodable {
        var id: String?
        var date: String
        var index: Double
    }

    /// Reads a "Bring in" file. Entries that cannot be read are skipped and named; the rest still comes in.
    public static func read(_ bytes: Data) throws -> Outcome {
        guard let file = try? JSONDecoder.app.decode(File.self, from: bytes), file.courses != nil || file.rounds != nil || file.handicaps != nil else {
            throw Problem.notReadable
        }
        if let f = file.format, f > format { throw Problem.newer(f) }
        let when = (file.madeAt ?? longAgo).toMillisecond
        var skipped: [String] = []
        var courses: [Course] = []
        for (i, raw) in (file.courses ?? []).enumerated() {
            guard let c = raw.decoded(FileCourse.self), !c.id.isEmpty, !c.name.trimmingCharacters(in: .whitespaces).isEmpty else {
                skipped.append("Course \(i + 1) could not be read."); continue
            }
            let count = c.holeCount ?? 18
            guard count == 9 || count == 18 else { skipped.append("\(c.name): a course has 9 or 18 holes, not \(count)."); continue }
            var tees: [Tee] = []
            for t in c.tees ?? [] where !t.name.trimmingCharacters(in: .whitespaces).isEmpty {
                let id = (t.id?.isEmpty == false ? t.id! : c.id + "-" + t.name.lowercased().replacingOccurrences(of: " ", with: "-"))
                guard !tees.contains(where: { $0.id == id }) else { continue }
                tees.append(Tee(id: id, name: t.name, par: t.par18, courseRating: t.courseRating, slope: t.slope, courseRating9: t.courseRating9, slope9: t.slope9,
                                courseRating9Back: t.courseRating9Back, slope9Back: t.slope9Back, lengthMetres: t.lengthMetres))
            }
            var holes: [Hole] = []
            let given = c.holes ?? []
            if !given.isEmpty {
                let numbersRight = given.count == count && Set(given.map(\.number)) == Set(1...count)
                let valuesRight = given.allSatisfy { ($0.par ?? 0) == 0 || Course.pars.contains($0.par ?? 0) } && given.allSatisfy { (0...18).contains($0.index ?? 0) }
                if numbersRight && valuesRight {
                    holes = given.sorted { $0.number < $1.number }.map { h in
                        var lengths: [String: Int] = [:]
                        for (name, metres) in h.lengths ?? [:] { if let tee = tees.first(where: { $0.name == name }), metres > 0 { lengths[tee.id] = metres } }
                        return Hole(number: h.number, par: h.par ?? 0, index: h.index ?? 0, lengths: lengths)
                    }
                } else {
                    skipped.append("\(c.name): its holes could not be read and were left empty.")
                }
            }
            courses.append(Course(id: c.id, name: c.name, place: c.place ?? "", holeCount: count, tees: tees, holes: holes, now: when))
        }
        var rounds: [Round] = []
        for (i, raw) in (file.rounds ?? []).enumerated() {
            guard let r = raw.decoded(FileRound.self), !r.id.isEmpty, let start = Day.date(r.date),
                  (1...18).contains(r.holesPlayed), r.totalStrokes > 0, (r.totalPoints ?? 0) >= 0 else {
                skipped.append("Round \(i + 1) could not be read."); continue
            }
            let course = courses.first { $0.id == r.courseID }
            let tee = course?.tees.first { $0.id == r.teeID }
            var round = Round(id: r.id, day: r.date, startedAt: start.addingTimeInterval(12 * 3600).toMillisecond,
                              courseID: course?.id ?? r.courseID ?? "", courseName: course?.name ?? r.courseName ?? "Unknown course",
                              teeID: tee?.id ?? r.teeID ?? "", teeName: tee?.name ?? r.teeName ?? "",
                              handicapIndex: r.handicapIndex, totalHoles: r.holesPlayed, totalStrokes: r.totalStrokes, totalPoints: r.totalPoints,
                              note: r.note ?? "", now: when)
            round.finishedAt = round.startedAt
            rounds.append(round)
        }
        var handicaps: [HandicapEntry] = []
        for (i, raw) in (file.handicaps ?? []).enumerated() {
            guard let h = raw.decoded(FileHandicap.self), Day.date(h.date) != nil, HandicapEntry.range.contains(h.index) else {
                skipped.append("Handicap value \(i + 1) could not be read."); continue
            }
            handicaps.append(HandicapEntry(id: h.id?.isEmpty == false ? h.id! : "hcp-" + h.date, day: h.date, index: h.index, now: when))
        }
        return Outcome(data: GolfData(courses: courses, rounds: rounds, handicaps: handicaps),
                       courses: courses.count, rounds: rounds.count, handicaps: handicaps.count, skipped: skipped)
    }
}
