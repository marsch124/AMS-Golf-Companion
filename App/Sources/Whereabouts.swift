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
    /// When the last usable position was read, and the watch that lets it go once it is too old.
    private var readAt = Date.distantPast
    private var ageWatch: Task<Void, Never>?

    #if os(iOS)
    private let manager = CLLocationManager()
    #endif

    override init() {
        super.init()
        #if os(iOS)
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // Every position is taken, also while the player stands still: with a filter of 2 m the iPhone keeps the
        // better position to itself until the player walks, and the line stays on "Finding…" or "About…".
        manager.distanceFilter = kCLDistanceFilterNone
        // The iPhone may otherwise stop reading by itself when a player waits on the tee, and does not start again.
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .fitness
        // The app leaves the screen (locked, in the pocket): what was read is where the player WAS, so it goes.
        // Back on the screen a fresh position is asked for.
        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            // Read no more until the app is back: the battery has to last the round.
            MainActor.assumeIsolated { self?.manager.stopUpdatingLocation(); self?.forget() }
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
        // One read just before the app left the screen may have come in after `forget`: it goes too.
        forget()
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
            watchAge()
        } else {
            manager.stopUpdatingLocation()
            ageWatch?.cancel(); ageWatch = nil
            // An old position must never be shown as today's.
            forget()
        }
        #endif
    }
}

#if os(iOS)
extension Whereabouts {
    /// No position for half a minute (deep trees, a tunnel): the old one goes, and the line says "Finding…".
    fileprivate func watchAge() {
        guard ageWatch == nil else { return }
        ageWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self, !Task.isCancelled else { return }
                if Date().timeIntervalSince(self.readAt) > GreenDistance.tooOld { self.forget() }
            }
        }
    }
    fileprivate func take(_ spot: Spot, off: Double, at: Date) {
        // Too rough to be of use (the first seconds, under trees): a good one read a moment ago stays until it is
        // too old; without one the line says "Finding where you stand…" rather than a wrong number.
        guard GreenDistance.usable(accuracy: off) else { return }
        // One rougher reading under a tree does not take front and back away: a good one counts for ten seconds.
        if let accuracy, accuracy <= GreenDistance.sure, off > GreenDistance.sure, at.timeIntervalSince(readAt) < 10 { return }
        readAt = at
        let old = here.flatMap { h in accuracy.map { (here: h, accuracy: $0) } }
        if GreenDistance.isNews(from: old, to: spot, accuracy: off) { here = spot; accuracy = off }
    }
}
extension Whereabouts: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.questionOpen = false; self.refresh() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // A position older than half a minute is where the player was, not where they stand.
        guard let last = locations.last, last.horizontalAccuracy >= 0, last.timestamp.timeIntervalSinceNow > -GreenDistance.tooOld else { return }
        let spot = Spot(lat: last.coordinate.latitude, lon: last.coordinate.longitude), off = last.horizontalAccuracy, at = last.timestamp
        Task { @MainActor in
            guard self.mode == .on, self.watchers > 0 else { return }
            self.take(spot, off: off, at: at)
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No position right now: the iPhone goes on trying by itself. What was read a moment ago stays until it is
        // too old (`watchAge`); a permission taken away is told by `locationManagerDidChangeAuthorization`.
    }
}
#endif
