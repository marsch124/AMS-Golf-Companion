import SwiftUI
import GolfCore
#if os(iOS)
import CoreLocation
import UIKit
#endif

/// Where the player stands, for "148 m to the middle of the green" on the hole screen (iPhone and iPad).
/// Asked for only after a tap on "Show my distance"; read only while a hole's picture is on the screen; never kept
/// and never sent anywhere.
@MainActor
final class Whereabouts: NSObject, ObservableObject {
    static let shared = Whereabouts()

    enum Mode: Equatable {
        /// Not switched on (the start), or switched off again.
        case off
        /// Switched on; the iPhone is asking, or has not answered yet.
        case asking
        /// Switched on and allowed.
        case on
        /// Switched on, but location is not allowed for this app in the iPhone's Settings.
        case refused
        /// Switched on and allowed, but only roughly ("Precise Location" is off for this app): no use for metres.
        case rough
    }
    @Published private(set) var mode: Mode = .off
    @Published private(set) var here: Spot?
    /// How many metres the position may be off.
    @Published private(set) var accuracy: Double?

    /// Pictures and screen tests: `-here 0.55` stands the player that far along the way from tee to green.
    static let testFraction: Double? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-demo") || args.contains("-uiTesting") else { return nil }
        return LaunchArg.value("-here").flatMap(Double.init)
    }()
    /// True on a device that can say where it is (not the Mac).
    static var canShow: Bool {
        #if os(iOS)
        return !ProcessInfo.processInfo.isiOSAppOnMac
        #else
        return false
        #endif
    }

    private static let key = "showDistance"
    private var wanted: Bool {
        get { UserDefaults.standard.bool(forKey: Whereabouts.key) }
        set { UserDefaults.standard.set(newValue, forKey: Whereabouts.key) }
    }
    /// How many pictures of a hole are on the screen.
    private var watchers = 0
    /// True from the tap on "Show my distance" until the iPhone has its answer.
    private var questionOpen = false

    #if os(iOS)
    private let manager = CLLocationManager()
    #endif

    override init() {
        super.init()
        #if os(iOS)
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 2
        // The app leaves the screen (locked, in the pocket): what was read is where the player WAS, so it goes.
        // Back on the screen a fresh position is asked for.
        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.forget() }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.readAfresh() }
        }
        #endif
        refresh()
    }

    private func forget() { if here != nil { here = nil; accuracy = nil } }
    private func readAfresh() {
        #if os(iOS)
        // Back on the screen and the iPhone's question is still without an answer (it went away unanswered):
        // "Show my distance" is offered again instead of waiting for ever.
        if manager.authorizationStatus == .notDetermined { questionOpen = false }
        refresh()
        guard mode == .on, watchers > 0 else { return }
        // Started again: the iPhone then gives a position at once, also when the player has not moved.
        manager.stopUpdatingLocation()
        manager.startUpdatingLocation()
        #endif
    }

    /// "Show my distance": the iPhone asks once whether the app may know where it is.
    func turnOn() {
        wanted = true
        #if os(iOS)
        if manager.authorizationStatus == .notDetermined { questionOpen = true; manager.requestWhenInUseAuthorization() }
        #endif
        refresh()
    }
    func turnOff() { wanted = false; refresh() }

    /// A hole's picture came on the screen, or left it. The position is read only while one is there.
    func watch(_ on: Bool) {
        watchers = max(0, watchers + (on ? 1 : -1))
        refresh()
    }

    private func refresh() {
        if Whereabouts.testFraction != nil { mode = .on; return }
        #if os(iOS)
        let status = manager.authorizationStatus
        let new: Mode
        if !wanted { new = .off }
        else if status == .denied || status == .restricted { new = .refused }
        // Not asked yet — or allowed once and taken back by the iPhone since: "Show my distance" asks again.
        else if status == .notDetermined { new = questionOpen ? .asking : .off }
        else if manager.accuracyAuthorization == .reducedAccuracy { new = .rough }
        else { new = .on }
        if new != mode { mode = new }
        if new == .on, watchers > 0 {
            manager.startUpdatingLocation()
        } else {
            manager.stopUpdatingLocation()
            // An old position must never be shown as today's.
            forget()
        }
        #endif
    }
}

#if os(iOS)
extension Whereabouts: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.questionOpen = false; self.refresh() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // A position older than half a minute is where the player was, not where they stand.
        guard let last = locations.last, last.horizontalAccuracy >= 0, last.timestamp.timeIntervalSinceNow > -30 else { return }
        let spot = Spot(lat: last.coordinate.latitude, lon: last.coordinate.longitude), off = last.horizontalAccuracy
        Task { @MainActor in
            guard self.mode == .on, self.watchers > 0 else { return }
            // Too rough to be of use (the first seconds, indoors): rather "Finding where you stand…" than a wrong number.
            if GreenDistance.usable(accuracy: off) { self.here = spot; self.accuracy = off } else { self.forget() }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No position right now (indoors, no signal): the line goes on saying "Finding where you stand…".
        Task { @MainActor in self.forget() }
    }
}
#endif
