import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.
// 0.1 has words and signs only; pictures of the real screens follow (they are paused for every app until 31 Dec 2026).

public enum Guide {
    public static let appVersion = "0.7.1"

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
            "Putts start at 2; fairway asks where your tee shot ended, but not on a par 3.",
            "\"Picked up\" is one tap for a hole you do not play out: it counts the strokes that give no points.",
            "\"Next hole\" saves the hole and moves on; a second tap right after it does nothing.",
        ]),
        Part(id: "picture", title: "The hole's picture", symbol: "location.fill", hex: Hex.play, lines: [
            "Under the numbers is a satellite picture of the hole, with a white line from tee to green.",
            "Tap it to see it bigger; there you can move and pinch it.",
            "\"Show my distance\" (iPhone, iPad): the metres to the green's middle; front and back where its edge is known.",
            "Your own note for the hole shows at the top every time you play it; tap it to change it.",
            "A hole that is not on the map yet says so; \"Place the holes\" puts it there.",
        ]),
        Part(id: "lock", title: "On the Lock Screen", symbol: "lock.iphone", hex: Hex.play, lines: [
            "On iPhone and iPad, a card on the Lock Screen shows the hole and your strokes while you play.",
            "Its minus and plus change the strokes without opening the app.",
            "A tap on the card opens the app; \"Next hole\" is pressed there.",
            "The card shows for a round of today; Settings on the iPhone or iPad can switch it off.",
        ]),
        Part(id: "card", title: "The card", symbol: "list.number", hex: Hex.card, lines: [
            "Every hole in one list: par, strokes, points and putts.",
            "The last rows are the totals; while you play they say \"so far\" and count the holes played.",
            "Tap a hole to change it, or to take its score away when it was saved by mistake.",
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
            "Rules help says what to do in 17 situations, each in three or four plain lines.",
            "The search field at the top finds a situation by any word in it.",
            "Open it on the first screen, or with \"Rules\" at the top of the hole screen while you play.",
            "Each situation says what it costs; the button under it opens the official rule.",
            "It is a reminder, not the rule book: the club's local rules come first.",
        ]),
        Part(id: "courses", title: "Courses", symbol: "map.fill", hex: Hex.courses, lines: [
            "Each course has its tees with course rating and slope, and every hole with par, index and length.",
            "\"Add a course\" finds it on the internet by name, reads its card from a photo, or lets you type it.",
            "Check what came in against the card; nothing is saved until you press Save.",
            "\"Place the holes on the map\": fetch them from OpenStreetMap, or tap each tee and green on the picture.",
            "Strokes need a tee with its rating and every hole with its own index; a round needs every hole's par.",
        ]),
        Part(id: "internet", title: "Courses and the internet", symbol: "globe", hex: Hex.courses, lines: [
            "A course found on the internet gets its holes on the map from OpenStreetMap, where it is drawn there.",
            "In \"Change this course\", \"Check against the internet\" shows what differs; you switch on what you take.",
            "\"The club's page\" opens the club's own web page, where its card and slope table are.",
            "Each tee can have the rating and slope of each nine: nine holes then get their exact strokes.",
            "Without them, a round of nine holes gets half of the 18-hole figure.",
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
            "A round can be played on a device that still needs an update; it is sent on after the update.",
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
        Sign(id: "picked-up", symbol: "hand.raised.fill", hex: Hex.play, name: "Raised hand", meaning: "Picked up: the hole was not played out and gives no points."),
        Sign(id: "eraser", symbol: "eraser.fill", hex: Hex.play, name: "Eraser", meaning: "Takes the score of a hole away: it counts as not played again."),
        Sign(id: "hole-line", symbol: "line.diagonal", hex: Hex.play, name: "White line", meaning: "On a hole's picture: the way from the tee to the green; the white dots are its two ends."),
        Sign(id: "green-edge", symbol: "circle", hex: Hex.play, name: "Thin white ring", meaning: "On a hole's picture: the edge of the green. Front and back are measured to it."),
        Sign(id: "where", symbol: "location.fill", hex: Hex.play, name: "Arrow head, and the blue dot", meaning: "Where you stand, and the metres from there to the green: to its middle, and to its front and back where its edge is known."),
        Sign(id: "note", symbol: "note.text", hex: Hex.play, name: "Lined note", meaning: "Your own note: for a hole, or for a round."),
        Sign(id: "lock-card", symbol: "lock.iphone", hex: Hex.play, name: "Phone with a lock", meaning: "The Lock Screen card on iPhone and iPad: the hole and your strokes while it is locked."),
        Sign(id: "green", symbol: "figure.golf", hex: Hex.play, name: "Green", meaning: "Playing: starting a round, the hole screen, Next hole."),
        Sign(id: "blue", symbol: "list.number", hex: Hex.card, name: "Blue", meaning: "The card."),
        Sign(id: "violet", symbol: "chart.bar.fill", hex: Hex.round, name: "Violet", meaning: "Your round against your handicap."),
        Sign(id: "orange", symbol: "map.fill", hex: Hex.courses, name: "Orange", meaning: "Courses."),
        Sign(id: "pin", symbol: "mappin.and.ellipse", hex: Hex.courses, name: "Pin", meaning: "A place: where a course is, and placing its holes on the map."),
        Sign(id: "placed", symbol: "7.circle.fill", hex: Hex.courses, name: "Orange dot with a number", meaning: "On \"Place the holes\": a hole that is already on the map."),
        Sign(id: "bend", symbol: "circle.circle", hex: Hex.courses, name: "White dot in an orange ring", meaning: "On \"Place the holes\": a bend of the hole you tapped."),
        Sign(id: "fetch", symbol: "square.and.arrow.down", hex: Hex.courses, name: "Arrow down into a box", meaning: "On \"Place the holes\": fetches the holes from OpenStreetMap."),
        Sign(id: "offline", symbol: "wifi.slash", hex: Hex.storage, name: "Crossed-out waves", meaning: "No internet: a hole's picture may stay empty and the course search cannot look; the line and the metres still work."),
        Sign(id: "read-card", symbol: "doc.viewfinder", hex: Hex.courses, name: "Page in a frame", meaning: "Reads a scorecard from a photo."),
        Sign(id: "find", symbol: "globe", hex: Hex.courses, name: "Globe", meaning: "The course search: finds a new course on the internet, or checks one you have against it; its key is in Settings."),
        Sign(id: "plum", symbol: "person.text.rectangle.fill", hex: Hex.handicap, name: "Plum", meaning: "Your handicap."),
        Sign(id: "brown", symbol: "questionmark.circle.fill", hex: Hex.rules, name: "Brown", meaning: "Rules help."),
        Sign(id: "web", symbol: "safari.fill", hex: Hex.rules, name: "Compass", meaning: "Opens a page in your browser: an official rule, the course service, or a club's own page."),
        Sign(id: "notes", symbol: "tray.and.arrow.down.fill", hex: Hex.storage, name: "Tray with an arrow", meaning: "A round brought in from your notes: totals only."),
        Sign(id: "cloud", symbol: "icloud.fill", hex: Hex.storage, name: "Grey cloud", meaning: "A line about iCloud and saving."),
        Sign(id: "alarm", symbol: "exclamationmark.triangle.fill", hex: Hex.alarm, name: "Red triangle", meaning: "Something could not be saved, read or fetched."),
    ]
}
