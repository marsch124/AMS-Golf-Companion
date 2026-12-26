import SwiftUI
import GolfCore

/// Rules help (brown): the situations in one list — a tap opens one; the search field filters it. Nothing is saved
/// here, so the page is safe to open in the middle of a hole: the hole screen keeps its numbers.
/// The words are in GolfCore's `RulesHelp`; they are our own, the official rules are only linked.
struct RulesHelpScreen: View {
    @EnvironmentObject private var nav: Nav
    @State private var typed = ""

    /// On the iPhone and iPad the field stays in sight under the title; the Mac puts it in the toolbar.
    private var searchPlace: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .automatic
        #endif
    }

    var body: some View {
        let found = RulesHelp.search(typed)
        Page {
            Text(RulesHelp.intro)
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                .accessibilityIdentifier("rules-intro")
            if found.isEmpty {
                Card {
                    Text("Nothing found for “\(typed.trimmingCharacters(in: .whitespacesAndNewlines))”.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("rules-none")
                }
            }
            ForEach(found) { s in
                NavRow(symbol: s.symbol, colour: Theme.rules, title: s.title, sub: s.cost, id: "rules-row-\(s.id)") { nav.open(.rule(s.id)) }
            }
            OfficialLink(title: "The official Rules of Golf", address: RulesHelp.official, id: "rules-official")
            SmallPrint()
        }
        .searchable(text: $typed, placement: searchPlace, prompt: "Search the situations")
        .autocorrectionDisabled()
        .navigationTitle("Rules help")
        .inlineTitle()
        .screenID("rules-screen")
    }
}

/// One situation: what it costs, then its few lines, and the button to the official rule.
struct RuleScreen: View {
    let id: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Page {
            if let s = RulesHelp.situation(id) {
                Card(wash: Theme.rules) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            IconBadge(symbol: s.symbol, colour: Theme.rules, size: 44)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(s.title).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("rule-title")
                                Text(s.cost).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.rules, scheme))
                                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("rule-cost")
                            }
                        }
                        ForEach(Array(s.lines.enumerated()), id: \.offset) { i, line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(Theme.ink(Theme.rules, scheme)).frame(width: 6, height: 6).offset(y: -3).accessibilityHidden(true)
                                Text(line).font(.body).fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("rule-line-\(i)")
                            }
                        }
                    }
                }
                OfficialLink(title: "The official Rule \(s.rule)", address: s.link, id: "rule-official")
                SmallPrint()
            } else {
                Card { Text("This page is not here.").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Rules help")
        .inlineTitle()
        .screenID("rule-screen")
    }
}

/// Opens a page of the official rules in the browser; the button says where it goes.
private struct OfficialLink: View {
    var title: String
    var address: String
    var id: String
    var body: some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                VStack(spacing: 0) {
                    Label(title, systemImage: "safari.fill")
                    Text("Opens randa.org in your browser").font(.footnote.weight(.regular)).opacity(0.85)
                }
            }
            .buttonStyle(TintButtonStyle(colour: Theme.rules, height: 50))
            .accessibilityIdentifier(id)
        }
    }
}

private struct SmallPrint: View {
    var body: some View {
        Text(RulesHelp.smallPrint)
            .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 2)
            .accessibilityIdentifier("rules-small-print")
    }
}
