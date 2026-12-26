// − and + on the Lock Screen card. Part of BOTH the app and the card's own little program: the card needs to
// know the two buttons, but iOS always runs them inside the APP (that is what `LiveActivityIntent` means) — it
// starts the app in the background for it when it is not running, without opening it.
// iPhone and iPad only: on the Mac this file is empty.
#if os(iOS)
import AppIntents

/// What a tap on − or + does. The app sets it at its start (`LockCard.atLaunch`); in the card's own program it
/// stays empty, so nothing can happen there.
@MainActor
enum GolfCardSteps {
    static var handler: (@MainActor (Int) async -> Void)?
}

struct OneStrokeFewer: LiveActivityIntent {
    static let title: LocalizedStringResource = "One stroke fewer"
    /// Only for the card's button: not offered in Shortcuts or Siri.
    static let isDiscoverable = false
    /// Said outright from iOS 27 on (before, it is what a `LiveActivityIntent` does anyway): inside the app only.
    @available(iOS 27.0, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult {
        await GolfCardSteps.handler?(-1)
        return .result()
    }
}

struct OneStrokeMore: LiveActivityIntent {
    static let title: LocalizedStringResource = "One stroke more"
    static let isDiscoverable = false
    @available(iOS 27.0, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult {
        await GolfCardSteps.handler?(1)
        return .result()
    }
}
#endif
