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
//
// Format 2 (since 0.3) may also carry where the holes of a course lie on the map:
//   "layouts": [{ "course": "<course id>", "courseName": "<or its name>", "credit": "OpenStreetMap contributors",
//                 "holes": [{ "number": 1, "tee": [lat, lon], "green": [lat, lon], "bends": [[lat, lon]] }] }]
// A layout is laid onto a course that is already there (or comes in the same file): each hole that is not on the
// map yet gets its tee and green; a hole placed by hand is never changed. So twice is once here too.

public enum BringIn {
    public static let fileName = "Bring in.json"
    public static let format = 2
    /// Records from a file without "madeAt" count as very old: they never replace anything.
    static let longAgo = Date(timeIntervalSince1970: 946_684_800)

    public struct Outcome: Equatable, Sendable {
        /// The records to merge into the app's data.
        public var data: GolfData
        public var courses: Int
        public var rounds: Int
        public var handicaps: Int
        /// Where holes lie on the map, to be laid onto courses (`BringIn.place`).
        public var layouts: [Layout] = []
        /// What could not be taken, one plain line each.
        public var skipped: [String]
        /// True when the file holds courses, rounds or handicap values (and not only places on the map).
        public var hasRecords: Bool { courses + rounds + handicaps > 0 }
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

    /// Where the holes of one course lie on the map, as a file gives it.
    public struct Layout: Equatable, Sendable {
        public var courseID: String
        public var courseName: String
        public var credit: String
        public var holes: [Place]
        public struct Place: Equatable, Sendable {
            public var number: Int
            public var tee: Spot
            public var green: Spot
            public var bends: [Spot]
        }
    }

    /// What laying the places onto the courses did.
    public struct Placed: Equatable, Sendable {
        public var data: GolfData
        /// How many holes got their place, and at which courses.
        public var holes: Int
        public var courses: [String]
        /// Layouts whose course is not in the app, by the name the file gives.
        public var unmatched: [String]
        /// Courses that are in the app but have none of the file's holes typed yet, so nothing could be placed.
        public var noHoles: [String] = []
        /// True when something has to be said although nothing changed.
        public var leftOut: Bool { !unmatched.isEmpty || !noHoles.isEmpty }
        /// "The places of tee and green came in for 18 holes at Birch Hill." — nil when the file had none.
        public var line: String? {
            var parts: [String] = []
            if holes > 0 { parts.append("The places of tee and green came in for \(holes) \(holes == 1 ? "hole" : "holes") at \(courses.joined(separator: " and ")).") }
            if !unmatched.isEmpty { parts.append("Places for \(unmatched.joined(separator: " and ")) fit no course here and were left out.") }
            if !noHoles.isEmpty { parts.append("Places for \(noHoles.joined(separator: " and ")) were left out: its holes are not typed yet.") }
            return parts.isEmpty ? nil : parts.joined(separator: " ")
        }
    }

    /// Lays the places onto the courses they belong to (by id, else by name). Only a hole with neither tee nor
    /// green on the map gets one — what was placed by hand stays. A course that got a place is stamped `now`.
    public static func place(_ layouts: [Layout], in data: GolfData, now: Date = .stamp) -> Placed {
        var out = data, holes = 0, names: [String] = [], unmatched: [String] = [], noHoles: [String] = []
        func plain(_ t: String) -> String { t.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
        for layout in layouts {
            let found = out.courses.firstIndex { !$0.isRemoved && $0.id == layout.courseID && !layout.courseID.isEmpty }
                ?? out.courses.firstIndex { !$0.isRemoved && !layout.courseName.isEmpty && plain($0.name) == plain(layout.courseName) }
            guard let i = found else { unmatched.append(layout.courseName.isEmpty ? layout.courseID : layout.courseName); continue }
            var got = 0, known = 0
            for p in layout.holes {
                guard let h = out.courses[i].holes.firstIndex(where: { $0.number == p.number }) else { continue }
                known += 1
                guard out.courses[i].holes[h].tee == nil, out.courses[i].holes[h].green == nil else { continue }
                out.courses[i].holes[h].tee = p.tee; out.courses[i].holes[h].green = p.green; out.courses[i].holes[h].bends = p.bends
                got += 1
            }
            // None of the file's holes is typed at this course: said, not silent. (All placed already: nothing to say.)
            if known == 0 { noHoles.append(out.courses[i].name) }
            guard got > 0 else { continue }
            if out.courses[i].layoutCredit.isEmpty { out.courses[i].layoutCredit = layout.credit }
            out.courses[i].meta.touch(now)
            holes += got; names.append(out.courses[i].name)
        }
        return Placed(data: out, holes: holes, courses: names, unmatched: unmatched, noHoles: noHoles)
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
        var layouts: [JSONValue]?
    }
    private struct FileLayout: Decodable {
        var course: String?
        var courseName: String?
        var credit: String?
        /// Read one by one: a hole that cannot be read is left out, the others still come in.
        var holes: [JSONValue]
    }
    private struct FilePlace: Decodable {
        var number: Int
        var tee: [Double]
        var green: [Double]
        var bends: [[Double]]?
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
        guard let file = try? JSONDecoder.app.decode(File.self, from: bytes), file.courses != nil || file.rounds != nil || file.handicaps != nil || file.layouts != nil else {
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
        var layouts: [Layout] = []
        func spot(_ pair: [Double]) -> Spot? {
            guard pair.count == 2 else { return nil }
            let s = Spot(lat: pair[0], lon: pair[1])
            return s.isValid ? s : nil
        }
        for (i, raw) in (file.layouts ?? []).enumerated() {
            guard let l = raw.decoded(FileLayout.self), !(l.course ?? "").isEmpty || !(l.courseName ?? "").isEmpty else {
                skipped.append("Hole places \(i + 1) could not be read."); continue
            }
            var places: [Layout.Place] = []
            for h in l.holes.compactMap({ $0.decoded(FilePlace.self) }) where (1...18).contains(h.number) && !places.contains(where: { $0.number == h.number }) {
                guard let tee = spot(h.tee), let green = spot(h.green), tee != green else { continue }
                places.append(.init(number: h.number, tee: tee, green: green, bends: (h.bends ?? []).compactMap(spot)))
            }
            guard !places.isEmpty else { skipped.append("Hole places \(i + 1) could not be read."); continue }
            layouts.append(Layout(courseID: l.course ?? "", courseName: l.courseName ?? "", credit: l.credit ?? "", holes: places))
        }
        return Outcome(data: GolfData(courses: courses, rounds: rounds, handicaps: handicaps),
                       courses: courses.count, rounds: rounds.count, handicaps: handicaps.count, layouts: layouts, skipped: skipped)
    }
}
