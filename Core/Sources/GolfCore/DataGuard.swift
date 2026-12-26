import Foundation

// The pure rules behind "nothing is ever lost and a removal never comes back". No disk here: the Store calls
// these and they are tested. Removed records keep their tombstone for good: an old device can never bring one back.

public extension GolfData {
    /// How many of every kind, for proving a copy or a file.
    struct Counts: Equatable, Sendable {
        public var courses = 0, rounds = 0, handicaps = 0, unreadable = 0
    }
    var counts: Counts {
        Counts(courses: courses.count, rounds: rounds.count, handicaps: handicaps.count,
               unreadable: unreadableCourses.count + unreadableRounds.count + unreadableHandicaps.count)
    }
    /// No record of any kind (removed ones count: they are what carries a removal to the other devices).
    /// A file that holds nothing is never written: it could only ever replace something.
    var holdsNothing: Bool { counts == Counts() }
    var isEmpty: Bool { holdsNothing }
}

public enum DataGuard {
    public struct Restored: Equatable {
        public var data: GolfData
        /// Records that exist now but not in the copy: they are removed (with a tombstone), visibly.
        public var removed: Int
        public var broughtBack: Int
    }

    /// Everything as it was in a safety copy, in a form that HOLDS on every device: each restored record is stamped
    /// "now", so it wins over the newer (unwanted) versions the other devices still have; what exists now but not in
    /// the copy is removed with a tombstone, never silently.
    public static func restored(copy: GolfData, current: GolfData, now: Date = .stamp) -> Restored {
        var out = copy
        var removed = 0, back = 0
        func go<T: Record>(_ path: WritableKeyPath<GolfData, [T]>) {
            var list = copy[keyPath: path]
            let inCopy = Set(list.map(\.id))
            for i in list.indices { list[i].meta.modifiedAt = now; if !list[i].isRemoved { back += 1 } }
            for var r in current[keyPath: path] where !inCopy.contains(r.id) {
                if !r.isRemoved { removed += 1; r.meta.deletedAt = now }
                r.meta.modifiedAt = now
                list.append(r)
            }
            out[keyPath: path] = list
        }
        go(\.courses); go(\.rounds); go(\.handicaps)
        let inCopyRounds = Set(copy.rounds.map(\.id))
        // Every hole of a restored round is stamped too, the unplayed ones as well: a hole saved on another device
        // after the copy was made must not creep back in.
        for i in out.rounds.indices where inCopyRounds.contains(out.rounds[i].id) { for h in out.rounds[i].holes.indices { out.rounds[i].holes[h].at = now } }
        let both = GolfData.merged(current, copy)
        out.unreadableCourses = both.unreadableCourses; out.unreadableRounds = both.unreadableRounds; out.unreadableHandicaps = both.unreadableHandicaps
        out.format = max(copy.format, current.format)
        return Restored(data: out, removed: removed, broughtBack: back)
    }

    /// The rounds changed on this device while a newer version of the app has the shared file: that file is not
    /// written by this older version, so they are kept on this device by themselves until the app is updated.
    /// Only rounds — nothing else can be changed then.
    public static func waitingRounds(_ data: GolfData, ids: Set<String>) -> GolfData {
        GolfData(rounds: data.rounds.filter { ids.contains($0.id) })
    }
    /// Rounds kept that way, laid into the data: newest save of each hole, as between two devices.
    /// Courses and handicap values stay exactly as they are.
    public static func takingIn(waiting: GolfData, _ data: GolfData) -> GolfData {
        GolfData.merged(data, GolfData(rounds: waiting.rounds))
    }

    /// The proof before a file is written: the bytes decode again and hold the same number of every kind of record
    /// as what is in memory. Nothing that fails this is written.
    public static func bytesHold(_ bytes: Data, _ data: GolfData) -> Bool {
        guard let back = try? JSONDecoder.app.decode(GolfData.self, from: bytes) else { return false }
        return back.counts == data.counts
    }
}
