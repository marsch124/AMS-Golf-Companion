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
        ChangeEntry(version: "0.7.2", date: "2 Jan 2027", new: [], changed: [], fixed: [
            "On a new device with a slow start of iCloud, the app now waits for iCloud's answer before it saves there. Before: after 45 seconds it could make a second data file beside the real one, and what stood in it could be missed. Your change is always kept on the device itself meanwhile.",
        ]),
        ChangeEntry(version: "0.7.1", date: "31 Dec 2026", new: [
            "Golf Companion has its own address, amsgolf://. AMS Walk Through opens it as a step, and a Shortcut can too.",
            "The app opens as you left it, or on the hole while a round is on. Nothing you typed is lost.",
        ], changed: [], fixed: []),
        ChangeEntry(version: "0.7", date: "27 Dec 2026", new: [
            "While a round is on, the app opens straight on the hole you are playing, on the iPhone or iPad you score on. Before, it opened on the first screen and you tapped \"Go on with your round\". It does so when it starts, and when you come back after a minute or more. The way back leads to the first screen.",
            "Go to any hole: on the card of a round you are playing, tap an open hole and it is played next. So you can begin an 18-hole round on hole 10, or go back to a hole you left out. After hole 18 the app goes on with hole 1. A played hole still opens to be changed.",
            "\"Ready for the round?\" on the first screen: one page that says, at home, what is still missing before you play. It looks at your handicap, the metres to the green, and each course: pars, indexes, course rating and slope, and holes that are not on the map. Each line has a button that takes you to the place to put it right.",
            "The metres to the green can be switched on there, so the iPhone asks for your position at home and not on the first tee.",
            "A round you forgot to finish: from the next day on, the first screen says \"Not finished: your round of …\" with the button \"Finish this round\". It asks first. You can also go on with it. A round without any score can be removed there.",
        ], changed: [
            "On the card of a round you are playing, a tap on an open hole goes to that hole. Before, it opened the page \"Change hole\".",
            "The hole to play next is the first open one after the hole saved last. Before, it was always the first open hole of the round, so a round begun on hole 10 pointed back to hole 1 on another device.",
        ], fixed: [
            "When a round was finished on another device, the hole screen stayed open here. It now shows \"Your round\", unless you typed something that is not saved yet.",
        ]),
        ChangeEntry(version: "0.6", date: "26 Dec 2026", new: [
            "A round can be played on a device that still needs an update. Before, once a newer version of the app had saved your data on another device, this one saved nothing: no scoring. Now the round is kept on this device, and it is joined with the rest after the update. Courses and the handicap still wait for the update.",
            "A score saved by mistake can be taken away: on the card, tap the hole, then \"Not played: take the score away\". It asks first. The hole counts as not played again, on all your devices.",
            "\"Start a round\" names the courses that cannot be played yet and says what is missing. Before, they were left out without a word.",
        ], changed: [
            "The line about iCloud without internet now says first that your changes are saved on this device.",
            "The position is no longer read the moment the app leaves the screen, which saves battery.",
            "How it works and Signs in this app name the new things: the second tap that does nothing, the eraser, and a round played before an update.",
        ], fixed: [
            "A double tap on \"Next hole\" saved two holes: the second at par, without a stroke played. On the last hole but one it even finished the round. A tap within a second after a new hole appears now does nothing.",
            "\"Picked up\" tapped by mistake lost the strokes you had counted. A second tap now brings strokes and putts back.",
            "The distance to the green could stay on \"Finding where you stand…\" or \"About\" while you stood still, because the iPhone kept its better position until you walked. It is now taken at once.",
            "The iPhone could stop reading the position by itself while you waited on a tee. It no longer does.",
            "One failed reading (under trees) took the metres away at once. The last good position now stays for up to 30 seconds.",
            "A quick double tap on \"Go on with your round\" opened the hole screen twice, and the app could then open on the wrong hole.",
            "\"Start round\" did nothing when a round had begun on another device in the meantime. It now says so.",
            "When a round gets its strokes only after it began, an index or a length that had been missing now also shows on its holes.",
        ]),
        ChangeEntry(version: "0.5", date: "26 Dec 2026", new: [
            "Holes on the map by themselves: a course you take from the internet now gets its tees, greens and bends from OpenStreetMap, where the course is drawn there. The page says, for example, \"From OpenStreetMap: 18 of 18 holes placed.\" No tapping 18 holes — but look at them once on \"Place the holes\": a map drawn by many hands can be wrong.",
            "For a course you already have: \"Place the holes on the map\" has the new button \"Fetch the holes from OpenStreetMap\". Move the picture onto the course first (Find does it by the course's name), then tap the button. Look at the holes, then Save.",
            "A hole you placed yourself stays where it is: only holes that are not on the map yet are placed. A hole placed by hand gets the edge of its green, when its green lies on the one drawn there.",
            "A neighbouring course is kept out: the holes on the map must fit the course's card, and a hole that clearly belongs to the course beside is not taken for a hole of yours that is not drawn. When the pars do not fit, or two courses lie side by side and the map has too few pars to tell them apart, nothing is placed and the page says why.",
            "Save pressed while the app still looks for the holes asks first: \"Save now\" or \"Wait\".",
            "Not every course is drawn on OpenStreetMap. When yours is not, the page says so, and its holes are tapped as before.",
            "Only the course's place, to about a hundred metres, is sent to OpenStreetMap's service — never where you stand, no round, no handicap. It needs no key and no account. The course page names \"OpenStreetMap contributors\" for the places.",
            "Metres to the front and back of the green: where OpenStreetMap has the green's edge, the hole's picture reads, for example, \"Front 139 · Middle 148 · Back 157 m\", and the edge is drawn as a thin white ring. Front is the edge nearest to you on your line to the middle of the green; back is the far edge on that line.",
            "Without a known edge, or while your position is rough, the picture gives the metres to the middle, as before. A green you move by hand loses its edge, because the edge no longer belongs to it.",
            "The club's page one tap away: a course has the new field \"Club's web page\". The course search fills it when it knows the club's page (it does for some clubs, not all). You can also type or paste any address — the page with the club's scorecard, for example. The course page then has the button \"The club's page\", which opens it in your browser.",
            "Right strokes on nine holes: on an 18-hole course each tee has four new fields — rating and slope of holes 1–9, and rating and slope of holes 10–18 — typed from the club's slope table for nine holes. With them a round of nine holes gets its strokes as the handicap rules count them; without them it gets half of the 18-hole figure, as before.",
            "When the course search has the rating of each nine, it fills those fields. It has them for few courses; the club's table is the sure place.",
            "Check a course against the internet: \"Change this course\" has the new button \"Check against the internet\". Tap the course in the list. The page \"What differs\" shows every difference on one line with a switch: a par, an index, a tee's rating and slope, its metres, a tee you do not have, the club's page.",
            "What fills a gap is switched on from the start; what would replace a number of yours is off. \"Take 2 changes\" puts what is switched on into the course's page. Nothing is saved until you press Save there; Cancel throws it away. Rounds already played keep their own card.",
            "A course you took something from is remembered: the next check fetches it at once and costs one of the day's 35 questions instead of two. A look that takes nothing is not remembered.",
            "How it works has a new part, \"Courses and the internet\". Signs in this app has two new signs — the arrow down into a box (fetches the holes from OpenStreetMap) and the thin white ring (the edge of a green) — and the arrow head, the globe and the compass say what they now also stand for.",
        ], changed: [
            "The distance on a hole's picture has three figures where the green's edge is known. The middle one is the figure it always had.",
            "The course page lists the rating and slope of each nine under the tees, for the tees that have them.",
            "\"Place the holes\" opens at the course's place when the course service named it.",
            "The course search no longer leaves out the ratings of each nine, as 0.4 did: the page now has fields that show them.",
            "The app's data has a new form for what 0.5 added (the green's edge, the club's page, the course's place). Update the app on every device: once one of these is saved, a device still on 0.4 shows your data but changes nothing until it is updated, and says so. Opening 0.5 alone does not shut a 0.4 device out.",
            "On \"Place the holes\", Cancel now asks about \"what you changed on this page\", because holes can also come from OpenStreetMap.",
        ], fixed: []),
        ChangeEntry(version: "0.4", date: "26 Dec 2026", new: [
            "A new course from the internet: in Courses, \"Add a course\" now has \"Find the course on the internet\". Type the club's name (one word is enough), tap Search, and tap your course in the list.",
            "The course found shows its tees with course rating, slope and metres. When the service has men's and ladies' tees, you choose which list to take.",
            "\"Use this course\" fills the page with the name, the place, every tee and every hole with par, index and metres. One line says how much came in, what is missing, and when it replaced numbers already on the page. Nothing is saved until you press Save; Cancel throws it away.",
            "Lengths the service has only in yards are turned into metres. A number that cannot be right (a par of 9, a slope of 0) is left empty, never taken.",
            "When two tees give a hole another par or index, the first tee's are taken, and the line names the holes: check those against the card.",
            "Only numbers you can see on the page come in. The service's own ratings of each nine are not taken; nine holes get half of the 18-hole figure, as before.",
            "The service does not have every course. When yours is missing, the page says so, and the course is typed or read from the card's photo as before.",
            "The courses come from the free service golfcourseapi.com. Only the words you type, the course you tap and the key of the search are sent there — no round, no handicap, no position.",
            "Settings has a new row \"Course search\": it says whether the key of the search is saved, and opens a page to paste a key, get a free one, or remove it. The key is kept in the app's iCloud folder, so one device is enough.",
            "When the search does not work, the page says why, at the top, with the red triangle (no internet: the crossed-out waves): no answer, the key not accepted, too much found, or today's 35 questions used up. Each search is one question, and each course opened is one.",
            "A key set on another device comes by itself through iCloud. Until it is there, the search says so and has \"Look again\".",
            "How it works: the part Courses names the search. Signs in this app names the globe; the compass now stands for any page that opens in your browser; the red triangle and the crossed-out waves also stand for a search that failed.",
        ], changed: [
            "The editor of a new course has two buttons under the name instead of one: \"Find the course on the internet\" and \"Read the card from a photo\".",
            "Settings has a new orange heading \"Courses\" above iCloud.",
            "An empty Courses page now reads \"No course yet. Add the first one: find it on the internet, or use its scorecard.\"",
        ], fixed: []),
        ChangeEntry(version: "0.3", date: "26 Dec 2026", new: [
            "The hole's picture: under the numbers on the hole screen is Apple's satellite picture of the hole, tee on the left, green on the right, with a white line from tee to green that follows the bends.",
            "A tap on the picture shows the hole over the whole screen, tee at the bottom. There you can move and pinch it; \"Whole hole\" puts it back.",
            "Distance to the green (iPhone and iPad): tap \"Show my distance\" on the picture once. The iPhone asks whether the app may know where you are; after that the picture shows a blue dot where you stand and, for example, \"148 m to the middle of the green\". It reads \"About\" when the position is rough, \"Finding where you stand…\" while it is too rough to use, and \"You are not at this hole\" from far away.",
            "Without internet the picture says \"No internet\": it may stay empty. The line and the metres still work.",
            "Your position is read only while a hole's picture is on the screen. It is not kept and not sent anywhere. \"Hide my distance\" on the big picture switches it off again.",
            "Place the holes: a course page has \"Place the holes on the map\". On the satellite picture you tap the middle of the tee, then the middle of the green, then any bend, hole by hole. \"Find\" moves the picture to the course by its name. Undo takes the last tap back. Cancel and Save; Cancel asks first when you have tapped something.",
            "A hole that is not on the map yet says so on the hole screen, with the button \"Place the holes\".",
            "Hole places can also come in from a file in the app's iCloud folder, for a course that is already there. A hole you placed yourself is never changed by a file. Places that come from OpenStreetMap say so under the big picture and on the course page.",
            "Picked up: one tap at the top of the Strokes card when you stop playing a hole. It writes the strokes that give no points (par + 2 + the strokes you get on the hole), shows \"Picked up: counts as 7\", and counts no putts. Minus, plus or a second tap take it back. The card says \"picked up\" under the hole's number.",
            "A note for each hole: where to aim, which club, what to keep away from. It is kept with the course and shows at the top of the hole screen every time you play that hole. \"Add a note for this hole\" writes one; a tap on the note changes it; an empty box removes it.",
            "Lock Screen card (iPhone and iPad): while you play, a card on the Lock Screen shows the hole, its par, your strokes and the points, with a minus and a plus that change the strokes without opening the app. On an iPhone with a Dynamic Island the hole and the strokes show there too.",
            "A tap on the card opens the app on that hole. The hole is still saved with \"Next hole\" in the app: the card never saves a hole, it shows for a round of today, and it goes when the round is finished or removed.",
            "Settings has a new switch \"Lock Screen card\". It is on at first; off takes the card away at once.",
            "\"Finish the round now\" first saves the strokes typed for the hole in play that are not saved yet, also those counted on the Lock Screen card. Its question names that hole.",
            "A new course from a photo of its scorecard: in the course editor, \"Read the card from a photo\" takes a photo (iPhone, iPad) or opens one, and fills par, index and metres. One line says how much came in; what could not be read stays empty. Nothing is saved until you press Save. The photo is read on the device and not kept.",
            "It reads cards with the holes across or down, in English and Swedish, and says so when a sum on the card does not agree with the numbers read.",
            "Rules help: five more situations, 17 in all — ball hits the flag, a person or a bag; on a wrong green; club hits the ball twice; on the tee; whose turn is it.",
            "Rules help has a search field: it leaves only the situations that hold every word you type, and says so when there is none.",
            "How it works has two new parts, \"The hole's picture\" and \"On the Lock Screen\". Signs in this app names the raised hand, the white line, the arrow head with the blue dot, the note, the phone with a lock, the pin, the orange dot with a number, the white dot in an orange ring, the page in a frame and the crossed-out waves.",
        ], changed: [
            "The hole screen: the room under the round's line, empty before, now holds the hole's picture. \"Picked up\" sits at the top right of the Strokes card, so the word Strokes moved to the left.",
            "The course page has a new block \"On the map\" that says how many holes are placed.",
            "On the Mac the app may now load map pictures from the internet and read a picture file you choose.",
            "This device's own copy of your data can now be opened while the iPhone is locked (after its first unlock), so a tap on the Lock Screen card finds your round.",
            "Your data file has a new form (2) for the hole places, the hole notes and \"picked up\". A device still on 0.2 says \"needs update\" and saves nothing until it is updated — update all your devices.",
        ], fixed: []),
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
