import Foundation
import CryptoKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import GolfCore

/// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
enum FileState: Equatable {
    /// Read, or known not to exist: the app works normally.
    case ready
    /// iCloud has not said yet whether a file exists. Every start begins here, for a moment.
    case looking
    /// The file exists but cannot be read right now (not downloaded, device offline, locked).
    case waiting
    /// The file was read but is damaged. Its bytes are parked under Safety copies; a person decides what happens.
    case damaged
}

/// Names and small helpers every part of the storage shares (usable from any thread).
enum StoreFiles {
    static let containerID = "iCloud.com.schabbauer.AMSGolfCompanion"
    static let fileName = "golf.json"
    /// A copy of the app built under another name (for a start check or a picture round) is a TEST COPY: it never
    /// opens the shared iCloud folder and keeps everything in its own folder. It would save there — and a copy of
    /// a newer build would turn the shared file into its newer format before that version is out, which shuts the
    /// released app out on every device ("A newer version of the app saved your data").
    static let isTestCopy = Bundle.main.bundleIdentifier != String(containerID.dropFirst("iCloud.".count))
    /// This device's own folder, outside iCloud.
    static func localRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSGolfCompanion")
    }
    static func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    /// "2026-11-09T13.07.08": a moment that is safe in a file name.
    static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }
}

/// Where the shared folder is (in iCloud when iCloud Drive is on). Known a moment after the start: asking iCloud
/// for its folder can take seconds, so it is never asked on the screen's thread.
struct Place: Equatable {
    let home: URL
    var dataURL: URL { home.appendingPathComponent(StoreFiles.fileName) }
    var copiesURL: URL { home.appendingPathComponent("Safety copies") }
    /// A file with older courses and rounds, put here once to be brought in.
    var bringInURL: URL { home.appendingPathComponent(BringIn.fileName) }
    var inCloud: Bool { home.path.contains("Mobile Documents") }
}

/// Everything AMS Golf Companion knows, and the only thing allowed to touch disk.
/// ONE file, `golf.json`, in the Documents folder of the app's iCloud container, merged record by record before
/// every write. This device keeps its own full copy outside iCloud (read first, always written), a safety copy is
/// written each day (60 kept, each read back before it counts), and nothing is ever written over a file that
/// could not be read. The six weaknesses this guards against, as proven in AMS Health Mgt:
///  1. a new device with nothing on it must not write an empty file over the real one (`sharedLoaded`, `holdsNothing`);
///  2. a file that exists but is not downloaded yet is waited for, never replaced (`.waiting`);
///  3. a damaged file is parked untouched and a person decides (`.damaged`, `park`);
///  4. a file from a newer version of the app is never written by this older one (`needsUpdate`) — a round can
///     still be played then: it is kept on this device by itself (`waitingURL`) until the app is updated;
///  5. two devices writing at the same moment: iCloud's conflict copies are merged in (`conflictCopies`);
///  6. a change of Apple account never merges one account's data into another's iCloud (`accountMark`).
///
/// 🚨 Since 0.2 nothing at the start or in everyday use touches iCloud on the screen's thread. (Only two things a
/// person asks for by hand and waits for still run on the spot: "Make a copy now" and "Put back".) 0.1 asked iCloud for its folder, read the
/// shared file (four times in the first seconds of a start) and wrote it, all on the thread that draws — and the
/// app stood still whenever iCloud was slow to answer. Now: the start reads only this device's own small copy
/// (a local file), and every look at the shared folder and every write of the shared file runs on `io`, one piece
/// at a time (`Disk`). The results come back to the screen's thread, where the same rules as before decide.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var data = GolfData()
    @Published private(set) var fileState: FileState = .looking
    @Published private(set) var safetyCopies: [URL] = []
    /// Copies iCloud had set aside (two devices wrote at the same moment) that this device merged in.
    @Published private(set) var conflictsMerged = 0
    @Published private(set) var lastSynced: Date?
    /// What iCloud says about the shared file right now.
    @Published private(set) var cloudState = ""
    @Published private(set) var syncing = false
    /// Why the last save did not go through; nil once a save works again.
    @Published private(set) var saveProblem: String?
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false
    /// Where the shared folder is; nil for the first moment of a start.
    @Published private(set) var place: Place?
    /// Looking has gone on long enough to say so (a start normally knows within a moment).
    @Published private var lookingLong = false

    /// Launch argument `-demo`: invented sample data in a fresh temporary folder, never iCloud.
    nonisolated static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    /// Launch argument `-uiTesting`: empty data in a fresh temporary folder, never iCloud.
    nonisolated static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
    /// The one store. The screens use it, and so do − and + on the Lock Screen card — a tap there can start the
    /// app in the background, before any screen exists.
    static let shared = Store()

    let isTestRun: Bool
    /// This device's own full copy, outside iCloud. Read first at every start and written at every save, so the app
    /// opens at once and works offline even when iCloud has moved the shared file off the device.
    private let localURL: URL
    /// Rounds played here while a newer version of the app has the shared file (`needsUpdate`), kept by themselves
    /// until the app is updated. The own copy above is not written then: it stays as this version last knew it.
    private let waitingURL: URL
    /// The rounds that file holds, or is to hold with the next save.
    private var waitingRounds: Set<String> = []
    /// Rounds changed while this device could not write at all (storage full).
    private var notKept: Set<String> = []
    private let defaults: UserDefaults
    /// The shared folder's files. Only ever used on `io`.
    private let disk: Disk
    /// All work on the shared folder, one piece at a time, never on the screen's thread.
    private let io = DispatchQueue(label: "com.schabbauer.AMSGolfCompanion.files", qos: .userInitiated)
    private var saveWork: Task<Void, Never>?
    private var retryWork: Task<Void, Never>?
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    private var startedLooking = Date()
    private let startedAt = Date()
    private var screenShown = false
    /// True when this device was last used with another Apple account: its old local copy was set aside.
    private(set) var accountChanged = false
    /// At this start the copy kept on this device could not be read. It was set aside, never written over; the
    /// first screen says so, because rounds scored without iCloud may be missing.
    private(set) var ownCopyUnreadable = false

    var needsUpdate: Bool { data.isFromNewerVersion }
    var inCloud: Bool { place?.inCloud ?? false }
    /// The iCloud line in Settings.
    var cloudLine: String {
        guard let place else { return "Looking …" }
        return place.inCloud ? cloudState : "Off — saved on this \(Device.word) only"
    }

    init() {
        isTestRun = Store.isDemo || Store.isUITesting
        let args = ProcessInfo.processInfo.arguments
        let d: UserDefaults = isTestRun ? (UserDefaults(suiteName: "AMSGolfCompanion-Test") ?? .standard) : .standard
        if isTestRun { d.removePersistentDomain(forName: "AMSGolfCompanion-Test") }
        defaults = d
        let fm = FileManager.default
        // Tests: a fresh temporary folder, or with `-testHome <name>` the same one again (what a first run wrote
        // is read back by the next run).
        var testHome: URL?
        if isTestRun {
            let name = LaunchArg.value("-testHome") ?? UUID().uuidString
            testHome = fm.temporaryDirectory.appendingPathComponent("AMSGolfCompanion-Test-\(name)")
        }
        let localDir = testHome ?? StoreFiles.localRoot()
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        let local = localDir.appendingPathComponent("golf-local.json")
        localURL = local
        let waiting = localDir.appendingPathComponent("golf-waiting.json")
        waitingURL = waiting
        // 1. What this device itself last knew, also everything typed while iCloud was off or out of reach.
        //    Only for the SAME Apple account: after a change of account the old copy is set aside, never merged.
        //    A small local file: read here, at once, so the first screen already shows the real days.
        var changed = false
        var unreadable = false
        var shut = false
        var own: GolfData?
        if !isTestRun {
            let account = Store.accountMark()
            let last = d.string(forKey: "accountMark")
            if let account, let last, account != last {
                if fm.fileExists(atPath: local.path) {
                    try? fm.moveItem(at: local, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " " + local.lastPathComponent))
                }
                if fm.fileExists(atPath: waiting.path) {
                    try? fm.moveItem(at: waiting, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " " + waiting.lastPathComponent))
                }
                changed = true
                // Remembered until the first look has set the offline file aside too: if the app is stopped
                // before that, the next start still knows (it would otherwise see "same account" and merge it).
                d.set(true, forKey: Store.accountChangeOpen)
            } else {
                // The own copy of the account before was set aside at the start before this one; only the offline
                // file is still to do. The own copy that is here now belongs to this account: read as always.
                if d.bool(forKey: Store.accountChangeOpen) { changed = true }
                if let raw = try? Data(contentsOf: local) {
                    if let read = try? JSONDecoder.app.decode(GolfData.self, from: raw) { own = read }
                    else if !raw.isEmpty {
                        // Never written over: what was scored without iCloud may live only in this file.
                        try? fm.moveItem(at: local, to: localDir.appendingPathComponent("Could not be read " + StoreFiles.stamp() + " " + local.lastPathComponent))
                        unreadable = true
                    }
                } else if fm.fileExists(atPath: local.path) {
                    // There, but it cannot be opened now — as when iOS starts the app in the background while the
                    // iPhone is locked (a tap on the Lock Screen card). It is NOT "no copy" — see `ownCopyShut`,
                    // which settles it at the first save or when the app comes to the front.
                    shut = true
                }
            }
            if let account { d.set(account, forKey: "accountMark") }
            if own != nil { Store.opensWhileLocked(local) }
        }
        disk = Disk(testHome: testHome, localDir: localDir, accountChanged: changed)
        accountChanged = changed
        ownCopyUnreadable = unreadable
        ownCopyShut = shut
        if let own { data = GolfData.merged(data, own) }
        takeInWaitingRounds()
        // No first-start seed: a real first start is EMPTY. Only `-demo` fills the (temporary) data with the sample.
        // `-empty` shows the very first start.
        if Store.isDemo {
            data = args.contains("-empty") ? GolfData() : GolfData.sample(now: Date(), inProgress: !args.contains("-noRound"))
            if args.contains("-noHandicap") { data.handicaps = [] }
            // Pictures of a course whose holes are not on the map yet.
            if args.contains("-noPlaces") {
                for c in data.courses.indices {
                    data.courses[c].layoutCredit = ""
                    for h in data.courses[c].holes.indices { data.courses[c].holes[h].tee = nil; data.courses[c].holes[h].green = nil; data.courses[c].holes[h].bends = []; data.courses[c].holes[h].greenShape = [] }
                }
            }
            if args.contains("-oldHandicap") { for i in data.handicaps.indices { data.handicaps[i].day = Day.adding(data.handicaps[i].day, days: -90) ?? data.handicaps[i].day } }
            // The round in progress was forgotten yesterday.
            if args.contains("-oldRound") { for i in data.rounds.indices where data.rounds[i].inProgress { data.rounds[i].day = Day.adding(data.rounds[i].day, days: -1) ?? data.rounds[i].day } }
            if args.contains("-broughtIn") { broughtInNote = "3 courses, 7 rounds and 1 handicap value came in from your notes." }
        } else if !isTestRun {
            broughtInNote = d.string(forKey: Store.broughtInKey)
        }
        if isTestRun && args.contains("-needsUpdate") { data.format = GolfData.currentFormat + 1 }
        if isTestRun && args.contains("-saveProblem") { saveProblem = "The file could not be written." }
        if !isTestRun {
            StartLog.shared.begin(device: Device.logName)
            StallWatch.shared.start()
        }
        // Another device's save shows up here by itself: the watcher says so, and the store looks again.
        disk.onChange = { [weak self] in Task { @MainActor in self?.requestLoad() } }
        // 2. The shared file — in the background. The screen is already there.
        load()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if let self, self.fileState == .looking {
                self.lookingLong = true
                if !self.firstLookDone, !self.isTestRun { StartLog.shared.note("🚨 iCloud has not answered 3 s after the start.", notable: true) }
            }
        }
        LockCard.watch(self)
    }

    private static let accountChangeOpen = "accountChangeOpen"

    /// A short mark of the Apple account iCloud is signed in to (nil when signed out or iCloud Drive is off).
    /// (Apple: this token is safe to ask for on the screen's thread; it answers at once.)
    private static func accountMark() -> String? {
        guard !StoreFiles.isTestCopy, let token = FileManager.default.ubiquityIdentityToken,
              let bytes = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else { return nil }
        return String(StoreFiles.sha256(bytes).prefix(16))
    }

    // MARK: Load

    private var loading = false
    private var loadAgain = false
    private var firstLookDone = false
    /// Things to do once the look now running (or the one after it, when another is already asked for) is in.
    private var afterLook: [() -> Void] = []

    /// Looks at the shared folder in the background and takes in what it finds. Asked again while a look is
    /// running: one more look follows, however often it was asked.
    func load(then: (() -> Void)? = nil) {
        if let then { afterLook.append(then) }
        if loading { loadAgain = true; return }
        loading = true
        let disk = self.disk
        io.async { [weak self] in
            let found = disk.look()
            Task { @MainActor in self?.apply(found) }
        }
    }

    private var loadSoon: Task<Void, Never>?
    /// The watcher saw a change. iCloud reports one change in several steps: they become one look.
    private func requestLoad() {
        guard loadSoon == nil else { return }
        loadSoon = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self else { return }
            self.loadSoon = nil
            self.load()
        }
    }

    private func setData(_ new: GolfData) { if new != data { data = new } }
    private func setState(_ new: FileState) {
        if new != fileState { fileState = new }
        if new != .looking, lookingLong { lookingLong = false }
    }

    /// What a look found, taken in on the screen's thread. The rules are the same as in 0.1.
    private func apply(_ r: Disk.Look) {
        if place != r.place { place = r.place }
        // A file written while iCloud was off (first look only): merged like any other copy of this device.
        if let offline = r.offline {
            let before = data
            setData(GolfData.merged(data, offline))
            // Read at a later look (it could not be opened at the first one): the shared file gets it now, not at
            // the next change. (At the first look the save below does it.)
            if sharedLoaded, data != before { scheduleSave() }
        }
        // Said afresh at every look, never kept: a first list of iCloud's folder can be empty before the folder
        // has come, and the shared file can turn up a look later.
        listedNoSharedFile = false
        switch r.found {
        case .read(let shared):
            sharedFileRead = true
            // Merge, never a blind replace: anything this device changed that is not saved yet stays.
            startedEmpty = false
            setData(GolfData.merged(data, shared))
            if lastSynced.map({ Date().timeIntervalSince($0) > 30 }) ?? true { lastSynced = Date() }
            let first = !sharedLoaded
            sharedLoaded = true
            setState(.ready)
            if first || waitingToShare { scheduleSave() }
            // The handicap typed on another device: the round being played here takes its strokes now.
            giveStrokesToRoundInProgress()
        case .damaged:
            // Its bytes are parked under Safety copies already.
            if !sharedLoaded { setState(.damaged) }
        case .unreadable:
            if !sharedLoaded { setState(.waiting) }
        case .absent:
            // iCloud has listed its folder and no shared file is there: nothing is on its way that hole places
            // from a "Bring in" file would have to wait for (a first-ever start of the app).
            listedNoSharedFile = r.listKnown
            if sharedLoaded { break }
            if !r.place.inCloud || isTestRun {
                sharedLoaded = true; setState(.ready)
                if waitingToShare { scheduleSave() }      // something was saved here before this first look
            } else if data.holdsNothing {
                // A device with nothing on it. Going on is safe: a device holding nothing never writes (`saveNow`),
                // every later save merges with the shared file when it turns up, and the watcher keeps looking.
                // So: ready once iCloud has listed the folder, or after 10 seconds.
                if r.listKnown || Date().timeIntervalSince(startedLooking) > 10 {
                    sharedLoaded = true; setState(.ready)
                    // Ready for the screens, but nothing is written until iCloud has said what exists (see Disk.write).
                    startedEmpty = true
                } else {
                    setState(.looking)
                    scheduleLookAgain()
                }
            } else if r.listKnown || Date().timeIntervalSince(startedLooking) > 45 {
                // This device HOLDS records and iCloud lists no file: writing them cannot destroy anything.
                // Not listed yet after 45 seconds: the write itself waits until iCloud has said what exists, or a second file could stand beside the real one.
                if !r.listKnown { startedEmpty = true }
                sharedLoaded = true; setState(.ready)
                scheduleSave()
            } else {
                setState(.looking)
                scheduleLookAgain()
            }
        }
        // Copies iCloud had set aside (two devices wrote at the same moment): merged in, kept on this device at
        // once (they are already cleared from iCloud's list), then written to the shared file.
        if !r.conflicts.isEmpty {
            var merged = data
            for other in r.conflicts { merged = GolfData.merged(merged, other.data) }
            if merged != data { conflictsMerged += r.conflicts.count; data = merged }
            // Always written on: the copy set aside may be THIS device's own save that lost — then memory already
            // holds it and only the shared file lacks it. (A write that adds nothing writes nothing.)
            scheduleSave()
            // Cleared from iCloud's list only once they are safe in this device's own copy (a copy this version
            // cannot keep — data from a newer version, or a full disk — stays in iCloud's list).
            if !needsUpdate, writeLocal() {
                let marks = r.conflicts.map(\.mark)
                let disk = self.disk
                io.async { disk.clearConflicts(marks) }
            }
        }
        takeIn(r.bringIn)
        if safetyCopies != r.copies { safetyCopies = r.copies }
        if cloudState != r.cloudState { cloudState = r.cloudState }
        if !firstLookDone {
            firstLookDone = true
            // The look has set the offline file aside — it can only do so with the iCloud folder there.
            if accountChanged, r.place.inCloud { defaults.removeObject(forKey: Store.accountChangeOpen) }
            if isTestRun && ProcessInfo.processInfo.arguments.contains("-waitingForCloud") { setState(.waiting); sharedLoaded = false }
            StartLog.shared.firstLook(r.times, state: "\(fileState)", after: Date().timeIntervalSince(startedLooking), home: r.place.inCloud ? r.place.home : nil)
        }
        loading = false
        if loadAgain {
            loadAgain = false
            load()
        } else {
            let todo = afterLook
            afterLook = []
            for t in todo { t() }
        }
    }

    // MARK: Bringing older rounds in

    /// What came in from a "Bring in" file, shown on the first screen until it is closed (kept on this device).
    @Published private(set) var broughtInNote: String?
    /// A "Bring in" file that could not be used, and why.
    @Published private(set) var bringInProblem: String?
    private static let broughtInKey = "broughtInNote"

    /// A "Bring in" file was found in the shared folder: its courses, rounds and handicap values are merged in
    /// (each with the id and the moment the file gives it, so twice is once and later changes here stay), kept in
    /// this device's own copy, and only then the file is renamed "Brought in <day>.json". Never deleted.
    private func takeIn(_ found: Disk.BringInFound?) {
        guard let found else { return }
        switch found {
        case .read(let outcome):
            guard !needsUpdate else { return }
            // Hole places are laid onto the courses that are HERE: not before the shared file has been read —
            // else a new or slow device finds no course for them (and uses the file up), or lays them onto an
            // older copy of a course and that wins over a newer change still on its way. The file waits.
            guard outcome.layouts.isEmpty || hasReadSharedFile else { return }
            // Courses, rounds and handicap values first; then the places of tee and green are laid onto the
            // courses that are there now.
            let placed = BringIn.place(outcome.layouts, in: GolfData.merged(data, outcome.data))
            let merged = placed.data
            let changed = merged != data
            if changed { data = merged }
            // Safe on this device first; the shared file follows like any other change.
            guard writeLocal() || isTestRun else { return }
            // What the file brought: its records, its places, and places that fit no course here (said even when
            // nothing changed, so a file that did nothing is not silent).
            var parts = [outcome.hasRecords || outcome.layouts.isEmpty ? outcome.line : nil, placed.line].compactMap { $0 }
            if !(outcome.hasRecords || outcome.layouts.isEmpty), !outcome.skipped.isEmpty {
                parts.append("\(outcome.skipped.count) \(outcome.skipped.count == 1 ? "entry" : "entries") could not be read.")
            }
            let line = parts.joined(separator: " ")
            if changed || placed.leftOut || !outcome.skipped.isEmpty {
                broughtInNote = line
                defaults.set(line, forKey: Store.broughtInKey)
            }
            if changed { scheduleSave() }
            if bringInProblem != nil { bringInProblem = nil }
            let disk = self.disk
            io.async { disk.bringInDone() }
        case .notReadable:
            let line = "A file to bring in could not be read. It is kept in the app's iCloud folder as \"Could not be brought in\"."
            if bringInProblem != line { bringInProblem = line }
        case .newer:
            let line = "A file to bring in was made for a newer version of the app. Update the app; the file stays where it is."
            if bringInProblem != line { bringInProblem = line }
        }
    }

    func closeBroughtInNote() {
        broughtInNote = nil
        defaults.removeObject(forKey: Store.broughtInKey)
    }

    private var lookAgain: Task<Void, Never>?
    /// This device went on without having read the shared file (it held nothing). Until iCloud has listed its folder,
    /// nothing is written.
    private var startedEmpty = false
    /// While looking, looks once more after 11 seconds (no iCloud event may come when there is no file at all).
    private func scheduleLookAgain() {
        guard lookAgain == nil else { return }
        lookAgain = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 11_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.lookAgain = nil
            if self.fileState == .looking { self.load() }
        }
    }

    /// The person says there is nothing from before (only offered after iCloud has had its time to answer).
    /// A save still merges with the shared file if it turns up and never writes a file that holds nothing.
    func startWithoutWaiting() {
        guard fileState == .looking, place != nil else { return }
        sharedLoaded = true
        setState(.ready)
        // As after an empty start: nothing is written to the shared file until iCloud has said what exists.
        startedEmpty = true
        if waitingToShare { scheduleSave() }
    }

    /// The shared file is damaged and the person chose to go on with what this device holds.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        setState(.ready)
        saveNow()
    }

    /// One plain line for the first screen when something about saving needs saying; nil when all is well.
    var storageNotice: String? {
        switch fileState {
        case .looking: return lookingLong ? "iCloud has not answered yet. What you change is saved on this \(Device.word) and sent on as soon as it does." : nil
        case .waiting: return "Waiting for iCloud: your data exists but has not been fetched to this device yet. What you change is saved here and sent on as soon as the file can be read."
        case .damaged: return "The shared file could not be read. It is kept untouched under Safety copies. What you change is saved on this device until you restore a copy."
        case .ready:
            if needsUpdate { return "A newer version of the app saved your data. You can play: your round is kept on this \(Device.word) and sent on after you update the app. Courses and handicap can be changed after the update." }
            if !inCloud && !isTestRun { return "Saved on this device only: iCloud Drive is not on for the app." }
            if accountChanged { return "This device changed iCloud account. What it held for the previous account is set aside and was not moved over." }
            if let bringInProblem { return bringInProblem }
            if data.counts.unreadable > 0 { return "\(data.counts.unreadable) entries in the file could not be read. They stay untouched in the file and are not shown." }
            if waitingToShare { return "Saved on this \(Device.word). Your changes go to iCloud as soon as it answers." }
            return nil
        }
    }

    /// Asks iCloud (in the background) what it says about the shared file.
    private func refreshCloudState() {
        let disk = self.disk
        io.async { [weak self] in
            let text = disk.cloudStateNow()
            Task { @MainActor in if let self, self.cloudState != text { self.cloudState = text } }
        }
    }

    /// Fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        saveWork?.cancel()
        if savePending { writeLocal() }      // what was about to be saved is on this device before the wait begins
        let disk = self.disk
        io.async { [weak self] in
            disk.fetchNewest()
            Task { @MainActor in
                guard let self else { return }
                self.load { [weak self] in
                    guard let self else { return }
                    self.saveNow()
                    if self.writing { self.syncWaitsForWrite = true } else { self.syncing = false }
                }
            }
        }
    }

    // MARK: Save

    private var savePending = false
    private var writing = false
    private var writeAgain = false
    func scheduleSave() {
        savePending = true
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy at once (a small local file), then — in the background — the shared file:
    /// merged with what is there, and never over a file that exists but could not be read.
    func saveNow() {
        savePending = false
        writeLocal()
        guard sharedLoaded else { if !waitingToShare { waitingToShare = true }; refreshCloudState(); return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !data.holdsNothing else { refreshCloudState(); return }
        // One write at a time. What changed meanwhile is written right after.
        if writing { writeAgain = true; return }
        writing = true
        watchWrite()
        let snapshot = data
        let empty = startedEmpty
        let disk = self.disk
        // The app may leave the screen right now: iOS is asked for the moment the write needs.
        let hold = BackgroundHold("Save to iCloud")
        io.async { [weak self] in
            let result = disk.write(snapshot, startedEmpty: empty)
            Task { @MainActor in
                self?.finishWrite(result, wrote: snapshot)
                hold.end()
            }
        }
    }

    /// The background write is done: take in what it merged from the file, and say what happened.
    private func finishWrite(_ r: Disk.Written, wrote snapshot: GolfData) {
        writing = false
        // Something may have been changed here while the file was being written: it stays (merged, never replaced).
        func takeIn(_ merged: GolfData) { setData(data == snapshot ? merged : GolfData.merged(merged, data)) }
        switch r.wrote {
        case .fetchFirst, .blocked:
            // Not an alarm: the change IS stored on this device.
            if !waitingToShare { waitingToShare = true }
            retrySoon()
        case .held(let merged):
            // A file a newer version saved is never written by this older one.
            takeIn(merged)
        case .done(let merged):
            takeIn(merged)
            if waitingToShare { waitingToShare = false }
            writeLocal()
            noteSave(nil)
        case .problem(let why):
            if !waitingToShare { waitingToShare = true }
            retrySoon()
            noteSave(why)
        }
        if safetyCopies != r.copies { safetyCopies = r.copies }
        if cloudState != r.cloudState { cloudState = r.cloudState }
        // Something changed while the file was being written: written right now (not in 0.4 s — the app may be
        // on its way to the background, and this call asks iOS for the moment the next write needs).
        if writeAgain { writeAgain = false; saveWork?.cancel(); saveNow() }
        if syncWaitsForWrite, !writing { syncWaitsForWrite = false; syncing = false }
    }

    /// "Sync now" is over when its write is.
    private var syncWaitsForWrite = false
    private var writeCount = 0
    /// A write that has not come back after 45 seconds (iCloud not answering): say so. The change is on this device.
    private func watchWrite() {
        writeCount += 1
        let mine = writeCount
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            guard let self, self.writing, self.writeCount == mine else { return }
            if !self.waitingToShare { self.waitingToShare = true }
            StartLog.shared.note("🚨 A write of the shared file has not come back after 45 s.", notable: true)
        }
    }

    /// True when this device's own copy was really written.
    @discardableResult
    private func writeLocal() -> Bool {
        guard !isTestRun else { return false }
        if needsUpdate { return writeWaitingRounds() }
        guard ownCopyTakenIn(), let bytes = try? JSONEncoder.app.encode(data) else { return false }
        let ok = StallWatch.shared.during("this device's own copy") {
            // Opens also while the iPhone is locked (after its first unlock), like the shared file: a tap on the
            // Lock Screen card can start the app then, and it must find its rounds. (Up to 0.2: only while unlocked.)
            (try? bytes.write(to: localURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
        }
        sayLocal(ok)
        if ok { notKept = [] }
        // The own copy holds the rounds that had waited for an update as well now.
        if ok, waitingTakenIn {
            waitingTakenIn = false; waitingRounds = []
            try? FileManager.default.removeItem(at: waitingURL)
        }
        return ok
    }
    /// Never silent: a hole that could not even be kept on this device is said on the screen.
    private func sayLocal(_ ok: Bool) {
        let line = ok ? nil : "Could not save on this \(Device.word). Free some storage, then change something again."
        if localProblem != line { localProblem = line }
    }

    /// The file of waiting rounds is part of `data` (read at the start, or written by this run).
    private var waitingTakenIn = false

    /// Lays the rounds of that file into the data. Read at the start; read again before it is written over, should
    /// it not have opened then.
    @discardableResult
    private func takeInWaitingRounds() -> Bool {
        guard !isTestRun, !waitingTakenIn, FileManager.default.fileExists(atPath: waitingURL.path) else { return true }
        guard let raw = try? Data(contentsOf: waitingURL) else { return false }
        if let kept = try? JSONDecoder.app.decode(GolfData.self, from: raw) {
            waitingRounds.formUnion(kept.rounds.map(\.id))
            waitingTakenIn = true
            setData(DataGuard.takingIn(waiting: kept, data))
        } else {
            // Never written over: set aside, and the first screen says so.
            try? FileManager.default.moveItem(at: waitingURL, to: waitingURL.deletingLastPathComponent().appendingPathComponent("Could not be read " + StoreFiles.stamp() + " " + waitingURL.lastPathComponent))
            ownCopyUnreadable = true
        }
        return true
    }

    /// A newer version has the shared file: the rounds changed here are written to their own file, at once.
    private func writeWaitingRounds() -> Bool {
        guard takeInWaitingRounds() else { sayLocal(false); return false }
        // Rounds whose last save did not reach this device (storage full) are kept here now.
        waitingRounds.formUnion(notKept)
        guard !waitingRounds.isEmpty else { return true }
        let ok = (try? JSONEncoder.app.encode(DataGuard.waitingRounds(data, ids: waitingRounds)))
            .map { (try? $0.write(to: waitingURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil } ?? false
        if ok { waitingTakenIn = true; notKept = [] }
        sayLocal(ok)
        return ok
    }
    /// This device's own copy could not be written (storage full): said on every screen until it works again.
    @Published private(set) var localProblem: String?

    /// Since 0.3 the app can be started in the background while the iPhone is locked — by a tap on − or + on the
    /// Lock Screen card. A file that opens only while unlocked (as 0.2 wrote this device's own copy) cannot be read
    /// then. True: the own copy is there but could not be opened at this start. That is NOT "no copy": nothing is
    /// written over it (`writeLocal`) and the Lock Screen card is left alone, until it could be read and taken in.
    private(set) var ownCopyShut = false

    /// Takes this device's own copy in as soon as it opens (the iPhone was unlocked), like any other copy of this
    /// device. False while it is still shut.
    private func ownCopyTakenIn() -> Bool {
        guard ownCopyShut else { return true }
        guard let raw = try? Data(contentsOf: localURL) else {
            // Not on the screen: the iPhone may still be locked — wait.
            guard Device.inFront else { return false }
            // In front, so unlocked, and still not to be read: as at any start before 0.3, it counts as no copy.
            ownCopyShut = false
            return true
        }
        ownCopyShut = false
        if let own = try? JSONDecoder.app.decode(GolfData.self, from: raw) {
            let merged = GolfData.merged(data, own)
            // What only this copy held (holes played without internet) goes on to the shared file.
            if merged != data { data = merged; scheduleSave() }
            Store.opensWhileLocked(localURL)
        } else if !raw.isEmpty {
            // Never written over: set aside, and the first screen says so (as at a start).
            try? FileManager.default.moveItem(at: localURL, to: localURL.deletingLastPathComponent().appendingPathComponent("Could not be read " + StoreFiles.stamp() + " " + localURL.lastPathComponent))
            objectWillChange.send()
            ownCopyUnreadable = true
        }
        return true
    }

    /// A copy written by 0.2 opens only while the iPhone is unlocked. From its first start 0.3 lets it open while
    /// locked too (after the first unlock) — the same as the shared file. (A Mac has no such lock.)
    private static func opensWhileLocked(_ url: URL) {
        #if os(iOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
        #endif
    }
    /// Said once, as an alert, when a change could not be kept because a newer version of the app has saved the
    /// data: a form must never close as if it had saved.
    @Published var notSaved: String?
    /// How many pages with Save are open over the main window: the alert shows on the one in front.
    @Published var sheetsOpen = 0
    private func refuse() {
        notSaved = "A newer version of the app has saved your data. Update this \(Device.word) first, then do it again — nothing was changed. A round can be played without the update."
    }
    /// For a page with Save: true (and the alert) when nothing can be saved now, so the page stays open with
    /// what was typed instead of closing as if it had saved.
    func refusesChanges() -> Bool {
        guard needsUpdate else { return false }
        refuse()
        return true
    }

    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load { [weak self] in
                guard let self, self.waitingToShare else { return }
                self.saveWork?.cancel()
                self.saveNow()
            }
        }
    }

    private func noteSave(_ problem: String?) {
        if isTestRun && ProcessInfo.processInfo.arguments.contains("-saveProblem") { return }
        if saveProblem != problem { saveProblem = problem }
    }

    // MARK: Safety copies, each one read back before it counts

    /// A copy made by hand (Settings) or before a restore. A person asked for it and waits for the answer.
    @discardableResult
    func writeCopy(named: String? = nil) -> Bool {
        guard let place, !needsUpdate else { return false }
        let ok = Copies.write(data, to: place.copiesURL.appendingPathComponent((named ?? "Copy") + " " + StoreFiles.stamp() + ".json"))
        safetyCopies = Copies.list(place.copiesURL)
        return ok
    }

    func refreshCopies() {
        guard let place else { return }
        io.async { [weak self] in
            let list = Copies.list(place.copiesURL)
            Task { @MainActor in if let self, self.safetyCopies != list { self.safetyCopies = list } }
        }
    }

    /// What a copy holds, without restoring it (nil when it cannot be read).
    func peek(_ url: URL) -> GolfData? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder.app.decode(GolfData.self, from: $0) }
    }

    /// Puts everything back as it was in the copy, after keeping a copy of now. The restored records are stamped
    /// "now" so they hold on every device; what exists now but not in the copy is removed with a tombstone.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard Copies.isOnDevice(url) else { try? FileManager.default.startDownloadingUbiquitousItem(at: url); return false }
        guard !needsUpdate, let incoming = peek(url), !incoming.isFromNewerVersion else { return false }
        if !data.isEmpty, !writeCopy(named: "Before restore") { return false }
        data = DataGuard.restored(copy: incoming, current: data).data
        if fileState == .damaged { sharedLoaded = true; setState(.ready) }     // the person chose what the file shall hold
        saveNow()
        return true
    }

    // MARK: Changes, the only way in

    /// Applies a change, saves (debounced) and merges with what is on disk.
    func update(_ change: (inout GolfData) -> Void) {
        guard !needsUpdate else { refuse(); return }
        change(&data)
        scheduleSave()
    }

    func save<T: Record>(_ record: T, in path: WritableKeyPath<GolfData, [T]>) {
        var r = record; r.meta.modifiedAt = .stamp
        update { upsert(&$0[keyPath: path], r) }
    }
    /// Removes a record with a tombstone, so the removal reaches the other devices too.
    func remove<T: Record>(_ id: String, in path: WritableKeyPath<GolfData, [T]>) {
        update { d in
            guard let i = d[keyPath: path].firstIndex(where: { $0.id == id }) else { return }
            let now = Date.stamp
            d[keyPath: path][i].meta.deletedAt = now; d[keyPath: path][i].meta.modifiedAt = now
        }
    }
    // MARK: Golf

    /// The handicap in force today (nil when none was typed yet).
    var handicapNow: HandicapEntry? { data.handicap(on: Day.today) }
    var roundInProgress: Round? { data.roundInProgress }

    /// Starts a round and writes it at once. Nil when one is already in progress or the course cannot be played.
    @discardableResult
    func startRound(course: Course, tee: Tee, part: RoundPart) -> Round? {
        // Never a button that does nothing: the page says why no round starts.
        if let other = data.roundInProgress {
            notSaved = "A round at \(other.courseName) is already being played, perhaps started on another device. Press Cancel: the first screen goes on with it."
            return nil
        }
        guard let round = RoundMaker.start(course: course, tee: tee, part: part, handicap: handicapNow?.index) else {
            notSaved = "This course cannot be played yet. \(course.missing ?? "Look at it in Courses.")"
            return nil
        }
        data.rounds.append(round)
        if needsUpdate { waitingRounds.insert(round.id) }
        playsHere(round.id)
        saveNow()
        return round
    }

    /// The only way a round changes. Never refused: with a newer version's file in iCloud the round is kept on this
    /// device by itself (`writeWaitingRounds`) — nobody stands on a course without a way to score.
    private func changeRound(_ id: String, _ change: (inout Round) -> Void) {
        guard let i = data.rounds.firstIndex(where: { $0.id == id && !$0.isRemoved }) else { return }
        var r = data.rounds[i]
        change(&r)
        guard r != data.rounds[i] else { return }
        r.meta.modifiedAt = .stamp
        data.rounds[i] = r
        if needsUpdate { waitingRounds.insert(id) }
        // A hole is never left waiting: this device's own copy is written before this returns.
        saveNow()
        if localProblem != nil { notKept.insert(id) }
    }

    /// "Next hole": the hole is saved at once, also without internet.
    /// False when the round is not here any more: the numbers kept on this device stay.
    /// `pickedUp`: the hole was not played out — its strokes are then the number that gives no points, and no
    /// putts are kept for it.
    @discardableResult
    func saveHole(round id: String, hole: Int, strokes: Int, putts: Int, fairway: Fairway?, pickedUp: Bool = false) -> Bool {
        guard data.round(id) != nil else { return false }
        changeRound(id) { $0.save(hole: hole, strokes: strokes, putts: pickedUp ? nil : putts, fairway: fairway, pickedUp: pickedUp) }
        // The hole screen's place is kept (the card's "Go on" names it); its typed numbers are now the saved ones.
        if draft?.round == id, draft?.hole == hole, let saved = data.round(id)?.hole(hole), let s = saved.strokes {
            keepDraft(Draft(round: id, hole: hole, strokes: s, putts: saved.putts ?? putts, fairway: saved.fairway, touched: false, pickedUp: saved.pickedUp))
        }
        return true
    }
    /// Takes the score of a hole away — saved by a wrong tap: it counts as not played again, on every device.
    @discardableResult
    func clearHole(round id: String, hole: Int) -> Bool {
        guard let round = data.round(id), round.hole(hole)?.isPlayed == true else { return false }
        changeRound(id) { $0.clear(hole: hole) }
        // The hole screen's place is kept; numbers typed for this hole go with its score.
        if draft?.round == id, draft?.hole == hole, let r = data.round(id), let start = Store.savedOrStart(hole: hole, in: r) {
            keepDraft(Draft(round: id, hole: hole, strokes: start.strokes, putts: start.putts, fairway: nil, touched: false))
        }
        return true
    }
    /// The player's own note for one hole of a course ("aim left of the bunker"), shown every time it is played.
    @discardableResult
    func setHoleNote(course id: String, hole number: Int, _ text: String) -> Bool {
        guard !refusesChanges(), var course = data.course(id), let i = course.holes.firstIndex(where: { $0.number == number }) else { return false }
        let note = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard course.holes[i].note != note else { return true }
        course.holes[i].note = note
        save(course, in: \.courses); flushSoon()
        return true
    }
    /// Where the holes of a course lie on the map, as set on "Place the holes". Only the places change: anything
    /// else changed meanwhile (on another device) stays.
    @discardableResult
    /// `credit`: who places on this page came from when they were fetched, not tapped ("OpenStreetMap contributors").
    func savePlaces(course id: String, _ holes: [Hole], credit: String? = nil) -> Bool {
        guard !refusesChanges(), var course = data.course(id) else { return false }
        var changed = false
        for h in holes {
            guard let i = course.holes.firstIndex(where: { $0.number == h.number }) else { continue }
            if course.holes[i].tee != h.tee || course.holes[i].green != h.green || course.holes[i].bends != h.bends || course.holes[i].greenShape != h.greenShape {
                course.holes[i].tee = h.tee; course.holes[i].green = h.green; course.holes[i].bends = h.bends; course.holes[i].greenShape = h.greenShape
                changed = true
            }
        }
        guard changed else { return true }
        if let credit, course.layoutCredit.isEmpty { course.layoutCredit = credit }
        // Once no place is left, nobody is owed a credit for them.
        if course.holesPlaced == 0 { course.layoutCredit = "" }
        save(course, in: \.courses); flushSoon()
        return true
    }
    /// Numbers typed for the hole in play of this round that are not saved yet: "Finish the round now" saves them
    /// first, and its question says so. nil when there are none — also when they equal what is saved for the hole
    /// (those are not saved a second time: a new time stamp could win over another device).
    func typedNotSaved(in id: String) -> (hole: Int, strokes: Int, putts: Int, fairway: Fairway?, pickedUp: Bool, played: Bool)? {
        guard let d = draft, d.round == id, d.touched, let round = data.round(id), round.inProgress, let h = round.hole(d.hole) else { return nil }
        let s = StrokeCount.fitting(d.strokes), p = Putts.fitting(d.putts, strokes: s)
        let same = h.strokes == s && h.pickedUp == d.pickedUp && h.fairway == d.fairway && (d.pickedUp || h.putts == p)
        return same ? nil : (d.hole, s, p, d.fairway.flatMap(Fairway.init(rawValue:)), d.pickedUp, h.strokes != nil)
    }

    @discardableResult
    func finishRound(_ id: String) -> Bool {
        guard data.round(id) != nil else { return false }
        // Numbers typed for the hole in play and not saved yet are saved first — they can come from − and + on
        // the Lock Screen card while another screen was in front. Finishing never throws them away.
        if let t = typedNotSaved(in: id) {
            _ = saveHole(round: id, hole: t.hole, strokes: t.strokes, putts: t.putts, fairway: t.fairway, pickedUp: t.pickedUp)
        }
        changeRound(id) { $0.finish() }
        if draft?.round == id { clearDraft() }
        return true
    }
    @discardableResult
    func setNote(round id: String, _ text: String) -> Bool {
        guard data.round(id) != nil else { return false }
        changeRound(id) { $0.note = text }
        return true
    }
    /// The hole the hole screen is on for this round (kept on this device), else the first hole not played yet.
    /// The first screen and the card name this hole on their "Go on" buttons.
    func holeInPlay(_ r: Round) -> Int? {
        if let d = draft, d.round == r.id, let h = r.hole(d.hole) { return h.number }
        return r.nextHole?.number
    }
    /// A tap on an open hole of the card: the hole screen goes there. Numbers typed for the hole it leaves and not
    /// saved yet are saved first (they can come from the Lock Screen card), as "Card" and "Finish" do.
    @discardableResult
    func goTo(hole: Int, round id: String) -> Bool {
        if let t = typedNotSaved(in: id), t.hole != hole {
            _ = saveHole(round: id, hole: t.hole, strokes: t.strokes, putts: t.putts, fairway: t.fairway, pickedUp: t.pickedUp)
        }
        guard let round = data.round(id), round.inProgress else { return false }
        // Numbers already typed for this very hole stay.
        if let d = draft, d.round == id, d.hole == hole { return true }
        guard let s = Store.savedOrStart(hole: hole, in: round) else { return false }
        keepDraft(Draft(round: id, hole: hole, strokes: s.strokes, putts: s.putts, fairway: s.fairway, touched: false, pickedUp: s.pickedUp))
        return true
    }
    /// This device is the one the round is scored on: it was started here, or a hole was saved on its hole screen.
    /// Only looking at a round (on the Mac at home) does not count.
    func playsHere(_ id: String) { if defaults.string(forKey: Store.playsHereKey) != id { defaults.set(id, forKey: Store.playsHereKey) } }
    private static let playsHereKey = "playsHere"
    /// The round the app opens on: played today, and scored on THIS device. Another one opens on the first screen.
    var roundToOpenOn: Round? {
        guard let r = roundInProgress, r.isPlayedToday() else { return nil }
        let typedHere = draft.map { $0.round == r.id && $0.touched } ?? false
        return typedHere || defaults.string(forKey: Store.playsHereKey) == r.id ? r : nil
    }
    /// The question before a round is finished, on the card and on the first screen.
    func finishQuestion(_ r: Round) -> String {
        var open = r.holes.count - r.holesPlayed
        // Numbers typed for the hole in play and not saved yet (they can come from the Lock Screen card) are saved
        // by Finish: the question names that hole and does not count it as "not played".
        var first = ""
        if let t = typedNotSaved(in: r.id) {
            if !t.played { open -= 1 }
            first = t.pickedUp ? " Hole \(t.hole) is saved first, as picked up." : " Hole \(t.hole) is saved first, with \(count(t.strokes, "stroke"))."
        }
        return (open > 0 ? "Finish with \(count(open, "hole")) not played? You can still type them later from the card." : "Finish this round?") + first
    }
    /// Why a round has no strokes — as things are NOW, not as they were when it started: after the handicap is
    /// typed, a round that still lacks its tee's rating must not go on saying "No handicap typed yet".
    func whyNoStrokes(_ r: Round) -> NoStrokes? {
        guard r.playingHandicap == nil, !r.isTotalsOnly else { return nil }
        guard let course = data.course(r.courseID), let tee = course.tee(r.teeID) else { return r.whyNoStrokes }
        return RoundMaker.playing(course: course, tee: tee, numbers: r.holes.map(\.number), index: data.handicap(on: r.day)?.index).why ?? r.whyNoStrokes
    }
    /// A round started without strokes gets them once the handicap (or the course's rating) is there.
    func giveStrokes(round id: String) {
        guard let r = data.round(id), let course = data.course(r.courseID), let h = data.handicap(on: r.day) else { return }
        changeRound(id) { $0.give(handicap: h.index, course: course) }
    }
    /// True when "give strokes" would change something for this round.
    func canGiveStrokes(_ r: Round) -> Bool {
        guard !r.isTotalsOnly, r.playingHandicap == nil, let course = data.course(r.courseID), let tee = course.tee(r.teeID),
              let h = data.handicap(on: r.day) else { return false }
        return RoundMaker.playing(course: course, tee: tee, numbers: r.holes.map(\.number), index: h.index).strokes != nil
    }
    @discardableResult
    func removeRound(_ id: String) -> Bool {
        saveWork?.cancel()
        changeRound(id) { $0.meta.deletedAt = .stamp }
        if draft?.round == id { clearDraft() }
        return true
    }

    @discardableResult
    func saveCourse(_ course: Course) -> Bool {
        guard !refusesChanges() else { return false }
        var course = course
        // The editor shows neither where the holes lie on the map nor the notes for them. They are taken from the
        // course as it is NOW: placed or written elsewhere (another device, a "Bring in" file) while the page was open.
        if let now = data.course(course.id) {
            course.layoutCredit = now.layoutCredit
            for i in course.holes.indices {
                guard let h = now.hole(course.holes[i].number) else { continue }
                course.holes[i].tee = h.tee; course.holes[i].green = h.green; course.holes[i].bends = h.bends; course.holes[i].note = h.note
                course.holes[i].greenShape = h.greenShape
            }
            if course.holesPlaced == 0 { course.layoutCredit = "" }
        }
        save(course, in: \.courses); flushSoon(); giveStrokesToRoundInProgress()
        return true
    }
    /// Rounds played there keep their own card and the course's name.
    @discardableResult
    func removeCourse(_ id: String) -> Bool {
        guard !refusesChanges() else { return false }
        remove(id, in: \.courses); flushSoon()
        return true
    }

    /// The handicap read in Min Golf on a day. One value per day: typing again for the same day replaces it.
    @discardableResult
    func setHandicap(_ index: Double, day: String) -> Bool {
        guard !refusesChanges() else { return false }
        guard HandicapEntry.range.contains(index) else { return false }
        let value = (index * 10).rounded() / 10
        if var same = data.liveHandicaps.first(where: { $0.day == day }) {
            same.index = value
            save(same, in: \.handicaps)
        } else {
            save(HandicapEntry(day: day, index: value), in: \.handicaps)
        }
        flushSoon()
        giveStrokesToRoundInProgress()
        return true
    }
    /// A round in progress that got no strokes at its start takes them as soon as they can be given: the handicap
    /// typed, or the course's rating and indexes filled in, while the round is being played — on this device or
    /// on another one (after every read of the shared file). A round that already has its strokes keeps them.
    private func giveStrokesToRoundInProgress() {
        // With a newer version's file, only a round played on this device: one played elsewhere is left alone.
        if let r = roundInProgress, !needsUpdate || waitingRounds.contains(r.id), canGiveStrokes(r) { giveStrokes(round: r.id) }
    }
    @discardableResult
    func removeHandicap(_ id: String) -> Bool {
        guard !refusesChanges() else { return false }
        remove(id, in: \.handicaps); flushSoon()
        return true
    }

    /// A change made by hand on a page with Save: written right away, not in 0.4 s.
    private func flushSoon() { saveWork?.cancel(); saveNow() }

    // MARK: The hole being typed (this device only)

    /// What is on the hole screen before "Next hole" is pressed. Kept on this device, so closing the app in the
    /// middle of a hole loses nothing.
    /// `touched`: the numbers were changed by hand on the hole screen and are not saved yet. An untouched one only
    /// keeps the place (which hole the screen is on) — what is saved for that hole is what counts.
    struct Draft: Codable, Equatable {
        var round: String; var hole: Int; var strokes: Int; var putts: Int; var fairway: String?; var touched: Bool
        /// "Picked up" is chosen on the hole screen (since 0.3).
        var pickedUp: Bool
        init(round: String, hole: Int, strokes: Int, putts: Int, fairway: String?, touched: Bool, pickedUp: Bool = false) {
            self.round = round; self.hole = hole; self.strokes = strokes; self.putts = putts; self.fairway = fairway; self.touched = touched
            self.pickedUp = pickedUp
        }
        /// One kept without `touched` (an earlier build) held numbers typed by hand.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            round = try c.decode(String.self, forKey: .round); hole = try c.decode(Int.self, forKey: .hole)
            strokes = try c.decode(Int.self, forKey: .strokes); putts = try c.decode(Int.self, forKey: .putts)
            fairway = try c.decodeIfPresent(String.self, forKey: .fairway)
            touched = try c.decodeIfPresent(Bool.self, forKey: .touched) ?? true
            pickedUp = try c.decodeIfPresent(Bool.self, forKey: .pickedUp) ?? false
        }
    }
    private static let draftKey = "holeDraft"
    private(set) lazy var draft: Draft? = defaults.data(forKey: Store.draftKey).flatMap { try? JSONDecoder().decode(Draft.self, from: $0) }
    func keepDraft(_ d: Draft) {
        guard d != draft else { return }
        draft = d
        defaults.set(try? JSONEncoder().encode(d), forKey: Store.draftKey)
        LockCard.sync(self)
    }
    func clearDraft() {
        guard draft != nil else { return }
        draft = nil
        defaults.removeObject(forKey: Store.draftKey)
        LockCard.sync(self)
    }

    // MARK: The Lock Screen card (iPhone and iPad; what it shows is decided in LockCard.swift)

    /// Goes up when the numbers kept for the hole in play were changed outside the hole screen (− and + on the
    /// Lock Screen card): the hole screen then shows what is kept.
    @Published private(set) var outsideChange = 0
    private static let lockCardOffKey = "lockCardOff"
    /// The switch in Settings, kept on this device: on until it is switched off. Off ends the card at once.
    var lockCardOn: Bool {
        get { !defaults.bool(forKey: Store.lockCardOffKey) }
        set {
            guard newValue != lockCardOn else { return }
            objectWillChange.send()
            defaults.set(!newValue, forKey: Store.lockCardOffKey)
            LockCard.sync(self)
        }
    }
    private var lastLookFromCard = Date.distantPast
    private var backgroundStartNoted = false

    /// The numbers in play for the hole kept on this device — ONE rule for the hole screen, the Lock Screen card
    /// and its − and +: typed by hand and not saved yet, those; else what is saved for the hole (another device
    /// may have saved it since), else the hole's starting numbers. nil when the round has no such hole.
    static func inPlay(_ d: Draft, in round: Round) -> (strokes: Int, putts: Int, pickedUp: Bool)? {
        guard let base = savedOrStart(hole: d.hole, in: round) else { return nil }
        if d.touched {
            let s = StrokeCount.fitting(d.strokes)
            return (s, Putts.fitting(d.putts, strokes: s), d.pickedUp)
        }
        return (base.strokes, base.putts, base.pickedUp)
    }
    /// What is saved for a hole, or — not played yet — its starting numbers (par, two putts, no fairway).
    static func savedOrStart(hole: Int, in round: Round) -> (strokes: Int, putts: Int, fairway: String?, pickedUp: Bool)? {
        guard let h = round.hole(hole) else { return nil }
        if let saved = h.strokes { return (saved, h.putts ?? Putts.fitting(Putts.start, strokes: saved), h.knownFairway?.rawValue, h.pickedUp) }
        let start = StrokeCount.fitting(h.par)
        return (start, Putts.fitting(Putts.start, strokes: start), nil, false)
    }

    /// − or + on the Lock Screen card (`by` is −1 or +1). iOS runs this inside the app, and starts the app in the
    /// background for it when it is not running.
    /// 🚨 The tap itself changes only the numbers kept on this device for the hole in play — exactly what − and +
    /// on the hole screen do. It never saves a hole and never finishes a round: the hole is saved by "Next hole"
    /// in the app, as always. (When iOS started the app for the tap, the app also looks at the shared file, as at
    /// every start — that look follows the usual rules of merging and saving.)
    func stepOnLockCard(_ by: Int) async {
        if !ownCopyShut, let d = draft, let round = data.round(d.round), let play = Store.inPlay(d, in: round),
           let base = Store.savedOrStart(hole: d.hole, in: round),
           let face = LockCardFace(round: round, hole: d.hole, strokes: play.strokes, pickedUp: play.pickedUp),
           let new = LockCardFace.stepped(strokes: face.strokes, putts: play.putts, by: by) {
            // A hole that had been picked up is played on. "Typed and not saved yet" (`touched`) is, as on the hole
            // screen, what differs from what is saved for the hole or from its starting numbers: plus and then
            // minus leaves nothing typed.
            let fairway = d.touched ? d.fairway : base.fairway
            let typed = new.strokes != base.strokes || new.putts != base.putts || fairway != base.fairway || base.pickedUp
            keepDraft(Draft(round: d.round, hole: d.hole, strokes: new.strokes, putts: new.putts, fairway: fairway, touched: typed, pickedUp: false))
            outsideChange += 1
        } else {
            // No hole is in play any more (the round was finished or removed): the card goes.
            LockCard.sync(self)
        }
        if Device.inBackground {
            // iOS started the app for this tap and no screen was ever shown: the start log must not read this
            // start as one that hung.
            if !screenShown, !backgroundStartNoted { backgroundStartNoted = true; StartLog.shared.startedInBackground() }
            // Nothing listens to the shared file while the app is not in front (a start begins listening; in
            // the background no screen is there to stop it).
            wentToBack()
            // The moment to learn that the round was finished on another device — then the card goes. At most
            // one look every 20 seconds, and iOS is asked for the moment the look needs.
            if loading || Date().timeIntervalSince(lastLookFromCard) > 20 {
                lastLookFromCard = Date()
                let hold = BackgroundHold("Lock Screen card")
                if loading { afterLook.append { hold.end() } } else { load { hold.end() } }
            }
        }
        await LockCard.settled()
    }

    /// The app leaves the screen: write now instead of in 0.4 s (it may be stopped before then) — only when
    /// something is waiting to be written. This device's own copy is written before this returns.
    func flush() {
        guard savePending || waitingToShare else { return }
        saveWork?.cancel()
        saveNow()
    }

    // MARK: In front, in the back

    /// The first screen is drawn (for the start log).
    func firstScreenShown() {
        guard !screenShown else { return }
        screenShown = true
        if !isTestRun { StartLog.shared.reachedScreen(after: Date().timeIntervalSince(startedAt)) }
    }

    /// The app is in front again: listen for other devices' saves again, and look.
    func cameToFront() {
        let disk = self.disk
        io.async { disk.listen(true) }
        load()
        // The iPhone is unlocked now: an own copy that could not be opened at a start in the background is taken in.
        if ownCopyShut, ownCopyTakenIn() { saveNow() }
        let before = data
        takeInWaitingRounds()
        if data != before { scheduleSave() }
        LockCard.sync(self, mayStart: true)
    }
    /// The app is in the background: stop listening. (Apple: an app must not keep listening to a file while it
    /// is not running — iCloud would wait for its answer.) What was to be written is written first.
    func wentToBack() {
        let disk = self.disk
        io.async { disk.listen(false) }
        StartLog.shared.share()
    }

    /// This device has read the real shared file (not only started empty while iCloud was still quiet).
    var hasReadSharedFile: Bool { sharedFileRead || listedNoSharedFile || (sharedLoaded && (!inCloud || isTestRun)) }
    /// The shared iCloud file was really read at least once (not only "went on without it").
    private var sharedFileRead = false
    /// At the look just taken in, iCloud had listed its folder and no shared file was in it.
    private var listedNoSharedFile = false
}

/// Asks iOS for a moment more when the app leaves the screen while a save is on its way. (A Mac needs none.)
@MainActor
final class BackgroundHold {
    #if os(iOS)
    private var id = UIBackgroundTaskIdentifier.invalid
    init(_ name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }
    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
    #else
    private var activity: NSObjectProtocol?
    init(_ name: String) { activity = ProcessInfo.processInfo.beginActivity(options: [.suddenTerminationDisabled, .automaticTerminationDisabled], reason: name) }
    func end() {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
    #endif
}

/// The word for the device the app runs on, for lines like "saved on this iPhone".
enum Device {
    @MainActor static var word: String {
        #if os(iOS)
        if ProcessInfo.processInfo.isiOSAppOnMac { return "Mac" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #else
        return "Mac"
        #endif
    }
    /// True while the app is on the screen and in use — an iPhone is unlocked then. (A Mac: always.)
    /// 🚨 Not to be asked "is this a start in the background?" at the start itself: iOS answers "not in front"
    /// during every start, also an ordinary one.
    @MainActor static var inFront: Bool {
        #if os(iOS)
        return UIApplication.shared.applicationState == .active
        #else
        return true
        #endif
    }
    /// True when the app runs without being on the screen — as when iOS runs it for a tap on the Lock Screen
    /// card. Only to be trusted once the start is over. (Never on a Mac.)
    @MainActor static var inBackground: Bool {
        #if os(iOS)
        return UIApplication.shared.applicationState == .background
        #else
        return false
        #endif
    }
    /// For the start log: the kind of device and four letters that tell two of the same kind apart. Nothing personal.
    @MainActor static var logName: String {
        #if os(iOS)
        return UIDevice.current.model + " " + (UIDevice.current.identifierForVendor?.uuidString.prefix(4) ?? "----")
        #else
        return "Mac"
        #endif
    }
}

/// Insert or replace by id.
private func upsert<T: Record>(_ list: inout [T], _ record: T) {
    if let i = list.firstIndex(where: { $0.id == record.id }) { list[i] = record } else { list.append(record) }
}

// MARK: - The shared folder, off the screen's thread

/// Every touch of the shared folder: asking iCloud where it is, reading and writing the shared file, iCloud's
/// conflict copies, the safety copies. Used ONLY on the store's file queue — never on the screen's thread, because
/// each of these can wait for iCloud. A read gives up after 20 seconds and a write after 30 (the next try comes
/// by itself), so one slow answer never holds up the ones after it for good.
final class Disk: @unchecked Sendable {
    /// What a look at the shared file can find. (A damaged file's bytes are parked before this is handed on.)
    enum Found { case read(GolfData), damaged, unreadable, absent }

    struct Look {
        var place: Place
        var found: Found
        /// A file written while iCloud was off, found next to this device's own copy (first look only).
        var offline: GolfData?
        /// Copies iCloud had set aside (two devices wrote at the same moment), each with the fingerprint of its
        /// bytes. They stay in iCloud's list until the store has kept them (`clearConflicts`).
        var conflicts: [(data: GolfData, mark: String)]
        var copies: [URL]
        var cloudState: String
        /// iCloud has answered what exists in the app's folder.
        var listKnown: Bool
        /// How long each piece took, for the start log.
        var times: [(String, TimeInterval)]
        /// A "Bring in" file found in the shared folder.
        var bringIn: BringInFound?
    }

    /// A "Bring in" file: read, not a file of this kind (already renamed), or made for a newer version.
    enum BringInFound { case read(BringIn.Outcome), notReadable, newer }

    enum Wrote {
        /// iCloud has the file (or a newer version) and it is not on this device yet: fetch first, write later.
        case fetchFirst
        /// The file is there but could not be read, or iCloud did not answer in time.
        case blocked
        /// A newer version of the app wrote the file: not written. Holds what the file and this device know together.
        case held(GolfData)
        case done(GolfData)
        case problem(String)
    }
    struct Written { var wrote: Wrote; var copies: [URL]; var cloudState: String }

    /// Called (on any thread) when the shared file changed: another device's save arrived.
    var onChange: @Sendable () -> Void = {}

    private let testHome: URL?
    private let localDir: URL
    private let accountChanged: Bool
    private var place: Place?
    private var watcher: FileWatcher?
    private var firstLook = true
    /// A file written while iCloud was off is there but could not be opened yet.
    private var offlineUnread = false
    private var lastFetchAsk = Date.distantPast
    private var lastConflictFetch = Date.distantPast
    private var times: [(String, TimeInterval)] = []

    init(testHome: URL?, localDir: URL, accountChanged: Bool) {
        self.testHome = testHome; self.localDir = localDir; self.accountChanged = accountChanged
    }

    /// Where the shared folder is. Asked of iCloud once per start — this is the call that can take seconds.
    private func resolve() -> Place {
        if let place { return place }
        let fm = FileManager.default
        let t = Date()
        let home: URL
        if let testHome { home = testHome }
        else if !StoreFiles.isTestCopy, let cloud = fm.url(forUbiquityContainerIdentifier: StoreFiles.containerID) { home = cloud.appendingPathComponent("Documents") }
        else { home = localDir }
        let p = Place(home: home)
        for dir in [p.home, p.copiesURL] { try? fm.createDirectory(at: dir, withIntermediateDirectories: true) }
        // Live updates: another device's save shows up here by itself. (Not for tests.)
        if testHome == nil {
            let changed = onChange
            watcher = FileWatcher(url: p.dataURL) { changed() }
        }
        place = p
        times.append(("iCloud folder", Date().timeIntervalSince(t)))
        return p
    }

    /// Listen for other devices' saves (app in front) or stop (app in the background).
    func listen(_ on: Bool) {
        _ = resolve()
        if on { watcher?.resume() } else { watcher?.pause() }
    }

    // MARK: Looking

    func look() -> Look {
        let p = resolve()
        let fm = FileManager.default
        var offline: GolfData?
        if firstLook {
            firstLook = false
            offlineUnread = false
            // A file written while iCloud was off sits next to this device's own copy. In iCloud now: merge it in
            // (same account) or set it aside (another account). Not in iCloud: it IS the shared file, read below.
            let off = localDir.appendingPathComponent(StoreFiles.fileName)
            if testHome == nil, off.standardizedFileURL.path != p.dataURL.standardizedFileURL.path, fm.fileExists(atPath: off.path) {
                if accountChanged {
                    try? fm.moveItem(at: off, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " " + off.lastPathComponent))
                } else if let raw = try? Data(contentsOf: off) {
                    offline = try? JSONDecoder.app.decode(GolfData.self, from: raw)
                } else {
                    // There, but it cannot be opened now (the iPhone is locked): tried again at the next look,
                    // and not set aside before it was read.
                    firstLook = true
                    offlineUnread = true
                }
            }
        }
        let t = Date()
        // Asked BEFORE the file is looked for: a list that finishes in between must not read as "listed, and no
        // file" while the file is in iCloud.
        let listKnown = watcher?.cloudListIsKnown == true
        let found = readShared(p)
        times.append(("reading the file", Date().timeIntervalSince(t)))
        let conflicts = conflictCopies(p)
        let look = Look(place: p, found: found, offline: offline, conflicts: conflicts, copies: Copies.list(p.copiesURL),
                        cloudState: cloudState(p), listKnown: listKnown, times: times, bringIn: readBringIn(p))
        times = []
        return look
    }

    // MARK: Bringing in

    private var lastBringInAsk = Date.distantPast

    /// Looks for a "Bring in" file. Not on this device yet: iCloud is asked for it (at most every 10 seconds) and
    /// the watcher says when it has come. Never touches the shared file.
    private func readBringIn(_ p: Place) -> BringInFound? {
        let fm = FileManager.default
        let url = p.bringInURL
        func ask() {
            guard p.inCloud, Date().timeIntervalSince(lastBringInAsk) > 10 else { return }
            lastBringInAsk = Date()
            try? fm.startDownloadingUbiquitousItem(at: url)
        }
        guard fm.fileExists(atPath: url.path) else {
            let standIn = p.home.appendingPathComponent("." + BringIn.fileName + ".icloud")
            if p.inCloud, fm.fileExists(atPath: standIn.path) || watcher?.cloudHasBringIn == true { ask() }
            return nil
        }
        if p.inCloud, let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus, status != .current {
            ask(); return nil
        }
        guard let raw = try? Data(contentsOf: url), !raw.isEmpty else { return nil }      // still being written: next look
        do { return .read(try BringIn.read(raw)) }
        catch BringIn.Problem.newer { return .newer }
        catch {
            // Not a file of this kind: renamed so it is not tried at every look. Kept, never deleted.
            try? fm.moveItem(at: url, to: p.home.appendingPathComponent("Could not be brought in " + StoreFiles.stamp() + ".json"))
            return .notReadable
        }
    }

    /// The store has merged the file and kept it on this device: now it is renamed, so it is brought in only once.
    func bringInDone() {
        let p = resolve()
        let fm = FileManager.default
        guard fm.fileExists(atPath: p.bringInURL.path) else { return }
        var to = p.home.appendingPathComponent(BringIn.doneName())
        if fm.fileExists(atPath: to.path) { to = p.home.appendingPathComponent("Brought in " + StoreFiles.stamp() + ".json") }
        try? fm.moveItem(at: p.bringInURL, to: to)
    }

    private func standIn(_ p: Place) -> URL {
        p.home.appendingPathComponent("." + StoreFiles.fileName + ".icloud")
    }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    private func isCurrent(_ p: Place) -> Bool {
        guard p.inCloud else { return true }
        guard let v = try? p.dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    /// Asks iCloud to bring the file — at most every 10 seconds. (0.1 asked at every look and at every word from
    /// iCloud; each ask can make iCloud speak again, which made the next look: a loop.)
    private func fetch(_ p: Place) {
        guard p.inCloud, Date().timeIntervalSince(lastFetchAsk) > 10 else { return }
        lastFetchAsk = Date()
        try? FileManager.default.startDownloadingUbiquitousItem(at: p.dataURL)
    }

    private func readShared(_ p: Place) -> Found {
        let fm = FileManager.default
        if !fm.fileExists(atPath: p.dataURL.path) {
            // Not on this device. In iCloud (a stand-in file, or iCloud's own list says so)? Then: wait.
            fetch(p)
            return (p.inCloud && (fm.fileExists(atPath: standIn(p).path) || watcher?.cloudHasFile == true)) ? .unreadable : .absent
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher says so).
        guard isCurrent(p) else { fetch(p); return .unreadable }
        var found = Found.unreadable
        let err = coordinate(p.dataURL, writing: false, limit: 20) { url in
            guard let raw = try? Data(contentsOf: url) else { return }
            if raw.isEmpty { found = .absent; return }
            if let d = try? JSONDecoder.app.decode(GolfData.self, from: raw) { found = .read(d) } else { self.park(raw, p); found = .damaged }
        }
        return err == nil ? found : .unreadable
    }

    /// One coordinated read or write of the shared file, given up after `limit` seconds (iCloud not answering must
    /// never hold the file queue for good). Made with the watcher as its presenter, so the app does not wake
    /// itself up with its own writes.
    private func coordinate(_ url: URL, writing: Bool, limit: TimeInterval, _ body: (URL) -> Void) -> NSError? {
        let c = NSFileCoordinator(filePresenter: watcher)
        let giveUp = DispatchWorkItem { c.cancel() }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + limit, execute: giveUp)
        var err: NSError?
        if writing { c.coordinate(writingItemAt: url, options: .forMerging, error: &err, byAccessor: body) }
        else { c.coordinate(readingItemAt: url, options: [.withoutChanges], error: &err, byAccessor: body) }
        giveUp.cancel()
        return err
    }

    /// Parks bytes that could not be read, once per content (named by their fingerprint, so they never pile up).
    private func park(_ raw: Data, _ p: Place) {
        let url = p.copiesURL.appendingPathComponent("Could not be read " + StoreFiles.sha256(raw).prefix(8) + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    /// When two devices write at the same moment, iCloud keeps one write as the file and sets the other aside
    /// as a "conflict copy" nobody sees. Every copy set aside is read here; the store merges them in, keeps them
    /// on this device and only then has them cleared (`clearConflicts`) — stopped in between, they are read again.
    private func conflictCopies(_ p: Place) -> [(data: GolfData, mark: String)] {
        guard testHome == nil, p.inCloud else { return [] }
        var out: [(data: GolfData, mark: String)] = []
        for v in NSFileVersion.unresolvedConflictVersionsOfItem(at: p.dataURL) ?? [] {
            var raw: Data?
            if v.hasLocalContents { raw = try? Data(contentsOf: v.url) }
            else if Date().timeIntervalSince(lastConflictFetch) > 60 {
                // Not on this device yet: asked of iCloud, at most once a minute and for 15 seconds at most.
                lastConflictFetch = Date()
                _ = coordinate(v.url, writing: false, limit: 15) { raw = try? Data(contentsOf: $0) }
            }
            guard let raw else { continue }
            if let other = try? JSONDecoder.app.decode(GolfData.self, from: raw) { out.append((other, StoreFiles.sha256(raw))) }
            else if !raw.isEmpty {
                // Cannot be read: its bytes are parked under Safety copies, then it may go.
                park(raw, p)
                v.isResolved = true
                try? v.remove()
            }
        }
        return out
    }

    /// The store has merged these copies and kept them on this device: now they may leave iCloud's list.
    /// Only the very copies that were merged (by the fingerprint of their bytes); one that arrived since stays.
    func clearConflicts(_ marks: [String]) {
        let p = resolve()
        guard testHome == nil, p.inCloud, !marks.isEmpty else { return }
        for v in NSFileVersion.unresolvedConflictVersionsOfItem(at: p.dataURL) ?? [] {
            guard v.hasLocalContents, let raw = try? Data(contentsOf: v.url), marks.contains(StoreFiles.sha256(raw)) else { continue }
            v.isResolved = true
            try? v.remove()
        }
    }

    func cloudStateNow() -> String { cloudState(resolve()) }

    private func cloudState(_ p: Place) -> String {
        guard p.inCloud else { return "Not in iCloud: turn on iCloud Drive for the app on every device" }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        guard let v = try? p.dataURL.resourceValues(forKeys: keys) else { return "No shared file yet" }
        if let e = v.ubiquitousItemUploadingError { return "Upload failed: \(e.localizedDescription)" }
        if let e = v.ubiquitousItemDownloadingError { return "Download failed: \(e.localizedDescription)" }
        if v.ubiquitousItemIsDownloading == true { return "Downloading…" }
        if v.ubiquitousItemIsUploading == true { return "Uploading…" }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { return "A newer version is waiting in iCloud" }
        if v.ubiquitousItemIsUploaded == false { return "Waiting to upload" }
        return "Up to date"
    }

    /// "Sync now": asks for the newest version and gives iCloud up to 10 seconds to bring it.
    func fetchNewest() {
        let p = resolve()
        guard p.inCloud else { return }
        lastFetchAsk = Date()
        try? FileManager.default.startDownloadingUbiquitousItem(at: p.dataURL)
        for _ in 0..<20 {
            let v = try? p.dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey])
            if v == nil || (v?.ubiquitousItemIsDownloading != true && (v?.ubiquitousItemDownloadingStatus ?? .current) == .current) { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    // MARK: Writing

    /// Writes the shared file: merged with what is there, never over a file that exists but could not be read,
    /// never a file a newer version saved. Then the day's safety copy.
    func write(_ snapshot: GolfData, startedEmpty: Bool) -> Written {
        let p = resolve()
        let fm = FileManager.default
        func out(_ w: Wrote) -> Written { Written(wrote: w, copies: Copies.list(p.copiesURL), cloudState: cloudState(p)) }
        // Not on this device yet, but iCloud has it (or has not said yet, after an empty start): fetch first, write later.
        if p.inCloud, !fm.fileExists(atPath: p.dataURL.path) {
            let cloudHas = fm.fileExists(atPath: standIn(p).path) || watcher?.cloudHasFile == true
            let unknown = startedEmpty && watcher?.cloudListIsKnown != true
            if cloudHas || unknown { fetch(p); return out(.fetchFirst) }
        }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        guard isCurrent(p) else { fetch(p); return out(.fetchFirst) }
        var toWrite = snapshot
        var problem: String?
        var held = false
        var blocked = false
        var same = false
        let t = Date()
        let err = coordinate(p.dataURL, writing: true, limit: 30) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? JSONDecoder.app.decode(GolfData.self, from: raw) {
                    toWrite = GolfData.merged(onDisk, toWrite)
                    // The file already holds everything this device knows: nothing to write (0.1 wrote the file
                    // again at every start, which made iCloud upload it and report back several times).
                    same = toWrite == onDisk
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds everything
                    // from its last good read, so writing is safe.
                    self.park(raw, p)
                }
            }
            // A file a newer version saved is never written by this older one.
            guard toWrite.format <= GolfData.currentFormat else { held = true; return }
            if same { return }
            do {
                let bytes = try JSONEncoder.app.encode(toWrite)
                // Proved before it counts: the bytes decode again and hold what is in memory.
                guard DataGuard.bytesHold(bytes, toWrite) else { problem = "The file could not be checked after encoding."; return }
                // Protected the way iCloud expects of a file it has to send and replace also while the iPhone is
                // locked. (0.1 used a stricter lock here; in AMS Beast Mode that kept iCloud from replacing the file.)
                try bytes.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            } catch { problem = error.localizedDescription }
        }
        let took = Date().timeIntervalSince(t)
        if took > 1 { StartLog.shared.note(String(format: "Writing the shared file took %.1f s.", took), notable: true) }
        if let err {
            // Given up after 30 seconds: not an alarm, the change is on this device and is tried again.
            if err.domain == NSCocoaErrorDomain && err.code == NSUserCancelledError { blocked = true } else { problem = err.localizedDescription }
        }
        if blocked { return out(.blocked) }
        if held { return out(.held(toWrite)) }
        if problem == nil { setAsideOfflineFile(p) }
        dailySafetyCopy(toWrite, p)
        return out(problem.map { .problem($0) } ?? .done(toWrite))
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile(_ p: Place) {
        let offline = localDir.appendingPathComponent(StoreFiles.fileName)
        guard testHome == nil, !offlineUnread, offline.standardizedFileURL.path != p.dataURL.standardizedFileURL.path, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: p.copiesURL.appendingPathComponent("Saved without iCloud " + StoreFiles.stamp() + ".json"))
    }

    private func dailySafetyCopy(_ data: GolfData, _ p: Place) {
        let url = p.copiesURL.appendingPathComponent("Daily " + Day.today + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !data.isEmpty else { return }
        Copies.write(data, to: url)
    }
}

/// Safety copies: each one read back before it counts.
enum Copies {
    @discardableResult
    static func write(_ data: GolfData, to url: URL) -> Bool {
        guard !data.isFromNewerVersion, let payload = try? JSONEncoder.app.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back, decoded, and the same number of every kind of record.
        guard let back = try? Data(contentsOf: url), DataGuard.bytesHold(back, data) else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        prune(url.deletingLastPathComponent())
        return true
    }

    /// Daily copies: keep 60. Named copies ("Before restore"): keep all.
    static func prune(_ dir: URL) {
        let all = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let old = all.filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(60)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    /// False while a copy still has to come from iCloud (reading it would wait).
    static func isOnDevice(_ url: URL) -> Bool {
        guard url.path.contains("Mobile Documents") else { return true }
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
        return status == nil || status == .current
    }

    /// Newest first.
    static func list(_ dir: URL) -> [URL] {
        func modified(_ u: URL) -> Date? { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }
        return ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { (modified($0) ?? .distantPast) > (modified($1) ?? .distantPast) }
    }
}

/// Tells the store when the shared file changes: written by another device through iCloud.
/// Listens only while the app is in front (`resume` / `pause`).
final class FileWatcher: NSObject, NSFilePresenter, @unchecked Sendable {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let inCloud: Bool
    /// Made, started and stopped on the screen's thread only (it reports there).
    private var query: NSMetadataQuery?
    private let lock = NSLock()
    private var known = false
    /// When iCloud first answered with an empty list: the 30 seconds count from here.
    private var emptySince: Date?
    private var has = false
    private var hasBringIn = false
    private var listening = false

    /// True once iCloud has answered what exists in the app's folder. On a brand-new device the first answer is often
    /// an empty list given before iCloud has fetched its list: "no file" only counts 30 seconds after that answer.
    var cloudListIsKnown: Bool { lock.lock(); defer { lock.unlock() }; return known && (has || emptySince.map { Date().timeIntervalSince($0) > 30 } ?? false) }
    /// True when iCloud's list holds the file (whether or not it is on this device).
    var cloudHasFile: Bool { lock.lock(); defer { lock.unlock() }; return has }
    /// True when iCloud's list holds a "Bring in" file.
    var cloudHasBringIn: Bool { lock.lock(); defer { lock.unlock() }; return hasBringIn }

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        inCloud = url.path.contains("Mobile Documents")
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        resume()
    }

    func resume() {
        lock.lock(); let was = listening; listening = true; lock.unlock()
        guard !was else { return }
        NSFileCoordinator.addFilePresenter(self)
        guard inCloud, let name = presentedItemURL?.lastPathComponent else { return }
        DispatchQueue.main.async {
            if self.query == nil {
                let q = NSMetadataQuery()
                q.searchScopes = [NSMetadataQueryUbiquitousDataScope, NSMetadataQueryUbiquitousDocumentsScope]
                q.predicate = NSPredicate(format: "%K == %@ OR %K == %@", NSMetadataItemFSNameKey, name, NSMetadataItemFSNameKey, BringIn.fileName)
                NotificationCenter.default.addObserver(self, selector: #selector(self.queryUpdated(_:)), name: .NSMetadataQueryDidUpdate, object: q)
                NotificationCenter.default.addObserver(self, selector: #selector(self.queryUpdated(_:)), name: .NSMetadataQueryDidFinishGathering, object: q)
                self.query = q
            }
            self.query?.start()
        }
    }

    func pause() {
        lock.lock(); let was = listening; listening = false; lock.unlock()
        guard was else { return }
        NSFileCoordinator.removeFilePresenter(self)
        DispatchQueue.main.async { self.query?.stop() }
    }

    func presentedItemDidChange() { changed() }

    @objc private func queryUpdated(_ n: Notification) {
        // Only a finished list says what exists: a list still being gathered (or stopped because the app went to
        // the background) must never read as "iCloud has no file".
        lock.lock(); let on = listening; lock.unlock()
        guard on, let q = query, n.name == .NSMetadataQueryDidFinishGathering || !q.isGathering else { return }
        // Two names are listed: the shared file and a "Bring in" file. Each is told apart by its name.
        let own = presentedItemURL?.lastPathComponent
        var names: [String] = []
        q.disableUpdates()
        for i in 0..<q.resultCount { if let item = q.result(at: i) as? NSMetadataItem, let n = item.value(forAttribute: NSMetadataItemFSNameKey) as? String { names.append(n) } }
        q.enableUpdates()
        lock.lock(); known = true; has = names.contains { $0 == own }; hasBringIn = names.contains(BringIn.fileName); if has { emptySince = nil } else if emptySince == nil { emptySince = Date() }; lock.unlock()
        changed()
        // The content often lands a moment after iCloud's list changed: one more look then.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
        // "No file" counts only after 30 seconds (see cloudListIsKnown): one more look then.
        if !cloudHasFile { DispatchQueue.main.asyncAfter(deadline: .now() + 31) { [weak self] in self?.changed() } }
    }
}
