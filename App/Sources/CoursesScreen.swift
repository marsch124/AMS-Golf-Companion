import SwiftUI
import GolfCore

/// Courses (orange): every course with its tees and holes. Add one from the internet, a photo of its card, or by typing.
struct CoursesScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    @State private var opened = false

    var body: some View {
        Page {
            ForEach(store.data.liveCourses) { c in
                Button { nav.open(.course(c.id)) } label: {
                    Card {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "map.fill", colour: Theme.courses, size: 38)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(c.name).font(.headline).foregroundStyle(.primary)
                                Text(line(c)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                if let missing = c.missing {
                                    Text(missing + " It cannot be played yet.").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                                }
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("course-row-\(c.id)")
            }
            if store.data.liveCourses.isEmpty {
                Card { Text("No course yet. Add the first one: find it on the internet, or use its scorecard.").font(.subheadline).foregroundStyle(.secondary) }
                    .accessibilityIdentifier("courses-none")
            }
            Button { adding = true } label: { Label("Add a course", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(colour: Theme.courses))
                .accessibilityIdentifier("courses-add")
        }
        .navigationTitle("Courses")
        .inlineTitle()
        .tint(Theme.courses)
        .screenID("courses-screen")
        .sheet(isPresented: $adding) { CourseEditor(course: Course(holeCount: 18)) }
        .onAppear {
            // Pictures: `-sheet find` opens a new course with the search on top.
            guard store.isTestRun, !opened else { return }
            opened = true
            if PictureArgs.sheet == "find" { adding = true }
        }
    }

    private func line(_ c: Course) -> String {
        var parts: [String] = []
        if !c.place.isEmpty { parts.append(c.place) }
        parts.append(count(c.holeCount, "hole"))
        if let par = c.par { parts.append("par \(par)") }
        if !c.tees.isEmpty { parts.append(count(c.tees.count, "tee")) }
        return parts.joined(separator: " · ")
    }
}

/// One course: its tees with course rating and slope, and every hole with par, index and length.
struct CourseScreen: View {
    let courseID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var changing = false
    @State private var placing = false
    @State private var confirmRemove = false
    @State private var opened = false
    @State private var teeID = ""

    var body: some View {
        Group {
            if let c = store.data.course(courseID) {
                Page {
                    Card(wash: Theme.courses) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "map.fill", colour: Theme.courses, size: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(c.name).font(.headline)
                                Text([c.place, count(c.holeCount, "hole"), c.par.map { "par \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    // The club's own page: its scorecard and slope table, one tap away (since 0.5).
                    if let page = CourseSearch.page(c.clubPage), let url = URL(string: page) {
                        Link(destination: url) {
                            VStack(spacing: 0) {
                                Label("The club's page", systemImage: "safari.fill")
                                Text("Opens \(CourseSearch.pageHost(page)) in your browser").font(.footnote.weight(.regular)).opacity(0.85)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }
                        .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 50))
                        .accessibilityIdentifier("course-page")
                    }
                    if let missing = c.missing { NoticeLine(text: missing + " The course cannot be played until every hole has its par.") }
                    else if let problem = c.indexProblem { NoticeLine(text: problem + " Without every hole's index you get no strokes here.") }
                    PartHeading(text: "Tees", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                    VStack(spacing: 0) {
                        tableRow(["Tee", "Rating", "Slope", "Metres"], header: true)
                        ForEach(c.tees) { t in
                            tableRow([t.name, t.courseRating.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–", t.slope.map(String.init) ?? "–",
                                      (t.lengthMetres ?? length(c, t)).map(String.init) ?? "–"])
                            if t.id != c.tees.last?.id { Divider().padding(.leading, 8) }
                        }
                    }
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .accessibilityIdentifier("course-tees")
                    if c.tees.contains(where: { !$0.hasRating }) {
                        Text("A tee without course rating and slope gives no strokes.").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
                    }
                    // Each nine's own rating and slope, for the tees that have them (since 0.5).
                    if c.holeCount == 18, let nines = nineLines(c) {
                        Text(nines).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
                            .accessibilityIdentifier("course-nines")
                    }
                    if !c.holes.isEmpty {
                        PartHeading(text: "Holes", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                        if c.tees.count > 1 {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: Theme.gap) {
                                    ForEach(c.tees) { t in
                                        ChoiceButton(title: t.name, symbol: nil, chosen: t.id == shownTee(c)?.id, colour: Theme.courses, id: "course-tee-\(t.name)") { teeID = t.id }
                                            .frame(minWidth: 84)
                                    }
                                }
                            }
                        }
                        VStack(spacing: 0) {
                            tableRow(["Hole", "Par", "Index", "Metres"], header: true)
                            ForEach(c.sortedHoles) { h in
                                tableRow(["\(h.number)", h.par > 0 ? "\(h.par)" : "–", h.index > 0 ? "\(h.index)" : "–",
                                          shownTee(c).flatMap { h.lengths[$0.id] }.map(String.init) ?? "–"])
                                if h.number != c.sortedHoles.last?.number { Divider().padding(.leading, 8) }
                            }
                        }
                        .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("course-holes")
                        // Where the holes lie on the map: how many are placed, and the way to place them.
                        PartHeading(text: "On the map", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                        Card {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.placedLine ?? "No hole is on the map yet").font(.subheadline.weight(.semibold))
                                Text("A hole on the map shows its picture on the hole screen and, on iPhone and iPad, the metres to the green.")
                                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                if let credit = c.creditLine {
                                    Text(credit + ".").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("course-placed")
                        Button { placing = true } label: { Label("Place the holes on the map", systemImage: "mappin.and.ellipse") }
                            .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("course-place")
                    }
                    Button { changing = true } label: { Label("Change this course", systemImage: "pencil") }
                        .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("course-change")
                    Button { confirmRemove = true } label: { Label("Remove this course", systemImage: "trash") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage, height: 40)).accessibilityIdentifier("course-remove")
                }
                .sheet(isPresented: $changing) { CourseEditor(course: c) }
                .bigPage(isPresented: $placing) { PlaceHolesScreen(courseID: c.id) }
                .onAppear {
                    guard store.isTestRun, !opened else { return }
                    opened = true
                    if PictureArgs.sheet == "editor" || PictureArgs.sheet == "check" { changing = true }
                    if PictureArgs.sheet == "place" { placing = true }
                }
                .confirmationDialog("Remove \(c.name)? Rounds played there stay, with their own card.", isPresented: $confirmRemove, titleVisibility: .visible) {
                    Button("Remove course", role: .destructive) {
                        if store.removeCourse(courseID) { nav.back() }
                    }
                    Button("Cancel", role: .cancel) {}
                }
            } else {
                Page { Card { Text("This course is not here any more.").font(.subheadline).foregroundStyle(.secondary) } }
            }
        }
        .navigationTitle("Course")
        .inlineTitle()
        .tint(Theme.courses)
        .screenID("course-screen")
    }

    private func shownTee(_ c: Course) -> Tee? { c.tee(teeID) ?? c.tees.first }
    /// "Nine holes — Yellow: holes 1–9 35.2 / 124, holes 10–18 34.9 / 126." nil when no tee has a nine's rating.
    private func nineLines(_ c: Course) -> String? {
        func both(_ r: Double?, _ s: Int?, _ what: String) -> String? {
            guard let r, let s else { return nil }
            return "\(what) \(CourseCheck.number(r)) / \(s)"
        }
        let lines = c.tees.compactMap { t -> String? in
            let parts = [both(t.courseRating9, t.slope9, "holes 1–9"), both(t.courseRating9Back, t.slope9Back, "holes 10–18")].compactMap { $0 }
            return parts.isEmpty ? nil : "\(t.name): " + parts.joined(separator: ", ")
        }
        return lines.isEmpty ? nil : "Rating and slope of nine holes — " + lines.joined(separator: "; ") + "."
    }
    /// The tee's length as the sum of its holes, when every hole has one.
    private func length(_ c: Course, _ t: Tee) -> Int? {
        let all = c.holes.compactMap { $0.lengths[t.id] }
        return all.count == c.holeCount && !all.isEmpty ? all.reduce(0, +) : nil
    }

    private func tableRow(_ cells: [String], header: Bool = false) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { i, text in
                Text(text)
                    .font(header ? .footnote.weight(.bold) : (i == 0 ? .body.weight(.semibold) : .body))
                    .monospacedDigit()
                    .foregroundStyle(header ? Theme.ink(Theme.courses, scheme) : .primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, header ? 6 : 8)
    }
}

/// A line that says what a course still lacks (orange words, not an alarm).
struct NoticeLine: View {
    var text: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Card(wash: Theme.courses) {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier("course-missing")
    }
}
