import SwiftUI
import GolfCore

/// The first screen (green): start a round or go on with the one in progress, your handicap, Courses, Rules help
/// and Settings, and every round.
struct HomeScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var starting = false
    @State private var typingHandicap = false
    @State private var addingCourse = false
    @State private var finishing = false
    @State private var removing = false
    /// Read in `body`: back in front after midnight, the page is drawn again and knows the new day.
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Page {
            notices
            let _ = phase
            if let playing = store.roundInProgress { if playing.isLeftOver() { leftOver(playing) } else { goOn(playing) } } else { start }
            handicapRow
            // Three of equal size side by side; with larger text, as soon as the longest word no longer fits in
            // its third, one under the other — never cut off.
            ViewThatFits(in: .horizontal) {
                EqualRow(spacing: Theme.gap) { places }
                VStack(spacing: Theme.gap) { places }
            }
            rounds
        }
        .navigationTitle("AMS Golf Companion")
        .inlineTitle()
        .screenID("home-screen")
        .sheet(isPresented: $starting) { StartRoundSheet() }
        .sheet(isPresented: $typingHandicap) { HandicapSheet() }
        .sheet(isPresented: $addingCourse) { CourseEditor(course: Course(holeCount: 18)) }
        .onAppear {
            guard store.isTestRun else { return }
            if PictureArgs.sheet == "start" { starting = true }
            if PictureArgs.sheet == "handicap" { typingHandicap = true }
        }
    }

    // MARK: Courses, Rules help, Settings

    @ViewBuilder private var places: some View {
        Button { nav.open(.courses) } label: { Label("Courses", systemImage: "map.fill").lineLimit(1) }
            .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 48)).accessibilityIdentifier("home-courses")
        Button { nav.open(.rules) } label: { Label("Rules help", systemImage: "questionmark.circle.fill").lineLimit(1) }
            .buttonStyle(TintButtonStyle(colour: Theme.rules, height: 48)).accessibilityIdentifier("home-rules")
        Button { nav.open(.settings) } label: { Label("Settings", systemImage: "gearshape.fill").lineLimit(1) }
            .buttonStyle(TintButtonStyle(colour: Theme.storage, height: 48)).accessibilityIdentifier("home-settings")
    }

    // MARK: Lines about saving

    @ViewBuilder private var notices: some View {
        if let problem = store.localProblem { NoticeCard(text: problem, alarm: true, id: "notice-local") }
        if store.ownCopyUnreadable {
            NoticeCard(text: "The copy kept on this \(Device.word) could not be read. It was set aside, not removed. What is in iCloud is shown; a round played without internet may be missing.", alarm: true, id: "notice-unreadable")
        }
        if let notice = store.storageNotice { NoticeCard(text: notice, alarm: store.fileState == .damaged) }
        if let problem = store.saveProblem {
            NoticeCard(text: "Not saved to iCloud: \(problem) It is kept on this \(Device.word) and tried again.", alarm: true, id: "notice-save")
        }
        if store.fileState == .looking, store.storageNotice != nil {
            Button("Nothing from before — start now") { store.startWithoutWaiting() }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("home-start-without-waiting")
        }
        if store.fileState == .damaged {
            Button("Go on with what this \(Device.word) holds") { store.keepThisDevice() }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("home-keep-this-device")
        }
        if ProcessInfo.processInfo.isiOSAppOnMac {
            NoticeCard(text: "This is the iPhone edition running on your Mac. In TestFlight, pick the Mac edition for the full window.", id: "notice-edition")
        }
        if let note = store.broughtInNote {
            Card(wash: Theme.storage) {
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: "tray.and.arrow.down.fill", colour: Theme.storage, size: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Button("Close") { store.closeBroughtInNote() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme))
                            .buttonStyle(.plain).accessibilityIdentifier("home-brought-in-close")
                    }
                }
            }
            .screenID("home-brought-in")
        }
    }

    // MARK: Start, or go on

    private var playable: [Course] { store.data.liveCourses.filter(\.canBePlayed) }
    /// A course exists but none can be played yet.
    private var unfinished: Bool { playable.isEmpty && !store.data.liveCourses.isEmpty }

    @ViewBuilder private var start: some View {
        Card(wash: Theme.play) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "figure.golf", colour: Theme.play, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Ready to play").font(.headline)
                        Text(playable.isEmpty ? (unfinished ? "Your course still misses a par or a tee." : "Add a course first, with the par of every hole.") : "Pick the course, the tee, and 9 or 18 holes.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                if playable.isEmpty {
                    // A course typed half-way already exists: its list, so it is finished, not typed a second time.
                    Button { if unfinished { nav.open(.courses) } else { addingCourse = true } } label: {
                        Label(unfinished ? "Finish your course" : "Add a course", systemImage: unfinished ? "map.fill" : "plus")
                    }
                    .buttonStyle(MainButtonStyle(colour: Theme.courses)).accessibilityIdentifier("home-add-course")
                } else {
                    Button { starting = true } label: { Label("Start a round", systemImage: "flag.fill") }
                        .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("home-start")
                }
                if !store.data.liveCourses.isEmpty {
                    Button { nav.open(.ready) } label: { Label("Ready for the round?", systemImage: "list.clipboard.fill").padding(.horizontal, 8) }
                        .buttonStyle(TintButtonStyle(colour: Theme.play, height: 28)).fixedSize()
                        .accessibilityIdentifier("home-ready")
                }
            }
        }
    }

    private func goOn(_ r: Round) -> some View {
        Card(wash: Theme.play) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "figure.golf", colour: Theme.play, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Round in progress").font(.headline)
                        Text("\(r.courseName) · \(r.teeName) · \(count(r.holesPlanned, "hole"))").font(.subheadline).foregroundStyle(.secondary)
                        Text(r.runningLine ?? "No hole played yet.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Button { nav.open(.hole(r.id)) } label: {
                    Label(store.holeInPlay(r).map { "Go on with your round — hole \($0)" } ?? "Go on with your round", systemImage: "flag.fill")
                }
                .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("home-go-on")
            }
        }
        .screenID("home-in-progress")
    }

    /// A round from a day before today that was never finished (since 0.7): finished here with one tap and a
    /// question, or played on. One without any score can only be taken away: there is nothing to finish.
    private func leftOver(_ r: Round) -> some View {
        let scored = r.holesPlayed > 0 || store.typedNotSaved(in: r.id) != nil
        return Card(wash: Theme.play) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "figure.golf", colour: Theme.play, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Not finished: your round of \(niceDay(r.day))").font(.headline).fixedSize(horizontal: false, vertical: true)
                        Text("\(r.courseName) · \(r.teeName) · \(count(r.holesPlanned, "hole"))").font(.subheadline).foregroundStyle(.secondary)
                        Text(r.runningLine ?? "No hole played yet.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                if scored {
                    Button { finishing = true } label: { Label("Finish this round", systemImage: "flag.checkered") }
                        .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("home-finish")
                } else {
                    Button { removing = true } label: { Label("Remove this round", systemImage: "trash") }
                        .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("home-remove")
                }
                Button { nav.open(.hole(r.id)) } label: {
                    Label(store.holeInPlay(r).map { "Go on with hole \($0)" } ?? "Go on with it", systemImage: "flag.fill").padding(.horizontal, 8)
                }
                .buttonStyle(TintButtonStyle(colour: Theme.play, height: 28)).fixedSize().accessibilityIdentifier("home-go-on")
            }
        }
        .screenID("home-left-over")
        .confirmationDialog(store.finishQuestion(r), isPresented: $finishing, titleVisibility: .visible) {
            Button("Finish round") { if store.finishRound(r.id) { nav.path = [.round(r.id)] } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove this round? It is removed on all your devices, also scores another device has not sent yet.", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove round", role: .destructive) { store.removeRound(r.id) }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: Handicap

    private var handicapRow: some View {
        Button { typingHandicap = true } label: {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "person.text.rectangle.fill", colour: Theme.handicap, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        if let h = store.handicapNow {
                            Text("Handicap \(h.index.formatted(.number.precision(.fractionLength(1))))").font(.headline).foregroundStyle(.primary)
                            Text("From Min Golf, read \(niceDay(h.day))").font(.subheadline).foregroundStyle(.secondary)
                            if HandicapAge.isStale(readOn: h.day) {
                                Text("More than \(HandicapAge.staleAfterDays) days ago — look in Min Golf and type today's.")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.handicap, scheme))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("home-handicap-stale")
                            }
                        } else {
                            Text("No handicap yet").font(.headline).foregroundStyle(.primary)
                            Text("Type it from Min Golf. Without it you get no strokes.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(store.handicapNow == nil ? "Type it" : "Change").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.handicap, scheme))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-handicap")
    }

    // MARK: Rounds

    @ViewBuilder private var rounds: some View {
        let all = store.data.liveRounds
        PartHeading(text: all.isEmpty ? "Rounds" : "Rounds (\(all.count))", colour: Theme.round).padding(.top, 4).padding(.leading, 4)
        if all.isEmpty {
            Card { Text("No rounds yet. Your first one shows here.").font(.subheadline).foregroundStyle(.secondary) }
                .accessibilityIdentifier("home-no-rounds")
        }
        ForEach(all) { r in
            Button { nav.open(r.inProgress ? .hole(r.id) : .round(r.id)) } label: { RoundRow(round: r) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-round-\(r.id)")
        }
    }
}

/// One round in the list: the day, the course, strokes and points, and how it stands against the handicap.
struct RoundRow: View {
    let round: Round
    @Environment(\.colorScheme) private var scheme
    /// A round in progress shows its length here ("9 holes") and how far it is on the line below
    /// ("In progress · 4 of 9 holes"), so it never reads as a shorter round.
    private var holesLine: String { count(round.inProgress ? round.holes.count : round.holesPlayed, "hole") }
    var body: some View {
        Card {
            HStack(spacing: 8) {
                IconBadge(symbol: round.isTotalsOnly ? "tray.and.arrow.down.fill" : "chart.bar.fill", colour: round.isTotalsOnly ? Theme.storage : Theme.round, size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(round.courseName.isEmpty ? "Round" : round.courseName).font(.headline).foregroundStyle(.primary).lineLimit(1)
                    Text("\(niceDay(round.day)) · \(round.teeName.isEmpty ? "" : round.teeName + " · ")\(holesLine)")
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    if round.inProgress {
                        Text("In progress · \(round.holesPlayed) of \(count(round.holes.count, "hole"))")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.play, scheme)).lineLimit(1).minimumScaleFactor(0.8)
                    } else if let d = round.againstHandicap {
                        Text(Verdict.line(d)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.round, scheme))
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(round.strokes) strokes").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    if let p = round.points {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill").font(.caption).foregroundStyle(Theme.points)
                            Text(count(p, "point")).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
