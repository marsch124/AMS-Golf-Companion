import Foundation

// "Ready for the round" (since 0.7): what is still missing before a round, said at home in plain words, not found
// out at the first tee. Pure: the screen only shows these lines.

public enum ReadyCheck {
    /// What a course still lacks, the thing that stops a round first. Empty = nothing is missing.
    public static func lines(_ course: Course) -> [String] {
        var out: [String] = []
        if let missing = course.missing { out.append("You cannot start here yet. \(missing)") }
        if let problem = course.indexProblem { out.append("\(problem) You get no strokes here.") }
        let unrated = course.tees.filter { !$0.hasRating }.map { $0.name.isEmpty ? "One tee" : $0.name }
        if !unrated.isEmpty {
            out.append("\(list(unrated)) \(unrated.count == 1 ? "has" : "have") no course rating and slope: no strokes from there.")
        }
        let open = course.holes.isEmpty ? 0 : course.holeCount - course.holesPlaced
        if open >= course.holeCount { out.append("No hole is on the map: no picture and no metres to the green.") }
        else if open > 0 { out.append("\(open) of \(course.holeCount) holes \(open == 1 ? "is" : "are") not on the map: no picture and no metres there.") }
        return out
    }

    /// What the handicap lacks; nil when it is there and fresh.
    public static func line(handicap: HandicapEntry?, today: String = Day.today) -> String? {
        guard let handicap else { return "No handicap yet: you get no strokes." }
        return HandicapAge.isStale(readOn: handicap.day, today: today) ? "Your handicap is more than \(HandicapAge.staleAfterDays) days old. Look in Min Golf." : nil
    }

    /// The courses, the one played last on top: that is most likely where the next round is.
    public static func order(_ courses: [Course], rounds: [Round]) -> [Course] {
        func last(_ c: Course) -> String { rounds.filter { $0.courseID == c.id }.map(\.day).max() ?? "" }
        return courses.enumerated().sorted { a, b in
            let x = last(a.element), y = last(b.element)
            return x == y ? a.offset < b.offset : x > y
        }.map(\.element)
    }

    /// "Yellow", "Yellow and Red", "Yellow, Red and White".
    static func list(_ names: [String]) -> String {
        names.count < 2 ? names.joined() : names.dropLast().joined(separator: ", ") + " and " + names.last!
    }
}

public extension Round {
    /// Being played today: the app opens on its hole, on the device it is scored on.
    func isPlayedToday(_ today: String = Day.today) -> Bool { inProgress && day == today }
    /// Never finished, from a day before today: the first screen offers to finish it.
    func isLeftOver(_ today: String = Day.today) -> Bool { inProgress && day < today }
}
