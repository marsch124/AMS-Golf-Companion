import Foundation

// "Check against the internet" (since 0.5): a course that is already in the app is laid beside the same course at
// the course service, and every number that differs is listed — a new slope table, a hole that got longer, a tee
// the app does not have. He ticks what he wants; the editor takes those, and nothing is saved before Save.
// Pure: no screen, no internet. 🚨 The examples in the tests are invented.

public enum CourseCheck {
    /// One thing that differs, as one line with a switch.
    public struct Change: Equatable, Identifiable, Sendable {
        public var id: String
        /// "Yellow: course rating and slope 68.9 / 124 → 69.1 / 126"
        public var text: String
        /// It fills something that is empty here and replaces nothing: switched on from the start.
        public var fillsGap: Bool
    }

    public struct Report: Equatable, Sendable {
        public var changes: [Change]
        /// Tees here that the service does not have: nothing to lay beside them.
        public var notThere: [String]
        /// "3 things differ. Switch on what you want to take." / "Nothing differs …"
        public var headline: String
    }

    /// A number of a slope table, as the screens write it ("68.9", or "68,9" where a comma is used).
    public static func number(_ d: Double) -> String { d.formatted(.number.precision(.fractionLength(1))) }

    /// The men's or the ladies' tees of the service — whichever has more of the course's own tees in it
    /// (by rating and slope, then by name). Men's when it is a draw.
    public static func side(of d: CourseSearch.Detail, for mine: Course) -> CourseSearch.Who {
        func score(_ who: CourseSearch.Who) -> Int {
            guard let f = CourseSearch.fill(d, who: who) else { return -1 }
            return matched(mine, f).filter { $0.sure }.count
        }
        let men = score(.men), ladies = score(.ladies)
        if men < 0, ladies >= 0 { return .ladies }
        return ladies > men ? .ladies : .men
    }

    /// Everything that differs between the course here and the same course at the service.
    public static func compare(_ mine: Course, with theirs: CourseSearch.Filled) -> Report {
        guard mine.holeCount == theirs.holeCount else {
            return Report(changes: [], notThere: [], headline: "The service has this course with \(theirs.holeCount) holes; here it has \(mine.holeCount). Nothing can be laid side by side.")
        }
        let steps = plan(mine, theirs)
        let pairs = matched(mine, theirs)
        let notThere = mine.tees.enumerated().filter { i, _ in !pairs.contains { $0.mine == i } }.map { $0.element.name }
        let n = steps.count
        let headline = n == 0 ? "Nothing differs: every number the service has is the same as here."
            : "\(n) \(n == 1 ? "thing differs" : "things differ"). Switch on what you want to take."
        return Report(changes: steps.map(\.change), notThere: notThere, headline: headline)
    }

    /// The course with the chosen changes taken. Which course of the service it is (so the next check asks once,
    /// not twice) and where it lies are remembered only when it plainly is this course: something was taken from
    /// it, or nothing differs at all. A look at the wrong course — "Take nothing", or one with another number of
    /// holes — leaves no trace.
    public static func take(_ ids: Set<String>, of theirs: CourseSearch.Filled, into mine: Course) -> Course {
        guard mine.holeCount == theirs.holeCount else { return mine }
        var out = mine
        let steps = plan(mine, theirs)
        let taken = steps.filter { ids.contains($0.change.id) }
        for step in taken { step.apply(&out) }
        guard !taken.isEmpty || steps.isEmpty else { return out }
        if !theirs.serviceID.isEmpty { out.serviceID = theirs.serviceID }
        if let spot = theirs.spot { out.spot = spot }
        return out
    }

    /// "Taken from golfcourseapi.com: 3 changes. Check them, then press Save."
    public static func sentence(taken: Int) -> String {
        taken == 0 ? "Nothing was taken from \(CourseSearch.service)."
            : "Taken from \(CourseSearch.service): \(taken) \(taken == 1 ? "change" : "changes"). Check \(taken == 1 ? "it" : "them"), then press Save."
    }

    // MARK: Which tee is which

    private struct Pair { var mine: Int; var theirs: Int; var sure: Bool }

    private static func plain(_ t: String) -> String {
        t.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
    private static func total(_ tee: Tee, _ holes: [Hole], _ count: Int) -> Int? {
        let all = holes.prefix(count).compactMap { $0.lengths[tee.id] }
        return all.count == count && count > 0 ? all.reduce(0, +) : tee.lengthMetres
    }

    /// A tee here and its tee there: by name; else the one tee there with the same rating and slope; else the one
    /// with the same length. `sure` = the numbers agree as well as the name (used to choose men's or ladies').
    private static func matched(_ mine: Course, _ theirs: CourseSearch.Filled) -> [Pair] {
        var pairs: [Pair] = []
        var taken = Set<Int>()
        func free(_ j: Int) -> Bool { !taken.contains(j) }
        func sameRating(_ a: Tee, _ b: Tee) -> Bool { a.hasRating && a.courseRating == b.courseRating && a.slope == b.slope }
        for (i, t) in mine.tees.enumerated() {
            guard let j = theirs.tees.indices.first(where: { free($0) && !plain(t.name).isEmpty && plain(theirs.tees[$0].name) == plain(t.name) }) else { continue }
            taken.insert(j); pairs.append(Pair(mine: i, theirs: j, sure: sameRating(t, theirs.tees[j])))
        }
        for (i, t) in mine.tees.enumerated() where !pairs.contains(where: { $0.mine == i }) {
            let same = theirs.tees.indices.filter { free($0) && sameRating(t, theirs.tees[$0]) }
            guard same.count == 1 else { continue }
            taken.insert(same[0]); pairs.append(Pair(mine: i, theirs: same[0], sure: true))
        }
        for (i, t) in mine.tees.enumerated() where !pairs.contains(where: { $0.mine == i }) {
            guard let length = total(t, mine.holes, mine.holeCount) else { continue }
            let same = theirs.tees.indices.filter { free($0) && total(theirs.tees[$0], theirs.holes, theirs.holeCount) == length }
            guard same.count == 1 else { continue }
            taken.insert(same[0]); pairs.append(Pair(mine: i, theirs: same[0], sure: false))
        }
        return pairs
    }

    // MARK: What differs

    private struct Step { var change: Change; var apply: (inout Course) -> Void }

    private static func both(_ rating: Double?, _ slope: Int?) -> String {
        guard let rating, let slope else { return "none" }
        return "\(number(rating)) / \(slope)"
    }
    /// "hole 4 from 340 to 352" for up to three holes; nil for more (then the holes are only named).
    private static func each(_ list: [(number: Int, was: Int, now: Int)]) -> String? {
        guard !list.isEmpty, list.count <= 3 else { return nil }
        return list.map { "hole \($0.number) from \($0.was == 0 ? "none" : "\($0.was)") to \($0.now)" }.joined(separator: ", ")
    }

    private static func plan(_ mine: Course, _ theirs: CourseSearch.Filled) -> [Step] {
        var steps: [Step] = []
        let count = mine.holeCount
        func theirHole(_ n: Int) -> Hole? { theirs.holes.first { $0.number == n } }

        // Par and index: the course's, not a tee's.
        var pars: [(number: Int, was: Int, now: Int)] = [], indexes: [(number: Int, was: Int, now: Int)] = []
        for h in mine.sortedHoles.prefix(count) {
            guard let t = theirHole(h.number) else { continue }
            if t.par > 0, t.par != h.par { pars.append((h.number, h.par, t.par)) }
            if t.index > 0, t.index != h.index { indexes.append((h.number, h.index, t.index)) }
        }
        func holeStep(_ id: String, _ word: String, _ list: [(number: Int, was: Int, now: Int)], _ set: @escaping (inout Hole, Int) -> Void) {
            guard !list.isEmpty else { return }
            let text = each(list).map { "\(word): \($0)" } ?? "\(word) of \(CourseSearch.holesWord(list.map(\.number)))"
            steps.append(Step(change: Change(id: id, text: text, fillsGap: list.allSatisfy { $0.was == 0 })) { c in
                for item in list { if let i = c.holes.firstIndex(where: { $0.number == item.number }) { set(&c.holes[i], item.now) } }
            })
        }
        holeStep("par", "Par", pars) { $0.par = $1 }
        holeStep("index", "Index", indexes) { $0.index = $1 }

        let pairs = matched(mine, theirs)
        for p in pairs {
            let m = mine.tees[p.mine], t = theirs.tees[p.theirs]
            if t.hasRating, m.courseRating != t.courseRating || m.slope != t.slope {
                steps.append(Step(change: Change(id: "rating-\(m.id)", text: "\(m.name): course rating and slope \(both(m.courseRating, m.slope)) → \(both(t.courseRating, t.slope))",
                                                 fillsGap: m.courseRating == nil && m.slope == nil)) { c in
                    if let i = c.tees.firstIndex(where: { $0.id == m.id }) { c.tees[i].courseRating = t.courseRating; c.tees[i].slope = t.slope }
                })
            }
            if count == 18 {
                if t.courseRating9 != nil, t.slope9 != nil, m.courseRating9 != t.courseRating9 || m.slope9 != t.slope9 {
                    steps.append(Step(change: Change(id: "front-\(m.id)", text: "\(m.name), holes 1–9: rating and slope \(both(m.courseRating9, m.slope9)) → \(both(t.courseRating9, t.slope9))",
                                                     fillsGap: m.courseRating9 == nil && m.slope9 == nil)) { c in
                        if let i = c.tees.firstIndex(where: { $0.id == m.id }) { c.tees[i].courseRating9 = t.courseRating9; c.tees[i].slope9 = t.slope9 }
                    })
                }
                if t.courseRating9Back != nil, t.slope9Back != nil, m.courseRating9Back != t.courseRating9Back || m.slope9Back != t.slope9Back {
                    steps.append(Step(change: Change(id: "back-\(m.id)", text: "\(m.name), holes 10–18: rating and slope \(both(m.courseRating9Back, m.slope9Back)) → \(both(t.courseRating9Back, t.slope9Back))",
                                                     fillsGap: m.courseRating9Back == nil && m.slope9Back == nil)) { c in
                        if let i = c.tees.firstIndex(where: { $0.id == m.id }) { c.tees[i].courseRating9Back = t.courseRating9Back; c.tees[i].slope9Back = t.slope9Back }
                    })
                }
            }
            var metres: [(number: Int, was: Int, now: Int)] = []
            for h in mine.sortedHoles.prefix(count) {
                guard let now = theirHole(h.number)?.lengths[t.id], now > 0, h.lengths[m.id] != now else { continue }
                metres.append((h.number, h.lengths[m.id] ?? 0, now))
            }
            if !metres.isEmpty {
                var text = "\(m.name): metres, " + (each(metres) ?? CourseSearch.holesWord(metres.map(\.number)))
                if each(metres) == nil, let was = total(m, mine.holes, count), let now = total(t, theirs.holes, count), was != now { text += " (\(was) → \(now) m in all)" }
                steps.append(Step(change: Change(id: "metres-\(m.id)", text: text, fillsGap: metres.allSatisfy { $0.was == 0 })) { c in
                    for item in metres { if let i = c.holes.firstIndex(where: { $0.number == item.number }) { c.holes[i].lengths[m.id] = item.now } }
                    if let i = c.tees.firstIndex(where: { $0.id == m.id }) {
                        let all = c.holes.prefix(count).compactMap { $0.lengths[m.id] }
                        if all.count == count { c.tees[i].lengthMetres = all.reduce(0, +) }
                    }
                })
            }
        }
        // A tee the service has and the course does not.
        for (j, t) in theirs.tees.enumerated() where !pairs.contains(where: { $0.theirs == j }) {
            var facts: [String] = []
            if t.hasRating { facts.append(both(t.courseRating, t.slope)) }
            if let m = total(t, theirs.holes, count) { facts.append("\(m) m") }
            let text = "A tee that is not here: \(t.name)" + (facts.isEmpty ? "" : " (" + facts.joined(separator: ", ") + ")")
            steps.append(Step(change: Change(id: "tee-\(j)-\(plain(t.name))", text: text, fillsGap: false)) { c in
                var tee = t
                // Its own id here, so it can never be mistaken for a tee the course already has.
                tee.id = newID("tee")
                c.tees.append(tee)
                for i in c.holes.indices {
                    if let m = theirHole(c.holes[i].number)?.lengths[t.id], m > 0 { c.holes[i].lengths[tee.id] = m }
                }
            })
        }
        if mine.clubPage.isEmpty, !theirs.page.isEmpty {
            steps.append(Step(change: Change(id: "page", text: "The club's web page: \(CourseSearch.pageHost(theirs.page))", fillsGap: true)) { $0.clubPage = theirs.page })
        }
        return steps
    }
}
