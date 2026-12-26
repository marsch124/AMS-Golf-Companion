import SwiftUI
import GolfCore

/// Add or change a course (orange): its name, 9 or 18 holes, its tees with course rating and slope, and every hole
/// with par, index and length — typed from the scorecard, read from a photo of it, or (a new course) found on the
/// internet. Since 0.5: the club's web page, each nine's own rating and slope, the holes of a new course from
/// OpenStreetMap, and (a course he has) a check against the internet. Cancel and Save.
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
    /// The holes of a new course from the internet are being looked for on OpenStreetMap; what came of it.
    @State private var mapBusy = false
    @State private var mapSaid: String?
    @State private var mapWork: Task<Void, Never>?
    /// Counts the looks at OpenStreetMap: an answer that comes after a newer look has begun is dropped.
    @State private var mapRound = 0
    /// Save was pressed while the app was still looking for the holes: the page asks, and "Save now" saves as it is.
    @State private var askAboutHoles = false
    @State private var saveWithoutHoles = false
    private let isNew: Bool
    /// The course had 18 holes at some time on this page: the fields for the rating of each nine were there.
    @State private var wasEighteen: Bool

    private static let teeNames = ["White", "Yellow", "Blue", "Red", "Orange"]

    init(course: Course) {
        var c = course
        isNew = course.name.isEmpty && course.holes.isEmpty && course.tees.isEmpty
        _wasEighteen = State(initialValue: course.holeCount == 18)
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
        c.clubPage = c.clubPage.trimmingCharacters(in: .whitespacesAndNewlines)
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
        // Nobody is owed a credit for places that are not there.
        if c.holes.allSatisfy({ HoleLine($0) == nil }) { c.layoutCredit = "" }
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
                        // The club's own page: where its scorecard and slope table are, one tap away.
                        HStack(spacing: 8) {
                            IconBadge(symbol: "safari.fill", colour: Theme.courses, size: 34)
                            TextField("Club's web page (not needed)", text: $course.clubPage).textFieldStyle(.roundedBorder)
                                .plainTyping(capitals: false).webAddressKeys()
                                .accessibilityIdentifier("editor-page")
                            if let page = CourseSearch.page(course.clubPage), let url = URL(string: page) {
                                Link("Open", destination: url).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.ink(Theme.courses, scheme))
                                    .accessibilityHint("Opens \(CourseSearch.pageHost(page)) in your browser")
                                    .accessibilityIdentifier("editor-page-open")
                            }
                        }
                    }
                }
                // A new course can come from the internet; one he already has is his to change by hand.
                if isNew {
                    // A course from the internet replaces the page: what a photo said before, a photo still being
                    // read, and what a refused Save said are all about numbers that are gone.
                    CourseFinderSection(course: $course, holes: $holes, teeID: $teeID) { fills.count += 1; photoRound += 1; problem = nil; fetchHoles() }
                    if mapBusy {
                        Card {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Looking for the holes on \(MapHoles.service) …").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("editor-map-looking")
                    } else if let mapSaid {
                        Card(wash: Theme.courses) {
                            Text(mapSaid).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("editor-map-result")
                    }
                } else {
                    // A course he already has is laid beside the course service's: he takes what he wants.
                    CourseFinderSection(course: $course, holes: $holes, teeID: $teeID, checking: true) { problem = nil }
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
                            // Each nine's own rating and slope, from the club's table for nine holes (since 0.5).
                            if course.holeCount == 18 {
                                HStack(spacing: 6) {
                                    field("Rating 1–9") {
                                        TextField("35.2", value: $tee.courseRating9, format: .number.precision(.fractionLength(0...1)))
                                            .numberPad(decimal: true).accessibilityIdentifier("editor-tee-rating9")
                                    }
                                    field("Slope 1–9") {
                                        TextField("124", value: $tee.slope9, format: .number.grouping(.never))
                                            .numberPad().accessibilityIdentifier("editor-tee-slope9")
                                    }
                                    field("Rating 10–18") {
                                        TextField("35.2", value: $tee.courseRating9Back, format: .number.precision(.fractionLength(0...1)))
                                            .numberPad(decimal: true).accessibilityIdentifier("editor-tee-rating9b")
                                    }
                                    field("Slope 10–18") {
                                        TextField("126", value: $tee.slope9Back, format: .number.grouping(.never))
                                            .numberPad().accessibilityIdentifier("editor-tee-slope9b")
                                    }
                                }
                            }
                        }
                    }
                }
                Button { add() } label: { Label("Add a tee", systemImage: "plus") }
                    .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("editor-tee-add")
                Text("Course rating and slope are on the club's slope table, for men or ladies. Without them the tee gives no strokes."
                     + (course.holeCount == 9 ? " On a 9-hole course type the rating as the table gives it: for the nine (near its par) or for two rounds (near twice its par)."
                        : " Rating and slope of holes 1–9 and of holes 10–18 are on the club's table for nine holes. Beside the tee's course rating and slope they give a round of nine holes its exact strokes; without them it gets half of the 18-hole figure."))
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
            .onChange(of: course.holeCount) { _, now in if now == 18 { wasEighteen = true } }
            .alert("Still looking for the holes", isPresented: $askAboutHoles) {
                Button("Save now") { saveWithoutHoles = true; commit() }
                Button("Wait", role: .cancel) { }
            } message: {
                Text("The app is still looking on \(MapHoles.service). Saved now, the course may be without its holes on the map; \"Place the holes\" can fetch them later.")
            }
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
        .onDisappear { mapWork?.cancel() }
    }

    /// A new course from the internet: its holes are looked for on OpenStreetMap, round the place the course
    /// service names, and laid onto the page — instead of tapping 18 holes on "Place the holes" after Save.
    /// Only the course's place goes there. What comes late for a page that was filled again is dropped.
    private func fetchHoles() {
        mapWork?.cancel(); mapSaid = nil; mapBusy = false; saveWithoutHoles = false
        mapRound += 1
        guard let near = course.spot, near.isValid else { return }
        let round = mapRound, count = course.holeCount
        let pars = Dictionary(holes.prefix(count).map { ($0.number, $0.par) }, uniquingKeysWith: { a, _ in a })
        let later = " After Save you can fetch them on \"Place the holes\"."
        mapBusy = true
        mapWork = Task {
            // The look is over: the question "Still looking — save now?" goes away by itself.
            defer { if mapRound == round { mapBusy = false; askAboutHoles = false } }
            do {
                let answer = try await MapService.holes(near: near, pars: holes.prefix(count).map(\.par), sample: store.isTestRun)
                guard !Task.isCancelled, mapRound == round else { return }
                // 9 or 18 holes was switched meanwhile: the answer was for the other card. Said, not dropped silently.
                guard course.holeCount == count else { mapSaid = "The number of holes was changed while the app looked on \(MapHoles.service): no hole was placed." + later; return }
                let outcome = MapHoles.pick(answer, pars: pars, count: count, near: near)
                guard case .found(let drawn) = outcome else { mapSaid = (MapHoles.line(outcome) ?? "") + later; return }
                // Onto the holes as they are NOW: a par changed meanwhile stays changed.
                let laid = MapHoles.lay(drawn, on: Array(holes.prefix(count)))
                for h in laid.holes { if let i = holes.firstIndex(where: { $0.number == h.number }) { holes[i] = h } }
                if laid.placed > 0 { course.layoutCredit = MapHoles.credit }
                // No picture on this page: where to look at what came (a map drawn by many hands can be wrong).
                mapSaid = laid.line + (laid.placed > 0 ? " Look at them on \"Place the holes\" after Save." : "")
            } catch {
                guard !Task.isCancelled, mapRound == round else { return }
                mapSaid = MapService.sentence((error as? MapService.Problem) ?? .noAnswer) + later
            }
        }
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
        var c = result
        guard !c.name.isEmpty else { problem = "Give the course a name first."; return }
        // Still looking for the holes: Save now would save the course without them, without a word.
        if mapBusy, !saveWithoutHoles { askAboutHoles = true; return }
        // Saved with 9 holes after it had 18 on this page: the rating of each nine was typed for the 18-hole
        // card and shows no longer. It is not kept, so no figure that cannot be seen gives strokes. (A 9-hole
        // course that came with them from a file, and stayed at 9, keeps them.)
        if wasEighteen, c.holeCount == 9 {
            for i in c.tees.indices {
                c.tees[i].courseRating9 = nil; c.tees[i].slope9 = nil
                c.tees[i].courseRating9Back = nil; c.tees[i].slope9Back = nil
            }
        }
        if !c.clubPage.isEmpty {
            guard let page = CourseSearch.page(c.clubPage) else { problem = "The club's web page must be a web address like www.club.se — or leave it empty."; return }
            c.clubPage = page
        }
        if let t = c.tees.first(where: { ($0.courseRating != nil) != ($0.slope != nil) }) {
            problem = "\(t.name): type both the course rating and the slope, or neither."; return
        }
        if let t = c.tees.first(where: { $0.slope.map { !(55...155).contains($0) } ?? false }) { problem = "\(t.name): a slope is between 55 and 155."; return }
        if let t = c.tees.first(where: { $0.courseRating.map { !(20...90).contains($0) } ?? false }) { problem = "\(t.name): a course rating is a number like 70.4."; return }
        // Only where the four fields show (18 holes): what a file brought in for a 9-hole course is kept as it is.
        for t in c.tees where c.holeCount == 18 {
            for (rating, slope, what) in [(t.courseRating9, t.slope9, "holes 1–9"), (t.courseRating9Back, t.slope9Back, "holes 10–18")] {
                if (rating != nil) != (slope != nil) { problem = "\(t.name), \(what): type both the rating and the slope, or neither."; return }
                if let slope, !(55...155).contains(slope) { problem = "\(t.name), \(what): a slope is between 55 and 155."; return }
                if let rating, !(20...50).contains(rating) { problem = "\(t.name), \(what): the rating of nine holes is a number like 35.2 (about half of the one for 18)."; return }
            }
        }
        // Not saved (a newer version has the data): the page stays open with everything typed.
        if store.saveCourse(c) { dismiss() }
    }
}
