import Foundation

// Reads a paper scorecard from the words a text recogniser found on a photo of it. It is a helper for typing, not
// a clever importer: a number that does not fit its place is left out (he types it), never guessed.
//
// Both ways a card is printed work with ONE set of rules: the holes across the page, or — with the page turned on
// its side in the arithmetic — the holes down the page. The hole numbers are found first; they say where every
// hole's column is. Everything else is read only where it stands in one of those columns.

/// One word on the photo: its text and its box, 0…1 of the picture, measured from the top left corner.
public struct CardWord: Equatable, Sendable {
    public var text: String
    public var x, y, width, height: Double
    public init(_ text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text; self.x = x; self.y = y; self.width = width; self.height = height
    }
}

/// What was read from a scorecard. A hole that is missing was not read.
public struct CardReading: Equatable, Sendable {
    /// One row (or column) of metres, with its name as printed ("Gul", "57"); "" when the card gives none.
    public struct MetresRow: Equatable, Identifiable, Sendable {
        public var id: Int
        public var name: String
        public var metres: [Int: Int]
        public init(id: Int, name: String, metres: [Int: Int]) { self.id = id; self.name = name; self.metres = metres }
        /// "Gul: 345, 160, 480" — the name and the first three numbers, so he can find the row on the card.
        public var shown: String {
            let first = metres.sorted { $0.key < $1.key }.prefix(3).map { String($0.value) }.joined(separator: ", ")
            return (name.isEmpty ? "No name" : name) + ": " + first
        }
    }
    /// 9 or 18; nil when the photo does not show the whole card.
    public var holeCount: Int?
    public var par: [Int: Int]
    public var index: [Int: Int]
    public var rows: [MetresRow]
    /// Plain sentences about what does not add up or was left out.
    public var notes: [String]

    public init(holeCount: Int? = nil, par: [Int: Int] = [:], index: [Int: Int] = [:], rows: [MetresRow] = [], notes: [String] = []) {
        self.holeCount = holeCount; self.par = par; self.index = index; self.rows = rows; self.notes = notes
    }
    public var isEmpty: Bool { par.isEmpty && index.isEmpty && rows.isEmpty }

    /// The row that belongs to a tee by its name (Yellow = Gul); nil when none does, or more than one.
    public func row(forTee name: String) -> MetresRow? {
        let fits = rows.filter { CardReader.sameTee($0.name, name) }
        return fits.count == 1 ? fits[0] : nil
    }
}

// MARK: - Into the editor

/// What a reading changes in the editor's hole rows, and the words that say so.
public struct CardFill: Equatable, Sendable {
    public var holes: [Hole]
    /// Which row of metres each tee got, by the tee's id.
    public var rowOfTee: [String: Int]
    public var sentence: String
}

extension CardReading {
    /// Fills the holes 1…`count` with what was read: only the fields that were read, and metres only for a tee
    /// whose name is the row's name.
    public func fill(_ holes: [Hole], count: Int, tees: [Tee]) -> CardFill {
        var out = holes, replaced = false, pars = 0, indexes = 0
        var lengths: [(String, Int)] = [], rowOfTee: [String: Int] = [:]
        for i in out.indices where out[i].number <= count {
            let n = out[i].number
            if let v = par[n] { replaced = replaced || (out[i].par != 0 && out[i].par != v); out[i].par = v; pars += 1 }
            if let v = index[n] { replaced = replaced || (out[i].index != 0 && out[i].index != v); out[i].index = v; indexes += 1 }
        }
        for t in tees {
            guard let r = row(forTee: t.name), !rowOfTee.values.contains(r.id) else { continue }
            rowOfTee[t.id] = r.id
            for (n, v) in r.metres where n <= count { if let old = out.first(where: { $0.number == n })?.lengths[t.id], old != v { replaced = true } }
            out = CardReading.fill(out, count: count, teeID: t.id, from: r)
            lengths.append((t.name, r.metres.keys.filter { $0 <= count }.count))
        }
        guard !isEmpty else { return CardFill(holes: holes, rowOfTee: [:], sentence: CardReading.nothingRead) }

        // "par for 18 holes, index for 18, metres for 16" — the word "holes" once.
        var parts: [String] = [], said = false
        func part(_ what: String, _ n: Int) {
            guard n > 0 else { parts.append("no " + what); return }
            parts.append("\(what) for \(n)" + (said ? "" : n == 1 ? " hole" : " holes")); said = true
        }
        part("par", pars); part("index", indexes)
        for (name, n) in lengths { part(tees.count > 1 ? "metres (\(name))" : "metres", n) }
        if rows.isEmpty { part("metres", 0) }
        var s = "Read from the photo: " + parts.joined(separator: ", ") + "."
        if replaced { s += " This replaced what was typed." }
        let open = tees.filter { rowOfTee[$0.id] == nil }.map { $0.name.isEmpty ? "the tee" : $0.name }
        if !open.isEmpty && rows.contains(where: { !rowOfTee.values.contains($0.id) }) { s += " Choose the row of metres for \(open.joined(separator: " and ")) below." }
        for n in notes { s += " " + n }
        s += " Check every number before you save."
        return CardFill(holes: out, rowOfTee: rowOfTee, sentence: s)
    }

    /// One tee's metres from the row he chose. A hole that was not read keeps what was typed — but not a number
    /// from the row chosen by mistake just before (`instead`), or two rows would be mixed.
    public static func fill(_ holes: [Hole], count: Int, teeID: String, from row: MetresRow, instead: MetresRow? = nil) -> [Hole] {
        holes.map { h in
            var h = h
            guard h.number <= count else { return h }
            if let old = instead?.metres[h.number], h.lengths[teeID] == old { h.lengths[teeID] = nil }
            if let v = row.metres[h.number] { h.lengths[teeID] = v }
            return h
        }
    }

    public static let nothingRead = "Nothing could be read from this photo. Take it straight from above, in good light, and try again."

    /// An invented card for the screen test: 18 holes, one row of metres that is "Yellow", one that is no tee's name.
    public static let sample = CardReading(
        holeCount: 18,
        par: Dictionary(uniqueKeysWithValues: zip(1...18, [4, 3, 5, 4, 4, 3, 4, 5, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5])),
        index: Dictionary(uniqueKeysWithValues: zip(1...18, [7, 17, 3, 11, 1, 15, 9, 5, 13, 8, 2, 18, 4, 12, 6, 16, 10, 14])),
        rows: [MetresRow(id: 0, name: "Gul", metres: Dictionary(uniqueKeysWithValues: zip(1...16, [333, 147, 468, 351, 372, 139, 318, 455, 340, 329, 381, 152, 476, 344, 365, 128]))),
               MetresRow(id: 1, name: "49", metres: Dictionary(uniqueKeysWithValues: zip(1...18, [301, 122, 431, 315, 340, 118, 290, 420, 309, 300, 345, 131, 440, 312, 333, 107, 298, 433])))])
}

public enum CardReader {
    public static let metresRange = 50...700

    // MARK: Reading

    public static func read(_ words: [CardWord]) -> CardReading { read(pages: [words]) }

    /// Several pages are one card (its front and its back).
    public static func read(pages: [[CardWord]]) -> CardReading {
        var best: [Int: Nine] = [:]
        for page in pages {
            // No scorecard has thousands of words; a photo of a newspaper must not keep him waiting.
            let words = page.count > 1500 ? Array(page.prefix(1500)) : page
            let across = nines(words, down: false), down = nines(words, down: true)
            let chosen = down.map(\.found).reduce(0, +) > across.map(\.found).reduce(0, +) ? down : across
            for n in chosen where n.found > (best[n.first]?.found ?? 0) { best[n.first] = n }
        }
        guard !best.isEmpty else { return CardReading() }

        var out = CardReading()
        let all = best.values.sorted { $0.first < $1.first }
        for n in all {
            out.par.merge(n.par) { a, _ in a }
            out.index.merge(n.index) { a, _ in a }
            out.notes += n.notes
            var taken = Set<Int>()
            for r in n.rows {
                // The back nine's "Gul" goes on in the front nine's "Gul".
                if let i = out.rows.indices.first(where: { !taken.contains($0) && !r.name.isEmpty && fold(out.rows[$0].name) == fold(r.name)
                                                            && out.rows[$0].metres.keys.allSatisfy { $0 < n.first } }) {
                    out.rows[i].metres.merge(r.metres) { a, _ in a }; taken.insert(i)
                } else {
                    out.rows.append(.init(id: out.rows.count, name: r.name, metres: r.metres)); taken.insert(out.rows.count - 1)
                }
            }
        }
        // An index is one hole's alone: a number read twice is wrong at least once, so both stay empty.
        let twice = Dictionary(grouping: out.index.values, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
        if !twice.isEmpty {
            out.index = out.index.filter { !twice.contains($0.value) }
            out.notes.append("Index \(twice.map(String.init).joined(separator: " and ")) was read on more than one hole and is left empty.")
        }
        if best[1] != nil && best[10] != nil { out.holeCount = 18 }
        else if let n = best[1], !n.hasMore { out.holeCount = 9 }
        else { out.notes.append(best[1] != nil ? "Only holes 1–9 could be read. If the course has no more, choose 9 holes." : "Only holes 10–18 could be read.") }
        out.notes = out.notes.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        return out
    }

    // MARK: Tee names

    private static let colours: [String: String] = [
        "yellow": "yellow", "gul": "yellow", "gula": "yellow", "red": "red", "rod": "red", "roda": "red",
        "white": "white", "vit": "white", "vita": "white", "blue": "blue", "bla": "blue", "blaa": "blue",
        "orange": "orange", "black": "black", "svart": "black", "svarta": "black", "green": "green", "gron": "green", "grona": "green",
    ]

    /// Is the row's printed name this tee? The same words, or the same one colour in English or Swedish.
    public static func sameTee(_ a: String, _ b: String) -> Bool {
        let x = fold(a), y = fold(b)
        guard !x.isEmpty, !y.isEmpty else { return false }
        if x == y { return true }
        func colour(_ s: String) -> String? {
            let found = Set(tokens(s).compactMap { colours[$0] })
            return found.count == 1 ? found.first : nil
        }
        guard let c = colour(a), c == colour(b) else { return false }
        // "Yellow 57" and "Yellow 49" are two different tees.
        let n = tokens(a).compactMap { Int($0) }, m = tokens(b).compactMap { Int($0) }
        return n.isEmpty || m.isEmpty || n == m
    }

    /// Apple's recogniser writes some letters in Russian ("Hсp" with a Russian с): they look the same to him.
    private static let lookAlike: [Character: Character] = ["а": "a", "с": "c", "е": "e", "о": "o", "р": "p", "х": "x", "у": "y",
                                                            "н": "h", "к": "k", "м": "m", "т": "t", "в": "b", "і": "i"]

    static func tokens(_ s: String) -> [String] {
        String(s.lowercased().map { lookAlike[$0] ?? $0 })
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
    private static func fold(_ s: String) -> String { tokens(s).joined() }

    // MARK: One nine

    /// Nine holes read from one page: 1–9 or 10–18.
    private struct Nine {
        var first: Int
        var par: [Int: Int] = [:], index: [Int: Int] = [:]
        var rows: [(name: String, metres: [Int: Int])] = []
        var notes: [String] = []
        /// The card names a second nine that was not read.
        var hasMore = false
        var found: Int { par.count + index.count + rows.reduce(0) { $0 + $1.metres.count } }
    }

    /// A word as the rules see it: `along` the holes and `side` = which row, whichever way the card is printed.
    private struct Mark {
        var text: String
        var number: Int?
        var hole: Int?
        var along, side, deep: Double
    }

    /// The line of hole numbers of one nine, and where each hole's column is.
    private struct Axis {
        var first: Int
        var side: Double
        var columns: [Double]
        var pitch: Double
        var hits: Int
        func hole(at along: Double) -> Int? {
            guard let i = columns.indices.min(by: { abs(columns[$0] - along) < abs(columns[$1] - along) }),
                  abs(columns[i] - along) < pitch * 0.42 else { return nil }
            return first + i
        }
    }

    /// Digits only (a full stop, a comma or "m" after them is dropped). "S" is not made a 5: that would be a guess.
    static func number(_ text: String) -> Int? {
        var t = text.trimmingCharacters(in: CharacterSet(charactersIn: ".,:;|()[]*'\" "))
        if t.count > 1, t.last == "m" { t.removeLast() }
        guard (1...4).contains(t.count), t.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(t)
    }

    /// A hole number may be read with letters that look like digits: its place in the line proves it.
    private static func holeNumber(_ text: String) -> Int? {
        if let n = number(text) { return (1...18).contains(n) ? n : nil }
        guard text.count <= 2 else { return nil }
        let like: [Character: Character] = ["l": "1", "I": "1", "i": "1", "|": "1", "O": "0", "o": "0", "S": "5", "s": "5", "B": "8", "Z": "2", "z": "2"]
        guard let n = Int(String(text.map { like[$0] ?? $0 })), (1...18).contains(n) else { return nil }
        return n
    }

    private static func middle(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.sorted()[v.count / 2] }

    /// A photo is never quite straight: finds the lean that puts the numbers best in line, and takes it out.
    private static func straightened(_ marks: [Mark]) -> [Mark] {
        let numbers = marks.filter { $0.number != nil }
        let bin = middle(numbers.map(\.deep)) * 0.5
        guard numbers.count > 8, bin > 0 else { return marks }
        func score(_ lean: Double) -> Int {
            var total = 0
            for shift in [0.0, 0.5] {
                var counts: [Int: Int] = [:]
                for m in numbers { counts[Int(((m.side + lean * m.along) / bin + shift).rounded(.down)), default: 0] += 1 }
                total += counts.values.reduce(0) { $0 + $1 * $1 }
            }
            return total
        }
        var best = 0.0, bestScore = Double(score(0)) * 1.05
        for step in 1...60 {
            for lean in [Double(step) * 0.003, Double(step) * -0.003] {
                let s = Double(score(lean))
                if s > bestScore { best = lean; bestScore = s }
            }
        }
        return best == 0 ? marks : marks.map { var m = $0; m.side += best * m.along; return m }
    }

    /// Words that stand in one line, top to bottom.
    private static func lines(_ marks: [Mark], within room: Double) -> [[Mark]] {
        var out: [[Mark]] = []
        var sum = 0.0
        for m in marks.sorted(by: { $0.side < $1.side }) {
            if let last = out.last, m.side - sum / Double(last.count) <= room { out[out.count - 1].append(m); sum += m.side }
            else { out.append([m]); sum = m.side }
        }
        return out
    }

    private static func nines(_ words: [CardWord], down: Bool) -> [Nine] {
        var marks = words.compactMap { w -> Mark? in
            let t = w.text.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty, [w.x, w.y, w.width, w.height].allSatisfy(\.isFinite) else { return nil }
            let cx = w.x + w.width / 2, cy = w.y + w.height / 2
            return Mark(text: t, number: number(t), hole: holeNumber(t), along: down ? cy : cx, side: down ? cx : cy, deep: down ? w.width : w.height)
        }
        // The recogniser sometimes finds the same word twice in the same place.
        marks = marks.reduce(into: []) { kept, m in
            if !kept.contains(where: { $0.text == m.text && abs($0.along - m.along) < m.deep * 0.3 && abs($0.side - m.side) < m.deep * 0.3 }) { kept.append(m) }
        }
        // Straight along the rows, then straight along the columns.
        marks = straightened(marks)
        marks = straightened(marks.map(turned)).map(turned)

        let room = middle(marks.filter { $0.number != nil }.map(\.deep)) * 0.6
        guard room > 0 else { return [] }
        let holeLines = lines(marks.filter { $0.hole != nil }, within: room)
        let axes = [1, 10].compactMap { first in
            holeLines.compactMap { axis(in: $0, first: first) }.max { $0.hits < $1.hits }
        }
        return axes.map { a in read(a, other: axes.first { $0.first != a.first }, marks: marks, room: room, down: down) }
    }

    /// The lean across the rows is taken out by the same rule with the two directions changed over.
    private static func turned(_ m: Mark) -> Mark { var t = m; t.along = m.side; t.side = m.along; return t }

    /// Do these numbers count 1, 2, 3 … at even steps? At least six of the nine must stand where they should.
    private static func axis(in line: [Mark], first: Int) -> Axis? {
        let marks = line.filter { (first..<first + 9).contains($0.hole!) }
        guard marks.count >= 6, marks.count <= 60 else { return nil }
        var best: [Mark] = []
        for a in marks {
            for b in marks where b.hole! > a.hole! {
                let pitch = (b.along - a.along) / Double(b.hole! - a.hole!)
                guard pitch > 0 else { continue }
                var hit: [Int: Mark] = [:]
                for m in marks where abs(a.along + pitch * Double(m.hole! - a.hole!) - m.along) < pitch * 0.25 { hit[m.hole!] = m }
                if hit.count > best.count { best = Array(hit.values) }
            }
        }
        guard best.count >= 6 else { return nil }
        // The straight line through them says where a hole number that was not read stands.
        let n = Double(best.count), mx = best.reduce(0) { $0 + Double($1.hole!) } / n, my = best.reduce(0) { $0 + $1.along } / n
        let pitch = best.reduce(0) { $0 + (Double($1.hole!) - mx) * ($1.along - my) } / best.reduce(0) { $0 + pow(Double($1.hole!) - mx, 2) }
        let columns = (first..<first + 9).map { h in best.first { $0.hole == h }?.along ?? my + pitch * (Double(h) - mx) }
        return Axis(first: first, side: best.reduce(0) { $0 + $1.side } / n, columns: columns, pitch: pitch, hits: best.count)
    }

    private static let sumWords: Set<String> = ["out", "ut", "in", "total", "tot", "totalt", "summa", "sum"]

    private static func read(_ axis: Axis, other: Axis?, marks: [Mark], room: Double, down: Bool) -> Nine {
        var nine = Nine(first: axis.first)
        var from = -Double.infinity, to = Double.infinity
        /// Where the column of the first hole in this line stands: the rows' names come before it.
        var start = axis.columns[0]
        if let o = other {
            if abs(o.side - axis.side) < room * 2 {
                // All 18 in one line: the names stand once, before hole 1.
                start = min(start, o.columns[0])
            } else if o.columns[0] < axis.columns[8] && axis.columns[0] < o.columns[8] {
                // Two blocks, one after the other: each has its own rows, starting at its hole numbers.
                if o.side > axis.side { to = o.side - room } else { from = axis.side - room }
            }
        }
        let mine = marks.filter { $0.side > from && $0.side < to }
        let onAxis = mine.filter { abs($0.side - axis.side) <= room * 1.5 }
        let cells = mine.filter { abs($0.side - axis.side) > room && $0.number != nil && axis.hole(at: $0.along) != nil }
        let rows = lines(cells, within: room).filter { $0.count >= 3 }
        guard !rows.isEmpty else { return nine }
        let sides = rows.map { r in r.reduce(0) { $0 + $1.side } / Double(r.count) }

        // Each word before hole 1 names the row it is nearest to.
        var names: [[Mark]] = rows.map { _ in [] }
        var labels = mine.filter { $0.along < start - axis.pitch * 0.5 }
        if down {
            // Above the columns only the lines right over hole 1 are names; the club's name stands higher.
            var edge = start
            labels = labels.sorted { $0.along > $1.along }.filter { m in
                guard edge - m.along <= axis.pitch * (edge == start ? 2.6 : 1.1) else { return false }
                edge = m.along; return true
            }
        }
        for m in labels {
            guard let i = sides.indices.min(by: { abs(sides[$0] - m.side) < abs(sides[$1] - m.side) }),
                  abs(sides[i] - m.side) < abs(axis.side - m.side), abs(sides[i] - m.side) <= max(room * 1.3, down ? m.deep / 2 : 0) else { continue }
            names[i].append(m)
        }

        // The column of the sums, to check against — never to fill in a number.
        func sumColumn(_ words: Set<String>) -> Double? { onAxis.first { words.contains(fold($0.text)) && $0.along > axis.columns[8] }?.along }
        let sumAt = sumColumn(axis.first == 1 ? ["out", "ut"] : ["in"]) ?? (axis.first == 1 && other == nil ? sumColumn(["total", "tot", "totalt", "summa", "sum"]) : nil)
        nine.hasMore = axis.first == 1 && other == nil && (sumColumn(["out", "ut", "in"]) != nil
            || onAxis.filter { ($0.hole ?? 0) > 9 && $0.along > axis.columns[8] }.count >= 3)

        var parRows = 0, indexRows = 0
        for (i, row) in rows.enumerated() {
            // Read as printed: line by line above a column, left to right before a row.
            func place(_ m: Mark) -> (Double, Double) { down ? ((m.along / (axis.pitch * 0.5)).rounded(), m.side) : (0, m.along) }
            let words = names[i].sorted { place($0) < place($1) }.map(\.text)
            let folded = words.flatMap(tokens)
            func values(_ range: ClosedRange<Int>) -> [Int: Int] {
                var byHole: [Int: Set<Int>] = [:]
                for m in row { byHole[axis.hole(at: m.along)!, default: []].insert(m.number!) }
                // Two different numbers in one place: which one is right cannot be known.
                return byHole.compactMapValues { $0.count == 1 && range.contains($0.first!) ? $0.first : nil }
            }
            func check(_ v: [Int: Int], _ what: String) {
                guard v.count == 9, let at = sumAt,
                      let printed = mine.filter({ $0.number != nil && abs($0.side - sides[i]) <= room && abs($0.along - at) < axis.pitch * 0.6 }).first?.number else { return }
                let sum = v.values.reduce(0, +)
                if sum != printed { nine.notes.append("\(what) of holes \(axis.first)–\(axis.first + 8) adds up to \(sum), but the card says \(printed).") }
            }
            if folded.contains("par") {
                let v = values(Course.pars)
                guard v.count >= 3 else { continue }
                parRows += 1
                if parRows == 1 { nine.par = v; check(v, "The par") }
            } else if folded.contains(where: { ["hcp", "si", "idx", "handicap", "hcpindex", "strokeindex"].contains($0) || $0.hasSuffix("ndex") }) {
                let v = values(1...18)
                guard v.count >= 3 else { continue }
                indexRows += 1
                if indexRows == 1 { nine.index = v }
            } else {
                let v = values(metresRange)
                guard v.count >= 3, v.count * 2 > row.count else { continue }
                if folded.contains(where: { ["yards", "yard", "yds", "yd"].contains($0) }) {
                    nine.notes.append("A row in yards was left out."); continue
                }
                let name = rowName(words)
                nine.rows.append((name, v)); check(v, name.isEmpty ? "A row of metres" : "The row \(name)")
            }
        }
        if parRows > 1 { nine.notes.append("The card has \(parRows) rows of par; the first was read.") }
        if indexRows > 1 { nine.notes.append("The card has \(indexRows) rows of index; the first was read.") }
        return nine
    }

    /// "Yellow 57", as printed. At most one number: more are the lengths of holes that could not be placed.
    private static func rowName(_ words: [String]) -> String {
        var out: [String] = [], numbers = 0
        for w in words {
            if number(w) != nil { numbers += 1; if numbers > 1 { break } }
            out.append(w)
        }
        return out.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " :.,|-–"))
    }
}
