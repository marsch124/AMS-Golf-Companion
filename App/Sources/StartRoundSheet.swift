import SwiftUI
import GolfCore

/// Start a round (green): the course, the tee, 9 or 18 holes — all picked, nothing typed. Cancel and Start.
struct StartRoundSheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var courseID = ""
    @State private var teeID = ""
    @State private var part = RoundPart.first9
    @State private var ready = false
    /// Start was pressed and the round is there: a second tap does nothing.
    @State private var begun = false

    private var courses: [Course] { store.data.liveCourses.filter(\.canBePlayed) }
    private var course: Course? { courses.first { $0.id == courseID } }
    private var tee: Tee? { course?.tee(teeID) }

    var body: some View {
        NavigationStack {
            Page {
                PartHeading(text: "Course", colour: Theme.play).padding(.leading, 4)
                ForEach(courses) { c in
                    ChoiceButton(title: c.place.isEmpty ? c.name : "\(c.name) · \(c.place)", symbol: nil, chosen: c.id == courseID, colour: Theme.play, id: "start-course-\(c.id)") { pick(c) }
                }
                // A course that is missing from the list says why.
                ForEach(store.data.liveCourses.filter { !$0.canBePlayed }) { c in
                    NoticeLine(text: "\(c.name): \(c.missing ?? "") Finish it in Courses to play there.")
                }
                if let course {
                    PartHeading(text: "Tee", colour: Theme.play).padding(.top, 4).padding(.leading, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.gap), count: min(3, max(1, course.tees.count))), spacing: Theme.gap) {
                        ForEach(course.tees) { t in
                            ChoiceButton(title: t.name, symbol: nil, chosen: t.id == teeID, colour: Theme.play, id: "start-tee-\(t.name)") { teeID = t.id }
                        }
                    }
                    PartHeading(text: "Holes", colour: Theme.play).padding(.top, 4).padding(.leading, 4)
                    HStack(spacing: Theme.gap) {
                        ForEach(RoundPart.choices(for: course)) { p in
                            ChoiceButton(title: course.holeCount == 9 ? "9 holes" : p.title, symbol: nil, chosen: p == part, colour: Theme.play, id: "start-part-\(p.rawValue)") { part = p }
                        }
                    }
                    strokesLine(course)
                }
                Button { begin() } label: { Label("Start round", systemImage: "flag.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.play))
                    .padding(.top, 4)
                    .accessibilityIdentifier("start-go")
            }
            .navigationTitle("Start a round")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("start-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { begin() }.fontWeight(.semibold).accessibilityIdentifier("start-go-top")
                }
            }
        }
        .tint(Theme.play)
        .macSheet()
        .notSavedAlert()
        .onAppear(perform: prepare)
    }

    /// What the handicap gives on these holes — said before the round starts.
    @ViewBuilder private func strokesLine(_ course: Course) -> some View {
        if let tee {
            let h = store.handicapNow
            let playing = RoundMaker.playing(course: course, tee: tee, numbers: part.numbers.filter { course.hole($0) != nil }, index: h?.index)
            Card(wash: playing.strokes == nil ? Theme.storage : Theme.handicap) {
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: "person.text.rectangle.fill", colour: Theme.handicap, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        if let strokes = playing.strokes, let h {
                            Text("You get \(count(strokes, "stroke"))").font(.headline)
                            Text("Handicap \(h.index.formatted(.number.precision(.fractionLength(1)))) on these \(count(part.numbers.count, "hole"))")
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else if let why = playing.why {
                            Text("No strokes on this round").font(.headline)
                            Text(why.line + " " + why.fix).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("start-strokes")
        }
    }

    private func pick(_ c: Course) {
        courseID = c.id
        if c.tee(teeID) == nil { teeID = c.tees.first?.id ?? "" }
        if !RoundPart.choices(for: c).contains(part) { part = .first9 }
    }

    /// Starts where the last round was played: the same course and tee.
    private func prepare() {
        guard !ready else { return }
        ready = true
        let last = store.data.liveRounds.first { r in courses.contains { $0.id == r.courseID } }
        if let c = courses.first(where: { $0.id == last?.courseID }) ?? courses.first {
            teeID = c.tee(last?.teeID ?? "")?.id ?? ""
            pick(c)
        }
    }

    private func begin() {
        guard !begun, let course, let tee, let round = store.startRound(course: course, tee: tee, part: part) else { return }
        begun = true
        dismiss()
        nav.open(.hole(round.id))
    }
}
