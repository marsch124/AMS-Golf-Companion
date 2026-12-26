import Foundation

// "What's new": every version, newest first. All words are plain English.

public struct ChangeEntry: Sendable, Equatable, Identifiable {
    public let version: String
    public let date: String
    public let new: [String]
    public let changed: [String]
    public let fixed: [String]
    public var id: String { version }
}

public enum ChangeLog {
    public static let entries: [ChangeEntry] = [
        ChangeEntry(version: "0.2", date: "26 Dec 2026", new: [
            "Rules help: what to do in twelve situations you meet on the course, each in three or four plain lines.",
            "The twelve: lost ball or out of bounds, provisional ball, water and penalty areas, unplayable ball, path or ground under repair or a puddle, plugged ball, ball moved, leaves and stones and rakes, in a bunker, on the green, wrong ball, and how to drop.",
            "Each situation says first what it costs: no penalty, a free drop, 1 or 2 penalty strokes.",
            "Under each one a button opens the official rule at randa.org in your browser. The words in the app are a reminder in plain words, not the rule book; the club's local rules come first.",
            "Open it with \"Rules help\" on the first screen, or with \"Rules\" at the top of the hole screen while you play. The numbers you typed on the hole stay as they are, and nothing is saved by looking.",
            "Rules help works without internet; only the button to the official rule needs it.",
            "Rules help has its own colour, brown. How it works has a part for it, and Signs in this app names the brown and the compass.",
        ], changed: [
            "The first screen has three buttons side by side instead of two: Courses, Rules help and Settings.",
            "The hole screen has two words at the top instead of one: Rules and Card.",
        ], fixed: []),
        ChangeEntry(version: "0.1", date: "26 Dec 2026", new: [
            "The first version. AMS Golf Companion is your scorecard on the iPhone while you play, and a place to look at your rounds afterwards on the iPad and the Mac.",
            "Start a round: pick the course, the tee, and 9 or 18 holes. On an 18-hole course you choose holes 1–9 or 10–18 for a nine.",
            "The hole screen: the hole with its par, index and length, and how many strokes you get on it. A big strokes number that starts at par, with a large minus and plus.",
            "Stableford points beside the strokes, worked out at once from your handicap.",
            "Putts with minus and plus; they start at 2.",
            "Fairway: Left, Hit or Right — asked on every hole except a par 3.",
            "\"Next hole\" saves the hole and moves on. On the last hole it reads \"Finish round\".",
            "A round you are in the middle of is kept when you close the app, also without internet. Home then shows \"Go on with your round\".",
            "The card: every hole in one list with par, strokes, points and putts, and the totals (\"so far\" while you play). Tap a hole to change it. A round started by mistake can be removed there.",
            "Your round: strokes, points, how many points better or worse than your handicap, putts, and fairways hit.",
            "Your handicap: you type it from Min Golf, with the day you read it. Earlier values are kept. The app never works out a handicap of its own.",
            "After 30 days the app asks you to look in Min Golf again.",
            "Without a handicap you get no strokes: your strokes count against par only, and the screen says why. Type your handicap during the round and the round gets its strokes at once, if the tee has its rating.",
            "Courses: every course with its tees, course rating, slope and all holes. Add a course by typing it, or change one. A 9-hole course takes the rating of its nine or of two rounds, as the club's table gives it.",
            "Your earlier courses and rounds come in once from a file in the app's iCloud folder. Those older rounds have their totals only, no holes.",
            "Your data is kept in iCloud and shows on your iPhone, iPad and Mac. A safety copy is made every day you use the app. The app's folder shows in iCloud Drive and in Files.",
            "Under the icon on iPhone and iPad the app reads \"Golf Companion\": the whole name does not fit there.",
            "Settings has How it works, with Signs in this app, and What's new.",
        ], changed: [], fixed: []),
    ]
    public static var newest: ChangeEntry { entries[0] }
}
