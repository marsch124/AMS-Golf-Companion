# AMS Golf Companion — written specification

Version 0.7.2 (10) · 2 Jan 2027 · iPhone, iPad and Mac (one app, iOS 26 / macOS 26 or later).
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

Around them: the first screen, Start a round, Courses (orange), Rules help (brown, 0.2 — section 15),
Settings with your handicap (plum), How it works, What's new.

New in 0.3: the hole's picture and the distance to the green (section 16), Place the holes (17), "Picked up" and a
note for each hole (18), a new course from a photo of its scorecard (19), the Lock Screen card (20); Rules help
has 17 situations and a search (15).

New in 0.4: a new course found on the internet (section 21).

New in 0.5: the holes of a course from OpenStreetMap (22), the metres to the front and back of the green (23), the
club's web page (24), the rating and slope of each nine (25), and a course checked against the internet (26).

Not in 0.5: reading rounds from Garmin; views over several rounds (putts over time, per course, the year);
"Next hole" from the Lock Screen.

## 2. Colours and signs

| Colour | Means |
|---|---|
| Green | Playing: Start a round, the hole screen, Next hole |
| Blue | The card |
| Violet | Your round against your handicap |
| Orange | Courses |
| Plum | Your handicap |
| Brown | Rules help (0.2) |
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
arrow up-right = right), the six colours of the parts (brown = Rules help since 0.2), the compass (opens a page in the browser: an
official rule since 0.2, the course service since 0.4), the tray with an arrow (a round brought in from notes), the grey cloud
(a line about iCloud), the red triangle (alarm: something could not be saved, read or — since 0.4 — fetched). Since 0.3 also: the raised hand (picked up), the white line (on a
hole's picture: the way from tee to green), the arrow head with the blue dot (where you stand, and the metres to
the middle of the green; crossed out = location is off), the lined note (your own note, for a hole or a round),
the pin (a place: where a course is, placing its holes), the orange dot with a number (on "Place the holes": a
hole that is already on the map), the page in a frame (reads a scorecard from a photo). Since 0.4 also: the globe (the course search: finds a
new course on the internet; its key is in Settings); and the crossed-out waves (no internet; 0.3: a hole's
picture may stay empty) also stand on the course search when it has no internet. Since 0.5 also: the arrow down
into a box (on "Place the holes": fetches the holes from OpenStreetMap) and the thin white ring (on a hole's
picture and on "Place the holes": the edge of the green, to which front and back are measured); the arrow head now
stands for the metres to the green — its middle, and front and back where the edge is known; the globe also for
checking a course he has; the compass also for a club's own page. The switches on "What differs" are the
system's own on/off switch and mean what the page says in words: on = taken. The words on a hole's
picture (Tee, Green, the distance, Bigger) are white on dark, whatever the look, because they lie on a photo. The tick means "fairway hit" and nothing else: a chosen button is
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
  Since 0.7 a round from a day before today shows **Not finished: your round of …** instead (section 28), and
  under Start a round stands **Ready for the round?** (section 28).
  With no course at all: **Add a course**, which opens the course editor at once. With a course typed half-way
  (a par or a tee still missing): **Finish your course**, which opens the list of courses, so it is finished and
  not typed a second time.
- **Handicap** row: the value in force today, the day it was read in Min Golf, and — when that day is more than 30
  days ago — "look in Min Golf and type today's". A tap opens the handicap sheet.
- Three equal buttons side by side: **Courses**, **Rules help** (0.2) and **Settings**. With larger text, as soon
  as the longest word no longer fits in its third, the three stand one under the other; a word is never cut off.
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
- **Picked up** (0.3, a small button at the top right of the Strokes card; section 18).
- Your **note** for the hole, in the header, when it has one (0.3; section 18).
- The running line of the round so far.
- **The hole's picture** (0.3; section 16) in the room that is left above "Next hole" — or the line "This hole is
  not on the map yet." with **Place the holes** — and, when the hole has no note, **Add a note for this hole**.
- The main button **Next hole** saves the hole and shows the next hole not played yet. On the last hole it reads
  **Finish round**: it saves the hole, finishes the round and shows Your round.
- **Rules** (top right, the word, brown; 0.2) opens Rules help (section 15). Nothing is saved by looking: the
  numbers typed on the hole are kept on this device at every change and are on the screen again on the way back,
  and a hole not played yet stays "not played".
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
- "Tap a hole to change it." While a round is being played (0.7): "Tap an open hole to play it next, a played one
  to change it."
- A table: Hole · Par · Strokes · Points · Putts. Holes not played show "–". A hole that was picked up says
  **picked up** under its number, shows the strokes it counts as, 0 points, and "–" for putts (0.3). On 18 holes an **Out** row after hole 9
  and an **In** row after hole 18; always a **Total** row. While some holes of a row are still open, the row shows
  the par of the holes played so far beside the strokes of those holes (like beside like) and says **so far** under
  its name (on a round finished early: "7 holes"); with every hole played — or none — the full par.
- A tap on a hole (since 0.7, in a round being played: on a **played** hole; an open one is gone to, section 28)
  opens "Change hole N": the same strokes, putts and fairway as on the hole screen, with **Cancel**
  and **Save**. This works for finished rounds too.
- For the round in progress: **Go on with hole N** (N is the hole the hole screen is on), **Finish the round now**
  (after the first hole; asks first; holes not played can still be typed later from the card; since 0.3 it first
  saves numbers typed for the hole in play that are not saved yet — they can come from the Lock Screen card — and
  its question names that hole: "Hole 2 is saved first, with 5 strokes.") and **Remove this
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
  course 0.1 to 0.4 could not type a nine-hole rating; since 0.5 each tee has the four fields (section 25).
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
first leaves the field that is being typed in, so the last number typed is saved too. The editor keeps what it
does not show — where the holes lie on the map and the notes for them.
**Read the card from a photo** in the editor fills par, index and metres (0.3; section 19).
**Find the course on the internet** in the editor of a new course fills the whole page — name, place, tees with
course rating and slope, every hole (0.4; section 21).
The course page has a block **On the map** ("On the map: 5 of 18 holes" / "No hole is on the map yet", and whose
places they are when they came from a file or — since 0.5 — from OpenStreetMap) and the button **Place the holes on
the map** (0.3; section 17; since 0.5 with "Fetch the holes from OpenStreetMap", section 22).
Since 0.5 the editor also has the field **Club's web page** (24), on an 18-hole course four fields per tee for the
**rating and slope of each nine** (25), and — for a course he already has — **Check against the internet** (26); the
course page has the button **The club's page** and, under the tees, the line with each nine's rating and slope.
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

**Hole places in a file (0.3, file format 2).** A "Bring in" file may carry `layouts`: for a course (by its id, else
by its name, capitals and accents ignored) the tee, the green and the bends of its holes, with a credit. They are
laid onto a course that is already in the app or comes in the same file: a hole with neither tee nor green on the
map gets its place; a hole that has one — placed by hand — is never changed, so twice is once here too. The course
is stamped with the moment of bringing in, and its credit is kept ("OpenStreetMap contributors") and shown under
the big picture and on the course page. The first screen says, for example, "The places of tee and green came in
for 18 holes at Birch Hill." — and names places that fit no course, and a course whose holes are not typed yet.
The holes of a file are read one by one: a hole without a tee or a green is left out, the others come in. Holes
that are all placed already: nothing is said. A file with places waits until this device has read the shared
file (so the courses are really here, in their newest form) or, at that very look, iCloud has listed its folder
and no shared file is in it (a first start ever); until then it stays "Bring in.json". A device still
on 0.2 leaves a file that says `"format": 2` and carries `"courses"` (may be empty) where it is and says it was
made for a newer version — every file with places is written so.

## 11. Where the data lives, and how it is kept safe

**Format 3 since 0.5**: a hole of a course may also hold `greenShape` (the edge of its green: a list of places;
left out when empty); a course may also hold `clubPage` (the club's web address), `serviceID` (which course of
the course service it is) and `spot` (where the course lies) — each left out when empty, so a course without them
is written exactly as before. 0.5 reads formats 1 and 2 as they are. **The file gets the number 3 only when it
holds one of these four** (`neededFormat`); until then 0.5 writes it as format 2, the one 0.3 and 0.4 read — so
starting 0.5 on one device does not shut out a device still on 0.4, only saving something 0.5 added does. A
file is never written with a lower number than it was read with. Two copies of the data count as the same when a
save would write the same, whatever number the file carried. A device still on 0.4 (or older) that meets a
format-3 file says "A newer version of the app saved your data", shows it and writes nothing until it is updated
— so **every device is to be updated to 0.5**. Rule in the code: a new stored field raises the format by one in
the same version. Unchanged: a course is one record, and when two devices change the same course before they
have each other's change, the later save wins whole — also over holes fetched on the other device.

**Format 2 since 0.3** (0.1 and 0.2 wrote format 1): a hole of a course may hold `tee`, `green`, `bends` (places as
latitude and longitude) and `note`; a course `layoutCredit`; a hole of a round `pickedUp`. A hole without any of
them is written exactly as before. A device still on 0.2 that meets a format-2 file says "A newer version of the
app saved your data", shows it and writes nothing until it is updated. 0.3 reads format 1 as it is.
A course is one record: when two devices change the same course at the same time (one places holes, the other
writes a hole note), the later change wins whole.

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
4. A file saved by a newer version of the app is never written by an older one. Since 0.6 a round can be played
   all the same (section 27). Any other change tried on the older device (course, a hole's note, handicap) is
   answered with the alert "Not saved", shown on the very page with Save, which stays open with everything typed.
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
version, newest first); the version ("AMS Golf Companion 0.3 (4)"; 0.2 was build 3, 0.1 build 2, build 1 was
never sent out). On iPhone and iPad also the switch **Lock Screen card** (0.3; section 20).
Since 0.4 the row **Course search** under the orange heading Courses: it says whether the key of the course
search is saved ("Key saved — it ends in …1234", never the whole key) and opens the key page (section 21).
The version line reads "AMS Golf Companion 0.4 (5)".

## 13. Known limits

- A 9-hole course is played once round (no second round of the same nine as an 18).
- Since 0.5 a tee of an 18-hole course can have the rating and slope of each nine; a tee without them uses half
  of the 18-hole figure for nine holes.
- Not every course is drawn hole by hole on OpenStreetMap (tried on 26 Dec 2026 with five courses: three were
  drawn in full, with the edge of every green; two were not drawn at all). A course that is not drawn is placed
  by tapping. A course drawn there without pars cannot be checked against the card and is placed as drawn.
- Front and back of the green are known only where the green's edge came from OpenStreetMap; a green tapped or
  moved by hand has the middle only. They are measured along the straight line from the player to the middle of
  the green — not along the fairway, and not to the flag.
- The course service names a club's page for about four clubs in ten, and it is the club's home page, not the
  scorecard itself. Any other address can be typed or pasted.
- The course service has the rating of each nine for few courses; the club's slope table is the source.
- Handicaps better than 0 ("plus" handicaps) cannot be typed.
- One round in progress at a time; a round cannot be started for a day in the past.
- Rounds brought in from notes have no holes and cannot get them. A round in a "Bring in" file whose course is not
  in the same file comes in as "Unknown course".
- Every save writes the whole file; with several hundred full rounds a save may be felt as a short pause.
- "Put back" of a safety copy removes what the copy does not hold, also a round another device is still playing.
  A round that was finished after the copy was made stays finished (finished never turns back), with the holes of
  the copy.
- Running as the iPhone edition on a Mac is possible but not meant; the first screen says so.
- Rules help is in English only, covers stroke play and Stableford (not match play), and names 17 situations,
  not every rule. Each line is the common case in one sentence, not every exception. The lines are not updated
  by themselves when the official rules change.
- The hole's picture needs internet the first time a hole is shown (Apple keeps pictures it has loaded for a
  while); without it the line and the words Tee and Green stand on an empty ground. The distance to the green
  needs no internet. The picture is Apple's and as old as Apple's: a rebuilt hole may look different.
- The distance is to the middle of the green as it was placed, as the crow flies — not to the flag, and not round
  a bend. It is as good as the iPhone's position (a few metres in the open).
- A scorecard is read as well as the photo allows: folded, glossy or handwritten cards read worse than a flat
  printed one. Course rating and slope are not on a scorecard and are typed.
- Place the holes keeps the taps only with Save: if the app is closed before, they are tapped again.
- Numbers typed for a hole on this device and not saved yet are saved by Next hole, Card and Finish with the time
  of that saving: they win over the same hole saved on another device in between (one round is not meant to be
  scored on two devices at once).
- The Lock Screen card changes the strokes only; putts, fairway, "Picked up" and "Next hole" are in the app.
- The service does not have every course (tried on 26 Dec 2026 with six club names in Sweden and Spain: three
  were there, three were not). A course it lacks is typed or read from a photo.
- A course from the internet is as good as the service's data (it says itself that it may hold errors): every
  number is to be checked against the card. Par and index of a hole are taken once, from the first tee that has
  them — when another tee says otherwise, the line in the editor names those holes (more than six: how many). The
  service's free plan answers 35 questions a day (a search is one, a course opened is one). A course already in
  the app is not filled from the internet again (it would replace what was typed); since 0.5 it is checked
  against it instead, difference by difference (section 26).
- A key set on another device is on this one only when iCloud has brought it; a device iCloud has not told yet
  says "The search needs its key …" and offers "Look again". With iCloud off for the app the key stays on that
  device, also when iCloud is switched on later: it is pasted once more. Removing the key on one device in the
  very moment another saves one: iCloud decides which of the two stays.
- The key of the course search lies as plain text in the app's iCloud folder. Whoever can open that folder can
  read it; it opens nothing but the course search.

## 14. For tests and pictures

Launch arguments: `-demo` (invented data in a temporary folder, never iCloud), `-uiTesting` (empty), `-empty`,
`-noRound`, `-oldRound` (0.7: the round in progress is from yesterday), `-noHandicap`, `-oldHandicap`, `-broughtIn`, `-look dark|light`, `-open hole|card|round|round18|old|
courses|course|settings|guide|whatsnew|copies|rules|rule|ready` (`rule` opens "Water and penalty areas"; `-rule <id>` another one), `-sheet start|handicap|editor|note|edit`, `-testHome <name>`. Since 0.3: `-here 0.55` (stands the
player that far along the way from tee to green: the distance line and the blue dot without a real position),
`-picked` (the hole screen opens with "Picked up" chosen), `-noPlaces` (the invented courses have no hole on the map), `-sheet bigmap|holenote|placeholes` on the hole screen,
`-sheet place` on a course page, `-readCard sample` (the course editor opens with an invented reading of a card),
`-lockCard` (a test or picture run may start a Lock Screen card; without it such a run starts and ends none),
`-offline` (the pictures carry the "No internet" word). Since 0.4: `-sheet find` with `-open courses` (a new course
with the search on top), `-sheet key` with `-open settings` (the key page), `-find results|course|use|nokey|used|offline|refused|down` (the search shows invented
results, the first course found, the editor filled with it, the page without a key, or that problem). Since 0.5:
`-sheet check` with `-open course` (the editor of the course with the check on top; with `-find check` the page
"What differs" for the first course found), and `-map offline|busy|none` (the question to OpenStreetMap fails that
way, or finds nothing). In every test run the holes "from OpenStreetMap" are an invented answer laid round the
place asked for, with the pars of the course on the page — never the internet. In every test run the course search
answers with invented courses and never asks the internet. A value can also be joined with a colon
(`-open:hole`, `-look:dark`): on the Mac it must be, because a bare word after an argument is taken for a file to
open and the app then shows no window. Mac pictures: `Tools/mac-pictures.sh <built .app> <out-folder>` (a copy
built under its own name, without the sandbox; the pages open by themselves behind the other windows).
**A test copy never opens the shared iCloud folder** (0.3): a copy of the app built under another name than
`com.schabbauer.AMSGolfCompanion` — the start check, the Mac pictures — keeps everything in its own folder on the
Mac, as with iCloud off. (A start check of 0.3 had turned the real shared file into format 2 before 0.3 was out,
which shuts every 0.2 device out; the file was put back.)
Rule tests: `swift test --package-path Core`. A real "Bring in" file is checked with
`BRING_IN_FILE=<path> swift test --package-path Core --filter BringInTests`. With `GOLF_FILE=<a copy of golf.json>`
beside it, hole places in the file are laid onto that data and every hole must find its hole (0.3).

## 15. Rules help (new in 0.2)

What to do in the situations a golfer meets most, in plain words, for stroke play and Stableford. Brown.
Nothing is typed or saved on these two pages.

**Where it opens:** the button **Rules help** on the first screen; the word **Rules** at the top of the hole
screen (section 5). Both open the same list.

**The list:** one line of introduction ("What to do, in plain words. Penalty strokes are added to your strokes on
the hole."), then 17 rows (twelve in 0.2, five more in 0.3) — each with its own mark in a brown square, its name, and
under it what it costs. **Search (0.3):** a search field ("Search the situations"; under the title on iPhone and
iPad, in the toolbar on the Mac) leaves only the rows that hold every word typed — in the name, the cost or a
line, capitals and accents ignored; with none it says "Nothing found for “…”.".

| Situation | What it costs | Official rule |
|---|---|---|
| Lost ball or out of bounds | 1 penalty stroke | 18.2 |
| Provisional ball | No penalty for playing it | 18.3 |
| Water and penalty areas | Play it, or 1 penalty stroke | 17.1 |
| Unplayable ball | 1 penalty stroke | 19.2 |
| Path, ground under repair, puddle | Free drop | 16.1 |
| Plugged ball | Free drop | 16.3 |
| Ball moved | By you: 1 penalty stroke | 9.4 |
| Leaves, stones, rakes | No penalty | 15.1 |
| In a bunker | Touching the sand: 2 penalty strokes | 12.2 |
| On the green | Mark, lift, clean | 13.1 |
| Wrong ball | 2 penalty strokes | 6.3 |
| How to drop | From knee height | 14.3 |
| Ball hits the flag, a person or a bag (0.3) | No penalty | 11.1 |
| On a wrong green (0.3) | Free drop, and you must take it | 13.1 |
| Club hits the ball twice (0.3) | Counts as one stroke | 10.1 |
| On the tee (0.3) | Ball falls off the tee: no penalty | 6.2 |
| Whose turn is it (0.3) | No penalty in stroke play | 6.4 |

Under the rows: the button **The official Rules of Golf** (opens randa.org in the browser) and the small print
"A reminder, not the rule book. The club's local rules and the official Rules of Golf decide."

**One situation** (a tap on its row): its mark, its name, what it costs, then three or four lines of one sentence
each (never more than 130 letters a line), the button **The official Rule N** (opens that rule's page at randa.org:
`https://www.randa.org/en/rog/the-rules-of-golf/rule-<whole number>`), and the same small print.

**The words** live in `Core/Sources/GolfCore/RulesHelp.swift`. They are the app's own words: the official Rules of
Golf (The R&A and USGA) are copyrighted and are never copied in — the app only links to them. The lines were
checked against the rules in force since January 2023 on The R&A's pages (26 Dec 2026) and by a second reviewer.
What the lines say that is not obvious:

- Lost or out of bounds: 3 minutes to look; 1 penalty stroke and again from where the last shot was made; the
  club's local rule (two penalty strokes, drop near the place or at the fairway edge beside it) only where adopted.
- Provisional: only for a ball that may be lost outside a penalty area or out of bounds; said before the shot; ends when the first ball is found in play within 3 minutes; counts (with 1
  penalty stroke) when the first is not found or the second is hit from nearer the hole than where the first should
  be; picked up when the first ball is in a penalty area (then section "Water and penalty areas").
- Penalty area: play it as it lies without penalty; or 1 penalty stroke with again-from-the-same-place, back on
  the line, or (red only) two club-lengths from where it went in; only when the ball is found there or surely
  went in — otherwise it is a lost ball.
- Unplayable: the player alone decides, not in a penalty area; 1 penalty stroke with two club-lengths, back on the
  line, or again from the same place; out of a bunker backwards costs 2 in all.
- Free drop: made road or path, sprinkler, ground under repair, animal hole, temporary water — one club-length
  from the nearest place of full relief; not in a penalty area; in a bunker the free drop stays in the bunker.
- Ball moved: by the player 1 penalty stroke and back (none on the tee, while looking, marking, measuring, or by
  accident on the green); by wind or slope played from where it stops (on the green a ball already lifted and
  put back goes back); by someone or something else put back.
- Leaves, stones, rakes: leaves, twigs and stones may go anywhere, sand and loose soil only on the green (ball
  moves: 1 penalty stroke, none on the green);
  man-made movable things may go without penalty; white out-of-bounds stakes stay.
- Bunker: no touching the sand in front of or behind the ball, in a practice swing, on the backswing, or to test:
  2 penalty strokes.
- Green: mark, lift, clean, repair; flag may stay; a putt hitting another ball at rest on the green: 2 penalty strokes.
- Wrong ball: 2 penalty strokes, its strokes do not count; not put right before the next tee shot (last hole:
  before the card is handed in) = no points for the hole (Stableford), disqualified in stroke play.
- Drop: knee height, inside the relief area; twice out = placed where it touched the ground the second time;
  club-length = the longest club except the putter.
- Ball hits something (0.3): by accident no penalty for anyone and the ball is played where it lies; a putt from
  the green that hits a person (not the player, not whoever tends the flag) or their things on the green is
  played again; stopping or turning a moving ball on purpose: 2 penalty strokes.
- Wrong green (0.3): the ball on it, or the green in the way of stance or swing — relief must be taken: nearest
  place off it, not nearer the hole, one club-length, free; playing from it: 2 penalty strokes.
- Twice (0.3): an accidental double hit is one stroke without penalty; pushing, scraping, scooping: 2.
- On the tee (0.3): between the markers and up to two club-lengths behind; a ball that falls off before a stroke
  is teed again free; an air shot counts and the ball may be teed again; from outside the teeing area: 2 penalty
  strokes and again from inside (stroke play).
- Whose turn (0.3): the draw or agreement on the first tee, then the lowest score of the last hole, then the ball
  farthest from the hole; out of turn costs nothing in stroke play (ready golf); in match play the opponent may
  have the stroke played again.
The five lines of 0.3 were read against The R&A's pages for Rules 6, 10, 11 and 13 on 26 Dec 2026.

**Marks:** each situation has one SF Symbol used nowhere else in the app (a rule test checks this): binoculars,
dashed circle, drop, tree, cone, arrow down to a line, wind, leaf, beach umbrella, bubbles (clean the ball on the
green), two arrows,
hand pointing down; in 0.3 a burst, a no-entry sign, a 2 in a circle, two dots side by side (the tee-markers),
two people. The compass on the two buttons means "opens the official rule in your browser" (since 0.4 the same compass is
on "Get a free key", section 21: it always means "opens a page in your browser").

**Without internet** the lists and lines work (they are part of the app); only the two buttons need internet.

**Tests:** `RulesHelpTests` (17 situations, the search, 3–4 one-sentence lines of at most 130 letters, the link of every
rule, marks not used elsewhere, How it works and Signs name it); the screen test
`testRulesHelpOpensAndTheHoleKeepsItsNumbers` (opens from the hole and from the first screen; back on the hole the
typed strokes are still there and the round's running line is unchanged, so the hole was not saved);
`testRulesHelpSearchFindsASituation` (0.3).

## 16. The hole's picture and the distance to the green (new in 0.3)

**The card on the hole screen.** For a hole whose tee and green are on the map, the room between the round's line
and "Next hole" holds Apple's satellite picture of the hole: the tee on the left, the green on the right, a white
line from the tee over the bends to the green, the words **Tee** and **Green** at its ends. The card is as high
as the room that is left (at least 130, at most 280 points; on a small phone the page scrolls). The camera stands
so that the hole fills 78 % of the picture's width and the picture shows at least 90 m across the hole. The picture
cannot be moved; a tap anywhere on it (the word **Bigger** says so) opens the big picture.

**The big picture** (over the whole screen on iPhone and iPad, a sheet on the Mac): "Par 4 · Index 4 · 361 m"
above it; the hole with the tee at the bottom and the green at the top; it can be moved, pinched and turned;
**Whole hole** puts it back; the hole's note; "Move and pinch the picture to look closer." and, when the places
came from a file, "Tee and green: © OpenStreetMap contributors."; **Done** (Escape on the Mac).

**Distance to the green (iPhone and iPad only).** The picture carries **Show my distance** until it is tapped
once. The iPhone then asks whether the app may know where it is ("To show how many metres are left to the green,
the app reads where you stand while the hole screen is open. Nothing is kept or sent."). Allowed: a blue dot where
the player stands, and the line "148 m to the middle of the green" — the straight distance to the middle of the
green as placed; "About 150 m …" (the nearest ten) when the position may be more than 15 m off; "You are not at
this hole" beyond 1 500 m; "Finding where you stand…" before the first position and while the position may be
more than 100 m off. Refused: "Location is off: allow it in Settings"; allowed only roughly: "Switch on
Precise Location in Settings" (a tap on either opens the iPhone's Settings for the app). The iPhone's question
left without an answer: **Show my distance** is offered again when the app is back on the screen. Allowed once only: the
iPhone takes that back when the app leaves the screen, and the picture carries **Show my distance** again.
The position is read only while a hole's picture is on the screen; a position older than 30 seconds is not used;
when the app leaves the screen (locked, in the pocket) the position goes and is read afresh on the way back; and
nothing is kept or sent.
**Without internet** the picture carries "No internet" at its bottom right (also the big picture; Place the holes says
"No internet: the picture may stay empty." above its map; Apple's mark and "Legal" at the bottom left stay free): a picture Apple has not loaded before cannot load; the line, Tee, Green and the metres work. **Hide my distance**
on the big picture switches it off again; the choice is kept on the device. The Mac shows the picture without a
distance.

Rules: `Geo` (metres, direction), `HoleLine` (the line with its bends in playing order, the camera), `GreenDistance`
(the line of words) in `Core/Sources/GolfCore/Geo.swift`; tests `HolePlacesTests`. Screens: `HoleMap.swift`,
`Whereabouts.swift`. Screen test: `testTheHoleScreenHasItsPictureNoteAndPickedUp`.

## 17. Place the holes (new in 0.3)

**Place the holes on the map** on a course page — or **Place the holes** on the hole screen of a hole that is not
on the map — opens a page (orange; whole screen on iPhone and iPad) with Apple's satellite picture, north at the
top, **Cancel** and **Save**.

- At the top a field with the course's name and place and **Find**: it asks Apple's map for that name (as the Maps
  app would) and moves the picture there; "Looking for the place…"; not found, or no internet: one line says so and
  that the picture can be moved there by hand. It is asked by itself once when no hole of the course is placed yet.
- The line under it always says what the next tap does: "Hole 3: tap the middle of the tee" → "Hole 3: now tap the
  middle of the green" → "Hole 3 is on the map. Tap where it bends, or go on to hole 4." — and "On the map: 2 of 18
  holes".
- A tap on the picture sets the tee, then the green, then a bend with each further tap. Bends are put in playing
  order whatever order they were tapped in. Two quick taps are the map's own "look closer" and place nothing (a tap
  counts after a third of a second).
- Holes already placed show as a thin white line with an orange dot carrying the hole's number at the tee.
- Bottom row, three equal buttons: **‹ Hole 2** · **Undo** (takes this hole's last tap back: a bend, then the
  green, then the tee) · **Hole 4 ›** (full colour).
- Save keeps only the places of the holes changed on this page (anything else changed meanwhile on another
  device stays, also the place of a hole not touched here). Cancel keeps nothing — and asks first when a place
  was changed: "Leave without saving? The places you tapped on this page are not kept." with **Leave without
  saving** and **Go on placing**. When no place is left on a course, its credit goes.

Screen test: `testPlacingTheHolesOfACourse`.

## 18. Picked up, and a note for each hole (new in 0.3)

**Picked up.** A small button at the top right of the Strokes card (raised hand). One tap: the strokes become the
number that gives no points — par + 2 + the strokes received on the hole, never more than 15 (the handicap rules'
"net double bogey") — the line under the number reads "Picked up: counts as 7", the star shows 0, and the putts
show "–" with their buttons resting: no putts are kept for a hole that was picked up. The button is full green
while chosen. Minus or plus mean the hole is played out after all and take the mark away; a second tap takes it
away and leaves the number. The number is worked out afresh whenever the round's strokes are given afresh (a
handicap or a rating typed after the hole, or on another device) — a picked-up hole never earns a point. "Putts
a hole" on Your round divides by the holes that have putts. It is kept with the hole like the strokes (also in the numbers kept on the device
before "Next hole"), travels between devices with the hole, and shows on the card and on "Change hole N".
On a round without strokes it counts as par + 2.

**A note for each hole.** Kept with the course (not with the round), so it shows every time that hole is played:
in the hole screen's header, with the note mark and the word **Change**. A hole without a note has the button **Add
a note for this hole** under its picture. Both open "Note for hole N": a box where Enter makes a new line,
**Cancel** and **Save**; an empty box removes the note. The note also shows under the big picture.

## 19. A new course from a photo of its scorecard (new in 0.3)

In the course editor (new course and Change this course), under the name: **Read the card from a photo**. It
offers **Take a photo** (iPhone and iPad: the document camera, which straightens the page), **Choose a photo**, on
the Mac also **Choose a file**. The photo is read on the device by Apple's text recognition and is not kept.
"Reading the card…", then one notice: "Read from the photo: par for 18 holes, index for 18, metres for 16. Check
every number before you save." — with, when true: "This replaced what was typed.", "The course is set to 9 holes,
like the card." (new course only), the tee whose row of metres must be chosen ("Metres row for Yellow": each row by
its printed name and first three numbers — never picked silently), a sum on the card that does not agree with the
numbers read. Nothing read: "Nothing could be read from this photo. Take it straight from above, in good light, and
try again." Only the fields that were read are filled; nothing is saved before **Save**.

A photo taken sideways or upside down is turned: the first of the four ways that reads the whole card is used,
else the way that read the most numbers.

It reads cards with the holes across or down, in English and Swedish (Hål, Par, Index/Hcp, Gul = Yellow …), skips
the Out / In / Total columns and uses them only to check. It is strict: a par is 3–6, an index 1–18 without
repeats, metres 50–700; a number that does not fit is left empty, never guessed (an S is not made a 5).
Rules: `CardReader` in GolfCore, tests `CardReaderTests` (invented cards, as Apple's recognition really returns
them: 1 484 of 1 512 numbers right on clean drawn cards, none wrong, 28 left empty). Screen test:
`testReadingACardFillsTheEditor`.

## 20. The Lock Screen card (new in 0.3; iPhone and iPad)

While a round is being played, the Lock Screen shows a card (a Live Activity; green): the hole's number in a green
square, "Par 4 · hole 5 of 9" and the course, the strokes typed so far for that hole with the golfer's word
("Bogey", "Picked up"), the gold star with the points when the round has strokes, and a round **−** and **+**.
On an iPhone with a Dynamic Island the hole (flag and number) and the strokes show there too; held, it opens to
the same content with − and +.

- **The one rule** (`LockCard.target`): a card shows when the switch is on AND numbers are kept on this device
  for a hole (the hole screen keeps them at every change) AND their round is being played AND it is a round of
  today (a round left unfinished brings no card back on a later day). Otherwise there is no card. There is never
  more than one.
- **The numbers in play** (`Store.inPlay` for the card and its − and +; the hole screen follows the same rule in
  its own `show`): numbers typed by hand and not saved yet; else what is saved for the hole (another device may
  have saved it since); else the hole's starting numbers. "Typed and not saved yet" is what differs from what is
  saved for the hole, or from its starting numbers — also after − and + on the card (plus, then minus, leaves
  nothing typed).
- **− and +** change the strokes exactly as on the hole screen (1–15; putts are pulled down when they would be more
  than strokes − 1; a hole that was picked up is played on). A tap changes only the numbers kept on this device
  for the hole: it never saves a hole and never finishes a round — the hole is saved by **Next hole** in the app,
  as always (and by **Finish the round now** on the card screen, which saves numbers typed and not saved yet
  before it finishes, so strokes counted on the Lock Screen are never thrown away). iOS runs the two buttons
  inside the app and starts the app in the background for a tap when it is not running; several quick taps are
  taken one after another and the card ends on the last number. An app started that way looks at the shared file
  as at every start, by the usual rules of merging and saving.
- − and + need no unlocking: whoever holds the phone can change the count of the hole in play (nothing else).
- Minus first on a hole whose putts then no longer fit (a par 3 at its start: 3 strokes, 2 putts) pulls the putts
  down to 1, and plus does not bring them back: that hole then counts as typed, with one putt fewer — look at the
  putts in the app.
- With the app open on that hole, the hole screen follows the card and the card follows the hole screen.
- A tap on the card opens the app on the hole screen of the round — unless a page with Save is open.
- "Next hole" moves the card to the next hole; finishing or removing the round takes it away at once. When the
  round is finished on another device, this device's card goes when its app next reads the shared file — when it
  is opened, or a moment after the next tap on − or + (it looks then, at most every 20 seconds).
- iOS starts a card only for an app that is on the screen: the card appears when the hole screen is opened, and a
  card that was swiped away comes back when the app is next in front during the round. iOS itself ends a card
  after some hours; it comes back the same way.
- **Settings → Lock Screen card**: a switch, on at first, kept on the device; off takes the card away at once.
  When Live Activities are switched off for the app in the iPhone's own Settings, the row says so instead.
- What anyone can read on the locked phone: the course's name, the hole, par, strokes and points of the hole in
  play. Nothing else, and nothing is sent anywhere. iOS itself may show the same card on a paired Apple Watch,
  in CarPlay and, with iPhone Mirroring, on the Mac.
- The Mac has no card and nothing of it: the card's own little program (`GolfCard`, in the app for iPhone and
  iPad only) only draws; what it shares with the app is in `Shared/`.

**This device's own copy and the locked iPhone.** Up to 0.2 the device's own copy could be opened only while the
iPhone is unlocked. A tap on the card can start the app while it is locked, so since 0.3 the copy can be opened
from the first unlock after a restart on (like the shared file); 0.3 marks an older copy so at its first start.
A copy that is there but cannot be opened at such a start is never taken for "no copy": nothing is written over
it and the card is left alone until the copy could be read and taken in.

Rules: `LockCardFace` in GolfCore (what the card shows, the stepping), test `LockCardTests`. Screen tests:
`testLockScreenCardSwitchIsInSettings`; `testLockScreenCardOnARealStart` drives the simulator's Lock Screen (run by
hand with `TEST_RUNNER_LOCK_CARD=1`, fresh install): the card shows what was typed, + counts, − counts with the
app stopped, the app then shows the same number, "Next hole" moves the card on, + with the card screen in front
is saved by "Finish the round now", and the finished round takes the card away.

## 21. A new course from the internet (new in 0.4)

**Where.** Courses → Add a course: the editor of a NEW course has **Find the course on the internet** (globe)
above "Read the card from a photo". A course that is already in the app does not have it.

**The search** (a sheet, Cancel closes it). A field "Club or course name" — filled with the name already typed in
the editor — and the orange button **Search** (Return searches too). Fewer than two letters: "Type at least two
letters of the name." The answer is a list, at most 30 lines ("3 courses found — tap yours"; more than 30: "The
first 30 — type more of the name"): each line the club's name (with the course's name when it says more), town
and country, and how many men's and ladies' tees the service has. None: "No course found for "…". Try one word of
the club's name. The service does not have every course: one it lacks is typed, or read from the card's photo." Under it always: "Looked up at golfcourseapi.com. Only the words you type, the course you tap
and the key go there."

**The course found.** A tap on a line fetches the course and shows it: name, place, holes and par; **Men's tees /
Ladies' tees** when the service has both (men's first; the ladies' when there are no men's); a table of the tees
that would come in (tee, course rating, slope, metres); and the orange button **Use this course**. "It fills the
page behind this one with the name, the tees and every hole. Nothing is saved until you press Save there." A list
without a tee of 9 or 18 holes says the course cannot be used.

**What comes in.** Name and place; 18 holes when a tee has 18, else 9; every tee of the chosen list with that
number of holes (a tee with another number is left out and counted), with its name, course rating and slope
(only as a pair, a rating from 20 to 90 and a slope from 55 to 155 — else the tee comes in without them; a
nine-hole tee whose only rating is that of its nine gets that one), and its length (the sum of its holes when
every hole has one — the figure the course page shows after Save — else the service's total); every hole's par
(3–6) and index (1–18) from the first tee that has them, and its metres from every tee. Lengths the service has
only in yards are turned into metres (1 yard = 0.9144 m). A number no hole can have — also one far too big to be
a number at all — is left empty, never taken. Nothing the page cannot show is taken: not the tee's own 18-hole par
(the holes say the par). Up to 0.4 the service's ratings of each nine were not taken either, because the page had
no place to show them; since 0.5 it has (section 25), and they are taken — so still no number he cannot see and
change gives strokes. Since 0.5 "Use this course" also takes the club's page (when the search's line had one),
the course's id at the service and its place, and then looks for the holes on OpenStreetMap (section 22).

**The line in the editor** then says, for example: "Filled in from golfcourseapi.com: 18 holes, 3 tees. 1 tee
without course rating and slope. 1 tee with another number of holes left out. Check it against the card, then
press Save." When tees do not agree on a hole: "On holes 3 and 7 the tees differ in par or index: the first
tee's are taken." (one hole: "On hole 4 …"; more than six: "On 9 holes …"). A place he typed stays when the
service has none. When the page already held numbers (typed, or read from a photo), they are replaced and the line adds "It
replaced what was on the page."; what a photo said before is taken away, a photo still being read is dropped
when it is ready (never written over the new numbers), and what a refused Save said is taken away too. Nothing is saved before **Save**; Cancel
throws it away.

**The key.** The service gives a key to everyone who signs up with an email address (free: 35 questions a day).
The key is one line of text in the file `Course search key.txt` in the app's iCloud folder, so every device has
it; it is not in the app as built and not in this repository. **Settings → Course search** (and "Set the key" in
the search when there is none) opens the key page, with Cancel and Save: what the key is for, whether one is saved
(only its last four letters are shown), a field "Paste the key here", **Get a free key** (opens the service's
sign-in page in the browser) and, when a key is saved, **Remove the key** (asks first; the search then stops on
all devices). A key is one word of 8 to 200 letters, digits, "-", "_" or "." — anything else: "This is not a key …".
The file is written and read back before "saved" counts. A key that iCloud has listed but not brought to this
device yet is waited for (six seconds), then: "The key is not on this iPhone yet: iCloud is still bringing the
app's files. Try again in a moment." (with **Try again**). A key iCloud has not even listed here yet (a new
device, or set elsewhere a moment ago) cannot be told from none: the card then says "The search needs its key on
this iPhone first. Already set on another device? Then it comes by itself — look again in a moment.", with **Set
the key** and **Look again** side by side. While the key is looked for longer than a moment (and at once after
"Look again" / "Try again") the page says "Looking for the key …"; a look started by one of the two buttons shows
that for at least 0.8 seconds and, when the key is still not there, says "Looked: the key is not on this iPhone
yet." (or "Looked: iCloud has not brought the key yet."), so the button never reads as dead. A search tapped
while that look runs waits for it. Saving a key drops a question still on its way with the old one. With iCloud off for the app the key page says "iCloud is off for this
app, so the key is kept on this iPhone only."

**What is sent, and where.** Only to `api.golfcourseapi.com`, over https: the words typed (or the id of the
course tapped) and the key. No round, no handicap, no position, no name. Nothing is kept between two questions
(no cookies, no cache), and an answer that would send the app on to another address is not followed, so the key
goes nowhere else. Each question gives up when nothing has come for 15 seconds, and after 25 in all; an answer
is taken in as it comes and stopped at 2 MB.

**When it does not work**, the page says which: "No internet. The course search needs it." · "The course service
did not answer (error 503). Try again in a moment." · "The course service did not accept the key. Set the key
again." (with the button) · "Today's 35 questions are used up (each search is one, each course opened is one). Try again tomorrow." ·
"This course is not at the service any more. Search again." · "The answer of the course service could not be
read. Try again later." · "The course service found too much for one answer. Type more of the name." The reason is
written at the top of the page, and the page goes there (a list of thirty may be scrolled away from it). **How
it looks:** something that failed is a card with the red triangle (also "The key could not be saved"); no
internet is a grey card with the crossed-out waves; a hint what to type ("Type at least two letters of the
name.", "Paste the key first.") is an orange line like the page.

**Questions on their way.** A new search drops a course that is still being fetched (it is not shown over the
new list); closing the search drops both, so nothing answers into a closed page. On the Mac, Cancel (and Escape)
on "Course found" and on the key page go one page back; on the search itself they close it.

**Tried against the real service (26 Dec 2026, with his key):** the key goes as `Authorization: Bearer …`; a
search answers `{"courses":[…]}` with ids of eight small letters and digits; a course answers wrapped in
`{"course":{…}}`, every hole with `par`, `yardage`, `meters` and `handicap`; no key or a wrong one answers 401.
One course that was already in the app from the club's own card came back the same in every number (both
ratings and slopes, 18 pars, 18 indexes, 36 lengths). The whole path — search, course, "Use this course", Save —
was run in the app itself on the simulator. What "35 a day used up" answers (taken to be 429) was not tried.

Rules: `CourseSearch` in GolfCore (reading the answers, turning a course into one of the app's; tests
`CourseSearchTests`, invented answers only — among them: a filled course gives handicap 18.4 its 22 strokes, 11
on nine holes; a number far too big is left empty; `testARealAnswerOfTheServiceIsRead` reads a real answer from
a file outside the repository when one is given, and is skipped otherwise). The key file and the questions: `CourseService.swift`. Screens:
`CourseFinder.swift`. Screen test: `testFindingACourseOnTheInternet` (no key → the key page → a search → a
course → the editor → Save).

## 22. The holes from OpenStreetMap (new in 0.5)

**What it is.** OpenStreetMap is a free map of the world drawn by volunteers. Many golf courses are drawn there
hole by hole: each hole as a line from its tee to its green (with its number, usually its par, often its index),
each green as an outline. The app can take these instead of 18 holes being tapped by hand.

**When.** (1) By itself, for a **new course taken from the internet**: after "Use this course" the editor looks
round the place the course service names. While it looks, a line reads "Looking for the holes on OpenStreetMap …";
then one orange line says what came of it, for example "From OpenStreetMap: 18 of 18 holes placed." A new "Use
this course" starts a new look, and a late answer of the old one is dropped. (2) By the button **Fetch the holes
from OpenStreetMap** (the arrow down into a box) on "Place the holes", for **any course**: it looks round the
middle of what the picture shows (so the picture is first moved onto the course — "Find" does it by name; a
course that came from the internet opens there by itself). The button is always there — also when every hole is
on the map: holes placed by hand then get the edge of their green. Its line ends "Look at them, then press Save."
(or, when only edges came, "Press Save to keep them.").

**What is asked, and of whom.** One question to `overpass-api.de` (OpenStreetMap's public question service): every
line tagged as a golf hole and every outline tagged as a green within 2500 metres of a place. The place is the
course's — rounded to three decimals, about a hundred metres. Never the player's position, no round, no handicap,
no name. No key, no account. The answer is taken in only from that host, over a safe connection, not following
a forward to another address, at most 4 million letters, giving up after 30 seconds of silence or 45 in all.

**What is read.** Only lines with a hole number from 1 to 18 (the first number in the tag, so "Hole 7" is 7), at
least two places, 30 to 900 metres long; a par from 3 to 6 (anything else counts as "no par given"); only closed
green outlines of at least four places that are less than 150 metres across (thinned to 40 places at most). At
most 400 holes and 400 greens, 200 places a line. Anything else in the answer is ignored; an answer that is not
one is "could not read". The service also answers "here is the list" when it ran out of time or room, with a
remark saying so: that is read as "busy, try again in a minute" — never as "nothing is drawn here", and a half
list is never taken.

**Which holes are this course's.** A hole's green outline is the one its last place lies in — or its first place
(the hole was drawn backwards and is turned round), or the nearest outline within 20 metres. **One hole of each
number: they are the course**, however far two of them lie apart. Where a number occurs more than once (a
neighbouring course, a short course beside the big one), the round is followed from every hole drawn, forwards
and backwards: the next hole is the one whose tee is nearest to the green before (a par that is not the card's
counts as 300 metres more; a tee more than 700 metres away is another course — with numbers missing between two
holes the reach is two or three times that). **A hole that clearly follows another course's hole is never
taken**, also when this course's own hole of that number is not drawn: "clearly" means its tee is the nearest to
that green, that green the nearest to its tee, they lie within 700 metres, and that green lies less than half as
far from the tee as this round's own hole. Where two greens lie about as near to one tee (two courses meeting at
the clubhouse, a hole drawn twice) nothing is clear, and the hole is not refused. Of all the rounds this gives,
the best is the one with the most pars equal to the course's card, then the most holes, the fewest pars that
differ, the least walking, and the one lying nearest to the place asked. **A round is taken only when at most
one sixth of its known pars differ** (3 of 18): the best round that passes is taken, but never a smaller round
in place of a bigger one that does not pass; when none can be taken the line reads "OpenStreetMap has holes drawn
here, but their pars do not fit this course's card (0 of 18 fit): nothing was placed." **With more than one
course drawn there and pars on fewer than half the holes, nothing can be told**: "OpenStreetMap has more than
one course drawn here, and too few pars to tell which is this one: nothing was placed." And with more than one
course drawn, a hole whose par is not the card's is left out. One course alone, drawn without pars, is placed as
drawn. Nothing drawn: "OpenStreetMap has no golf holes drawn here." **What stays possible**, and why the lines say
"Look at them": (1) two courses side by side, and a hole of this course is not drawn: the other course's hole of
that number can still be taken when its par fits the card or is not on the map, and one of these holds — two
holes in a row of this course are not drawn (or its first or last hole and the one beside it); this course's
green before it lies within twice the other course's own walk to that tee; or the other course has nine holes
and this course's 9 is not drawn, so that its 9th leads straight to this course's 10th. And the other way round:
where another course's green lies less than half as far from one of this course's tees as its own green before
it, that hole is left out ("Not found there"). (2) no
number drawn twice: a lone hole of another course anywhere in the circle asked, with a number this course lacks,
is taken — and a course that is not drawn at all is replaced by the one course that is, when the map has no pars
to compare; (3) one number drawn twice (a doubled line, a practice hole) makes the map count as "more than one
course": a course without pars on the map is then not placed, and a hole whose par lags the card is left out;
(4) a round that passes is not taken when a bigger round with more fitting pars does not pass (17 holes of this
course with few pars, 18 of a neighbour with many): the line then says the pars do not fit.

**What is laid onto the course.** A hole that is not whole on the map — no tee, or no green (also a hole half
tapped) — gets its tee (the line's first place), its green, up to six bends (of more, six spread evenly along the
hole), and the green's edge. The green is the middle of the green's outline when that is the hole's own green —
it lies inside the outline and within 40 metres of the line's end; on a big green shared by two holes the line's
end stays the green; an outline the line does not end on, and whose middle is far, is another green's and is not
taken. **A hole that is on the map already, with tee and green, keeps its places**; it only gets the green's
edge, and only when its green lies inside that edge. The lines: "From OpenStreetMap: 16 of 18 holes placed. 2
were on the map already and stay." · "… Not found there: holes 17 and 18." (not drawn, or not told apart from a
course beside) · "The holes were on the map already and stay where they are. 12 greens got their edge from
OpenStreetMap, for front and back." · "Every hole OpenStreetMap has was on the map already. Nothing was changed."
· "OpenStreetMap has no hole of this course drawn."

**When it does not work** the line says why: no internet, the service busy ("Try again in a minute"), no answer,
or an answer that could not be read. In the editor it adds: "After Save you can fetch them on "Place the holes"."
Two more words in the editor, so nothing is dropped silently: when 9 or 18 holes is switched while the app looks,
"The number of holes was changed while the app looked on OpenStreetMap: no hole was placed."; and when Save is
pressed while it still looks, a question comes up — "Still looking for the holes" with "Save now" (saves the
course as it is, maybe without its holes on the map) and "Wait" (also Escape on the Mac). The question goes away by
itself when the look ends. When holes were placed, the editor's line ends "Look at them on "Place the holes" after
Save." (the editor has no picture).

Rules: `MapHoles.swift` (tests `MapHolesTests`: an invented answer with two rows of holes, a hole drawn
backwards, a "Hole 3", and a nine-hole short course beside it that must not be picked; a real answer can be read
from a file outside the repository, skipped otherwise). The question: `MapService.swift`.

## 23. Metres to the front and back of the green (new in 0.5)

Where a hole's green has its edge (section 22), the distance line on the hole's picture reads **"Front 139 ·
Middle 148 · Back 157 m"** instead of "148 m to the middle of the green", and the edge is drawn on the picture
as a thin white ring (also on "Place the holes").

**How it is measured.** A straight line from where the player stands to the middle of the green is crossed with
the edge: the nearest crossing is the front, the farthest the back. So front and back are those of the green
as it lies before the player, wherever on the hole they stand. The middle is the same figure as before.

**When only the middle shows.** No edge known; the position is rough (worse than 15 metres: "About 150 m to the
middle of the green"); the player stands on the green; or the edge does not hold the green's middle. A green
that is moved or taken back by hand on "Place the holes" loses its edge. More than 1500 metres away it reads "You
are not at this hole", as before.

Rules: `GreenEnds`, `GreenDistance.line` in `Geo.swift`. The invented course of the pictures has a ring of 11
metres round every green.

## 24. The club's web page (new in 0.5)

A course has the field **Club's web page (not needed)** in the editor, beside the compass. The course search
fills it when its list names a page for the club (it does for about four clubs in ten; it is the club's home
page). Any address can be typed or pasted — the page with the club's scorecard, for example.

**What is accepted.** A web address beginning with http or https (a bare "www.club.se" gets "https://" put
before it), with a host that has a dot, no name-and-password in it, no spaces, at most 300 letters. Anything else
stops Save with "The club's web page must be a web address like www.club.se — or leave it empty."

**Where it shows.** In the editor, "Open" beside the field; on the course page the button **The club's page**
with the line "Opens club.se in your browser" (the host, without "www."). Both open the system's browser.

## 25. The rating and slope of each nine (new in 0.5)

On an 18-hole course each tee has four more fields in the editor: **Rating 1–9**, **Slope 1–9**, **Rating
10–18**, **Slope 10–18** — from the club's slope table for nine holes. A round of the first or the second nine on
that tee then gets its strokes by the handicap rule for nine holes (section 8: half the index × the nine's slope
÷ 113 + the nine's rating − the nine's par); a tee without them gets half of the 18-hole figure, as before.

**What is accepted.** Rating and slope of a nine only as a pair; a slope from 55 to 155; a rating from 20 to 50.
Otherwise Save says which tee and which nine. A nine's rating counts only on a tee that also has its course
rating and slope for 18 holes (a tee without those gives no strokes, and the editor says so). A course saved
with 9 holes after it had 18 on the page loses the ratings of its nines at Save (the fields no longer show, and a figure
that cannot be seen must not give strokes); a 9-hole course that came with them from a file keeps them. On a 9-hole course the four fields do not show; a nine's rating
that a file brought in for such a course is kept and used as before (section 8). The course page lists
them under the tees ("Rating and slope of nine holes — Yellow: holes 1–9 35.2 / 124, holes 10–18 34.9 / 126.").
The course search fills them when the service has them (it has for few courses) and says so in its line ("1 tee
with the rating of each nine.").

## 26. Check a course against the internet (new in 0.5)

**Change this course** has the button **Check against the internet** (the globe) where a new course has "Find the
course on the internet". It opens the same search, with the course's name typed in; he taps the course. A course
that was found or checked before is fetched at once by the id the app remembered — one question instead of two.

**The page "What differs".** The service's course at the top ("at golfcourseapi.com, beside your Birch Hill");
men's and ladies' tees to choose when the service has both (it opens with the list that fits his tees better);
then one orange line — "4 things differ. Switch on what you want to take." or "Nothing differs: every number the
service has is the same as here." — and **one line with a switch for each difference**:
"Par: hole 3 from 4 to 3" · "Index: holes 4, 7 and 12" · "White: course rating and slope 71.9 / 131 → 72.3 / 133"
· "White, holes 1–9: rating and slope none → 36.0 / 131" · "White: metres, hole 4 from 370 to 385" (more than
three holes: how many, and the tee's total before and after) · "A tee that is not here: Red (66.4 / 115, 4995 m)"
· "The club's web page: birchhill.example". A tee of his is matched with the service's by its name, else by the
same rating and slope, else by the same length; a tee of his the service lacks is named under the list and stays.

**The switches.** What fills a gap (a rating where he has none, the club's page) is on from the start; what would
replace a number of his is off. The main button counts them: "Take 2 changes" / "Take nothing" / "Back to the
course". It puts what is switched on into the editor, whose line then reads "Taken from golfcourseapi.com: 2
changes. Check them, then press Save." **Nothing is saved before Save; Cancel throws it away.** The course
remembers which course of the service it is, and where it lies, only when it plainly is that course: something
was taken from it, or nothing differs at all. "Take nothing" leaves no trace, so a wrong tap in the list is not
remembered. A course with another number of holes at the service cannot be laid beside his; the page says so and
nothing is taken or remembered. Rounds already played keep their own card.

Rules: `CourseCheck.swift` (tests in `MapHolesTests`). Screens: `CourseCheckPage` in `CourseFinder.swift`.
Screen test: `testCheckingACourseAgainstTheInternet` (Change → check → a course → a switch → Take → Save).

## 27. Nothing goes wrong on the course (new in 0.6)

A whole round was gone through for what can go wrong. What changed:

- **A device that needs an update still scores.** When a newer version of the app has saved the shared file
  (`needsUpdate`), starting a round, saving, changing and taking away a hole, the round's note, finishing and
  removing a round all work. The rounds changed that way are written at once to a file of their own on this device,
  `golf-waiting.json` (outside iCloud; `writeWaitingRounds`), because this older version may write neither the shared
  file nor its own full copy then. Every start lays that file into the data (newest save of each hole wins). After
  the update the first save of this device's own copy holds the rounds too; the file is then removed and the shared
  file gets them. A file that cannot be read is set aside, never written over. The first screen and the hole screen
  say where the round is kept. Courses, notes for holes, the handicap and safety copies wait for the update.
  Limit: a round **begun by the newer version** and played on here loses what that version added to rounds, if
  anything.
- **A double tap on Next hole** counts once: for 0.8 seconds after a hole has come on the screen the button does
  nothing. (It stays under the finger, and a second tap saved the next hole at par, or finished the round.)
- **Picked up, tapped twice**, brings back the strokes and putts counted before.
- **Not played: take the score away** (eraser) on the page "Change hole N", for a hole that has a score; asks first.
  The hole keeps the time of the removal, so an older copy on another device does not bring the score back.
- **Each page opens once**, however quickly its button is tapped twice (`Nav.open`).
- **Start a round** names each course that cannot be played yet with what is missing, and answers with "Not saved"
  and the reason when no round can start (one is being played already, perhaps from another device).
- **The position**: every reading is taken (no 2-metre filter: a player standing still got no better position), the
  iPhone may not pause reading by itself, a failed or useless reading (over 100 m off) leaves the last one for up to
  30 seconds (`GreenDistance.tooOld`), a rough one (over 15 m off) replaces a good one only after 10 seconds, and reading stops the moment the app leaves the screen. The line changes only for a step
  of 2 metres or when the position becomes good or rough (`GreenDistance.isNews`).
- **An index or a length that was missing** when the round started is filled in when the round gets its strokes; one
  that was there is never changed.

Rules: `DataGuard.waitingRounds` / `takingIn`, `GreenDistance.isNews`; tests `HardeningTests`. Screen tests:
`testARoundIsPlayedWhileTheAppNeedsAnUpdate`, `testWrongTapsDoNoHarm`.

## 28. Open on the hole, any hole, ready for the round, a round left over (new in 0.7)

**The app opens on the hole.** When the app starts, or comes back after 60 seconds or more in the background, it goes
straight to the hole screen if a round of **today** is in progress and is scored on **this** device (it was
started here, a hole was saved on the hole screen here, or strokes typed here wait to be saved). Another device, such as a Mac at home, opens on the first screen as
always. It never happens over an open page or sheet: only from the first screen. Back leads to the first screen.
`Store.roundToOpenOn`, `RootView.openOnTheHole`. When the round turns out to be finished on another device, the hole
screen gives way to Your round — unless numbers typed here are not saved yet: those stay on
the screen, a line says that the round is finished, and the button reads **Save this hole**. A round played past
midnight counts as left over from then on (limit).

**Any hole from the card.** In a round being played, a tap on an open hole ("–") opens the hole screen on it; a tap
on a played hole opens "Change hole N" as before. In a finished round every tap changes the hole. Numbers typed for
the hole that is left and not saved yet are saved first (`Store.goTo`). "Next hole" then takes the next open hole
after it, and after the last one the first open hole: a round begun on hole 10 runs 10–18, then 1–9. Where no hole is
kept on the device, the hole to play next is the first open one after the hole **saved last** (`Round.nextHole`).

**Ready for the round** (page, green; button on the first screen while no round is on and a course exists). It lists
only what is missing; a row with nothing missing says so.

- Handicap: none typed, or read more than 30 days ago → **Type it** opens the handicap sheet.
- Metres to the green (iPhone and iPad): switched off → **Show my distance**, and the device asks for the position
  here, at home; not allowed, or only roughly → **Settings** opens the device's settings of the app.
- Each course, the one played last on top: what stops a round there (no tee, a par missing), missing or doubled
  indexes, tees without course rating and slope, holes not on the map → **Open** opens the course.
- A line when the app needs an update, and one that the satellite picture needs internet.

It does not look at the internet, the battery, or whether a course's numbers are right. No tick is used: a tick means
"fairway hit" in this app.

**A round left over.** A round in progress from a day before today shows on the first screen as **Not finished: your
round of 26 Dec 2026** with **Finish this round** (the same question as on the card: holes not played, a hole saved
first) and **Go on with hole N**. Without any score it has **Remove this round** in place of Finish. It keeps the day
it was played. The app does not open on the hole of such a round.

Rules: `ReadyCheck.swift`, `Round.nextHole`; tests `ReadyCheckTests`. Screen tests:
`testAnyHoleReadyAndYesterdaysRound`, `testRealStartARoundSurvivesStoppingTheApp`.

## Its own address (new in 0.7.1, 31 Dec 2026)
- `amsgolf://` opens the app on iPhone, iPad and Mac (CFBundleURLTypes). AMS Walk Through uses it for its step.
- The app comes up as it was left: the address itself opens or closes no page and changes no data. While a round is on, the rule of section 28 still opens the hole. Anything unknown after the address is ignored.
- On the Mac the address comes to the main window; no second window opens.

## 0.7.2 (build 10), 2 Jan 2027: repairs

- Found by reading the code, never seen happening. `Store.load()`, no file found, this device holds records, 45 seconds without iCloud's list: the store goes on, but the first write waits (`startedEmpty`) until iCloud has listed its folder or the file turns up. The device's own copy is written as always; it looks again every 20 seconds. "No file" counts only 30 seconds after iCloud's first empty answer, because a new device's first list is often empty; a file that iCloud lists but has not brought yet holds the write too. "Start without waiting" goes the same way.
