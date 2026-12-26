import SwiftUI
import GolfCore
#if os(iOS)
import ActivityKit
import Combine
import UIKit

/// The Lock Screen card (iPhone and iPad; green): while a round is being played, the Lock Screen and the Dynamic
/// Island show which hole, its par, the strokes typed so far for it — with − and + — and the points they give.
/// A tap on the card opens the app on the hole screen.
///
/// ONE place decides what the card shows: `target`. Whenever something it depends on changes, the card is put in
/// step with it — the round's data (watched here, see `watch`), the numbers kept for the hole (`Store.keepDraft`,
/// `clearDraft`), the switch in Settings, the app coming to the front. There is never more than one card.
///
/// 🚨 A tap on − or + changes only the numbers kept on this device for the hole (`Store.stepOnLockCard`): it never
/// saves a hole and never finishes a round — a hole is saved by "Next hole" in the app, as always.
/// Test and picture runs (`-demo`, `-uiTesting`) start and end no card, unless `-lockCard` is given.
/// The card itself is drawn by its own little program (GolfCard/); what the two share is in Shared/.
@MainActor
enum LockCard {
    /// What the card should show: for which round, and what.
    struct Target: Equatable {
        var round: String
        var state: GolfCardAttributes.ContentState
    }

    /// THE rule. A card shows when the switch is on AND numbers are kept on this device for a hole AND their round
    /// is being played (not finished, not removed) AND is a round of today — a round left unfinished must not
    /// bring a card back days later. Otherwise there is no card.
    /// The numbers are the ones in play (`Store.inPlay`): what the hole screen would show.
    static func target(data: GolfData, draft: Store.Draft?, on: Bool, today: String = Day.today) -> Target? {
        guard on, let d = draft, let round = data.round(d.round), round.day == today, let play = Store.inPlay(d, in: round),
              let face = LockCardFace(round: round, hole: d.hole, strokes: play.strokes, pickedUp: play.pickedUp) else { return nil }
        return Target(round: round.id, state: .init(hole: face.hole, par: face.par, position: face.position, holes: face.holes,
                                                    strokes: face.strokes, word: face.word, points: face.points, course: round.courseName,
                                                    canMinus: face.canMinus, canPlus: face.canPlus))
    }

    /// At the very start of the app, before any screen: − and + on the card run inside the app, also when iOS
    /// starts it in the background for the tap. (The store is made when the first tap or the first screen asks.)
    static func atLaunch() {
        GolfCardSteps.handler = { by in await Store.shared.stepOnLockCard(by) }
    }

    private static var watching: AnyCancellable?
    private static var inFrontAgain: NSObjectProtocol?

    /// Called once, when the store is made: from now on every change of the data puts the card in step — a hole
    /// saved, the round finished or removed here, or finished on another device and read from the shared file.
    /// Its first answer comes at once: a card left over from a round that is over goes.
    static func watch(_ store: Store) {
        guard runsHere(store) else { return }
        watching = store.$data.sink { [weak store] data in
            // `data` is the value about to be stored (the store still holds the one before).
            MainActor.assumeIsolated {
                guard let store, !store.ownCopyShut else { return }
                want(target(data: data, draft: store.draft, on: store.lockCardOn), mayStart: Device.inFront, force: false)
            }
        }
        // The app is in front (at its start, and every time it comes back): now a card may be started.
        inFrontAgain = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak store] _ in
            MainActor.assumeIsolated {
                if let store { sync(store, mayStart: true) }
            }
        }
    }

    /// Puts the card in step with the store. `mayStart`: a card that is not there may be started — iOS starts a
    /// card only for an app that is in front, so nil means "if the app is in front". Said by hand (the app came to
    /// the front), the card is looked at even when what it should show did not change: it may have been swiped away.
    static func sync(_ store: Store, mayStart: Bool? = nil) {
        // The data could not be read at this start (see `Store.ownCopyShut`): the card is left as it is.
        guard runsHere(store), !store.ownCopyShut else { return }
        want(target(data: store.data, draft: store.draft, on: store.lockCardOn), mayStart: mayStart ?? Device.inFront, force: mayStart != nil)
    }

    /// Not in a test or picture run (invented data): such a run must neither start a card nor end the real one.
    private static func runsHere(_ store: Store) -> Bool {
        !store.isTestRun || ProcessInfo.processInfo.arguments.contains("-lockCard")
    }

    /// Waits until the card shows what was last asked for (a tap on − or + is over only then).
    static func settled() async { await work?.value }

    // MARK: One change at a time, the last one wins

    private static var asked = false
    private static var wanted: Target?
    private static var canStart = false
    private static var turn = 0
    private static var work: Task<Void, Never>?
    /// What this run of the app last handed to the card (nil: nothing yet, or no card).
    private static var shown: Target?

    private static func want(_ target: Target?, mayStart: Bool, force: Bool) {
        if asked, !force, target == wanted { return }
        asked = true; wanted = target; canStart = mayStart; turn += 1
        guard work == nil else { return }
        // iOS takes a moment for each change. Three quick taps on + must end on the last number, so one piece
        // of work goes on until the card shows what was asked for last.
        work = Task {
            var done = 0
            while done != turn {
                done = turn
                await apply(wanted, mayStart: canStart)
            }
            work = nil
        }
    }

    private static func apply(_ target: Target?, mayStart: Bool) async {
        var live: Activity<GolfCardAttributes>?
        for card in Activity<GolfCardAttributes>.activities {
            let alive = card.activityState == .active || card.activityState == .stale
            if let target, live == nil, alive, card.attributes.round == target.round { live = card }
            // No card wanted, a card of another round, or a second one: gone at once.
            else { await card.end(nil, dismissalPolicy: .immediate) }
        }
        guard let target else { shown = nil; return }
        let content = ActivityContent(state: target.state, staleDate: nil)
        if let live {
            if shown != target { await live.update(content); shown = target }
        } else {
            shown = nil
            guard mayStart, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            do {
                _ = try Activity.request(attributes: GolfCardAttributes(round: target.round), content: content, pushType: nil)
                shown = target
            } catch { StartLog.shared.note("The Lock Screen card could not be started: \(error.localizedDescription)") }
        }
    }
}

/// The switch in Settings (green): "Lock Screen card". When Live Activities are switched off for the app in the
/// iPhone's own Settings, the row says so instead of showing a switch that does nothing.
struct LockCardSetting: View {
    @EnvironmentObject private var store: Store
    @State private var allowed = ActivityAuthorizationInfo().areActivitiesEnabled

    var body: some View {
        Card {
            HStack(spacing: 8) {
                IconBadge(symbol: "lock.iphone", colour: Theme.play, size: 34)
                if allowed {
                    Toggle(isOn: $store.lockCardOn) {
                        words("Shows the hole and your strokes on the Lock Screen while you play, with − and +.")
                    }
                    .tint(Theme.play)
                    .accessibilityIdentifier("settings-lock-card")
                } else {
                    words("The card cannot show: Live Activities are switched off for this app in the \(Device.word)'s Settings, under Apps › Golf Companion.")
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("settings-lock-card")
                    Spacer(minLength: 0)
                }
            }
        }
        .task {
            // Switched on or off in the iPhone's Settings while the app is open: the row follows.
            let info = ActivityAuthorizationInfo()
            for await on in info.activityEnablementUpdates { allowed = on }
        }
    }

    private func words(_ line: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Lock Screen card").font(.body.weight(.semibold))
            Text(line).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A tap on the card opens the app on the hole screen of the round being played — unless a page with Save is
/// open (what is typed there is not thrown away) or the hole screen is in front already.
struct OpensFromLockCard: ViewModifier {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav

    func body(content: Content) -> some View {
        content.onOpenURL { url in
            guard GolfCardLink.isHole(url), store.sheetsOpen == 0, let d = store.draft, let round = store.data.round(d.round),
                  round.inProgress, nav.path.last != .hole(round.id) else { return }
            nav.path = [.hole(round.id)]
        }
    }
}

#else

/// The Mac has no Lock Screen card: nothing happens here.
@MainActor
enum LockCard {
    static func atLaunch() {}
    static func watch(_ store: Store) {}
    static func sync(_ store: Store, mayStart: Bool? = nil) {}
    static func settled() async {}
}

struct LockCardSetting: View {
    var body: some View { EmptyView() }
}

struct OpensFromLockCard: ViewModifier {
    func body(content: Content) -> some View { content }
}

#endif
