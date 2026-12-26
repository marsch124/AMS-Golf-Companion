import Foundation

// The Lock Screen card (iPhone and iPad): what it shows for the hole in play, and what its − and + do.
// Pure, like every rule here: the app hands in the round and the numbers kept on the device for that hole
// (they are not saved into the round before "Next hole"); the card only draws the answer.

public struct LockCardFace: Equatable, Sendable {
    public let hole: Int
    public let par: Int
    /// The hole's place among the holes of the round, and how many there are: "hole 5 of 9".
    public let position: Int
    public let holes: Int
    public let strokes: Int
    /// The hole's result in a golfer's word ("Bogey"), or "Picked up".
    public let word: String
    /// The points these strokes give; nil when the round gives no strokes (then no points are counted).
    public let points: Int?
    /// Minus and plus stop at the ends of what a hole can be.
    public let canMinus: Bool
    public let canPlus: Bool

    /// nil when the round is not being played (finished, removed, totals only) or has no such hole: no card then.
    /// A hole that was picked up shows the strokes that are written down for it — the number that gives no points.
    public init?(round: Round, hole number: Int, strokes: Int, pickedUp: Bool = false) {
        guard round.inProgress, let i = round.holes.firstIndex(where: { $0.number == number }) else { return nil }
        let h = round.holes[i]
        let s = pickedUp ? PickedUp.strokes(par: h.par, received: h.received) : StrokeCount.fitting(strokes)
        hole = h.number; par = h.par; position = i + 1; holes = round.holes.count
        self.strokes = s
        word = pickedUp ? "Picked up" : Verdict.name(strokes: s, par: h.par)
        points = round.givesStrokes ? (pickedUp ? 0 : Stableford.points(par: h.par, received: h.received, strokes: s)) : nil
        canMinus = s > StrokeCount.range.lowerBound
        canPlus = s < StrokeCount.range.upperBound
    }

    /// − or + on the card: one stroke fewer or more, never outside what a hole can be, and the putts never stay
    /// above strokes − 1 (as on the hole screen). nil when nothing changes: the strokes are at the end already.
    public static func stepped(strokes: Int, putts: Int, by: Int) -> (strokes: Int, putts: Int)? {
        let s = StrokeCount.fitting(strokes + by)
        guard s != strokes else { return nil }
        return (s, Putts.fitting(putts, strokes: s))
    }
}
