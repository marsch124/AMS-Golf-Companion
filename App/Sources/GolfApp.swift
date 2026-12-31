import SwiftUI
import GolfCore

@main
struct GolfApp: App {
    @StateObject private var store = Store.shared
    @StateObject private var nav = Nav()

    /// − and + on the Lock Screen card must find the app also when iOS starts it in the background. (The store
    /// itself is NOT made here: this runs before iOS has set the app up.)
    init() { LockCard.atLaunch() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(nav)
                .modifier(TestLook())
                #if os(macOS)
                // An address comes to the window that is there; without this the Mac opens a second one.
                .onOpenURL { _ in }
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .frame(minWidth: 420, minHeight: 560)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 760)
        // One window: the app keeps one place (which screen, which page with Save is open) for itself, so a
        // second window would only mirror the first — and an alert could show in the wrong one.
        .commands { CommandGroup(replacing: .newItem) { } }
        #endif
    }
}

/// `-look dark` / `-look light` force the look for pictures (simulators turn dark by themselves after sunset).
private struct TestLook: ViewModifier {
    private static let forced: ColorScheme? = {
        let v = LaunchArg.value("-look")
        return v == "dark" ? .dark : v == "light" ? .light : nil
    }()
    func body(content: Content) -> some View { content.preferredColorScheme(TestLook.forced) }
}

/// `-sheet start|handicap|editor|note|edit` opens that sheet on the page shown (pictures).
enum PictureArgs {
    static let sheet: String? = LaunchArg.value("-sheet")
}

/// The value of a launch argument, written `-open hole` (simulators) or `-open:hole` (the Mac).
/// On the Mac a bare word after an argument is taken for a file to open, and the app then shows no window
/// at all — so Mac pictures use the joined form.
/// "Not saved": a change that could not be kept. On the main window and on every page with Save — an alert on
/// the window behind never shows over an open sheet, so each sheet carries its own.
private struct NotSavedAlert: ViewModifier {
    let onSheet: Bool
    @EnvironmentObject private var store: Store
    func body(content: Content) -> some View {
        content.alert("Not saved", isPresented: Binding(get: { store.notSaved != nil && store.sheetsOpen == (onSheet ? 1 : 0) },
                                                         set: { if !$0 { store.notSaved = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(store.notSaved ?? "") }
        .onAppear { if onSheet { store.sheetsOpen += 1 } }
        .onDisappear { if onSheet { store.sheetsOpen = max(0, store.sheetsOpen - 1) } }
    }
}
extension View {
    func notSavedAlert(onSheet: Bool = true) -> some View { modifier(NotSavedAlert(onSheet: onSheet)) }
}

enum LaunchArg {
    static func value(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        if let joined = a.first(where: { $0.hasPrefix(name + ":") }) { return String(joined.dropFirst(name.count + 1)) }
        guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
}

/// Every page behind the first one.
enum Route: Hashable {
    case hole(String), card(String), round(String)
    case courses, course(String)
    case settings, guide, whatsNew, copies
    case rules, rule(String)
    case ready
}

/// Where the app is: the pages on top of the first screen.
@MainActor
final class Nav: ObservableObject {
    @Published var path: [Route] = []
    /// A quick double tap opens a page once: two hole screens on top of each other would both keep "their" hole.
    func open(_ r: Route) { if path.last != r { path.append(r) } }
    /// Replaces the page on top (the hole screen becomes "Your round" when the round is finished).
    func replaceTop(with r: Route) {
        if !path.isEmpty { path.removeLast() }
        path.append(r)
    }
    func back() { if !path.isEmpty { path.removeLast() } }
    func home() { path = [] }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.scenePhase) private var phase
    @State private var opened = false
    /// The app was started, or was away for a while, and has not yet looked whether a round is being played.
    @State private var arriving = true
    @State private var leftAt: Date?

    var body: some View {
        NavigationStack(path: $nav.path) {
            HomeScreen()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .hole(let id): HoleScreen(roundID: id)
                    case .card(let id): CardScreen(roundID: id)
                    case .round(let id): RoundScreen(roundID: id)
                    case .courses: CoursesScreen()
                    case .course(let id): CourseScreen(courseID: id)
                    case .settings: SettingsScreen()
                    case .guide: GuideView()
                    case .whatsNew: WhatsNewView()
                    case .copies: SafetyCopiesScreen()
                    case .rules: RulesHelpScreen()
                    case .rule(let id): RuleScreen(id: id)
                    case .ready: ReadyScreen()
                    }
                }
        }
        .tint(Theme.play)
        .notSavedAlert(onSheet: false)
        .modifier(OpensFromLockCard())
        .onAppear { store.firstScreenShown(); openForPictures(); openOnTheHole(); if phase == .active { arriving = false } }
        .onChange(of: phase) { _, new in
            if new == .active { store.cameToFront(); openOnTheHole(); arriving = false }
            else {
                store.flush()
                if new == .background { store.wentToBack(); leftAt = leftAt ?? Date() }
            }
        }
    }

    /// While a round is on, the app opens straight on its hole (since 0.7): at a start, and back from a minute or more
    /// away — only from the first screen, never over a page or a sheet that is open. Back leads to the first screen.
    private func openOnTheHole() {
        let away = leftAt.map { abs($0.timeIntervalSinceNow) > 60 } ?? false
        leftAt = nil
        guard arriving || away else { return }
        guard nav.path.isEmpty, store.sheetsOpen == 0, let round = store.roundToOpenOn else { return }
        nav.path = [.hole(round.id)]
    }

    /// `-open hole|card|round|old|courses|course|settings|guide|whatsnew|copies|rules|rule|ready`: opens on that page (pictures and screen tests).
    /// `-open rule -rule <id>` opens that situation of Rules help (without `-rule`: water).
    private func openForPictures() {
        guard !opened else { return }
        opened = true
        guard store.isTestRun, let page = LaunchArg.value("-open") else { return }
        let rounds = store.data.liveRounds
        let playing = store.roundInProgress?.id
        let finished = rounds.first { !$0.inProgress && !$0.isTotalsOnly }?.id
        switch page {
        case "hole": if let playing { nav.path = [.hole(playing)] }
        case "card": if let id = playing ?? finished { nav.path = [.card(id)] }
        case "round": if let finished { nav.path = [.round(finished)] }
        case "round18": if let id = rounds.first(where: { !$0.inProgress && $0.holes.count == 18 })?.id { nav.path = [.round(id)] }
        case "old": if let id = rounds.first(where: \.isTotalsOnly)?.id { nav.path = [.round(id)] }
        case "courses": nav.path = [.courses]
        case "course": if let c = store.data.liveCourses.first { nav.path = [.courses, .course(c.id)] }
        case "settings": nav.path = [.settings]
        case "guide": nav.path = [.settings, .guide]
        case "whatsnew": nav.path = [.settings, .whatsNew]
        case "copies": nav.path = [.settings, .copies]
        case "ready": nav.path = [.ready]
        case "rules": nav.path = [.rules]
        case "rule": nav.path = [.rules, .rule(LaunchArg.value("-rule") ?? "water")]
        default: break
        }
    }
}
