import Foundation

// A course from the internet (since 0.4). The app asks a course service (golfcourseapi.com) for courses by name
// and turns the one chosen into a course of its own, for the course editor to show: checked there, saved with Save.
// Everything here is pure. What the service answers is read tolerantly (a field may be missing, a number may come
// as text), and nothing unreasonable gets through (a slope of 0, a par of 9, a hole of four kilometres).
// 🚨 The examples in here are invented, like everything in this repository. The key of the service is never here.

public enum CourseSearch {
    /// The service as the screens name it, and where a key is to be had.
    public static let service = "golfcourseapi.com"
    public static let signUp = "https://golfcourseapi.com/sign-in/"
    public static let host = "api.golfcourseapi.com"
    /// Searches a day on the service's free plan (said when they are used up).
    /// Questions the free plan answers in a day: each search is one, and each course opened is one.
    public static let perDay = 35
    /// At most this many results are shown; more means "type more of the name".
    public static let shown = 30

    // MARK: What is typed

    /// The words to search for: trimmed, single spaces, at most 60 letters. nil below two letters.
    public static func query(_ typed: String) -> String? {
        let words = typed.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        guard words.count >= 2 else { return nil }
        return String(words.prefix(60))
    }

    /// A pasted key: the spaces and line ends around it taken off. nil when it cannot be a key — empty, shorter
    /// than 8 or longer than 200, or holding anything but plain letters, digits, "-", "_" and ".".
    public static func key(_ pasted: String) -> String? {
        let k = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (8...200).contains(k.count) else { return nil }
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.")
        return k.allSatisfy(allowed.contains) ? k : nil
    }

    /// The key's last four letters, for "ends in …" — the whole key is never shown.
    public static func keyEnd(_ key: String) -> String { String(key.suffix(4)) }

    /// A course's id as the service gives it: plain letters and digits only (it becomes part of an address).
    /// Looked at sign by sign, so a letter with a mark put on it does not pass as a plain one.
    public static func isID(_ id: String) -> Bool {
        let signs = id.unicodeScalars
        return (1...40).contains(signs.count) && signs.allSatisfy { ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) }
    }

    // MARK: What the service answers

    /// One line of a search result.
    public struct Found: Equatable, Identifiable, Sendable {
        public var id: String
        public var club: String
        public var course: String
        public var city: String
        public var state: String
        public var country: String
        /// How many tees the service has for men and for ladies.
        public var men: Int
        public var ladies: Int
        /// The club's web page, when the service has one (since 0.5); empty = none.
        public var page: String
        /// Where the course lies (since 0.5): the holes are looked for on the map round this place.
        public var spot: Spot?

        public init(id: String, club: String, course: String = "", city: String = "", state: String = "", country: String = "", men: Int = 0, ladies: Int = 0,
                    page: String = "", spot: Spot? = nil) {
            self.id = id; self.club = club; self.course = course; self.city = city; self.state = state; self.country = country
            self.men = men; self.ladies = ladies; self.page = page; self.spot = spot
        }

        /// The club's name; the course's name is added when it says something more ("Birch Hill Golf Club – Short Course").
        public var title: String {
            let a = club.trimmingCharacters(in: .whitespaces), b = course.trimmingCharacters(in: .whitespaces)
            if a.isEmpty { return b.isEmpty ? "A course without a name" : b }
            if b.isEmpty || a.localizedCaseInsensitiveContains(b) { return a }
            if b.localizedCaseInsensitiveContains(a) { return b }
            return a + " – " + b
        }
        /// "Northfield, Sweden": the town and the country, as far as the service has them.
        public var place: String {
            var parts: [String] = []
            for p in [city, country] where !p.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(p.trimmingCharacters(in: .whitespaces)) }
            if parts.isEmpty, !state.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(state.trimmingCharacters(in: .whitespaces)) }
            return parts.joined(separator: ", ")
        }
        /// "3 men's tees · 2 ladies' tees"; empty when the service names none.
        public var teesLine: String {
            var parts: [String] = []
            if men > 0 { parts.append(men == 1 ? "1 men's tee" : "\(men) men's tees") }
            if ladies > 0 { parts.append(ladies == 1 ? "1 ladies' tee" : "\(ladies) ladies' tees") }
            return parts.joined(separator: " · ")
        }
    }

    /// One hole from one tee; 0 = not given, or not a number a hole can have.
    public struct HoleBox: Equatable, Sendable {
        public var par: Int
        public var index: Int
        public var metres: Int
    }

    /// One tee as the service has it.
    public struct TeeBox: Equatable, Sendable {
        public var name: String
        /// Course rating and slope: both, or neither.
        public var rating: Double?
        public var slope: Int?
        /// The rating of the first nine and of the second (since 0.5 both are taken: the editor shows them).
        public var frontRating: Double?
        public var frontSlope: Int?
        public var backRating: Double?
        public var backSlope: Int?
        /// The tee's whole length; nil when the service has none.
        public var metres: Int?
        /// 9 or 18 when the tee can be used here; anything else cannot.
        public var holeCount: Int
        public var holes: [HoleBox]
    }

    /// The whole course.
    public struct Detail: Equatable, Sendable {
        public var found: Found
        public var men: [TeeBox]
        public var ladies: [TeeBox]
        public func tees(_ who: Who) -> [TeeBox] { who == .men ? men : ladies }
        /// The list to show first: men's tees, or the ladies' when there are no men's.
        public var first: Who { men.isEmpty && !ladies.isEmpty ? .ladies : .men }
    }

    public enum Who: String, CaseIterable, Identifiable, Sendable {
        case men, ladies
        public var id: String { rawValue }
        public var title: String { self == .men ? "Men's tees" : "Ladies' tees" }
    }

    public enum Problem: Error, Equatable { case unreadable }

    /// A search answer: `{"courses": [ … ]}`. A line without an id or a name is left out.
    public static func readSearch(_ raw: Data) throws -> [Found] {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], let list = top["courses"] as? [Any] else { throw Problem.unreadable }
        return list.compactMap { ($0 as? [String: Any]).flatMap(found) }
    }

    /// One course: the course itself, or wrapped as `{"course": { … }}`.
    public static func readCourse(_ raw: Data) throws -> Detail {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw Problem.unreadable }
        let c = (top["course"] as? [String: Any]) ?? top
        guard let f = found(c) else { throw Problem.unreadable }
        let tees = c["tees"] as? [String: Any] ?? [:]
        func boxes(_ key: String) -> [TeeBox] { Array(((tees[key] as? [Any]) ?? []).compactMap { ($0 as? [String: Any]).map(teeBox) }.prefix(12)) }
        var d = Detail(found: f, men: boxes("male"), ladies: boxes("female"))
        d.found.men = d.men.count; d.found.ladies = d.ladies.count
        return d
    }

    private static func found(_ c: [String: Any]) -> Found? {
        // The id is a short word; a service that still numbers its courses is understood too.
        // It is kept exactly as the service wrote it: the course is asked for by this very word.
        guard let id = text(c["id"]) ?? number(c["id"]).flatMap({ $0 == $0.rounded() && $0 >= 0 && $0 < 1e15 ? String(Int($0)) : nil }), isID(id) else { return nil }
        let club = text(c["club_name"]) ?? "", course = text(c["course_name"]) ?? ""
        guard !(club.isEmpty && course.isEmpty) else { return nil }
        let loc = c["location"] as? [String: Any] ?? [:]
        let counts = c["tees"] as? [String: Any] ?? [:]
        // A search line carries how many tees; a whole course carries the tees themselves.
        func howMany(_ key: String) -> Int { whole(counts[key]) ?? (counts[key] as? [Any])?.count ?? 0 }
        var spot: Spot?
        if let lat = number(loc["latitude"]), let lon = number(loc["longitude"]) {
            let s = Spot(lat: lat, lon: lon)
            if s.isValid { spot = s }
        }
        // The service calls it "scorecard_url"; what it holds is the club's web page.
        return Found(id: id, club: club, course: course, city: text(loc["city"]) ?? "", state: text(loc["state"]) ?? "",
                     country: text(loc["country"]) ?? "", men: max(0, howMany("male")), ladies: max(0, howMany("female")),
                     page: (c["scorecard_url"] as? String).flatMap(page) ?? "", spot: spot)
    }

    // MARK: A club's web page

    /// A web address as it may be kept and opened: "http" or "https", a host with a dot, no name-and-password in
    /// it, no spaces, at most 300 letters. A typed "www.club.se" gets "https://" in front. nil for anything else.
    public static func page(_ typed: String) -> String? {
        var t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t.count <= 300, !t.unicodeScalars.contains(where: { $0.properties.isWhitespace || $0.value < 0x21 || $0.value == 0x7F }) else { return nil }
        if !t.contains("://") { t = "https://" + t }
        guard let parts = URLComponents(string: t), let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = parts.host, host.contains("."), !host.hasPrefix("."), !host.hasSuffix("."), parts.user == nil, parts.password == nil,
              parts.url != nil else { return nil }
        return t
    }
    /// "club.se" — where a page is, to say on its button; the page itself when it has no host.
    public static func pageHost(_ page: String) -> String {
        guard let host = URLComponents(string: page)?.host?.lowercased() else { return page }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private static func teeBox(_ t: [String: Any]) -> TeeBox {
        let holes: [HoleBox] = Array(((t["holes"] as? [Any]) ?? []).prefix(18)).map { any in
            let h = any as? [String: Any] ?? [:]
            let par = whole(h["par"]) ?? 0, index = whole(h["handicap"]) ?? 0
            return HoleBox(par: Course.pars.contains(par) ? par : 0, index: (1...18).contains(index) ? index : 0,
                           metres: length(metres: h["meters"], yards: h["yardage"], upTo: 900) ?? 0)
        }
        let said = whole(t["number_of_holes"]) ?? 0
        let (rating, slope) = pair(t["course_rating"], t["slope_rating"], rating: 20...90)
        let (fr, fs) = pair(t["front_course_rating"], t["front_slope_rating"], rating: 20...50)
        let (br, bs) = pair(t["back_course_rating"], t["back_slope_rating"], rating: 20...50)
        return TeeBox(name: String((text(t["tee_name"]) ?? "").prefix(30)), rating: rating, slope: slope, frontRating: fr, frontSlope: fs,
                      backRating: br, backSlope: bs,
                      metres: length(metres: t["total_meters"], yards: t["total_yards"], upTo: 9000),
                      holeCount: [9, 18].contains(said) ? said : holes.count, holes: holes)
    }

    /// Course rating and slope, only as a pair and only when both are numbers a slope table can hold.
    private static func pair(_ rating: Any?, _ slope: Any?, rating range: ClosedRange<Double>) -> (Double?, Int?) {
        guard let r = number(rating), let s = whole(slope), range.contains(r), (55...155).contains(s) else { return (nil, nil) }
        return ((r * 10).rounded() / 10, s)
    }

    /// Metres as given; else yards turned into metres (1 yard = 0.9144 m).
    private static func length(metres: Any?, yards: Any?, upTo: Int) -> Int? {
        if let m = whole(metres), (1...upTo).contains(m) { return m }
        // Checked BEFORE it is made a whole number: a huge value cannot be one, and the app would stop.
        if let y = number(yards), y > 0, y * 0.9144 < Double(upTo) + 1 {
            let m = Int((y * 0.9144).rounded())
            if (1...upTo).contains(m) { return m }
        }
        return nil
    }

    private static func text(_ any: Any?) -> String? {
        guard let s = any as? String else { return nil }
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : String(t.prefix(120))
    }
    private static func number(_ any: Any?) -> Double? {
        if let n = any as? NSNumber {
            // true and false are not numbers (as a plain `is Bool` would also say of 0 and 1).
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
            let d = n.doubleValue
            return d.isFinite ? d : nil
        }
        if let s = any as? String, let d = Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")), d.isFinite { return d }
        return nil
    }
    private static func whole(_ any: Any?) -> Int? {
        guard let d = number(any), d == d.rounded(), abs(d) < 1_000_000 else { return nil }
        return Int(d)
    }

    // MARK: Into a course of this app

    /// "hole 4", "holes 3 and 7", "holes 3, 7 and 12" — so he knows which to check; more than six are counted.
    static func holesWord(_ numbers: [Int]) -> String {
        guard let last = numbers.last else { return "no hole" }
        if numbers.count == 1 { return "hole \(last)" }
        if numbers.count > 6 { return "\(numbers.count) holes" }
        return "holes " + numbers.dropLast().map(String.init).joined(separator: ", ") + " and \(last)"
    }

    /// What the editor is filled with, and the line that says how much came in.
    public struct Filled: Equatable, Sendable {
        public var name: String
        public var place: String
        public var holeCount: Int
        public var tees: [Tee]
        /// Holes 1 to `holeCount`.
        public var holes: [Hole]
        /// Tees of the service that have another number of holes than the course: not taken.
        public var leftOut: Int
        /// The numbers of the holes where the tees do not agree on par or index (the first tee's are taken).
        public var differ: [Int]
        /// Since 0.5: the club's web page (empty = none), the course's id at the service, and where it lies.
        public var page: String = ""
        public var serviceID: String = ""
        public var spot: Spot?
        /// What came in and what is missing, without the closing words.
        public var facts: String
        /// The line for the editor. `replaced` = the page held numbers before, and they are gone now.
        public func sentence(replaced: Bool) -> String {
            facts + (replaced ? " It replaced what was on the page." : "") + " Check it against the card, then press Save."
        }
        public var sentence: String { sentence(replaced: false) }
    }

    /// The course for the editor, from the men's or the ladies' tees. nil when that list has no tee of 9 or 18 holes.
    /// Par and index of a hole come from the first tee that has them (holes where another tee says otherwise are
    /// counted and said); every tee brings its own metres, and its length is their sum when every hole has one.
    /// Nothing the editor does not show is taken (not the tee's own 18-hole par), so no number he cannot see and
    /// change gives strokes. The service's ratings of each nine are taken since 0.5: the editor shows them.
    public static func fill(_ d: Detail, who: Who) -> Filled? {
        let all = d.tees(who)
        let usable = all.filter { [9, 18].contains($0.holeCount) }
        guard let count = usable.contains(where: { $0.holeCount == 18 }) ? 18 : (usable.isEmpty ? nil : 9) else { return nil }
        let boxes = usable.filter { $0.holeCount == count }
        var tees: [Tee] = []
        var holes = (1...count).map { Hole(number: $0) }
        var differs = Set<Int>()
        for (i, b) in boxes.enumerated() {
            var tee = Tee(name: b.name.isEmpty ? "Tee \(i + 1)" : b.name, courseRating: b.rating, slope: b.slope, lengthMetres: b.metres)
            if count == 9, tee.courseRating == nil, let r = b.frontRating, let s = b.frontSlope {
                // A nine-hole tee whose only rating is that of its nine: it is the tee's rating, shown in the editor.
                tee.courseRating = r; tee.slope = s
            }
            if count == 18 {
                // Each nine's own rating and slope (always as a pair): nine holes then get their exact strokes.
                tee.courseRating9 = b.frontRating; tee.slope9 = b.frontSlope
                tee.courseRating9Back = b.backRating; tee.slope9Back = b.backSlope
            }
            var sum = 0, lengths = 0
            for (n, h) in b.holes.prefix(count).enumerated() {
                if holes[n].par == 0 { holes[n].par = h.par } else if h.par != 0, h.par != holes[n].par { differs.insert(n) }
                if holes[n].index == 0 { holes[n].index = h.index } else if h.index != 0, h.index != holes[n].index { differs.insert(n) }
                if h.metres > 0 { holes[n].lengths[tee.id] = h.metres; sum += h.metres; lengths += 1 }
            }
            // The same figure the course page shows after Save: the sum of the holes, when every hole has a length.
            if lengths == count { tee.lengthMetres = sum }
            tees.append(tee)
        }
        var said = "Filled in from \(service): \(count) holes, \(tees.count == 1 ? "1 tee" : "\(tees.count) tees")."
        let noPar = holes.filter { $0.par == 0 }.count, noIndex = holes.filter { $0.index == 0 }.count
        if noPar > 0 { said += noPar == count ? " No hole has a par." : " \(noPar) \(noPar == 1 ? "hole has" : "holes have") no par." }
        if noIndex > 0 { said += noIndex == count ? " No hole has an index." : " \(noIndex) \(noIndex == 1 ? "hole has" : "holes have") no index." }
        if holes.allSatisfy({ $0.lengths.isEmpty }) { said += " No lengths." }
        let noRating = tees.filter { !$0.hasRating }.count
        if noRating > 0 { said += noRating == tees.count ? " No tee has a course rating and slope." : " \(noRating == 1 ? "1 tee" : "\(noRating) tees") without course rating and slope." }
        let nines = tees.filter { $0.courseRating9 != nil || $0.courseRating9Back != nil }.count
        if nines > 0 { said += " \(nines == 1 ? "1 tee" : "\(nines) tees") with the rating of each nine." }
        let odd = differs.sorted().map { $0 + 1 }
        if !odd.isEmpty { said += " On \(holesWord(odd)) the tees differ in par or index: the first tee's are taken." }
        let leftOut = all.count - boxes.count
        if leftOut > 0 { said += " \(leftOut == 1 ? "1 tee" : "\(leftOut) tees") with another number of holes left out." }
        return Filled(name: d.found.title, place: d.found.place, holeCount: count, tees: tees, holes: holes, leftOut: leftOut, differ: odd,
                      page: d.found.page, serviceID: d.found.id, spot: d.found.spot, facts: said)
    }

    // MARK: An invented answer (tests, and the app's own test runs — never the internet)

    public enum Sample {
        public static let keyForTests = "SAMPLEKEY1234"

        /// Three invented courses for any words; none for "nowhere".
        public static func search(_ words: String) -> Data {
            let none = words.lowercased().contains("nowhere")
            let courses: [[String: Any]] = none ? [] : [
                ["id": "b1rchh1l", "club_name": "Birch Hill Golf Club", "course_name": "Birch Hill Golf Club",
                 "location": ["address": "1 Fairway Road, Northfield", "city": "Northfield", "country": "Sweden", "latitude": 58.0, "longitude": 15.0],
                 "tees": ["male": 4, "female": 2], "scorecard_url": "https://www.birchhill.example/"],
                ["id": "b1rchsh0", "club_name": "Birch Hill Golf Club", "course_name": "Short Course",
                 "location": ["city": "Northfield", "country": "Sweden"], "tees": ["male": 1, "female": 1]],
                ["id": "lakes1de", "club_name": "Lakeside Links", "course_name": "",
                 "location": ["city": "Westbay", "state": "Coast", "country": "Spain"], "tees": ["male": 2]],
            ]
            return (try? JSONSerialization.data(withJSONObject: ["courses": courses])) ?? Data()
        }

        /// The whole invented course for an id of `search`; nil for any other id.
        public static func course(_ id: String) -> Data? {
            let pars = [4, 5, 3, 4, 4, 3, 5, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5, 4]
            let index = [7, 3, 15, 1, 11, 17, 5, 9, 13, 8, 16, 2, 10, 4, 18, 12, 6, 14]
            let metres = [340, 465, 150, 385, 320, 135, 480, 355, 330, 350, 160, 490, 345, 375, 140, 335, 470, 360]
            func holes(_ n: Int, shorter: Int, inMetres: Bool, withIndex: Bool = true) -> [[String: Any]] {
                (0..<n).map { i in
                    var h: [String: Any] = ["par": pars[i], "yardage": Int((Double(metres[i] - shorter) / 0.9144).rounded())]
                    if inMetres { h["meters"] = metres[i] - shorter }
                    if withIndex { h["handicap"] = index[i] }
                    return h
                }
            }
            func tee(_ name: String, _ rating: Any?, _ slope: Any?, shorter: Int, n: Int = 18, inMetres: Bool = true) -> [String: Any] {
                var t: [String: Any] = ["tee_name": name, "number_of_holes": n, "par_total": pars.prefix(n).reduce(0, +),
                                        "total_yards": Int((Double(metres.prefix(n).reduce(0, +) - shorter * n) / 0.9144).rounded()),
                                        "holes": holes(n, shorter: shorter, inMetres: inMetres)]
                if inMetres { t["total_meters"] = metres.prefix(n).reduce(0, +) - shorter * n }
                if let rating { t["course_rating"] = rating }
                if let slope { t["slope_rating"] = slope }
                return t
            }
            let course: [String: Any]
            switch id {
            case "b1rchh1l":
                var white = tee("White", 72.3, 133, shorter: 0)
                // The service's ratings of each nine: taken since 0.5 (the editor shows them).
                white["front_course_rating"] = 36.0; white["front_slope_rating"] = 131
                white["back_course_rating"] = 36.3; white["back_slope_rating"] = 135
                course = ["id": id, "club_name": "Birch Hill Golf Club", "course_name": "Birch Hill Golf Club",
                          "location": ["city": "Northfield", "country": "Sweden", "latitude": 58.0, "longitude": 15.0],
                          "tees": ["male": [white,
                                            // Lengths in yards only: they are turned into metres.
                                            tee("Yellow", 70.1, 128, shorter: 20, inMetres: false),
                                            // A slope no table can hold: this tee comes in without its rating.
                                            tee("Red", 66.4, 0, shorter: 55),
                                            tee("Junior", 31.0, 100, shorter: 150, n: 9)],
                                   "female": [tee("Red", 71.8, 126, shorter: 55), tee("Orange", 68.0, 118, shorter: 90)]]]
            case "b1rchsh0":
                course = ["id": id, "club_name": "Birch Hill Golf Club", "course_name": "Short Course",
                          "location": ["city": "Northfield", "country": "Sweden"],
                          "tees": ["male": [tee("Yellow", 33.4, 112, shorter: 60, n: 9)], "female": [tee("Red", 34.9, 115, shorter: 90, n: 9)]]]
            case "lakes1de":
                var blue = tee("Blue", "71,5", "130", shorter: 10, inMetres: false)
                blue["holes"] = holes(18, shorter: 10, inMetres: false, withIndex: false)
                course = ["course": ["id": id, "club_name": "Lakeside Links", "course_name": "",
                                     "location": ["city": "Westbay", "state": "Coast", "country": "Spain"],
                                     "tees": ["male": [blue, ["tee_name": "Pitch", "number_of_holes": 6, "holes": holes(6, shorter: 200, inMetres: true)]]]]]
            default: return nil
            }
            return try? JSONSerialization.data(withJSONObject: course)
        }
    }
}
