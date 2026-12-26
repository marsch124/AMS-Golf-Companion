import Foundation

// "Rules help": what to do in the situations a golfer meets most — each in three or four plain one-sentence lines,
// with a link to the official rule. For stroke play and Stableford (not match play).
// Seventeen situations; a search over them filters the list.
// 🚨 The words are our own. The official Rules of Golf (The R&A and USGA) are copyrighted and are never copied
// in: the app only links to them. The first twelve situations were checked against the rules in force
// since January 2023 (The R&A's pages, 26 Dec 2026) and by a second reviewer; five more were added in 0.3.
// When the official rules change, they are read again.
// Each line is the common case in one sentence — not every exception of the rule.
// A reminder, not the rule book: the club's local rules and the official text decide — the screens say so.

public enum RulesHelp {
    public struct Situation: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol that stands for nothing else in the app.
        public let symbol: String
        /// What it costs, in a few words: the line under the title.
        public let cost: String
        /// One sentence a line.
        public let lines: [String]
        /// The official rule, e.g. "18.2".
        public let rule: String
        /// The page of that rule at The R&A.
        public var link: String { RulesHelp.officialPage(rule) }
    }

    /// The R&A's page of a rule: one page for each whole rule ("18.2" → Rule 18).
    public static func officialPage(_ rule: String) -> String {
        let whole = rule.split(separator: ".").first.map(String.init) ?? rule
        return "https://www.randa.org/en/rog/the-rules-of-golf/rule-\(whole)"
    }
    /// All the official rules.
    public static let official = "https://www.randa.org/en/rog/the-rules-of-golf"

    public static let intro = "What to do, in plain words. Penalty strokes are added to your strokes on the hole."
    public static let smallPrint = "A reminder, not the rule book. The club's local rules and the official Rules of Golf decide."

    public static func situation(_ id: String) -> Situation? { situations.first { $0.id == id } }

    public static let situations: [Situation] = [
        Situation(id: "lost", title: "Lost ball or out of bounds", symbol: "binoculars.fill", cost: "1 penalty stroke", lines: [
            "You may look for your ball for 3 minutes; after that it is lost.",
            "Lost, or all of it outside the white stakes: add 1 penalty stroke and play again from where you just hit.",
            "After a tee shot that makes the new shot your third.",
            "Some clubs let you drop near that place or at the fairway edge beside it for 2 penalty strokes — only if their local rules say so.",
        ], rule: "18.2"),
        Situation(id: "provisional", title: "Provisional ball", symbol: "circle.dashed", cost: "No penalty for playing it", lines: [
            "Your ball may be lost outside a penalty area, or out of bounds: say \"provisional\" and play a second ball before you walk on.",
            "The first ball is found in play within 3 minutes: go on with it and pick the second one up.",
            "Not found, or the second is hit from nearer the hole than where the first should be: the second counts, with 1 penalty stroke.",
            "The first ball is in a penalty area: pick the second one up and go on as under Water and penalty areas.",
        ], rule: "18.3"),
        Situation(id: "water", title: "Water and penalty areas", symbol: "drop.fill", cost: "Play it, or 1 penalty stroke", lines: [
            "Red or yellow stakes mark a penalty area; you may play the ball as it lies there, without penalty.",
            "For 1 penalty stroke: play again from where you just hit, or drop behind the area, in line with the hole and where it went in.",
            "Red stakes only: or drop within two club-lengths of the point where it went in, not nearer the hole.",
            "You must find the ball in there or be sure it went in; a ball you only think is in there is a lost ball.",
        ], rule: "17.1"),
        Situation(id: "unplayable", title: "Unplayable ball", symbol: "tree.fill", cost: "1 penalty stroke", lines: [
            "You alone decide that your ball is unplayable — anywhere except in a penalty area.",
            "Add 1 penalty stroke and drop within two club-lengths of the ball, not nearer the hole.",
            "Or drop straight back, keeping the ball's place between you and the hole, or play again from where you just hit.",
            "In a bunker the drop stays in the bunker; a drop behind the bunker costs 2 penalty strokes.",
        ], rule: "19.2"),
        Situation(id: "relief", title: "Path, ground under repair, puddle", symbol: "cone.fill", cost: "Free drop", lines: [
            "A made road or path, a sprinkler, ground under repair, an animal hole or a puddle is in the way of your ball, stance or swing.",
            "Find the nearest place where it is no longer in the way, not nearer the hole.",
            "Drop within one club-length of that place, without penalty.",
            "Not when your ball lies in a penalty area; in a bunker the free drop stays in the bunker.",
        ], rule: "16.1"),
        Situation(id: "plugged", title: "Plugged ball", symbol: "arrow.down.to.line", cost: "Free drop", lines: [
            "A ball stuck in its own pitch mark on the fairway or in the rough may be lifted and cleaned.",
            "Drop it within one club-length of the spot right behind the mark, not nearer the hole, without penalty.",
            "Not in a bunker and not in a penalty area.",
        ], rule: "16.3"),
        Situation(id: "moved", title: "Ball moved", symbol: "wind", cost: "By you: 1 penalty stroke", lines: [
            "You make your ball move while it lies still: add 1 penalty stroke and put it back.",
            "No penalty on the tee, while you look for it, while you mark or measure, or by accident on the green; put it back.",
            "Wind or the slope moves it: no penalty, play it from where it stops; on the green a ball you had lifted and put back goes back.",
            "Another player, an animal or another ball moves it: no penalty, put it back.",
        ], rule: "9.4"),
        Situation(id: "loose", title: "Leaves, stones, rakes", symbol: "leaf.fill", cost: "No penalty", lines: [
            "Leaves, twigs and stones may be removed anywhere, also in a bunker; sand and loose soil only on the green.",
            "Your ball moves when you do that: add 1 penalty stroke and put it back; on the green there is no penalty.",
            "A rake, a bottle or another man-made thing may be moved away; if the ball moves, put it back without penalty.",
            "The white stakes that mark out of bounds must stay where they are.",
        ], rule: "15.1"),
        Situation(id: "bunker", title: "In a bunker", symbol: "beach.umbrella.fill", cost: "Touching the sand: 2 penalty strokes", lines: [
            "Before the shot, do not touch the sand with the club right in front of or behind the ball.",
            "Nor in a practice swing, nor on the way back for the shot.",
            "Do not test the sand with your hand or the club; each of these costs 2 penalty strokes.",
            "Leaves, stones and rakes may be removed.",
        ], rule: "12.2"),
        Situation(id: "green", title: "On the green", symbol: "bubbles.and.sparkles.fill", cost: "Mark, lift, clean", lines: [
            "Mark the ball before you lift and clean it, and put it back on the same spot.",
            "You may repair pitch marks and shoe damage, and the flag may stay in the hole.",
            "A ball or marker moved by accident is put back, without penalty.",
            "Your putt hits another ball lying on the green: 2 penalty strokes for you — ask for it to be marked first.",
        ], rule: "13.1"),
        Situation(id: "wrong", title: "Wrong ball", symbol: "arrow.left.arrow.right", cost: "2 penalty strokes", lines: [
            "You hit a ball that is not yours: add 2 penalty strokes.",
            "The strokes with the wrong ball do not count; go back and play your own ball.",
            "Not put right before your next tee shot: no points for the hole; in stroke play you are disqualified.",
            "On the last hole it must be put right before the card is handed in.",
        ], rule: "6.3"),
        Situation(id: "drop", title: "How to drop", symbol: "hand.point.down.fill", cost: "From knee height", lines: [
            "Let the ball fall straight down from knee height.",
            "It must land and stay inside the area you may drop in; if it rolls out, drop once more.",
            "It rolls out again: place it where it touched the ground on the second drop.",
            "A club-length is your longest club except the putter.",
        ], rule: "14.3"),
        Situation(id: "hits", title: "Ball hits the flag, a person or a bag", symbol: "burst.fill", cost: "No penalty", lines: [
            "Your moving ball hits the flagstick, a person, an animal or someone's equipment by accident: no penalty for anyone.",
            "Play the ball from where it comes to rest.",
            "A putt that hits someone else or their things on the green, but not whoever tends the flag, does not count: putt again.",
            "Nobody may stop or turn a moving ball on purpose: that costs 2 penalty strokes.",
        ], rule: "11.1"),
        Situation(id: "wronggreen", title: "On a wrong green", symbol: "nosign", cost: "Free drop, and you must take it", lines: [
            "Your ball lies on the green of another hole, or that green is in the way of your stance or swing: you may not play it there.",
            "Find the nearest place off that green, not nearer your hole, where it is no longer in your way.",
            "Drop within one club-length of that place, without penalty.",
            "Playing from the wrong green costs 2 penalty strokes.",
        ], rule: "13.1"),
        Situation(id: "twice", title: "Club hits the ball twice", symbol: "2.circle.fill", cost: "Counts as one stroke", lines: [
            "Your club hits the ball more than once in one swing by accident: it counts as one stroke, without penalty.",
            "Play the ball from where it comes to rest.",
            "Strike the ball with the head of the club; pushing, scraping or scooping it costs 2 penalty strokes.",
            "A practice swing that moves your ball is not a stroke: see Ball moved.",
        ], rule: "10.1"),
        // The two dots are the two tee-markers.
        Situation(id: "tee", title: "On the tee", symbol: "circle.grid.2x1.fill", cost: "Ball falls off the tee: no penalty", lines: [
            "Tee the ball between the two tee-markers or up to two club-lengths behind them; your feet may stand outside.",
            "The ball falls off the tee, or you knock it off, before you made a stroke at it: no penalty, tee it again.",
            "A swing meant to hit the ball that misses counts as a stroke; a ball still in the teeing area may be teed again.",
            "Played from outside the teeing area in stroke play: 2 penalty strokes, and you play again from inside it.",
        ], rule: "6.2"),
        Situation(id: "turn", title: "Whose turn is it", symbol: "person.2.fill", cost: "No penalty in stroke play", lines: [
            "On the first tee the order is as drawn or agreed; after that the lowest score on the last hole tees off first.",
            "After the tee shots the ball farthest from the hole is played first.",
            "Stroke play: playing out of turn has no penalty, and playing when ready, where it is safe, is encouraged.",
            "Match play: your opponent may make you play the stroke again in the right order.",
        ], rule: "6.4"),
    ]

    /// The situations that hold every typed word, in the title, the cost or a line; capitals and accents do not
    /// matter. Nothing typed: all of them. Always in the list's own order.
    public static func search(_ text: String) -> [Situation] {
        let words = text.split(whereSeparator: \.isWhitespace).map { plain(String($0)) }
        guard !words.isEmpty else { return situations }
        return situations.filter { s in
            let all = plain(([s.title, s.cost] + s.lines).joined(separator: " "))
            return words.allSatisfy { all.contains($0) }
        }
    }

    /// Small letters without accents; the iPhone's curly apostrophe counts as the straight one in the texts.
    private static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{2019}", with: "'").folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
