import SwiftUI
import GolfCore

/// Ready for the round (green): what is still missing before you play — said at home, not found out at the first tee.
/// Only what is missing is listed, each with the way to put it right.
struct ReadyScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @ObservedObject private var where_ = Whereabouts.shared
    @Environment(\.colorScheme) private var scheme
    @State private var typingHandicap = false

    var body: some View {
        Page {
            if store.needsUpdate {
                NoticeCard(text: "This app needs an update: update it before you play. A round played without it is kept on this \(Device.word).", id: "ready-update")
            }
            handicap
            if Whereabouts.canShow { distance }
            PartHeading(text: "Courses", colour: Theme.courses).padding(.top, 4).padding(.leading, 4)
            ForEach(ReadyCheck.order(store.data.liveCourses, rounds: store.data.liveRounds)) { course($0) }
            Text("The satellite picture of a hole needs internet on the course. Scoring and the metres work without it.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
        .navigationTitle("Ready for the round")
        .inlineTitle()
        .screenID("ready-screen")
        .sheet(isPresented: $typingHandicap) { HandicapSheet() }
    }

    private var handicap: some View {
        let missing = ReadyCheck.line(handicap: store.handicapNow)
        return row(symbol: "person.text.rectangle.fill", colour: Theme.handicap, title: store.handicapNow.map { "Handicap \($0.index.formatted(.number.precision(.fractionLength(1))))" } ?? "Handicap",
                   lines: missing.map { [$0] } ?? [], fine: "Read \(store.handicapNow.map { niceDay($0.day) } ?? ""). Nothing is missing.",
                   button: missing == nil ? nil : "Type it", id: "ready-handicap") { typingHandicap = true }
    }

    /// The iPhone asks for the position here, at home, instead of on the first tee.
    private var distance: some View {
        let line: String?, button: String?
        switch where_.mode {
        case .on: line = nil; button = nil
        case .off: line = "Your distance is switched off."; button = "Show my distance"
        case .asking: line = "The \(Device.word) asks whether the app may know where you are."; button = nil
        case .refused: line = "The app may not know where you are. Allow it in the \(Device.word)'s Settings."; button = "Settings"
        case .rough: line = "The app knows only roughly where you are. Switch on Precise Location in the \(Device.word)'s Settings."; button = "Settings"
        }
        return row(symbol: "location.fill", colour: Theme.play, title: "Metres to the green", lines: line.map { [$0] } ?? [],
                   fine: "Switched on. After \"Allow Once\" the \(Device.word) asks again on the course.", button: button, id: "ready-distance") {
            if where_.mode == .off { where_.turnOn(); return }
            #if os(iOS)
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            #endif
        }
    }

    private func course(_ c: Course) -> some View {
        let lines = ReadyCheck.lines(c)
        return row(symbol: "map.fill", colour: Theme.courses, title: c.name, lines: lines, fine: "Nothing is missing.",
                   button: lines.isEmpty ? nil : "Open", id: "ready-course-\(c.id)") { nav.open(.course(c.id)) }
    }

    private func row(symbol: String, colour: Color, title: String, lines: [String], fine: String, button: String?, id: String, action: @escaping () -> Void) -> some View {
        Card {
            HStack(alignment: .top, spacing: 8) {
                IconBadge(symbol: symbol, colour: colour, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if lines.isEmpty { Text(fine).font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(lines, id: \.self) { line in
                        Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(colour, scheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)
                if let button {
                    Button(action: action) { Text(button).padding(.horizontal, 8) }
                        .buttonStyle(TintButtonStyle(colour: colour, height: 28)).fixedSize()
                        .accessibilityLabel("\(button): \(title)")
                        .accessibilityIdentifier(id + "-fix")
                }
            }
        }
        .screenID(id)
    }
}
