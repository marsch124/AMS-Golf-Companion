import SwiftUI
import GolfCore

/// Your round (violet): strokes, points, how many points better or worse than your handicap, putts, fairways hit.
/// On a wide screen the card stands beside it.
struct RoundScreen: View {
    let roundID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var editing: RoundHole?
    @State private var writingNote = false
    @State private var confirmRemove = false
    @State private var opened = false

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 760
            Group {
                if let round = store.data.round(roundID) {
                    if wide && !round.isTotalsOnly {
                        ScrollView {
                            HStack(alignment: .top, spacing: Theme.gap * 2) {
                                VStack(alignment: .leading, spacing: Theme.gap) { summary(round, wide: true) }.frame(maxWidth: 440)
                                VStack(alignment: .leading, spacing: Theme.gap) {
                                    PartHeading(text: "Card — tap a hole to change it", colour: Theme.card).padding(.leading, 4)
                                    CardTable(round: round) { editing = $0 }
                                }
                                .frame(maxWidth: 520)
                            }
                            .padding(Theme.edge)
                            .frame(maxWidth: .infinity)
                        }
                        .background(Theme.page)
                    } else {
                        Page { summary(round, wide: false) }
                    }
                } else {
                    Page { Card { Text("This round is not here any more.").font(.subheadline).foregroundStyle(.secondary) } }
                }
            }
        }
        .navigationTitle("Your round")
        .inlineTitle()
        .tint(Theme.round)
        .screenID("round-screen")
        .sheet(item: $editing) { h in HoleEditSheet(roundID: roundID, number: h.number) }
        .sheet(isPresented: $writingNote) { NoteSheet(roundID: roundID) }
        .onAppear {
            // `-sheet note` opens the note box (pictures).
            guard store.isTestRun, !opened else { return }
            opened = true
            if PictureArgs.sheet == "note" { writingNote = true }
        }
        .confirmationDialog("Remove this round? It is removed on all your devices.", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove round", role: .destructive) {
                if store.removeRound(roundID) { nav.home() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private func summary(_ round: Round, wide: Bool) -> some View {
        Card(wash: Theme.round) {
            HStack(spacing: 8) {
                IconBadge(symbol: "chart.bar.fill", colour: Theme.round, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text(round.courseName.isEmpty ? "Round" : round.courseName).font(.headline)
                    Text("\(niceDay(round.day))\(round.teeName.isEmpty ? "" : " · " + round.teeName) · \(holesLine(round))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        verdict(round)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Theme.gap), GridItem(.flexible(), spacing: Theme.gap)], spacing: Theme.gap) {
            tile("Strokes", "\(round.strokes)", round.toPar.map(Verdict.toPar) ?? count(round.holesPlayed, "hole"), "figure.golf", Theme.play, "round-strokes")
            if let p = round.points {
                tile("Points", "\(p)", "Stableford", "star.fill", Theme.points, "round-points")
            }
            if let putts = round.putts {
                tile("Putts", "\(putts)", round.holesWithPutts > 0 ? "\((Double(putts) / Double(round.holesWithPutts)).formatted(.number.precision(.fractionLength(1)))) a hole" : "", "smallcircle.filled.circle", Theme.play, "round-putts")
            }
            if let f = round.fairways {
                tile("Fairways hit", "\(f.hit) of \(f.of)", f.of > 0 ? "\(Int((Double(f.hit) / Double(f.of) * 100).rounded())) %" : "", "road.lanes", Theme.play, "round-fairways")
            }
        }
        if round.isTotalsOnly {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "tray.and.arrow.down.fill", colour: Theme.storage, size: 30)
                    Text("Brought in from your notes: the totals only, no holes.").font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier("round-totals-only")
        }
        note(round)
        if !round.isTotalsOnly && !wide {
            Button { nav.open(.card(roundID)) } label: { Label("Card", systemImage: "list.number") }
                .buttonStyle(MainButtonStyle(colour: Theme.card)).accessibilityIdentifier("round-card")
        }
        if round.inProgress {
            Button { nav.path = [.hole(roundID)] } label: { Label("Go on with this round", systemImage: "flag.fill") }
                .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("round-go-on")
        }
        Button { confirmRemove = true } label: { Label("Remove this round", systemImage: "trash") }
            .buttonStyle(TintButtonStyle(colour: Theme.storage, height: 40))
            .padding(.top, 6)
            .accessibilityIdentifier("round-remove")
    }

    private func holesLine(_ r: Round) -> String {
        r.isTotalsOnly || r.holesPlayed == r.holesPlanned ? count(r.holesPlayed, "hole") : "\(r.holesPlayed) of \(count(r.holesPlanned, "hole")) played"
    }

    /// The violet line: better or worse than the handicap — or, without strokes, why there is none.
    @ViewBuilder private func verdict(_ round: Round) -> some View {
        if let d = round.againstHandicap, let p = round.points {
            VStack(alignment: .leading, spacing: 2) {
                Text(Verdict.line(d)).font(.title2.weight(.bold)).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(count(p, "point")) on \(count(round.holesPlayed, "hole")). Playing to your handicap is \(2 * round.holesPlayed).")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.inner + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.round, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("round-verdict")
        } else if !round.isTotalsOnly, round.holesPlayed > 0 {
            Card(wash: Theme.handicap) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(alignment: .top, spacing: 8) {
                        IconBadge(symbol: "person.text.rectangle.fill", colour: Theme.handicap, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("No strokes on this round").font(.headline)
                            Text((store.whyNoStrokes(round)?.line ?? "Your strokes count against par only.") + (store.canGiveStrokes(round) ? "" : " " + (store.whyNoStrokes(round)?.fix ?? "")))
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if store.canGiveStrokes(round), let h = store.data.handicap(on: round.day) {
                        Button { store.giveStrokes(round: roundID) } label: {
                            Label("Count it with handicap \(h.index.formatted(.number.precision(.fractionLength(1))))", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(MainButtonStyle(colour: Theme.handicap)).accessibilityIdentifier("round-give-strokes")
                    }
                }
            }
            .screenID("round-no-strokes")
        }
    }

    private func tile(_ title: String, _ value: String, _ sub: String, _ symbol: String, _ colour: Color, _ id: String) -> some View {
        Card {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, colour: colour, size: 38)
                VStack(alignment: .leading, spacing: -2) {
                    Text(title).font(.subheadline).foregroundStyle(.secondary)
                    Text(value).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private func note(_ round: Round) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "note.text", colour: Theme.round, size: 30)
                    Text("Note").font(.headline)
                    Spacer(minLength: 4)
                    Button(round.note.isEmpty ? "Add a note" : "Change") { writingNote = true }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.round, scheme))
                        .buttonStyle(.plain).accessibilityIdentifier("round-note-change")
                }
                if !round.note.isEmpty {
                    Text(round.note).font(.subheadline).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("round-note")
                }
            }
        }
    }
}

/// The note of a round: a box where Enter makes a new line. Cancel and Save.
struct NoteSheet: View {
    let roundID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var ready = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.gap) {
                TextEditor(text: $text)
                    .font(.body)
                    .focused($focused)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .frame(minHeight: 160)
                    .accessibilityIdentifier("note-text")
                Text("Who you played with, the weather, what went well.").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
            }
            .padding(Theme.edge)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Theme.page)
            .navigationTitle("Note")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("note-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.setNote(round: roundID, text.trimmingCharacters(in: .whitespacesAndNewlines)) { dismiss() }
                    }
                    .fontWeight(.semibold).accessibilityIdentifier("note-save")
                }
            }
        }
        .tint(Theme.round)
        .macSheet(height: 360)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            text = store.data.round(roundID)?.note ?? ""
            focused = true
        }
    }
}
