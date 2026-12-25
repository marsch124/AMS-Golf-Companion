import Foundation

// Invented sample data for pictures, tests and the `-demo` start. 🚨 Nothing here is real: the courses, the
// lengths, the ratings and the rounds are made up.

public extension GolfData {
    /// Two invented courses, a handicap, three finished rounds and (optionally) one round in progress.
    static func sample(now: Date = Date(), inProgress: Bool = true, calendar: Calendar = .current) -> GolfData {
        func day(_ back: Int) -> String { Day.text(calendar.date(byAdding: .day, value: -back, to: now) ?? now, calendar: calendar) }
        let stamp = now.toMillisecond

        // Birch Hill: 18 holes, par 72, two tees.
        let yellow = Tee(id: "birch-yellow", name: "Yellow", par: 72, courseRating: 70.1, slope: 128, lengthMetres: 5490)
        let red = Tee(id: "birch-red", name: "Red", par: 72, courseRating: 66.0, slope: 114, lengthMetres: 4720)
        let pars = [4, 5, 3, 4, 4, 3, 5, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5, 4]
        let indexes = [7, 3, 15, 1, 11, 17, 5, 9, 13, 8, 16, 2, 10, 4, 18, 12, 6, 14]
        let metres = [345, 452, 148, 372, 318, 131, 468, 336, 307, 329, 142, 471, 322, 361, 127, 311, 455, 295]
        let birch = Course(id: "course-birch", name: "Birch Hill", place: "Lakeside", holeCount: 18, tees: [yellow, red],
                           holes: (0..<18).map { Hole(number: $0 + 1, par: pars[$0], index: indexes[$0], lengths: ["birch-yellow": metres[$0], "birch-red": Int(Double(metres[$0]) * 0.86)]) },
                           now: stamp)
        // Harbour Nine: a 9-hole course, par 35 (70 over 18).
        let white = Tee(id: "harbour-white", name: "White", par: 70, courseRating: 67.4, slope: 119, lengthMetres: 2510)
        let hp = [4, 3, 4, 5, 4, 3, 4, 4, 4], hi = [3, 9, 5, 1, 7, 8, 2, 6, 4], hm = [301, 134, 322, 446, 288, 152, 339, 270, 258]
        let harbour = Course(id: "course-harbour", name: "Harbour Nine", place: "Old Port", holeCount: 9, tees: [white],
                             holes: (0..<9).map { Hole(number: $0 + 1, par: hp[$0], index: hi[$0], lengths: ["harbour-white": hm[$0]]) }, now: stamp)

        let handicap = HandicapEntry(id: "hcp-sample-2", day: day(12), index: 18.4, now: stamp)
        let earlier = HandicapEntry(id: "hcp-sample-1", day: day(75), index: 19.6, now: stamp)

        func played(_ course: Course, _ tee: Tee, _ part: RoundPart, back: Int, _ scores: [(Int, Int, Fairway?)], finished: Bool) -> Round {
            let start = (calendar.date(byAdding: .day, value: -back, to: now) ?? now).toMillisecond
            var r = RoundMaker.start(course: course, tee: tee, part: part, handicap: 18.4, day: day(back), now: start)!
            r.id = "round-sample-\(back)-\(part.rawValue)"
            for (i, s) in scores.enumerated() where i < r.holes.count {
                r.save(hole: r.holes[i].number, strokes: s.0, putts: s.1, fairway: s.2, now: start.addingTimeInterval(Double(i + 1) * 720).toMillisecond)
            }
            if finished { r.finish(now: start.addingTimeInterval(Double(scores.count + 1) * 720).toMillisecond) }
            return r
        }
        // A finished nine: 42 strokes, 16 putts.
        let nine = played(birch, yellow, .first9, back: 3,
                          [(5, 2, .hit), (6, 2, .left), (3, 1, nil), (5, 2, .hit), (4, 1, .hit), (4, 2, nil), (6, 2, .right), (5, 2, .hit), (4, 2, .left)], finished: true)
        // A finished eighteen.
        let eighteen = played(birch, yellow, .all18, back: 9,
                              [(5, 2, .hit), (6, 2, .hit), (4, 2, nil), (6, 3, .left), (5, 2, .hit), (3, 1, nil), (7, 2, .right), (5, 2, .hit), (5, 2, .hit),
                               (5, 2, .left), (4, 2, nil), (6, 2, .hit), (5, 2, .right), (6, 3, .hit), (3, 1, nil), (5, 2, .hit), (6, 2, .left), (5, 2, .hit)], finished: true)
        // A nine on the short course.
        let short = played(harbour, white, .first9, back: 16,
                           [(5, 2, .hit), (4, 2, nil), (5, 2, .left), (6, 2, .hit), (5, 2, .hit), (3, 1, nil), (5, 2, .right), (5, 3, .hit), (4, 1, .hit)], finished: true)
        // An older round with its totals only, as brought in from notes.
        var old = Round(id: "round-sample-old", day: day(60), startedAt: (calendar.date(byAdding: .day, value: -60, to: now) ?? now).toMillisecond,
                        courseID: birch.id, courseName: birch.name, teeID: red.id, teeName: red.name,
                        totalHoles: 9, totalStrokes: 47, totalPoints: 14, note: "Windy. Lost two balls on the fourth.", now: stamp)
        old.finishedAt = old.startedAt
        var rounds = [nine, eighteen, short, old]
        if inProgress {
            // Being played right now: four holes in, on the back nine.
            rounds.insert(played(birch, yellow, .second9, back: 0, [(5, 2, .hit), (3, 1, nil), (6, 2, .left), (5, 2, .hit)], finished: false), at: 0)
        }
        return GolfData(courses: [birch, harbour], rounds: rounds, handicaps: [handicap, earlier])
    }
}
