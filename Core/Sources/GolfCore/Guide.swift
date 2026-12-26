import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.
// 0.1 has words and signs only; pictures of the real screens follow (they are paused for every app until 31 Dec 2026).

public enum Guide {
    public static let appVersion = "0.2"

    /// One mark or colour with its meaning in a few plain words.
    public struct Sign: Sendable, Equatable, Identifiable {
        public let id: String
        public let symbol: String
        public let hex: String
        public let name: String
        public let meaning: String
        public init(id: String, symbol: String, hex: String, name: String, meaning: String) {
            self.id = id; self.symbol = symbol; self.hex = hex; self.name = name; self.meaning = meaning
        }
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        public let hex: String
        public let lines: [String]
    }

    /// The colours of the parts (day). The app's Theme uses the same values.
    public enum Hex {
        public static let play = "1F9D55"
        public static let card = "2563EB"
        public static let round = "7C3AED"
        public static let courses = "E07A10"
        public static let handicap = "BF2E9C"
        public static let rules = "8A5326"
        public static let points = "D9A400"
        public static let storage = "5B6B7F"
        public static let alarm = "D92D20"
    }

    public static let parts: [Part] = [
        Part(id: "home", title: "Start", symbol: "figure.golf", hex: Hex.play, lines: [
            "\"Start a round\" asks for the course, the tee, and 9 or 18 holes.",
            "It shows your handicap and how many strokes you get before you start.",
            "A round you have not finished shows as \"Go on with your round\".",
            "Below are all your rounds, the newest first; tap one to open it.",
        ]),
        Part(id: "hole", title: "The hole", symbol: "flag.fill", hex: Hex.play, lines: [
            "The strokes number starts at par; minus and plus change it.",
            "The star beside it shows your Stableford points for the hole.",
            "Putts start at 2; change them with minus and plus.",
            "Fairway asks where your tee shot ended; a par 3 has no fairway, so it is not asked there.",
            "\"Next hole\" saves the hole and moves on.",
        ]),
        Part(id: "card", title: "The card", symbol: "list.number", hex: Hex.card, lines: [
            "Every hole in one list: par, strokes, points and putts.",
            "The last rows are the totals; while you play they say \"so far\" and count the holes played.",
            "Tap a hole to change it.",
            "Opening the card saves the hole when you changed its numbers; a hole only looked at stays open.",
            "A round started by mistake is removed here with \"Remove this round\".",
        ]),
        Part(id: "round", title: "Your round", symbol: "chart.bar.fill", hex: Hex.round, lines: [
            "Strokes and points of the round, with putts and fairways hit.",
            "The violet line says how many points better or worse than your handicap you played.",
            "Playing to your handicap is 2 points a hole: 18 on nine holes, 36 on eighteen.",
            "Older rounds brought in from your notes show their totals only.",
        ]),
        Part(id: "rules", title: "Rules help", symbol: "questionmark.circle.fill", hex: Hex.rules, lines: [
            "Rules help says what to do in twelve situations, each in three or four plain lines.",
            "Open it on the first screen, or with \"Rules\" at the top of the hole screen while you play.",
            "The numbers you typed on the hole stay as they are.",
            "Each situation says what it costs; the button under it opens the official rule.",
            "It is a reminder, not the rule book: the club's local rules come first.",
        ]),
        Part(id: "courses", title: "Courses", symbol: "map.fill", hex: Hex.courses, lines: [
            "Each course has its tees with course rating and slope, and every hole with par, index and length.",
            "\"Add a course\" lets you type a new one from its scorecard.",
            "Strokes are given only when the tee has a rating and every hole has its own index.",
            "A 9-hole course takes the rating of its nine or of two rounds, as the club's table gives it.",
            "A course can be played once every hole has its par; until then the first screen says \"Finish your course\".",
        ]),
        Part(id: "handicap", title: "Your handicap", symbol: "person.text.rectangle.fill", hex: Hex.handicap, lines: [
            "You type your handicap from Min Golf in Settings, with the day you read it.",
            "A round uses the handicap that was in force on its day.",
            "After 30 days the app asks you to look in Min Golf again.",
            "Without a handicap you get no strokes, and your strokes count against par only.",
            "Typed during a round, it gives that round its strokes at once, if the tee has its rating.",
        ]),
        Part(id: "data", title: "Your data", symbol: "icloud.fill", hex: Hex.storage, lines: [
            "Everything is kept in iCloud and shows on your iPhone, iPad and Mac.",
            "Every hole is saved on the iPhone at once, also without internet.",
            "A safety copy is made each day you use the app; Settings can put one back.",
            "The app's folder shows in iCloud Drive and in Files as AMS Golf Companion.",
        ]),
    ]

    public static let signs: [Sign] = [
        Sign(id: "minus-plus", symbol: "plusminus", hex: Hex.play, name: "Minus and plus", meaning: "One fewer, one more: strokes or putts."),
        Sign(id: "star", symbol: "star.fill", hex: Hex.points, name: "Gold star", meaning: "Stableford points."),
        Sign(id: "received", symbol: "plus.circle.fill", hex: Hex.play, name: "Green plus in a circle", meaning: "Strokes you get on this hole from your handicap."),
        Sign(id: "fairway-left", symbol: "arrow.up.left", hex: Hex.play, name: "Arrow up and left", meaning: "Your tee shot ended left of the fairway."),
        Sign(id: "fairway-hit", symbol: "checkmark", hex: Hex.play, name: "Tick", meaning: "Your tee shot ended on the fairway."),
        Sign(id: "fairway-right", symbol: "arrow.up.right", hex: Hex.play, name: "Arrow up and right", meaning: "Your tee shot ended right of the fairway."),
        Sign(id: "green", symbol: "figure.golf", hex: Hex.play, name: "Green", meaning: "Playing: starting a round, the hole screen, Next hole."),
        Sign(id: "blue", symbol: "list.number", hex: Hex.card, name: "Blue", meaning: "The card."),
        Sign(id: "violet", symbol: "chart.bar.fill", hex: Hex.round, name: "Violet", meaning: "Your round against your handicap."),
        Sign(id: "orange", symbol: "map.fill", hex: Hex.courses, name: "Orange", meaning: "Courses."),
        Sign(id: "plum", symbol: "person.text.rectangle.fill", hex: Hex.handicap, name: "Plum", meaning: "Your handicap."),
        Sign(id: "brown", symbol: "questionmark.circle.fill", hex: Hex.rules, name: "Brown", meaning: "Rules help."),
        Sign(id: "web", symbol: "safari.fill", hex: Hex.rules, name: "Compass", meaning: "Opens the official rule in your browser."),
        Sign(id: "notes", symbol: "tray.and.arrow.down.fill", hex: Hex.storage, name: "Tray with an arrow", meaning: "A round brought in from your notes: totals only."),
        Sign(id: "cloud", symbol: "icloud.fill", hex: Hex.storage, name: "Grey cloud", meaning: "A line about iCloud and saving."),
        Sign(id: "alarm", symbol: "exclamationmark.triangle.fill", hex: Hex.alarm, name: "Red triangle", meaning: "Something could not be saved or read."),
    ]
}
