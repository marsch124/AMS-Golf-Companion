import SwiftUI
import GolfCore

/// A large round minus or plus.
struct StepButton: View {
    var symbol: String
    var colour: Color
    var size: CGFloat = 64
    var label: String
    var id: String
    var enabled = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(colour.opacity(enabled ? 1 : 0.35), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// The three things typed for a hole: strokes (with the points beside them), putts, and the fairway (not on a par 3).
/// Used on the hole screen and when a hole is changed from the card.
struct HoleEntry: View {
    let hole: RoundHole
    let givesStrokes: Bool
    @Binding var strokes: Int
    @Binding var putts: Int
    @Binding var fairway: Fairway?
    /// The ball was picked up: the hole counts the strokes that give no points, and no putts.
    @Binding var pickedUp: Bool
    /// What was counted before "Picked up" was tapped: a second tap (a slip of the finger) brings it back.
    @State private var before: (hole: Int, strokes: Int, putts: Int)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: Theme.gap) {
            Card {
                VStack(spacing: 2) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "figure.golf", colour: Theme.play, size: 30)
                        PartHeading(text: "Strokes", colour: Theme.play)
                        Spacer(minLength: 4)
                        // One tap when the hole is not played out. Full colour while it is chosen; minus, plus or
                        // a second tap take it back.
                        Button { pick(!pickedUp) } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "hand.raised.fill").font(.system(size: 15, weight: .bold))
                                Text("Picked up").font(.subheadline.weight(.semibold)).lineLimit(1)
                            }
                            .foregroundStyle(pickedUp ? Color.white : Theme.ink(Theme.play, scheme))
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .background(pickedUp ? Theme.play : Theme.wash(Theme.play, scheme), in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("The hole was not played out: it counts the strokes that give no points")
                        .accessibilityAddTraits(pickedUp ? .isSelected : [])
                        .accessibilityIdentifier("hole-picked-up")
                    }
                    HStack(spacing: 0) {
                        StepButton(symbol: "minus", colour: Theme.play, label: "One stroke fewer", id: "hole-strokes-minus", enabled: strokes > StrokeCount.range.lowerBound) { set(strokes - 1) }
                        Spacer(minLength: 4)
                        VStack(spacing: -4) {
                            Text("\(strokes)")
                                .font(.system(size: 76, weight: .bold, design: .rounded)).monospacedDigit()
                                .contentTransition(.numericText())
                                .accessibilityLabel("\(count(strokes, "stroke"))")
                                .accessibilityIdentifier("hole-strokes")
                            Text(pickedUp ? "Picked up: counts as \(strokes)" : Verdict.name(strokes: strokes, par: hole.par))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .accessibilityIdentifier("hole-name")
                        }
                        if givesStrokes {
                            let p = Stableford.points(par: hole.par, received: hole.received, strokes: strokes)
                            VStack(spacing: 0) {
                                HStack(spacing: 3) {
                                    Image(systemName: "star.fill").font(.title3).foregroundStyle(Theme.points)
                                    Text("\(p)").font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText())
                                }
                                Text(p == 1 ? "point" : "points").font(.subheadline).foregroundStyle(.secondary)
                            }
                            .padding(.leading, 14)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(count(p, "point"))
                            .accessibilityIdentifier("hole-points")
                        }
                        Spacer(minLength: 4)
                        StepButton(symbol: "plus", colour: Theme.play, label: "One stroke more", id: "hole-strokes-plus", enabled: strokes < StrokeCount.range.upperBound) { set(strokes + 1) }
                    }
                }
            }
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "smallcircle.filled.circle", colour: Theme.play, size: 34)
                    Text("Putts").font(.headline)
                    Spacer(minLength: 4)
                    // A hole that was picked up has no putts to count: a dash, and the two buttons rest.
                    StepButton(symbol: "minus", colour: Theme.play, size: 50, label: "One putt fewer", id: "hole-putts-minus", enabled: putts > 0 && !pickedUp) { putts = max(0, putts - 1) }
                    Text(pickedUp ? "–" : "\(putts)").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit().frame(minWidth: 44)
                        .contentTransition(.numericText())
                        .accessibilityLabel(pickedUp ? "No putts counted" : count(putts, "putt"))
                        .accessibilityIdentifier("hole-putts")
                    StepButton(symbol: "plus", colour: Theme.play, size: 50, label: "One putt more", id: "hole-putts-plus", enabled: putts < strokes - 1 && !pickedUp) { putts = Putts.fitting(putts + 1, strokes: strokes) }
                }
            }
            if Fairway.applies(par: hole.par) {
                Card {
                    VStack(spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "road.lanes", colour: Theme.play, size: 30)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Fairway").font(.headline)
                                Text("Where your tee shot ended").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        HStack(spacing: Theme.gap) {
                            ForEach(Fairway.allCases) { f in
                                ChoiceButton(title: f.title, symbol: f.symbol, chosen: fairway == f, colour: Theme.play, id: "hole-fairway-\(f.rawValue)") {
                                    fairway = fairway == f ? nil : f
                                }
                            }
                        }
                    }
                }
                .screenID("hole-fairway")
            }
        }
    }

    /// The strokes change; the putts never stay above strokes − 1. Counting strokes means the hole is played out.
    private func set(_ new: Int) {
        pickedUp = false
        before = nil
        strokes = StrokeCount.fitting(new)
        putts = Putts.fitting(putts, strokes: strokes)
    }
    /// "Picked up": the strokes become the number that gives no points. Taken back, the strokes and putts counted
    /// before come back (on a hole opened as picked up, the number stays to be counted on).
    private func pick(_ on: Bool) {
        pickedUp = on
        guard on else {
            if let before, before.hole == hole.number { strokes = before.strokes; putts = before.putts }
            before = nil
            return
        }
        before = (hole.number, strokes, putts)
        strokes = PickedUp.strokes(par: hole.par, received: hole.received)
        putts = Putts.fitting(putts, strokes: strokes)
    }
}

/// What a hole is: its number, par, index and length, and the strokes the handicap gives on it.
struct HoleHeader: View {
    let round: Round
    let hole: RoundHole
    /// The player's own note for this hole of the course, and what a tap on it does (the hole screen: change it).
    var note = ""
    var onNote: (() -> Void)?
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Card(wash: Theme.play) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("\(hole.number)")
                        .font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(Theme.play, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(facts).font(.title3.weight(.semibold)).accessibilityIdentifier("hole-facts")
                        Text("\(round.courseName) · \(round.teeName) · hole \(position) of \(round.holes.count)")
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if round.givesStrokes, hole.received > 0 {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Theme.play).accessibilityHidden(true)
                    }
                    Text(received).font(.subheadline.weight(.semibold))
                        .foregroundStyle(round.givesStrokes ? Theme.ink(Theme.play, scheme) : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hole-received")
                }
                if !note.isEmpty {
                    Button { onNote?() } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "note.text").foregroundStyle(Theme.play).accessibilityHidden(true)
                            Text(note).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading).lineLimit(3)
                            Spacer(minLength: 4)
                            if onNote != nil { Text("Change").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.play, scheme)) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onNote == nil)
                    .accessibilityLabel("Your note: \(note)")
                    .accessibilityIdentifier("hole-note")
                }
            }
        }
    }

    private var position: Int { (round.holes.firstIndex { $0.number == hole.number } ?? 0) + 1 }
    private var facts: String {
        var parts = ["Par \(hole.par)"]
        if hole.index > 0 { parts.append("Index \(hole.index)") }
        if let m = hole.metres { parts.append("\(m) m") }
        return parts.joined(separator: " · ")
    }
    private var received: String {
        if round.givesStrokes { return hole.received == 0 ? "You get no stroke on this hole" : "You get \(count(hole.received, "stroke")) on this hole" }
        return store.whyNoStrokes(round)?.line ?? "You get no strokes on this round: your strokes count against par only."
    }
}

/// The hole screen (green): one hole at a time while you play. "Next hole" saves the hole.
struct HoleScreen: View {
    let roundID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var number = 0
    @State private var strokes = 4
    @State private var putts = Putts.start
    @State private var fairway: Fairway?
    @State private var pickedUp = false
    /// The numbers on the screen were changed by hand and are not saved yet: they differ from `shown`.
    @State private var touched = false
    /// What is saved for the hole on the screen (or its starting numbers when it is not played yet).
    @State private var shown = Shown(strokes: 4, putts: Putts.start, fairway: nil)
    private struct Shown: Equatable { var strokes: Int; var putts: Int; var fairway: Fairway?; var pickedUp = false }
    /// The hole's picture over the whole screen, the note being written, the holes being placed on the map.
    @State private var big: HolePicture?
    @State private var writingNote = false
    @State private var placing = false
    @State private var pictured = false
    /// When this hole came on the screen. "Next hole" stays under the finger: a double tap would save the hole that
    /// has just appeared, at par, without a stroke played.
    /// (Counted from the iPhone's start, not by its clock: a clock set back must never block the button.)
    @State private var cameUp = 0.0
    private static let settle = 0.8

    private var round: Round? { store.data.round(roundID) }
    /// The course as it is now: where its holes lie on the map and the notes written for them.
    private var course: Course? { round.flatMap { store.data.course($0.courseID) } }

    var body: some View {
        Group {
            if let round, let hole = round.hole(number) {
                // `fills`: the hole's picture takes the room that is left above "Next hole".
                Page(fills: true) {
                    if let problem = store.localProblem { NoticeCard(text: problem, alarm: true, id: "notice-local") }
                    if store.needsUpdate { NoticeCard(text: "This app needs an update. Your round is kept on this \(Device.word) and sent on after it.", id: "notice-update") }
                    if !round.inProgress { NoticeCard(text: "This round was finished on another device." + (touched ? " What you typed for this hole is not saved yet." : ""), id: "notice-finished") }
                    let onCourse = course?.hole(hole.number)
                    HoleHeader(round: round, hole: hole, note: onCourse?.note ?? "", onNote: { writingNote = true })
                    HoleEntry(hole: hole, givesStrokes: round.givesStrokes, strokes: $strokes, putts: $putts, fairway: $fairway, pickedUp: $pickedUp)
                    if let line = round.runningLine {
                        Text(line).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .center)
                            .accessibilityIdentifier("hole-running")
                    }
                    if let onCourse { aboutHole(onCourse, hole) }
                }
                .safeAreaInset(edge: .bottom) {
                    let last = round.holes.allSatisfy { $0.isPlayed || $0.number == number }
                    Button { next() } label: {
                        if round.inProgress { Label(last ? "Finish round" : "Next hole", systemImage: last ? "flag.checkered" : "arrow.right") }
                        else { Text(touched ? "Save this hole" : "Show your round") }
                    }
                    .buttonStyle(MainButtonStyle(colour: Theme.play))
                    .frame(maxWidth: 640 - 2 * Theme.edge)
                    .padding(.horizontal, Theme.edge).padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(Theme.page)
                    .accessibilityIdentifier("hole-next")
                }
                .navigationTitle("Hole \(hole.number)")
            } else {
                Page { Card { Text("This round is not here any more.").font(.subheadline).foregroundStyle(.secondary) } }
                    .navigationTitle("Hole")
            }
        }
        .inlineTitle()
        .toolbar {
            // Rules help in the middle of a hole: nothing is saved by looking, and the numbers typed here are
            // kept on this device at every change, so they are on the screen again on the way back.
            ToolbarItem(placement: .primaryAction) {
                Button { nav.open(.rules) } label: { Text("Rules").fontWeight(.semibold) }
                    .tint(Theme.rules)
                    .accessibilityIdentifier("hole-rules")
            }
            ToolbarItem(placement: .primaryAction) {
                // The word, not only a symbol: a toolbar shows a Label as its icon alone.
                Button { openCard() } label: { Text("Card").fontWeight(.semibold) }
                    .tint(Theme.card)
                    .accessibilityIdentifier("hole-card")
            }
        }
        .bigPage(item: $big) { HoleMapBig(picture: $0) }
        .sheet(isPresented: $writingNote) {
            if let course, number > 0 { HoleNoteSheet(courseID: course.id, number: number) }
        }
        .bigPage(isPresented: $placing) {
            if let course { PlaceHolesScreen(courseID: course.id, startAt: number) }
        }
        // Back from the card: show what is saved or kept for this hole (it may have been changed there).
        .onAppear {
            // The hole kept on this device comes first: a tap on an open hole of the card has put another one there.
            if number == 0 { begin() } else { showKept() }
            leaveWhenOver()
            forPictures()
        }
        .onChange(of: strokes) { _, _ in keep() }
        .onChange(of: putts) { _, _ in keep() }
        .onChange(of: fairway) { _, _ in keep() }
        .onChange(of: pickedUp) { _, _ in keep() }
        // The hole was changed somewhere else (from the card, or on another device): show what is saved.
        .onChange(of: round?.hole(number)?.at) { _, _ in showKept() }
        // Finished on another device while this screen was open (or the app opened on it before iCloud had answered):
        // "Your round" shows. Numbers typed here and not saved stay on the screen.
        // (Asked again when a page or sheet over this screen closes.)
        .onChange(of: round?.inProgress) { _, _ in leaveWhenOver() }
        .onChange(of: store.sheetsOpen) { _, _ in leaveWhenOver() }
        .onChange(of: big == nil) { _, _ in leaveWhenOver() }
        .onChange(of: placing) { _, _ in leaveWhenOver() }
        .onChange(of: nav.path) { _, _ in leaveWhenOver() }
        // − or + on the Lock Screen card changed the numbers kept for this hole: show them.
        .onChange(of: store.outsideChange) { _, _ in showKept() }
    }

    /// Under the numbers: the hole's picture (a tap shows it bigger) — or, when the hole is not on the map yet, the
    /// way to put it there — and the button for a note when the hole has none (a note shows in the header).
    @ViewBuilder
    private func aboutHole(_ onCourse: Hole, _ hole: RoundHole) -> some View {
        if let line = HoleLine(onCourse) {
            HoleMapCard(number: hole.number, line: line) { big = picture(hole, onCourse, line) }
        } else {
            Card {
                HStack(spacing: 8) {
                    Text("This hole is not on the map yet.").font(.subheadline).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button { placing = true } label: { Label("Place the holes", systemImage: "mappin.and.ellipse").padding(.horizontal, 10) }
                        .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 36))
                        .fixedSize()
                        .accessibilityIdentifier("hole-place")
                }
            }
        }
        if onCourse.note.isEmpty {
            Button { writingNote = true } label: { Label("Add a note for this hole", systemImage: "note.text") }
                .buttonStyle(TintButtonStyle(colour: Theme.play, height: 36))
                .accessibilityIdentifier("hole-note-add")
        }
    }

    private func picture(_ hole: RoundHole, _ onCourse: Hole, _ line: HoleLine) -> HolePicture {
        var parts = ["Par \(hole.par)"]
        if hole.index > 0 { parts.append("Index \(hole.index)") }
        if let m = hole.metres { parts.append("\(m) m") }
        return HolePicture(number: hole.number, facts: parts.joined(separator: " · "), line: line, note: onCourse.note, credit: course?.creditLine)
    }

    /// Pictures: `-picked` chooses "Picked up"; `-sheet bigmap|holenote|placeholes` opens that page on the hole.
    private func forPictures() {
        guard store.isTestRun, !pictured, number > 0, let hole = round?.hole(number) else { return }
        pictured = true
        if ProcessInfo.processInfo.arguments.contains("-picked") {
            pickedUp = true
            strokes = PickedUp.strokes(par: hole.par, received: hole.received)
        }
        switch PictureArgs.sheet {
        case "holenote": writingNote = true
        case "placeholes": placing = true
        case "bigmap":
            if let onCourse = course?.hole(number), let line = HoleLine(onCourse) { big = picture(hole, onCourse, line) }
        default: break
        }
    }

    /// Shows the hole kept on this device — another one than before after a tap on an open hole of the card.
    private func showKept() {
        guard let round, number > 0 else { return }
        if let d = store.draft, d.round == roundID, round.hole(d.hole) != nil { show(d.hole, in: round) }
        else { show(number, in: round) }
    }
    private func leaveWhenOver() {
        guard round?.inProgress == false, !touched, store.sheetsOpen == 0, big == nil, !placing, nav.path.last == .hole(roundID) else { return }
        nav.replaceTop(with: .round(roundID))
    }

    /// Opens on the hole that was being typed when the app was closed, else on the first hole not played yet.
    private func begin() {
        guard let round else { return }
        if let d = store.draft, d.round == roundID, round.hole(d.hole) != nil { show(d.hole, in: round) }
        else if let n = round.nextHole?.number ?? round.holes.last?.number { show(n, in: round) }
    }

    private func show(_ n: Int, in round: Round) {
        guard let h = round.hole(n) else { return }
        // What is saved for the hole, or its starting numbers.
        let base: Shown
        if let saved = h.strokes { base = Shown(strokes: saved, putts: h.putts ?? Putts.fitting(Putts.start, strokes: saved), fairway: h.knownFairway, pickedUp: h.pickedUp) }
        else { let start = StrokeCount.fitting(h.par); base = Shown(strokes: start, putts: Putts.fitting(Putts.start, strokes: start), fairway: nil) }
        var s = base.strokes, p = base.putts, f = base.fairway, up = base.pickedUp
        // Numbers typed here by hand and not saved yet come first. Otherwise what is saved counts — also when
        // another device saved this hole a moment ago: a screen that was only looked at never wins over it.
        if let d = store.draft, d.round == roundID, d.hole == n, d.touched {
            s = StrokeCount.fitting(d.strokes); p = Putts.fitting(d.putts, strokes: s); f = d.fairway.flatMap(Fairway.init(rawValue:)); up = d.pickedUp
        }
        if n != number { cameUp = ProcessInfo.processInfo.systemUptime }
        shown = base
        touched = Shown(strokes: s, putts: p, fairway: f, pickedUp: up) != base
        number = n; strokes = s; putts = p; fairway = f; pickedUp = up
        // The hole on this screen is always the one kept on this device: the app opens on it again, and the
        // first screen and the card name it on "Go on".
        store.keepDraft(Store.Draft(round: roundID, hole: n, strokes: s, putts: p, fairway: f?.rawValue, touched: touched, pickedUp: up))
    }

    /// The card shows what is saved. So a hole whose numbers were changed here is saved before the card opens;
    /// a hole only looked at — or changed and put back, a slip of the finger — stays as it was ("not played", or
    /// what was saved for it).
    private func openCard() {
        if touched, store.saveHole(round: roundID, hole: number, strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp) {
            shown = Shown(strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp)
            touched = false
            store.playsHere(roundID)
        }
        nav.open(.card(roundID))
    }

    /// What is on the screen is kept on this device at every change, so closing the app loses nothing.
    /// "Touched" = it differs from what is saved for the hole (or from its starting numbers).
    private func keep() {
        guard number > 0 else { return }
        touched = Shown(strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp) != shown
        store.keepDraft(Store.Draft(round: roundID, hole: number, strokes: strokes, putts: putts, fairway: fairway?.rawValue, touched: touched, pickedUp: pickedUp))
    }

    /// Saves this hole, then shows the next one not played yet — or finishes the round after the last.
    /// Not saved (the round is gone): the screen stays on this hole with its numbers.
    private func next() {
        guard ProcessInfo.processInfo.systemUptime - cameUp > HoleScreen.settle else { return }
        // Finished on another device meanwhile: only what was typed here is saved, then "Your round" shows.
        if round?.inProgress == false {
            if touched { guard store.saveHole(round: roundID, hole: number, strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp) else { return } }
            touched = false
            nav.replaceTop(with: .round(roundID))
            return
        }
        store.playsHere(roundID)
        // A hole already saved and not changed here is not saved a second time: a new time stamp would let this
        // screen win over a correction another device made a moment ago.
        let alreadySaved = !touched && round?.hole(number)?.isPlayed == true
        guard alreadySaved || store.saveHole(round: roundID, hole: number, strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp) else { return }
        touched = false
        guard let after = store.data.round(roundID), after.hole(number)?.isPlayed == true else { return }
        if let n = after.holes.first(where: { $0.number > number && !$0.isPlayed }) ?? after.holes.first(where: { !$0.isPlayed }) {
            show(n.number, in: after)
        } else if store.finishRound(roundID) {
            nav.replaceTop(with: .round(roundID))
        }
    }
}

/// One hole changed from the card: the same three things, with Cancel and Save.
struct HoleEditSheet: View {
    let roundID: String
    let number: Int
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var strokes = 4
    @State private var putts = Putts.start
    @State private var fairway: Fairway?
    @State private var pickedUp = false
    @State private var ready = false
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Group {
                if let round = store.data.round(roundID), let hole = round.hole(number) {
                    Page {
                        HoleHeader(round: round, hole: hole)
                        HoleEntry(hole: hole, givesStrokes: round.givesStrokes, strokes: $strokes, putts: $putts, fairway: $fairway, pickedUp: $pickedUp)
                        // Saved by a wrong tap: the hole can be made "not played" again.
                        if hole.isPlayed {
                            Button { confirmClear = true } label: { Label("Not played: take the score away", systemImage: "eraser.fill") }
                                .buttonStyle(TintButtonStyle(colour: Theme.play, height: 40))
                                .accessibilityIdentifier("edit-clear")
                        }
                    }
                    .confirmationDialog("Take the score of hole \(number) away? It counts as not played again.", isPresented: $confirmClear, titleVisibility: .visible) {
                        Button("Take it away", role: .destructive) { if store.clearHole(round: roundID, hole: number) { dismiss() } }
                        Button("Cancel", role: .cancel) {}
                    }
                    .onAppear {
                        guard !ready else { return }
                        ready = true
                        strokes = hole.strokes ?? StrokeCount.fitting(hole.par)
                        putts = hole.putts ?? Putts.fitting(Putts.start, strokes: strokes)
                        fairway = hole.knownFairway
                        pickedUp = hole.pickedUp
                    }
                } else {
                    Page { Card { Text("This hole is not here any more.").font(.subheadline).foregroundStyle(.secondary) } }
                }
            }
            .navigationTitle("Change hole \(number)")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("edit-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.saveHole(round: roundID, hole: number, strokes: strokes, putts: putts, fairway: fairway, pickedUp: pickedUp) { dismiss() }
                    }
                    .fontWeight(.semibold).accessibilityIdentifier("edit-save")
                }
            }
        }
        .tint(Theme.play)
        .macSheet(height: 560)
        .notSavedAlert()
    }
}
