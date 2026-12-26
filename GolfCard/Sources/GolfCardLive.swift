import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The app's colours, by value (this program does not hold the app's Theme): one by day, a brighter one at night.
enum CardLook {
    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    /// Green = playing a hole (the app's `Theme.play`).
    static func green(_ scheme: ColorScheme) -> Color { scheme == .dark ? rgb(0x2FB868) : rgb(0x1F9D55) }
    /// The gold star = Stableford points (the app's `Theme.points`).
    static func star(_ scheme: ColorScheme) -> Color { scheme == .dark ? rgb(0xF2BC1B) : rgb(0xD9A400) }
}

/// The card on the Lock Screen and in the Dynamic Island while a round is being played.
struct GolfCardLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GolfCardAttributes.self) { context in
            LockScreenCard(state: context.state)
                .widgetURL(GolfCardLink.hole)
        } dynamicIsland: { context in
            // The island is always dark: the night colours.
            let state = context.state
            let green = CardLook.green(.dark)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HoleSquare(number: state.hole, size: 36, colour: green)
                }
                DynamicIslandExpandedRegion(.center) {
                    HoleFacts(state: state, small: true)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    StrokesRow(state: state, green: green, star: CardLook.star(.dark), number: 40, button: 46)
                }
            } compactLeading: {
                HStack(spacing: 2) {
                    Image(systemName: "flag.fill").font(.system(size: 10, weight: .bold))
                    Text("\(state.hole)").font(.system(size: 14, weight: .bold, design: .rounded)).monospacedDigit()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(green, in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Hole \(state.hole)")
            } compactTrailing: {
                StrokesNumber(state: state, size: 16)
            } minimal: {
                StrokesNumber(state: state, size: 15)
            }
            .keylineTint(green)
            .widgetURL(GolfCardLink.hole)
        }
    }
}

/// The Lock Screen card: which hole on top, below it the strokes, the points, and − and +.
struct LockScreenCard: View {
    let state: GolfCardAttributes.ContentState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                HoleSquare(number: state.hole, size: 42, colour: CardLook.green(scheme))
                HoleFacts(state: state, small: false)
                Spacer(minLength: 0)
            }
            StrokesRow(state: state, green: CardLook.green(scheme), star: CardLook.star(scheme), number: 44, button: 48)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }
}

/// The hole number in a green rounded square, as on the hole screen.
struct HoleSquare: View {
    let number: Int
    let size: CGFloat
    let colour: Color
    var body: some View {
        Text("\(number)")
            .font(.system(size: size * 0.55, weight: .bold, design: .rounded)).monospacedDigit()
            .foregroundStyle(.white)
            .minimumScaleFactor(0.7)
            .frame(width: size, height: size)
            .background(colour, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityLabel("Hole \(number)")
            .accessibilityIdentifier("lockcard-hole")
    }
}

/// "Par 4 · hole 5 of 9", and the course under it.
struct HoleFacts: View {
    let state: GolfCardAttributes.ContentState
    let small: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Par \(state.par) · hole \(state.position) of \(state.holes)").font(small ? .subheadline.weight(.semibold) : .headline)
            if !state.course.isEmpty {
                Text(state.course).font(small ? .caption : .subheadline).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lockcard-facts")
    }
}

/// The strokes as a big number with their name, the points with the gold star, and − left of +.
struct StrokesRow: View {
    let state: GolfCardAttributes.ContentState
    let green: Color
    let star: Color
    let number: CGFloat
    let button: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("\(state.strokes)")
                    .font(.system(size: number, weight: .bold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 0) {
                    Text(state.strokes == 1 ? "stroke" : "strokes").font(.subheadline.weight(.semibold))
                    Text(state.word).font(.subheadline).foregroundStyle(.secondary)
                }
                .lineLimit(1).minimumScaleFactor(0.75)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(state.strokes) \(state.strokes == 1 ? "stroke" : "strokes"), \(state.word)")
            .accessibilityIdentifier("lockcard-strokes")
            Spacer(minLength: 6)
            if let points = state.points {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").font(.body).foregroundStyle(star)
                    Text("\(points) \(points == 1 ? "point" : "points")").font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(points) \(points == 1 ? "point" : "points")")
                .accessibilityIdentifier("lockcard-points")
                Spacer(minLength: 6)
            }
            StepButton(intent: OneStrokeFewer(), symbol: "minus", label: "One stroke fewer", id: "lockcard-minus",
                       colour: green, size: button, enabled: state.canMinus)
            StepButton(intent: OneStrokeMore(), symbol: "plus", label: "One stroke more", id: "lockcard-plus",
                       colour: green, size: button, enabled: state.canPlus)
                .padding(.leading, 10)
        }
    }
}

/// A large round green minus or plus, as on the hole screen. The tap runs in the app, without opening it.
struct StepButton<Step: AppIntent>: View {
    let intent: Step
    let symbol: String
    let label: String
    let id: String
    let colour: Color
    let size: CGFloat
    let enabled: Bool

    var body: some View {
        Button(intent: intent) {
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

/// The strokes alone, for the small ends of the Dynamic Island.
struct StrokesNumber: View {
    let state: GolfCardAttributes.ContentState
    let size: CGFloat
    var body: some View {
        Text("\(state.strokes)")
            .font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit()
            .contentTransition(.numericText())
            .accessibilityLabel("\(state.strokes) \(state.strokes == 1 ? "stroke" : "strokes")")
    }
}
