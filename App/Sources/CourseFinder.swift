import SwiftUI
import GolfCore

// A course from the internet (orange, since 0.4): "Find the course on the internet" in the editor of a NEW course.
// It searches the course service by name, shows the course found with its tees, and fills the editor with it —
// like the photo of a card, it saves nothing itself: he checks the page and presses Save, and Cancel throws it away.
// Since 0.5 the same search also checks a course he already has ("Check against the internet"): the course found is
// laid beside his, every number that differs gets a switch, and what he switches on is taken into the editor.

/// The button in the course editor, and the line that says how much came in.
struct CourseFinderSection: View {
    @Binding var course: Course
    @Binding var holes: [Hole]
    @Binding var teeID: String
    /// false = a new course is found and fills the page. true = the course on the page is checked against the
    /// service's, and what he switches on is taken (since 0.5).
    var checking = false
    /// Called when a course has filled the page (the editor then drops what a photo said before).
    var filled: () -> Void = {}
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var finding = false
    @State private var said: String?
    @State private var opened = false

    var body: some View {
        VStack(spacing: Theme.gap) {
            Button {
                // A number still being typed is handed over first; left open it would overwrite what comes in.
                Keyboard.endEditing()
                finding = true
            } label: { Label(checking ? "Check against the internet" : "Find the course on the internet", systemImage: "globe") }
                .buttonStyle(TintButtonStyle(colour: Theme.courses))
                .accessibilityIdentifier(checking ? "editor-check" : "editor-find")
            if let said {
                Card(wash: Theme.courses) {
                    Text(said).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(checking ? "editor-check-result" : "editor-find-result")
            }
        }
        .sheet(isPresented: $finding) {
            if checking { CourseFinderSheet(typed: course.name, check: mine) { _ in } took: { took($0, $1) } }
            else { CourseFinderSheet(typed: course.name) { use($0) } }
        }
        .onAppear {
            // Pictures: `-sheet find` (a new course) and `-sheet check` (one he has) open the search at once.
            if store.isTestRun, !opened, PictureArgs.sheet == (checking ? "check" : "find") { opened = true; finding = true }
        }
    }

    /// The course as the page has it now: what is laid beside the service's.
    private var mine: Course {
        var c = course
        c.holes = Array(holes.prefix(course.holeCount))
        return c
    }

    /// What he switched on is taken into the page. Nothing is saved before Save.
    private func took(_ c: Course, _ line: String) {
        Keyboard.endEditing()
        course.tees = c.tees
        course.clubPage = c.clubPage; course.serviceID = c.serviceID; course.spot = c.spot
        for h in c.holes { if let i = holes.firstIndex(where: { $0.number == h.number }) { holes[i] = h } }
        if course.tee(teeID) == nil { teeID = course.tees.first?.id ?? teeID }
        said = line
        filled()
    }

    private func use(_ f: CourseSearch.Filled) {
        Keyboard.endEditing()
        // Numbers already on the page (typed, or read from a photo) are replaced — and the line says so.
        let had = course.tees.count > 1 || course.tees.contains { $0.courseRating != nil || $0.slope != nil }
            || holes.contains { $0.par > 0 || $0.index > 0 || !$0.lengths.isEmpty }
        course.name = f.name
        // A place he typed stays when the service has none.
        if !f.place.isEmpty { course.place = f.place }
        course.holeCount = f.holeCount
        course.tees = f.tees
        holes = (1...18).map { n in f.holes.first { $0.number == n } ?? Hole(number: n) }
        teeID = f.tees.first?.id ?? teeID
        // The club's page (a typed one stays when the service has none), which course of the service this is,
        // and where it lies.
        if !f.page.isEmpty { course.clubPage = f.page }
        course.serviceID = f.serviceID; course.spot = f.spot
        course.layoutCredit = ""
        said = f.sentence(replaced: had)
        filled()
    }
}

/// The search: a name, the courses found, and — after a tap on one — the course with its tees. Cancel closes it.
struct CourseFinderSheet: View {
    let typed: String
    /// The course being checked (since 0.5); nil = a new course is being found.
    let check: Course?
    let use: (CourseSearch.Filled) -> Void
    /// Check: the course with what was switched on taken, and the line for the editor.
    let took: (Course, String) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var words: String
    /// nil = still being looked for.
    @State private var key: CourseKeyFile.Found?
    @State private var keyRefused = false
    @State private var busy = false
    @State private var results: [CourseSearch.Found]?
    /// The words the results on the page were found for.
    @State private var searched = ""
    @State private var problem: FinderLine?
    /// The two questions on their way: dropped when the search is closed, so nothing answers into a closed page
    /// and no question is spent that nobody waits for.
    @State private var asking: Task<Void, Never>?
    @State private var fetching: Task<Void, Never>?
    /// The key is being looked for and it takes a while (or "Look again" was tapped): the page says so.
    @State private var looking = false
    /// "Look again" / "Try again" was tapped and its look is still running.
    @State private var asked = false
    /// How many looks for the key are running (the first one, a search's own, a button's).
    @State private var looks = 0
    /// The result being fetched.
    @State private var opening: String?
    @State private var detail: CourseSearch.Detail?
    @State private var settingKey = false
    @State private var started = false
    /// The app's folder is the one in iCloud: a key set on another device may still be on its way.
    @State private var cloud = false
    /// Counts up when a reason is written at the top of the page while the list may be scrolled away from it.
    @State private var toTop = 0
    @FocusState private var typing: Bool

    init(typed: String, check: Course? = nil, use: @escaping (CourseSearch.Filled) -> Void, took: @escaping (Course, String) -> Void = { _, _ in }) {
        self.typed = typed; self.check = check; self.use = use; self.took = took
        _words = State(initialValue: typed.trimmingCharacters(in: .whitespaces))
    }

    private var needsKey: Bool { key == CourseKeyFile.Found.none || keyRefused }

    var body: some View {
        NavigationStack {
          ScrollViewReader { reader in
            Page {
                Card {
                    VStack(spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "globe", colour: Theme.courses, size: 34)
                            TextField("Club or course name", text: $words)
                                .textFieldStyle(.roundedBorder).plainTyping()
                                .focused($typing).submitLabel(.search).onSubmit { search() }
                                .accessibilityIdentifier("find-field")
                        }
                        Button { search() } label: { Label(busy ? "Searching…" : "Search", systemImage: "magnifyingglass") }
                            .buttonStyle(MainButtonStyle(colour: Theme.courses))
                            .accessibilityIdentifier("find-go")
                    }
                }
                .id("find-top")
                if let problem { FinderLineView(line: problem, id: "find-problem") }
                if looking {
                    Card {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Looking for the key …").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("find-key-looking")
                } else if needsKey {
                    Card(wash: Theme.courses) {
                        VStack(alignment: .leading, spacing: Theme.gap) {
                            if !keyRefused {
                                Text("The search needs its key on this \(Device.word) first.").font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.ink(Theme.courses, scheme)).fixedSize(horizontal: false, vertical: true)
                                if cloud {
                                    // A new device, or a key just set elsewhere: iCloud may not have told this one yet.
                                    Text("Already set on another device? Then it comes by itself — look again in a moment.")
                                        .font(.subheadline).foregroundStyle(Theme.ink(Theme.courses, scheme)).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            HStack(spacing: Theme.gap) {
                                Button { settingKey = true } label: { Label("Set the key", systemImage: "globe") }
                                    .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("find-set-key")
                                if cloud, !keyRefused {
                                    Button { lookAgain() } label: { Label("Look again", systemImage: "arrow.clockwise") }
                                        .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("find-key-look")
                                }
                            }
                        }
                    }
                    .screenID("find-needs-key")
                } else if key == .coming {
                    Card(wash: Theme.courses) {
                        VStack(alignment: .leading, spacing: Theme.gap) {
                            Text("The key is not on this \(Device.word) yet: iCloud is still bringing the app's files. Try again in a moment.").font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.ink(Theme.courses, scheme)).fixedSize(horizontal: false, vertical: true)
                            Button { lookAgain() } label: { Label("Try again", systemImage: "arrow.clockwise") }
                                .buttonStyle(TintButtonStyle(colour: Theme.courses)).accessibilityIdentifier("find-key-again")
                        }
                    }
                    .screenID("find-key-coming")
                }
                if opening != nil, results == nil {
                    // A course that was found here before is fetched straight away, without a search.
                    Card {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Fetching the course …").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("find-opening")
                }
                if let results {
                    if results.isEmpty {
                        Card {
                            Text("No course found for “\(searched)”. Try one word of the club's name. The service does not have every course" + (check == nil ? ": one it lacks is typed, or read from the card's photo." : "."))
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("find-none")
                    } else {
                        PartHeading(text: results.count > CourseSearch.shown ? "The first \(CourseSearch.shown) — type more of the name" : "\(count(results.count, "course")) found — tap yours",
                                    colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                        ForEach(results.prefix(CourseSearch.shown)) { r in row(r) }
                    }
                }
                Text("Looked up at \(CourseSearch.service). Only the words you type, the course you tap and the key go there.")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            }
            .navigationTitle(check == nil ? "Find a course" : "Check a course")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("find-cancel")
                }
            }
            .navigationDestination(isPresented: Binding(get: { detail != nil }, set: { if !$0 { detail = nil } })) {
                if let detail {
                    if let check { CourseCheckPage(mine: check, detail: detail) { took($0, $1); dismiss() } }
                    else { FoundCoursePage(detail: detail) { use($0); dismiss() } }
                }
            }
            .navigationDestination(isPresented: $settingKey) {
                CourseKeyPage {
                    // A question still on its way was asked with the OLD key: its answer is not for this page any more.
                    asking?.cancel(); fetching?.cancel(); opening = nil
                    keyRefused = false; problem = nil; key = nil
                    Task { await lookForKey() }
                }
            }
            // The reason is written at the top: the page goes there, so it is never said out of sight.
            .onChange(of: toTop) { withAnimation { reader.scrollTo("find-top", anchor: .top) } }
          }
        }
        .tint(Theme.courses)
        .macSheet(width: 480, height: 560)
        .screenID("find-screen")
        // The search is closed: what is still on its way is dropped.
        .onDisappear { asking?.cancel(); fetching?.cancel() }
        .task {
            guard !started else { return }
            started = true
            await lookForKey()
            // Pictures: `-find results` shows a search, `-find course` the first course found …
            if store.isTestRun, let show = LaunchArg.value("-find"), show != "nokey" {
                if words.isEmpty { words = "Birch" }
                search()
                if show == "course" || show == "use" || show == "check" {
                    // Waits for the answer itself, not for a guessed time (a window behind others runs slowly).
                    for _ in 0..<60 where results == nil { try? await Task.sleep(nanoseconds: 100_000_000) }
                    if let first = results?.first { open(first.id, from: first) }
                    for _ in 0..<60 where detail == nil { try? await Task.sleep(nanoseconds: 100_000_000) }
                }
                if show == "use", let d = detail, let f = CourseSearch.fill(d, who: d.first) {
                    // … and `-find use` the editor filled with it.
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    use(f); dismiss()
                }
            } else if let check, CourseSearch.isID(check.serviceID), case .key = key {
                // This course was found or checked here before: its one question is asked at once.
                open(check.serviceID, from: nil)
            } else if !needsKey { typing = true }
        }
    }

    private func row(_ r: CourseSearch.Found) -> some View {
        Button { open(r.id, from: r) } label: {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "map.fill", colour: Theme.courses, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.title).font(.body.weight(.semibold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                        let sub = [r.place, r.teesLine].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 4)
                    if opening == r.id { ProgressView().controlSize(.small) }
                    else { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("find-row-\(r.id)")
    }

    /// The key from the app's folder; the folder is known a moment after the start.
    private func lookForKey() async {
        if store.isTestRun, let show = LaunchArg.value("-find"), show != "nokey" { key = .key(CourseSearch.Sample.keyForTests); return }
        // A look that takes longer than a moment says so (iCloud may take its time).
        let slow = Task { try? await Task.sleep(nanoseconds: 700_000_000); if !Task.isCancelled { looking = true } }
        // (A look started by a button ends its "Looking …" itself, see lookAgain; and while another look is
        // still running the line stays.)
        looks += 1
        defer { looks -= 1; slow.cancel(); if !asked, looks == 0 { looking = false } }
        guard let home = await courseHome(store) else { key = .coming; return }
        // The app's own test runs use a throwaway folder; the picture of "no key" shows the page as it usually is.
        cloud = store.isTestRun ? LaunchArg.value("-find") == "nokey" : CourseKeyFile.inCloud(home)
        key = await CourseKeyFile.read(in: home)
    }

    /// "Look again" / "Try again": looks for the key, long enough to be seen, and says so when it is still not there
    /// (a look that finds nothing is over in a blink, and the same card coming back reads like a dead button).
    private func lookAgain() {
        guard !asked else { return }
        asked = true; looking = true; problem = nil
        Task {
            let start = Date()
            await lookForKey()
            // (Never longer than the 0.8 s, whatever the clock does meanwhile.)
            let rest = min(0.8, 0.8 - Date().timeIntervalSince(start))
            if rest > 0 { try? await Task.sleep(nanoseconds: UInt64(rest * 1_000_000_000)) }
            asked = false; looking = looks > 0
            // Said only on an empty line: a newer hint (a search typed meanwhile) is not written over.
            guard problem == nil else { return }
            switch key {
            case .some(.none): problem = FinderLine(text: "Looked: the key is not on this \(Device.word) yet.")
            case .some(.coming): problem = FinderLine(text: "Looked: iCloud has not brought the key yet.")
            default: break
            }
        }
    }

    private func search() {
        Keyboard.endEditing()
        guard !busy else { return }
        // A course still being fetched belongs to the old list: it is dropped, not shown over the new one.
        fetching?.cancel(); opening = nil
        guard let q = CourseSearch.query(words) else { problem = FinderLine(text: "Type at least two letters of the name."); results = nil; return }
        busy = true; problem = nil
        asking = Task {
            defer { busy = false }
            if key == nil { await lookForKey() }
            // A look started by "Look again" is waited for, so a search tapped meanwhile is not thrown away.
            var waited = 0
            while asked, waited < 250, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                waited += 1
            }
            // Without a key the card under the field says what to do.
            guard !Task.isCancelled, case .key(let k) = key else { return }
            do {
                let found = try await CourseService.search(q, key: k, sample: store.isTestRun)
                guard !Task.isCancelled else { return }
                results = found; searched = q; keyRefused = false; problem = nil
            } catch {
                guard !Task.isCancelled else { return }
                results = nil; fail(error)
            }
        }
    }

    /// Fetches one course. `r` = the line of the list it was tapped on (nil when the course is known by its id).
    private func open(_ id: String, from r: CourseSearch.Found?) {
        guard opening == nil, !busy, case .key(let k) = key else { return }
        opening = id; problem = nil
        fetching = Task {
            do {
                var found = try await CourseService.course(id, key: k, sample: store.isTestRun)
                // Dropped (a new search, or the page closed): `opening` is no longer this task's to change.
                guard !Task.isCancelled else { return }
                // The club's page and the place stand on the list's line; the course itself may come without.
                if found.found.page.isEmpty, let page = r?.page { found.found.page = page }
                if found.found.spot == nil { found.found.spot = r?.spot }
                detail = found
            } catch {
                guard !Task.isCancelled else { return }
                fail(error)
            }
            opening = nil
        }
    }

    private func fail(_ error: Error) {
        let p = (error as? CourseService.Problem) ?? .noAnswer(nil)
        if p == .keyRefused { keyRefused = true }
        problem = FinderLine(text: CourseService.sentence(p), kind: p == .offline ? .offline : .failed)
        toTop += 1
    }
}

/// The course found: its name and place, the tees it would bring, and the button that fills the editor.
struct FoundCoursePage: View {
    let detail: CourseSearch.Detail
    let use: (CourseSearch.Filled) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var who: CourseSearch.Who
    /// Worked out once for each list, so the tees keep their ids from the table to the editor.
    private let filled: [CourseSearch.Who: CourseSearch.Filled]

    init(detail: CourseSearch.Detail, use: @escaping (CourseSearch.Filled) -> Void) {
        self.detail = detail; self.use = use
        _who = State(initialValue: detail.first)
        var f: [CourseSearch.Who: CourseSearch.Filled] = [:]
        for w in CourseSearch.Who.allCases { f[w] = CourseSearch.fill(detail, who: w) }
        filled = f
    }

    var body: some View {
        let f = filled[who]
        Page {
            Card(wash: Theme.courses) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "map.fill", colour: Theme.courses, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(detail.found.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("found-name")
                        Text(([detail.found.place] + (f.map { [count($0.holeCount, "hole")] + (par($0).map { ["par \($0)"] } ?? []) } ?? [])).filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if !detail.men.isEmpty, !detail.ladies.isEmpty {
                HStack(spacing: Theme.gap) {
                    ForEach(CourseSearch.Who.allCases) { w in
                        ChoiceButton(title: w.title, symbol: nil, chosen: who == w, colour: Theme.courses, id: "found-\(w.rawValue)") { who = w }
                    }
                }
            }
            if let f {
                PartHeading(text: who.title, colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
                VStack(spacing: 0) {
                    tableRow(["Tee", "Rating", "Slope", "Metres"], header: true)
                    ForEach(f.tees) { t in
                        tableRow([t.name, t.courseRating.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–", t.slope.map(String.init) ?? "–",
                                  (t.lengthMetres ?? length(f, t)).map(String.init) ?? "–"])
                        if t.id != f.tees.last?.id { Divider().padding(.leading, 8) }
                    }
                }
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .accessibilityIdentifier("found-tees")
                if f.leftOut > 0 {
                    Text("\(count(f.leftOut, "tee")) with another number of holes \(f.leftOut == 1 ? "is" : "are") left out.")
                        .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
                }
                Button { use(f) } label: { Label("Use this course", systemImage: "map.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("found-use")
                Text("It fills the page behind this one with the name, the tees and every hole. Nothing is saved until you press Save there.")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            } else {
                Card(wash: Theme.courses) {
                    Text("The service has no \(who == .men ? "men's" : "ladies'") tee with 9 or 18 holes for this course, so it cannot be used.")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme)).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("found-unusable")
            }
        }
        .navigationTitle("Course found")
        .inlineTitle()
        #if os(macOS)
        // The Mac's Cancel and Escape: one page back, to the list — like Cancel on the key page. (The iPhone has
        // the back arrow.)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("found-cancel")
            }
        }
        #endif
        .screenID("found-screen")
    }

    private func par(_ f: CourseSearch.Filled) -> Int? {
        f.holes.allSatisfy { $0.par > 0 } ? f.holes.reduce(0) { $0 + $1.par } : nil
    }
    private func length(_ f: CourseSearch.Filled, _ t: Tee) -> Int? {
        let all = f.holes.compactMap { $0.lengths[t.id] }
        return all.count == f.holeCount ? all.reduce(0, +) : nil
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

/// "What differs" (since 0.5): the course he has, laid beside the same course at the service. Every number that
/// differs is one line with a switch; what fills a gap is switched on from the start, what would replace a number of
/// his is not. The button takes what is switched on into the editor — nothing is saved before Save there.
struct CourseCheckPage: View {
    let mine: Course
    let detail: CourseSearch.Detail
    /// The course with the changes taken, and the line for the editor.
    let take: (Course, String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var who: CourseSearch.Who
    @State private var on: Set<String>
    /// Worked out once for each list, so a tee keeps its id from this page to the editor.
    private let filled: [CourseSearch.Who: CourseSearch.Filled]

    init(mine: Course, detail: CourseSearch.Detail, take: @escaping (Course, String) -> Void) {
        self.mine = mine; self.detail = detail; self.take = take
        var f: [CourseSearch.Who: CourseSearch.Filled] = [:]
        for w in CourseSearch.Who.allCases { f[w] = CourseSearch.fill(detail, who: w) }
        filled = f
        let side = CourseCheck.side(of: detail, for: mine)
        _who = State(initialValue: side)
        _on = State(initialValue: Set(f[side].map { CourseCheck.compare(mine, with: $0).changes.filter(\.fillsGap).map(\.id) } ?? []))
    }

    var body: some View {
        let f = filled[who]
        let report = f.map { CourseCheck.compare(mine, with: $0) }
        Page {
            Card(wash: Theme.courses) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "globe", colour: Theme.courses, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(detail.found.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("check-name")
                        Text("at \(CourseSearch.service), beside your \(mine.name.isEmpty ? "course" : mine.name)")
                            .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !detail.men.isEmpty, !detail.ladies.isEmpty {
                HStack(spacing: Theme.gap) {
                    ForEach(CourseSearch.Who.allCases) { w in
                        ChoiceButton(title: w.title, symbol: nil, chosen: who == w, colour: Theme.courses, id: "check-\(w.rawValue)") { who = w }
                    }
                }
            }
            if let f, let report {
                Card(wash: Theme.courses) {
                    Text(report.headline).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("check-headline")
                ForEach(report.changes) { change in
                    Card {
                        Toggle(isOn: Binding(get: { on.contains(change.id) }, set: { if $0 { on.insert(change.id) } else { on.remove(change.id) } })) {
                            Text(change.text).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                        // A switch on the Mac too: there the system would draw a tick box, and the tick means
                        // "fairway hit" in this app and nothing else.
                        .toggleStyle(.switch)
                        .tint(Theme.courses)
                        .accessibilityIdentifier("check-change-\(change.id)")
                    }
                }
                if !report.notThere.isEmpty {
                    Text("Not at the service: \(report.notThere.joined(separator: ", ")). \(report.notThere.count == 1 ? "It stays" : "They stay") as \(report.notThere.count == 1 ? "it is" : "they are").")
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
                        .accessibilityIdentifier("check-not-there")
                }
                let chosen = on.intersection(report.changes.map(\.id))
                Button {
                    take(CourseCheck.take(chosen, of: f, into: mine), report.changes.isEmpty ? report.headline : CourseCheck.sentence(taken: chosen.count))
                } label: {
                    Label(report.changes.isEmpty ? "Back to the course" : (chosen.isEmpty ? "Take nothing" : "Take \(count(chosen.count, "change"))"), systemImage: "map.fill")
                }
                .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("check-take")
                Text("Switched on = taken into the page behind this one. What fills a gap is on already; what would replace a number of yours is off. Nothing is saved until you press Save there. The service's data can hold mistakes: the club's card decides.")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            } else {
                Card(wash: Theme.courses) {
                    Text("The service has no \(who == .men ? "men's" : "ladies'") tee with 9 or 18 holes for this course, so there is nothing to lay beside yours.")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme)).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("check-unusable")
            }
        }
        .navigationTitle("What differs")
        .inlineTitle()
        #if os(macOS)
        // The Mac's Cancel and Escape: one page back, to the list. (The iPhone has the back arrow.)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("check-cancel")
            }
        }
        #endif
        // The other list is another comparison: its own gaps are switched on, nothing is carried over.
        .onChange(of: who) { _, w in
            on = Set(filled[w].map { CourseCheck.compare(mine, with: $0).changes.filter(\.fillsGap).map(\.id) } ?? [])
        }
        .screenID("check-screen")
    }
}

/// The key of the course search: what it is for, where one is to be had, and a field to paste it. Cancel and Save.
/// Shown from Settings (a sheet) and from the search (pushed); `done` is called after a save or a removal.
struct CourseKeyPage: View {
    var done: () -> Void = {}
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var found: CourseKeyFile.Found?
    @State private var typed = ""
    @State private var problem: FinderLine?
    @State private var working = false
    @State private var confirmRemove = false
    /// The app's folder is the one in iCloud (the usual case); false when iCloud is off for this app.
    @State private var cloud = true

    private var state: String {
        switch found {
        case nil: "Looking …"
        case .some(.key(let k)): "A key is saved. It ends in …\(CourseSearch.keyEnd(k))."
        case .some(.none): "No key yet."
        case .some(.coming): "Not on this \(Device.word) yet: iCloud is still bringing the app's files."
        }
    }

    private var hasKey: Bool { if case .some(.key) = found { return true } else { return false } }

    var body: some View {
        Page {
            Card(wash: Theme.courses) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "globe", colour: Theme.courses, size: 40)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Course search").font(.headline)
                            Text(state).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("key-state")
                        }
                    }
                    Text("Finding a course on the internet uses the free service \(CourseSearch.service).")
                        .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    Text("It gives a key to everyone who signs up with an email address.")
                        .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hasKey ? "A new key" : "The key").font(.footnote).foregroundStyle(.secondary)
                    TextField("Paste the key here", text: $typed)
                        .textFieldStyle(.roundedBorder).font(.body.monospaced()).plainTyping(capitals: false)
                        .onSubmit { save() }
                        .accessibilityIdentifier("key-field")
                }
            }
            if let problem { FinderLineView(line: problem, id: "key-problem") }
            Button { save() } label: { Label(working ? "Saving…" : "Save key", systemImage: "globe") }
                .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("key-save-bottom")
            if let url = URL(string: CourseSearch.signUp) {
                Link(destination: url) {
                    VStack(spacing: 0) {
                        Label("Get a free key", systemImage: "safari.fill")
                        Text("Opens \(CourseSearch.service) in your browser").font(.footnote.weight(.regular)).opacity(0.85)
                    }
                }
                .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 50))
                .accessibilityIdentifier("key-get")
            }
            if hasKey {
                Button { confirmRemove = true } label: { Label("Remove the key", systemImage: "trash") }
                    .buttonStyle(TintButtonStyle(colour: Theme.storage, height: 40)).accessibilityIdentifier("key-remove")
            }
            Text((cloud ? "The key is kept in the app's iCloud folder, so your other devices have it too."
                        : "iCloud is off for this app, so the key is kept on this \(Device.word) only.")
                 + " The free service answers \(CourseSearch.perDay) questions a day: each search is one, each course opened is one.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
        }
        .navigationTitle("Course search")
        .inlineTitle()
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("key-cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("key-save")
            }
        }
        .screenID("key-screen")
        .task { await look() }
        .confirmationDialog("Remove the key? The course search then stops on all your devices until a key is set again.",
                            isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove key", role: .destructive) { remove() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func look() async {
        guard let home = await courseHome(store) else { found = .coming; return }
        // The app's own test runs use a throwaway folder; the page then reads as it usually does.
        cloud = store.isTestRun || CourseKeyFile.inCloud(home)
        found = await CourseKeyFile.read(in: home)
    }

    private func save() {
        Keyboard.endEditing()
        guard !working else { return }
        guard let key = CourseSearch.key(typed) else {
            problem = FinderLine(text: typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Paste the key first."
                                 : "This is not a key: a key is one word of letters and digits, without spaces.")
            return
        }
        guard let home = store.place?.home else { problem = FinderLine(text: "The app's folder is not ready yet. Try again in a moment.", kind: .failed); return }
        working = true; problem = nil
        Task {
            let ok = await CourseKeyFile.write(key, in: home)
            working = false
            if ok { done(); dismiss() } else { problem = FinderLine(text: "The key could not be saved. Try again.", kind: .failed) }
        }
    }

    private func remove() {
        guard !working, let home = store.place?.home else { return }
        working = true; problem = nil
        Task {
            let ok = await CourseKeyFile.write(nil, in: home)
            working = false
            if ok { done(); dismiss() } else { problem = FinderLine(text: "The key could not be removed. Try again.", kind: .failed) }
        }
    }
}

/// Settings: the course search and its key (orange, like Courses).
struct CourseSearchSetting: View {
    @EnvironmentObject private var store: Store
    @State private var found: CourseKeyFile.Found?
    @State private var setting = false
    @State private var opened = false

    private var line: String {
        switch found {
        case nil: "Looking …"
        case .some(.key(let k)): "Key saved — it ends in …\(CourseSearch.keyEnd(k))"
        case .some(.none): "No key yet — it is needed to find a course on the internet"
        case .some(.coming): "The key is still coming from iCloud"
        }
    }

    var body: some View {
        PartHeading(text: "Courses", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
        NavRow(symbol: "globe", colour: Theme.courses, title: "Course search", sub: line, id: "settings-search") { setting = true }
            .sheet(isPresented: $setting) {
                NavigationStack { CourseKeyPage { Task { await look() } } }
                    .tint(Theme.courses)
                    .macSheet(width: 480, height: 500)
            }
            .task(id: store.place?.home) { await look() }
            .onAppear {
                // Pictures: `-sheet key` opens the key page at once.
                if store.isTestRun, !opened, PictureArgs.sheet == "key" { opened = true; setting = true }
            }
    }

    private func look() async {
        guard let home = store.place?.home else { return }
        found = await CourseKeyFile.read(in: home)
    }
}

/// A line the search or the key page says about itself. A hint (what to type) is orange like the page; something
/// that failed has the red triangle; no internet has the crossed-out waves — the same marks as in the rest of the app.
struct FinderLine: Equatable {
    enum Kind { case hint, offline, failed }
    var text: String
    var kind: Kind = .hint
}

struct FinderLineView: View {
    let line: FinderLine
    let id: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        switch line.kind {
        case .hint:
            Card(wash: Theme.courses) {
                Text(line.text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(id)
        case .offline: NoticeCard(text: line.text, symbol: "wifi.slash", id: id)
        case .failed: NoticeCard(text: line.text, alarm: true, id: id)
        }
    }
}

/// The app's folder is known a moment after the start: waited for, five seconds at most.
@MainActor private func courseHome(_ store: Store) async -> URL? {
    var tries = 0
    while store.place?.home == nil, tries < 25 {
        try? await Task.sleep(nanoseconds: 200_000_000)
        tries += 1
    }
    return store.place?.home
}

extension View {
    /// A web address is typed on the keyboard made for it (iPhone and iPad).
    func webAddressKeys() -> some View {
        #if os(iOS)
        return keyboardType(.URL)
        #else
        return self
        #endif
    }
    /// A name or a key is typed as it is: no corrections; a key also without capitals put in.
    func plainTyping(capitals: Bool = true) -> some View {
        #if os(iOS)
        return autocorrectionDisabled().textInputAutocapitalization(capitals ? .words : .never)
        #else
        return autocorrectionDisabled()
        #endif
    }
}
