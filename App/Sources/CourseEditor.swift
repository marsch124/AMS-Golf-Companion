import SwiftUI
import GolfCore

/// Add or change a course (orange): its name, 9 or 18 holes, its tees with course rating and slope, and every hole
/// with par, index and length — typed from the scorecard, read from a photo of it, or (a new course) found on the
/// internet. Cancel and Save.
struct CourseEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var course: Course
    /// Always 18 here, so switching between 9 and 18 loses nothing typed; Save keeps the first 9 or all 18.
    @State private var holes: [Hole]
    @State private var teeID: String
    @State private var problem: String?
    @State private var photoRound = 0
    @State private var fills = PageFills()
    private let isNew: Bool

    private static let teeNames = ["White", "Yellow", "Blue", "Red", "Orange"]

    init(course: Course) {
        var c = course
        isNew = course.name.isEmpty && course.holes.isEmpty && course.tees.isEmpty
        if c.tees.isEmpty { c.tees = [Tee(name: "Yellow")] }
        _course = State(initialValue: c)
        _holes = State(initialValue: (1...18).map { n in course.hole(n) ?? Hole(number: n) })
        _teeID = State(initialValue: c.tees[0].id)
    }

    /// The course as it would be saved.
    private var result: Course {
        var c = course
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.place = c.place.trimmingCharacters(in: .whitespaces)
        for i in c.tees.indices where c.tees[i].name.trimmingCharacters(in: .whitespaces).isEmpty { c.tees[i].name = "Tee \(i + 1)" }
        let ids = Set(c.tees.map(\.id))
        c.holes = holes.prefix(c.holeCount).map { h in
            var h = h
            h.lengths = h.lengths.filter { ids.contains($0.key) && $0.value > 0 }
            return h
        }
        // A tee's total is the sum of its holes once every hole has a length.
        for i in c.tees.indices {
            let all = c.holes.compactMap { $0.lengths[c.tees[i].id] }
            if all.count == c.holeCount { c.tees[i].lengthMetres = all.reduce(0, +) }
        }
        return c
    }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "map.fill", colour: Theme.courses, size: 34)
                            TextField("Course name", text: $course.name).font(.headline).textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("editor-name")
                        }
                        HStack(spacing: 8) {
                            IconBadge(symbol: "mappin.and.ellipse", colour: Theme.courses, size: 34)
                            TextField("Place (not needed)", text: $course.place).textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("editor-place")
                        }
                    }
                }
                // A new course can come from the internet; one he already has is his to change by hand.
                if isNew {
                    // A course from the internet replaces the page: what a photo said before, a photo still being
                    // read, and what a refused Save said are all about numbers that are gone.
                    CourseFinderSection(course: $course, holes: $holes, teeID: $teeID) { fills.count += 1; photoRound += 1; problem = nil }
                }
                CardPhotoSection(course: $course, holes: $holes, teeID: $teeID, isNew: isNew, fills: fills).id(photoRound)
                HStack(spacing: Theme.gap) {
                    ChoiceButton(title: "9 holes", symbol: nil, chosen: course.holeCount == 9, colour: Theme.courses, id: "editor-9") { course.holeCount = 9 }
                    ChoiceButton(title: "18 holes", symbol: nil, chosen: course.holeCount == 18, colour: Theme.courses, id: "editor-18") { course.holeCount = 18 }
                }

                PartHeading(text: "Tees", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                ForEach($course.tees) { $tee in
                    Card {
                        VStack(spacing: Theme.gap) {
                            HStack(spacing: 8) {
                                IconBadge(symbol: "flag.fill", colour: Theme.courses, size: 34)
                                TextField("Tee", text: $tee.name).textFieldStyle(.roundedBorder).accessibilityIdentifier("editor-tee-name")
                                Menu {
                                    ForEach(CourseEditor.teeNames, id: \.self) { n in Button(n) { tee.name = n } }
                                } label: { Text("Pick").font(.subheadline.weight(.semibold)) }
                                #if os(macOS)
                                // The Mac's standard menu button showed nothing here (seen in the 0.1 pictures).
                                .menuStyle(.borderlessButton)
                                .foregroundStyle(Theme.ink(Theme.courses, scheme))
                                #endif
                                .fixedSize()
                                .accessibilityIdentifier("editor-tee-pick")
                                if course.tees.count > 1 {
                                    Button("Remove") { remove(tee.id) }
                                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme)).buttonStyle(.plain)
                                        .accessibilityIdentifier("editor-tee-remove")
                                }
                            }
                            HStack(spacing: 8) {
                                field("Course rating") {
                                    TextField("70.4", value: $tee.courseRating, format: .number.precision(.fractionLength(0...1)))
                                        .numberPad(decimal: true).accessibilityIdentifier("editor-tee-rating")
                                }
                                field("Slope") {
                                    TextField("125", value: $tee.slope, format: .number.grouping(.never))
                                        .numberPad().accessibilityIdentifier("editor-tee-slope")
                                }
                            }
                        }
                    }
                }
                Button { add() } label: { Label("Add a tee", systemImage: "plus") }
                    .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("editor-tee-add")
                Text("Course rating and slope are on the club's slope table, for men or ladies. Without them the tee gives no strokes."
                     + (course.holeCount == 9 ? " On a 9-hole course type the rating as the table gives it: for the nine (near its par) or for two rounds (near twice its par)." : ""))
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)

                PartHeading(text: "Holes", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                if course.tees.count > 1 {
                    Text("Metres for the tee:").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Theme.gap) {
                            ForEach(course.tees) { t in
                                ChoiceButton(title: t.name.isEmpty ? "Tee" : t.name, symbol: nil, chosen: t.id == teeID, colour: Theme.courses, id: "editor-lengths-\(t.name)") { teeID = t.id }
                                    .frame(minWidth: 84)
                            }
                        }
                    }
                }
                VStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Text("Hole").frame(width: 34)
                        Text("Par").frame(maxWidth: .infinity)
                        Text("Index").frame(width: 64)
                        Text("Metres").frame(width: 70)
                    }
                    .font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.courses, scheme)).padding(.vertical, 6)
                    ForEach($holes) { $hole in
                        if hole.number <= course.holeCount {
                            HStack(spacing: 6) {
                                Text("\(hole.number)").font(.body.weight(.semibold)).monospacedDigit().frame(width: 34)
                                Picker("Par of hole \(hole.number)", selection: $hole.par) {
                                    ForEach(Array(Course.pars), id: \.self) { Text("\($0)").tag($0) }
                                }
                                .pickerStyle(.segmented).labelsHidden()
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("editor-par-\(hole.number)")
                                Picker("Index of hole \(hole.number)", selection: $hole.index) {
                                    Text("–").tag(0)
                                    ForEach(1...18, id: \.self) { Text("\($0)").tag($0) }
                                }
                                .pickerStyle(.menu).labelsHidden()
                                .frame(width: 64)
                                .accessibilityIdentifier("editor-index-\(hole.number)")
                                TextField("m", value: Binding(get: { hole.lengths[teeID] }, set: { hole.lengths[teeID] = $0 }), format: .number.grouping(.never))
                                    .numberPad().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
                                    .frame(width: 70)
                                    .accessibilityIdentifier("editor-metres-\(hole.number)")
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .padding(.horizontal, 6)
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))

                if let hint { NoticeLine(text: hint) }
                Button { save() } label: { Label("Save course", systemImage: "map.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("editor-save-bottom")
            }
            .navigationTitle(isNew ? "Add a course" : "Change course")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("editor-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("editor-save")
                }
            }
        }
        .tint(Theme.courses)
        .macSheet(width: 560, height: 720)
        .notSavedAlert()
    }

    /// What is still missing, said before saving (saving half a course is fine: it is finished later).
    private var hint: String? {
        if let problem { return problem }
        let c = result
        if let missing = c.missing { return missing + " You can save now and finish later; the course can be played once every hole has its par." }
        if let index = c.indexProblem { return index + " Without every hole's index you get no strokes here." }
        if c.tees.contains(where: { !$0.hasRating }) { return "A tee without course rating and slope gives no strokes." }
        return nil
    }

    private func field<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            content().textFieldStyle(.roundedBorder)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func add() {
        let used = Set(course.tees.map(\.name))
        let tee = Tee(name: CourseEditor.teeNames.first { !used.contains($0) } ?? "")
        course.tees.append(tee)
        teeID = tee.id
    }
    private func remove(_ id: String) {
        course.tees.removeAll { $0.id == id }
        if teeID == id { teeID = course.tees.first?.id ?? "" }
    }

    /// A number field hands its value over only when it is left: leave it first, then save.
    private func save() {
        Keyboard.endEditing()
        DispatchQueue.main.async { commit() }
    }

    private func commit() {
        let c = result
        guard !c.name.isEmpty else { problem = "Give the course a name first."; return }
        if let t = c.tees.first(where: { ($0.courseRating != nil) != ($0.slope != nil) }) {
            problem = "\(t.name): type both the course rating and the slope, or neither."; return
        }
        if let t = c.tees.first(where: { $0.slope.map { !(55...155).contains($0) } ?? false }) { problem = "\(t.name): a slope is between 55 and 155."; return }
        if let t = c.tees.first(where: { $0.courseRating.map { !(20...90).contains($0) } ?? false }) { problem = "\(t.name): a course rating is a number like 70.4."; return }
        // Not saved (a newer version has the data): the page stays open with everything typed.
        if store.saveCourse(c) { dismiss() }
    }
}
