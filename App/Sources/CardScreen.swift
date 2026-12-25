import SwiftUI
import GolfCore

/// The card as a table: every hole with par, strokes, points and putts, and the totals. A tap on a hole changes it.
struct CardTable: View {
    let round: Round
    var onTap: (RoundHole) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            row(["Hole", "Par", "Strokes", "Points", "Putts"], header: true)
            ForEach(round.holes) { h in
                Button { onTap(h) } label: {
                    row(["\(h.number)", "\(h.par)", h.strokes.map(String.init) ?? "–", round.givesStrokes ? (h.points.map(String.init) ?? "–") : "–", h.putts.map(String.init) ?? "–"],
                        tint: h.isPlayed ? nil : Color.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(h))
                .accessibilityHint("Changes this hole")
                .accessibilityIdentifier("card-hole-\(h.number)")
                Divider().padding(.leading, 8)
                if round.holes.count == 18, h.number == 9 || h.number == 18 {
                    let half = round.holes.filter { h.number == 9 ? $0.number <= 9 : $0.number > 9 }
                    total(h.number == 9 ? "Out" : "In", half)
                    Divider().padding(.leading, 8)
                }
            }
            total("Total", round.holes).accessibilityIdentifier("card-total")
        }
        .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func label(_ h: RoundHole) -> String {
        guard let s = h.strokes else { return "Hole \(h.number), par \(h.par), not played" }
        var text = "Hole \(h.number), par \(h.par), \(count(s, "stroke"))"
        if round.givesStrokes, let p = h.points { text += ", \(count(p, "point"))" }
        if let p = h.putts { text += ", \(count(p, "putt"))" }
        return text
    }

    private func total(_ name: String, _ holes: [RoundHole]) -> some View {
        let played = holes.filter(\.isPlayed)
        let strokes = played.reduce(0) { $0 + ($1.strokes ?? 0) }
        let points = played.reduce(0) { $0 + ($1.points ?? 0) }
        let putts = played.reduce(0) { $0 + ($1.putts ?? 0) }
        // Like beside like: while some holes are still open, the par is the par of the holes played so far.
        let counted = played.isEmpty || played.count == holes.count ? holes : played
        return row([name, "\(counted.reduce(0) { $0 + $1.par })", played.isEmpty ? "–" : "\(strokes)",
                    played.isEmpty || !round.givesStrokes ? "–" : "\(points)", played.isEmpty ? "–" : "\(putts)"], bold: true)
            .background(Theme.wash(Theme.card, scheme))
    }

    private func row(_ cells: [String], header: Bool = false, bold: Bool = false, tint: Color? = nil) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { i, text in
                Group {
                    if i == 3 && !header && text != "–" {
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill").font(.caption2).foregroundStyle(Theme.points)
                            Text(text)
                        }
                    } else {
                        Text(text)
                    }
                }
                .font(header ? .footnote.weight(.bold) : (bold || i == 0 || i == 2 ? .body.weight(.semibold) : .body))
                .monospacedDigit()
                .foregroundStyle(header ? Theme.ink(Theme.card, scheme) : (tint ?? .primary))
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, header ? 6 : 9)
        .contentShape(Rectangle())
    }
}

/// The card (blue): every hole of a round in one list, with the totals. Tap a hole to change it.
struct CardScreen: View {
    let roundID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme
    @State private var editing: RoundHole?
    @State private var confirmFinish = false
    @State private var confirmRemove = false
    @State private var opened = false

    var body: some View {
        Group {
            if let round = store.data.round(roundID), !round.isTotalsOnly {
                Page {
                    Card(wash: Theme.card) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "list.number", colour: Theme.card, size: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(round.courseName).font(.headline)
                                Text("\(niceDay(round.day)) · \(round.teeName) · \(count(round.holes.count, "hole"))").font(.subheadline).foregroundStyle(.secondary)
                                Text(round.playingHandicap.map { $0 > 0 ? "You get \(count($0, "stroke")) on this round" : "You get no strokes on this round" } ?? "No strokes on this round")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Tap a hole to change it.").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.card, scheme))
                        .padding(.leading, 4).accessibilityIdentifier("card-hint")
                    CardTable(round: round) { editing = $0 }
                    if round.inProgress {
                        // Back to the hole screen, which stays on its hole: the button names that hole.
                        Button { nav.path = [.hole(roundID)] } label: {
                            Label((holeInPlay(round) ?? round.nextHole?.number).map { "Go on with hole \($0)" } ?? "Back to the hole", systemImage: "flag.fill")
                        }
                        .buttonStyle(MainButtonStyle(colour: Theme.play)).accessibilityIdentifier("card-go-on")
                        if round.holesPlayed > 0 {
                            Button { confirmFinish = true } label: { Label("Finish the round now", systemImage: "flag.checkered") }
                                .buttonStyle(TintButtonStyle(colour: Theme.card)).accessibilityIdentifier("card-finish")
                        }
                        // A round started by mistake (wrong course or tee) can be taken away again.
                        Button { confirmRemove = true } label: { Label("Remove this round", systemImage: "trash") }
                            .buttonStyle(TintButtonStyle(colour: Theme.storage, height: 40))
                            .padding(.top, 6)
                            .accessibilityIdentifier("card-remove")
                    }
                }
                .confirmationDialog(finishQuestion(round), isPresented: $confirmFinish, titleVisibility: .visible) {
                    Button("Finish round") {
                        store.finishRound(roundID)
                        nav.path = [.round(roundID)]
                    }
                    Button("Cancel", role: .cancel) {}
                }
            } else {
                Page { Card { Text("This round has no card.").font(.subheadline).foregroundStyle(.secondary) } }
            }
        }
        .navigationTitle("Card")
        .inlineTitle()
        .tint(Theme.card)
        .screenID("card-screen")
        .sheet(item: $editing) { h in HoleEditSheet(roundID: roundID, number: h.number) }
        .confirmationDialog("Remove this round? It is removed on all your devices.", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove round", role: .destructive) {
                store.removeRound(roundID)
                nav.home()
            }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            guard store.isTestRun, PictureArgs.sheet == "edit", !opened else { return }
            opened = true
            editing = store.data.round(roundID)?.holes.first
        }
    }

    /// The hole the hole screen is on (kept on this device), when it belongs to this round.
    private func holeInPlay(_ r: Round) -> Int? {
        guard let d = store.draft, d.round == roundID else { return nil }
        return r.hole(d.hole)?.number
    }

    private func finishQuestion(_ r: Round) -> String {
        let open = r.holes.count - r.holesPlayed
        return open > 0 ? "Finish with \(count(open, "hole")) not played? You can still type them later from the card." : "Finish this round?"
    }
}
