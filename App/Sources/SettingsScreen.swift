import SwiftUI
import GolfCore

/// One row that opens a page.
struct NavRow: View {
    var symbol: String
    var colour: Color
    var title: String
    var sub: String?
    var id: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: symbol, colour: colour, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        if let sub { Text(sub).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// Settings: your handicap (plum), the course search (orange), iCloud and safety copies (grey-blue), How it works,
/// What's new, the version.
struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var typing = false
    @State private var removing: HandicapEntry?

    var body: some View {
        Page {
            Card(wash: Theme.handicap) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "person.text.rectangle.fill", colour: Theme.handicap, size: 40)
                        VStack(alignment: .leading, spacing: 0) {
                            if let h = store.handicapNow {
                                Text("Handicap \(h.index.formatted(.number.precision(.fractionLength(1))))").font(.title3.weight(.bold))
                                    .accessibilityIdentifier("settings-handicap")
                                Text("From Min Golf, read \(niceDay(h.day))").font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                Text("No handicap yet").font(.title3.weight(.bold)).accessibilityIdentifier("settings-handicap")
                                Text("Without it you get no strokes.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let h = store.handicapNow, HandicapAge.isStale(readOn: h.day) {
                        Text("Read more than \(HandicapAge.staleAfterDays) days ago — look in Min Golf and type today's.")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.handicap, scheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button { typing = true } label: { Label("Type your handicap", systemImage: "pencil") }
                        .buttonStyle(MainButtonStyle(colour: Theme.handicap)).accessibilityIdentifier("settings-handicap-type")
                    Text("You read it in Min Golf and type it here. The app never works out a handicap of its own.")
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            let values = store.data.liveHandicaps
            if !values.isEmpty {
                PartHeading(text: "Every value you typed", colour: Theme.handicap).padding(.top, 4).padding(.leading, 4)
                VStack(spacing: 0) {
                    ForEach(values) { h in
                        HStack(spacing: 8) {
                            Text(h.index.formatted(.number.precision(.fractionLength(1)))).font(.body.weight(.semibold)).monospacedDigit().frame(width: 48, alignment: .leading)
                            Text(niceDay(h.day)).font(.subheadline).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Button("Remove") { removing = h }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme)).buttonStyle(.plain)
                                .accessibilityIdentifier("settings-handicap-remove-\(h.day)")
                        }
                        .padding(.vertical, 8).padding(.horizontal, Theme.inner)
                        if h.id != values.last?.id { Divider().padding(.leading, 8) }
                    }
                }
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                Text("A round uses the value that was in force on its day.").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
            }
            // iPhone and iPad only (nothing on the Mac): the switch for the Lock Screen card.
            LockCardSetting()
            // The key of the course search (a new course from the internet).
            CourseSearchSetting()

            PartHeading(text: "iCloud", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Card {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "icloud.fill", colour: Theme.storage, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.cloudLine).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("settings-cloud")
                            if let last = store.lastSynced {
                                Text("Last read \(last.formatted(date: .omitted, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                            }
                            if store.conflictsMerged > 0 {
                                Text("\(store.conflictsMerged) copies from two devices at once were merged in.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button { store.syncNow() } label: { Label(store.syncing ? "Syncing…" : "Sync now", systemImage: "arrow.triangle.2.circlepath") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("settings-sync")
                }
            }
            NavRow(symbol: "lifepreserver.fill", colour: Theme.storage, title: "Safety copies (\(store.safetyCopies.count))",
                   sub: "One a day; put one back when something went wrong", id: "settings-copies") { nav.open(.copies) }

            PartHeading(text: "About", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            NavRow(symbol: "book.fill", colour: Theme.storage, title: "How it works", sub: "The app in a minute, and Signs in this app", id: "settings-guide") { nav.open(.guide) }
            NavRow(symbol: "sparkles", colour: Theme.storage, title: "What's new", sub: "Every version, newest first", id: "settings-whatsnew") { nav.open(.whatsNew) }
            Text("AMS Golf Companion \(AppVersion.text)").font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center).padding(.top, 6)
                .accessibilityIdentifier("settings-version")
        }
        .navigationTitle("Settings")
        .inlineTitle()
        .screenID("settings-screen")
        .sheet(isPresented: $typing) { HandicapSheet() }
        .confirmationDialog(removing.map { "Remove the handicap \($0.index.formatted(.number.precision(.fractionLength(1)))) from \(niceDay($0.day))?" } ?? "",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let r = removing { store.removeHandicap(r.id) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Rounds already played keep the strokes they were given.") }
    }
}

/// Your handicap from Min Golf: picked on two wheels (whole and tenth), with the day you read it. Cancel and Save.
struct HandicapSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var whole = 36
    @State private var tenth = 0
    @State private var day = Date()
    @State private var ready = false

    private var value: Double { min(HandicapEntry.range.upperBound, Double(whole) + Double(tenth) / 10) }

    var body: some View {
        NavigationStack {
            Page {
                Card(wash: Theme.handicap) {
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "person.text.rectangle.fill", colour: Theme.handicap, size: 38)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Your handicap in Min Golf").font(.headline)
                                Text("Pick the number before and after the comma.").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        Text(value.formatted(.number.precision(.fractionLength(1))))
                            .font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Theme.ink(Theme.handicap, scheme))
                            .accessibilityIdentifier("handicap-value")
                        HStack(spacing: 0) {
                            wheel("Whole number", $whole, 0...54, "handicap-whole")
                            Text(",").font(.title.weight(.bold))
                            wheel("Tenth", $tenth, 0...9, "handicap-tenth")
                        }
                    }
                }
                Card {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "calendar", colour: Theme.handicap, size: 34)
                        DatePicker("Read on", selection: $day, in: ...Date(), displayedComponents: .date)
                            .accessibilityIdentifier("handicap-day")
                    }
                }
                Button { save() } label: { Label("Save handicap", systemImage: "person.text.rectangle.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.handicap)).accessibilityIdentifier("handicap-save-bottom")
            }
            .navigationTitle("Handicap")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("handicap-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("handicap-save")
                }
            }
        }
        .tint(Theme.handicap)
        .macSheet(height: 480)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            if let h = store.handicapNow {
                let tenths = Int((h.index * 10).rounded())
                whole = tenths / 10; tenth = tenths % 10
            }
        }
        // 54 is the highest handicap: no tenth above it, whichever wheel is turned.
        .onChange(of: whole) { _, new in if new == 54 { tenth = 0 } }
        .onChange(of: tenth) { _, new in if whole == 54, new != 0 { tenth = 0 } }
    }

    private func wheel(_ title: String, _ selection: Binding<Int>, _ range: ClosedRange<Int>, _ id: String) -> some View {
        Picker(title, selection: selection) {
            ForEach(Array(range), id: \.self) { Text("\($0)").tag($0) }
        }
        #if os(iOS)
        .pickerStyle(.wheel)
        .frame(maxWidth: 120, maxHeight: 130)
        #else
        .pickerStyle(.menu).labelsHidden()
        .frame(maxWidth: 90)
        #endif
        .accessibilityIdentifier(id)
    }

    private func save() {
        if store.setHandicap(value, day: Day.text(day)) { dismiss() }
    }
}

/// The safety copies: make one now, or put everything back as it was in one (after keeping a copy of now).
struct SafetyCopiesScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var restoreURL: URL?
    @State private var note = ""
    /// What each copy holds, read in the background (a copy may still have to come from iCloud). Missing = not read yet.
    @State private var holds: [URL: CopyInfo] = [:]
    enum CopyInfo { case holds(String), inCloud, unreadable }
    /// Raised to read the rows again (a copy asked of iCloud may have arrived).
    @State private var again = 0

    var body: some View {
        Page {
            Button { note = store.writeCopy(named: "Copy") ? "A copy was made and checked." : "The copy could not be made." } label: {
                Label("Make a copy now", systemImage: "plus")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.storage)).accessibilityIdentifier("copies-make")
            if !note.isEmpty { Text(note).font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("copies-note") }
            PartHeading(text: "Put back", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Text("Tap a copy to put everything back as it was then. A copy of how it is now is kept first.")
                .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            ForEach(store.safetyCopies, id: \.self) { url in
                Button { restoreURL = url } label: {
                    Card {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "lifepreserver.fill", colour: Theme.storage, size: 30)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(url.deletingPathExtension().lastPathComponent).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                switch holds[url] {
                                case .some(.holds(let line)): Text(line).font(.footnote).foregroundStyle(.secondary)
                                case .some(.inCloud): Text("Still coming from iCloud").font(.footnote).foregroundStyle(.secondary)
                                case .some(.unreadable): Text("Cannot be read").font(.footnote).foregroundStyle(Theme.warn)
                                case .none: Text("Reading …").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if store.safetyCopies.isEmpty {
                Card { Text("None yet — the first is made with your first save of the day.").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Safety copies")
        .inlineTitle()
        .tint(Theme.storage)
        .screenID("copies-screen")
        .onAppear { store.refreshCopies() }
        .task(id: "\(store.safetyCopies.count) \(store.safetyCopies.first?.lastPathComponent ?? "") \(again)") {
            // One copy after the other, each shown as soon as it is read; one still in iCloud is asked for, not waited for.
            for u in store.safetyCopies {
                let info = await Task.detached(priority: .userInitiated) { () -> CopyInfo in
                    guard Copies.isOnDevice(u) else { try? FileManager.default.startDownloadingUbiquitousItem(at: u); return .inCloud }
                    guard let raw = try? Data(contentsOf: u), let d = try? JSONDecoder.app.decode(GolfData.self, from: raw) else { return .unreadable }
                    return .holds("\(count(d.liveRounds.count, "round")) · \(count(d.liveCourses.count, "course")) · \(count(d.liveHandicaps.count, "handicap value"))")
                }.value
                if Task.isCancelled { return }
                holds[u] = info
            }
        }
        .confirmationDialog("Put everything back as it was in this copy?", isPresented: Binding(get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } }), titleVisibility: .visible) {
            Button("Put back") {
                guard let u = restoreURL else { return }
                if !Copies.isOnDevice(u) {
                    // Asked of iCloud again, and the rows are read again in a moment.
                    try? FileManager.default.startDownloadingUbiquitousItem(at: u)
                    holds[u] = .inCloud; note = "This copy is still coming from iCloud. Try again in a moment."
                    Task { try? await Task.sleep(nanoseconds: 3_000_000_000); again += 1 }
                    return
                }
                note = store.restore(from: u) ? "Put back. A copy of before was kept." : "It could not be put back."
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A copy of how it is now is kept first, so this can be undone.") }
    }
}
