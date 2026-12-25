# AMS Golf Companion — written specification

Version 0.1 (2) · 26 Dec 2026 · iPhone, iPad and Mac (one app, iOS 26 / macOS 26 or later).
The truth is the code; this document says in words what the code does. All examples are invented.

## 1. What the app is

A scorecard on the iPhone while you play, and a place to look at your rounds afterwards on the iPad and the Mac.
It replaces round notes written by hand after every round.

The name is **AMS Golf Companion** — in the app, in TestFlight and on the Mac. Under the icon on iPhone and iPad it
reads **Golf Companion**: the whole name is too long for that place, and the iPhone would drop its spaces and cut
it ("AMSGolfComp…").

Three screens carry the app:

1. **The hole** (green) — one hole at a time while you play.
2. **The card** (blue) — every hole of the round in one list.
3. **Your round** (violet) — the round against your handicap.

Around them: the first screen, Start a round, Courses (orange), Settings with your handicap (plum), How it works,
What's new.

Not in 0.1: reading rounds from Garmin; adding a course from the internet or from a photo of its scorecard; views
over several rounds (putts over time, per course, the year).

## 2. Colours and signs

| Colour | Means |
|---|---|
| Green | Playing: Start a round, the hole screen, Next hole |
| Blue | The card |
| Violet | Your round against your handicap |
| Orange | Courses |
| Plum | Your handicap |
| Gold star | Stableford points |
| Grey-blue | iCloud, saving, rounds brought in from notes; How it works and What's new |
| Red | Alarm only: something could not be saved or read |

On Your round the tiles for strokes, putts and fairways are green (they are what you played) and the points tile
is gold. In What's new the words New, Changed and Fixed are all grey-blue, so green, orange and blue keep their one
meaning. The buttons that save a form carry their own part's icon (Save handicap: the handicap card; Save course:
the map), never a tick and never a tray.

No teal anywhere. Icons inside the app are Apple's SF Symbols; the app icon is hand-drawn (a white flag in its hole
with a ball, on calm green; opaque).

"Signs in this app" (How it works) lists every mark: minus and plus (one fewer, one more), the gold star (points),
the green plus in a circle (strokes you get on this hole), the three fairway marks (arrow up-left = left, tick = hit,
arrow up-right = right), the six colours, the tray with an arrow (a round brought in from notes), the grey cloud
(a line about iCloud), the red triangle (alarm). The tick means "fairway hit" and nothing else: a chosen button is
shown by full colour, never by a tick.

Layout: 8 points at the edges, 6 between cards; Apple's standard text sizes; every row starts with a 30–40 point
icon in a full-colour square; main buttons are full colour and full width; choices side by side have equal size.

## 3. The first screen

From top to bottom:

- Lines about saving, only when there is something to say (section 11).
- A note of what came in from a "Bring in" file, with **Close** (section 10).
- **Ready to play** with the main button **Start a round** — or, when a round is in progress, **Round in progress**
  with the course, tee, number of holes, the running line ("After 4 holes: 19 strokes · 8 points") and the main
  button **Go on with your round — hole N**. Only one round can be in progress.
  The hole named is the hole the hole screen is on (kept on this device), else the first hole not played yet —
  the same hole the tap opens.
  With no course at all: **Add a course**, which opens the course editor at once. With a course typed half-way
  (a par or a tee still missing): **Finish your course**, which opens the list of courses, so it is finished and
  not typed a second time.
- **Handicap** row: the value in force today, the day it was read in Min Golf, and — when that day is more than 30
  days ago — "look in Min Golf and type today's". A tap opens the handicap sheet.
- Two equal buttons: **Courses** and **Settings**.
- **Rounds (N)**: every round, the newest first. Each row: course, day, tee, holes, strokes, points, and "N better /
  worse than your handicap". The round in progress shows its length ("9 holes") and "In progress · 4 of 9 holes", so
  it never reads as a shorter round than the card above it. A tap opens Your round (or the hole screen for the round in
  progress).

## 4. Start a round

A sheet with **Cancel** and **Start** (Escape cancels on the Mac). Everything is picked, nothing typed:

- **Course**: every course that can be played (each hole has its par, at least one tee).
- **Tee**: the tees of the course.
- **Holes**: on an 18-hole course "Holes 1–9", "Holes 10–18" or "18 holes"; on a 9-hole course "9 holes".
- A line that says what the handicap gives: "You get 9 strokes — Handicap 18.4 on these 9 holes" ("You get no
  strokes" when the handicap works out at zero or below), or "No strokes on this round" with the reason and what
  to do.

It opens with the course and tee of the last round. **Start round** makes the round, writes it at once and opens
the hole screen.

The round keeps its own copy of the card (par, index, length and strokes received for every hole), the handicap
used and the playing handicap. Changing the course later never changes a round already played.

## 5. The hole screen

- Header: the hole number; "Par 4 · Index 5 · 339 m"; course, tee, "hole 3 of 9"; and "You get 1 stroke on this
  hole" (green plus) / "You get no stroke on this hole" / the reason why the round has no strokes.
- **Strokes**: a big number that starts at par, with a large minus and plus. Range 1–15. Under it the golfer's word
  for the hole against par (Birdie, Par, Bogey, Double bogey …). Beside it the gold star with the Stableford points
  for the hole, worked out at once. Without strokes on the round there is no star.
- **Putts**: minus and plus; start at 2; never more than strokes − 1.
- **Fairway**: Left · Hit · Right, three equal buttons, where the tee shot ended. Not asked on a par 3. A second tap
  on the chosen one takes it away again (nothing is counted for that hole).
- The running line of the round so far.
- The main button **Next hole** saves the hole and shows the next hole not played yet. On the last hole it reads
  **Finish round**: it saves the hole, finishes the round and shows Your round.
- **Card** (top right, the word) opens the card. A hole whose numbers on this screen differ from what is saved
  for it (or from its starting numbers) is saved first, so the card shows it; a hole only looked at — or changed
  and put back, a slip of the finger — stays as it was ("not played", or what was saved for it). The hole screen
  stays on its hole: back from the card it shows what is saved for that hole.
- **Next hole** on a hole that is already saved and was not changed here just moves on, without saving it a
  second time (a new time stamp could win over a correction made on another device a moment ago).
- Numbers typed by hand and not saved yet come first on this screen. A screen that was only looked at follows
  what is saved — also when another device saves that hole meanwhile — and never writes its own figures over it.

What is on the screen before "Next hole" is pressed is kept on this device at every change — and which hole that
is, so the app opens on it again. Closing the app in the
middle of a hole — or the phone running out of battery — loses nothing: the app opens on that hole with those
numbers. Every saved hole is written to this device's own file before "Next hole" returns, and sent to iCloud in
the background, also later when there was no internet on the course.

## 6. The card

- Header: course, day, tee, holes, "You get N strokes on this round" ("You get 0 strokes…" when the handicap
  works out at zero: points are still counted) or "No strokes on this round, so no points".
- "Tap a hole to change it."
- A table: Hole · Par · Strokes · Points · Putts. Holes not played show "–". On 18 holes an **Out** row after hole 9
  and an **In** row after hole 18; always a **Total** row. While some holes of a row are still open, the row shows
  the par of the holes played so far beside the strokes of those holes (like beside like) and says **so far** under
  its name (on a round finished early: "7 holes"); with every hole played — or none — the full par.
- A tap on a hole opens "Change hole N": the same strokes, putts and fairway as on the hole screen, with **Cancel**
  and **Save**. This works for finished rounds too.
- For the round in progress: **Go on with hole N** (N is the hole the hole screen is on), **Finish the round now**
  (after the first hole; asks first; holes not played can still be typed later from the card) and **Remove this
  round** (asks first) — so a round started by mistake, with the wrong course or tee, can be taken away again.

## 7. Your round

- Header: course, day, tee, holes played.
- The violet line: **"3 better than your handicap"**, **"5 worse than your handicap"** or **"Right on your
  handicap"**, with "21 points on 9 holes. Playing to your handicap is 18."
- Tiles: **Strokes** (with "+6 to par"), **Points**, **Putts** (with putts a hole), **Fairways hit** ("4 of 7").
- **Note**: who you played with, the weather. "Add a note" / "Change" opens a box where Enter makes a new line, with
  Cancel and Save.
- **Card** opens the card. On a wide screen (iPad sideways, Mac) the card stands beside the round instead.
- **Remove this round** asks first; the round is removed on all devices.
- A round without strokes shows why, and — once a handicap and a rating exist — **Count it with handicap N**, which
  gives the strokes afterwards; what was played stays.
- A round brought in from notes shows its totals only (strokes, points, the violet line) and says so.

## 8. The golf rules the app uses

- **Course handicap, 18 holes** = handicap index × slope ÷ 113 + (course rating − par), rounded to the whole number
  (a half goes up). Example: 18.4 × 128 ÷ 113 + (70.1 − 72) = 18.94 → 19.
- **Nine holes**: when the tee has its own nine-hole rating, half the index × the nine's slope ÷ 113 + (the nine's
  rating − the nine's par). Otherwise half of the unrounded 18-hole figure (18.94 ÷ 2 = 9.47 → 9). On an 18-hole
  course 0.1 cannot type a nine-hole rating; none of the three first courses publishes one.
- **A 9-hole course** takes its rating as the club's table gives it. A rating under one and a half times the
  nine's par is the rating of the nine itself (34.2 against par 35): then half the index × slope ÷ 113 + (rating −
  par of the nine). Anything above is the rating for two rounds (68.4 against par 70): then half of the 18-hole
  figure. Example, index 18.4, slope 119: 9.2 × 119 ÷ 113 + (34.2 − 35) = 8.89 → 9 either way. The rule also holds
  on a short course (par 27: 26.1 is the nine's, 49.2 is for two rounds).
- **Strokes per hole**: the round's strokes are spread over the holes played — each hole gets the whole part
  (strokes ÷ holes), and the rest goes to the hardest holes, ranked by index among the holes played. Example: 10
  strokes on nine holes = one on every hole and a second on the hardest.
  *This differs from the first sketch ("spread the 18-hole figure by index over the nine played"): the rule above is
  how the World Handicap System does it, and it gives 9 or 10 strokes on a nine instead of sometimes 8 or 11.*
- The allowance is 100 %. A handicap that works out below zero gives no strokes in 0.1: the round then has 0
  strokes ("You get no strokes"), never a minus figure.
- **Stableford points on a hole** = 2 + par + strokes received − strokes, never below 0.
- **Against the handicap** = points − 2 × holes played. Nine holes: 18 points is playing to the handicap; eighteen: 36.
- **Fairways hit** counts only holes with par 4 or more where Left, Hit or Right was chosen.
- **No strokes**: with no handicap typed, a tee without course rating and slope, or a course where not every hole
  has its own index, the round gets no strokes. Strokes then count against par only, the screen says why, and there
  are no points and no violet line.
- The handicap a round uses is the newest value read on or before the round's day. When the first value was only
  read after that day, that first value counts.
- **Finished stays finished.** When two devices hold the same round and one has finished it, the round is finished
  on both, also when the other device saves a hole afterwards (that hole's newest save still counts).

## 9. Your handicap

Typed from Min Golf: Settings → **Type your handicap** (or the row on the first screen). Two wheels (whole number
0–54 and tenth) and the day it was read, with Cancel and Save. One value per day; typing again for the same day
replaces it. Every value typed is listed in Settings with **Remove**. The app never works out a handicap of its
own and never shows a second handicap figure.

More than 30 days after the day it was read, the first screen and Settings ask to look in Min Golf again.

A round in progress that got no strokes at its start (no handicap yet, or the course had no rating or indexes)
takes them at once when the handicap is typed or the course is completed while the round is played — on this
device, or on another one as soon as the shared file is read; what was played stays. A round that already has its
strokes keeps them. While a round has no strokes, the reason shown is worked out as things are now (after the
handicap is typed, a tee without rating says so, not "No handicap typed yet"). At 54, the highest handicap, the
tenth stays 0.

## 10. Courses, and bringing older rounds in

**Courses** lists every course (name, place, holes, par, tees) and says when one cannot be played yet. A course page
shows the tees (course rating, slope, metres) and every hole (par, index, metres for the tee chosen).
**Add a course** / **Change this course** opens the editor with Cancel and Save: name, place, 9 or 18 holes; tees
(name typed or picked from White, Yellow, Blue, Red, Orange; course rating; slope); every hole with par (3–6,
picked), index (picked) and metres for the tee chosen. A course can be saved half done and finished later. Save
first leaves the field that is being typed in, so the last number typed is saved too.
**Remove this course** asks first; rounds played there stay, with their own card.

Lengths are metres.

**Bring in.** A file named `Bring in.json` in the app's iCloud folder (iCloud Drive → AMS Golf Companion) is read
once: its courses, rounds and handicap values are merged in, and the file is renamed `Brought in <day>.json`. It is
never deleted. Every record keeps the id and the moment the file gives it, so bringing the same file in twice — or
on two devices — is the same as once, and anything changed in the app afterwards stays. Entries that cannot be read
are skipped and counted; a course whose holes cannot be read keeps its holes empty (nothing is guessed). A file
that is not of this kind is renamed `Could not be brought in <moment>.json`; a file made for a newer version stays
where it is and the first screen says so. The format is described at the top of `Core/Sources/GolfCore/BringIn.swift`.
Rounds brought in have their totals only.

## 11. Where the data lives, and how it is kept safe

One file, `golf.json`, in the Documents folder of the app's iCloud container, shared by all devices and merged
record by record (the newest change of each course, round and handicap value wins; of a round, the newest save of
**each hole** wins, so a hole scored on the iPhone is never lost to a change made on the iPad). Removed records
leave a mark, so a removal reaches every device. The newest change wins here too: a round removed on the Mac comes
back if a hole of it is saved on the iPhone *after* the removal (the iPhone had no signal and went on playing).

The folder shows in iCloud Drive and in Files as **AMS Golf Companion**.

Each device also keeps its own full copy outside iCloud, read first at every start and written at every save: the
app opens at once and works without internet. Should that copy ever be unreadable, it is set aside under the name
"Could not be read …", never written over, and the first screen says so in red until the app is started again.

Protections (the same as in the other AMS apps):

1. A device with nothing on it never writes an empty file over the real one.
2. A file that exists in iCloud but is not on the device yet is waited for, never replaced.
3. A damaged file is kept untouched under Safety copies; you decide what happens.
4. A file saved by a newer version of the app is never written by an older one ("Update this device first"). A
   change tried on the older device is answered with the alert "Not saved", shown on the very page with Save:
   that page (course, handicap, hole, note, start a round) stays open with everything typed, "Next hole" stays on
   its hole with its numbers, and nothing is removed or finished. The card can still be opened to look at.
   On the Mac the app has one window (no "New Window").
5. When two devices write at the same moment, iCloud's set-aside copy is merged in.
6. After a change of iCloud account the old device copy is set aside, never merged into the new account.
7. A safety copy is made each day the app saves (60 kept, each read back before it counts). Settings → Safety
   copies can make one now or put one back; a copy of "now" is kept first.

Nothing at the start or in everyday use waits for iCloud on the screen: all iCloud work runs in the background.

Lines the first screen can show: iCloud has not answered yet; waiting for iCloud; the shared file could not be
read; a newer version saved your data; saved on this device only (iCloud Drive off); this device changed iCloud
account; N entries could not be read; changes are waiting to be sent; not saved to iCloud (red); could not save on
this device (red).

## 12. Settings

Your handicap; every value typed; iCloud (state, last read, **Sync now**); Safety copies; How it works (each part
in a few one-sentence lines, then Signs in this app — pictures follow in a later version); What's new (every
version, newest first); the version ("AMS Golf Companion 0.1 (2)"; build 1 was never sent out).

## 13. Known limits of 0.1

- A 9-hole course is played once round (no second round of the same nine as an 18).
- A nine-hole rating of a tee cannot be typed; nine holes use half of the 18-hole figure.
- Handicaps better than 0 ("plus" handicaps) cannot be typed.
- One round in progress at a time; a round cannot be started for a day in the past.
- Rounds brought in from notes have no holes and cannot get them. A round in a "Bring in" file whose course is not
  in the same file comes in as "Unknown course".
- Every save writes the whole file; with several hundred full rounds a save may be felt as a short pause.
- "Put back" of a safety copy removes what the copy does not hold, also a round another device is still playing.
  A round that was finished after the copy was made stays finished (finished never turns back), with the holes of
  the copy.
- Running as the iPhone edition on a Mac is possible but not meant; the first screen says so.

## 14. For tests and pictures

Launch arguments: `-demo` (invented data in a temporary folder, never iCloud), `-uiTesting` (empty), `-empty`,
`-noRound`, `-noHandicap`, `-oldHandicap`, `-broughtIn`, `-look dark|light`, `-open hole|card|round|round18|old|
courses|course|settings|guide|whatsnew|copies`, `-sheet start|handicap|editor|note|edit`, `-testHome <name>`. A value can also be joined with a colon
(`-open:hole`, `-look:dark`): on the Mac it must be, because a bare word after an argument is taken for a file to
open and the app then shows no window. Mac pictures: `Tools/mac-pictures.sh <built .app> <out-folder>` (a copy
built under its own name, without the sandbox; the pages open by themselves behind the other windows).
Rule tests: `swift test --package-path Core`. A real "Bring in" file is checked with
`BRING_IN_FILE=<path> swift test --package-path Core --filter BringInTests`.
