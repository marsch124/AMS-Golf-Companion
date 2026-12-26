// The Lock Screen card, as iOS knows it. This file is part of BOTH the app and the card's own little program
// ("GolfCard", which draws the card on the Lock Screen and in the Dynamic Island) — they must agree on it.
// iPhone and iPad only: on the Mac this file is empty.
#if os(iOS)
import ActivityKit
import Foundation

struct GolfCardAttributes: ActivityAttributes {
    /// What the card shows right now. The app works it out (`LockCard.target`, from GolfCore's `LockCardFace`);
    /// the card only draws it.
    struct ContentState: Codable, Hashable {
        var hole: Int
        var par: Int
        /// "hole 5 of 9": the hole's place among the holes of the round, and how many there are.
        var position: Int
        var holes: Int
        /// The strokes typed so far for the hole — kept on this device, not saved into the round before "Next hole".
        var strokes: Int
        /// "Bogey", or "Picked up".
        var word: String
        /// The points these strokes give; nil when the round counts no points.
        var points: Int?
        var course: String
        /// Minus and plus stop at the ends of what a hole can be.
        var canMinus: Bool
        var canPlus: Bool
    }

    /// The round the card belongs to.
    var round: String
}

/// A tap on the card opens the app on the hole screen of the round being played.
enum GolfCardLink {
    static let hole = URL(string: "amsgolf://hole")!
    static func isHole(_ url: URL) -> Bool { url.scheme == hole.scheme && url.host == hole.host }
}
#endif
