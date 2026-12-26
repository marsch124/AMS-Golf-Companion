import XCTest
@testable import GolfCore

// A photo of a scorecard fills the editor: only numbers that fit their place, never a guess. Every card is invented.
final class CardReaderTests: XCTestCase {
    /// A printed table as words: one string a line, cells between "|". An empty cell is no word.
    private func words(_ table: [String]) -> [CardWord] {
        table.enumerated().flatMap { y, line in
            line.components(separatedBy: "|").enumerated().flatMap { x, cell -> [CardWord] in
                let parts = cell.split(separator: " ").map(String.init)
                return parts.enumerated().map { i, t in
                    let w = 0.008 * Double(t.count), centre = 0.04 + 0.042 * Double(x) + (Double(i) - Double(parts.count - 1) / 2) * 0.03
                    return CardWord(t, x: centre - w / 2, y: 0.1 + 0.04 * Double(y), width: w, height: 0.02)
                }
            }
        }
    }
    /// The same table with its rows as columns.
    private func turned(_ table: [String]) -> [String] {
        let cells = table.map { $0.components(separatedBy: "|") }
        return (0..<(cells.map(\.count).max() ?? 0)).map { c in cells.map { c < $0.count ? $0[c] : "" }.joined(separator: "|") }
    }
    private func list(_ v: [Int: Int]) -> [Int] { v.sorted { $0.key < $1.key }.map(\.value) }

    private let english = [
        "Hole|1|2|3|4|5|6|7|8|9|Out|10|11|12|13|14|15|16|17|18|In|Total",
        "Yellow|333|147|468|351|372|139|318|455|340|2923|329|381|152|476|344|365|128|310|470|2955|5878",
        "Par|4|3|5|4|4|3|4|5|4|36|4|4|3|5|4|4|3|4|5|36|72",
        "Index|7|17|3|11|1|15|9|5|13||8|2|18|4|12|6|16|10|14||",
    ]
    private let par = [4, 3, 5, 4, 4, 3, 4, 5, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5]
    private let index = [7, 17, 3, 11, 1, 15, 9, 5, 13, 8, 2, 18, 4, 12, 6, 16, 10, 14]
    private let yellow = [333, 147, 468, 351, 372, 139, 318, 455, 340, 329, 381, 152, 476, 344, 365, 128, 310, 470]

    func testBothLayoutsReadTheSameAndTheSumsAreLeftOut() {
        for table in [english, turned(english)] {
            let r = CardReader.read(words(table))
            XCTAssertEqual(r.holeCount, 18)
            XCTAssertEqual(list(r.par), par); XCTAssertEqual(list(r.index), index)
            XCTAssertEqual(r.rows.map(\.name), ["Yellow"]); XCTAssertEqual(list(r.rows[0].metres), yellow)
            XCTAssertEqual(r.notes, [], "the sums agree")
        }
    }

    func testANineInSwedishWithTwoTeesAndNoIndex() {
        let card = ["Hål|1|2|3|4|5|6|7|8|9|Tot", "Gul 57|310|140|455|300|350|125|330|470|290|2770",
                    "Röd 49|280|120|420|270|310|105|300|430|260|2495", "Par|4|3|5|4|4|3|4|5|4|36"]
        let r = CardReader.read(words(card))
        XCTAssertEqual(r.holeCount, 9)
        XCTAssertEqual(list(r.par), [4, 3, 5, 4, 4, 3, 4, 5, 4]); XCTAssertEqual(r.index, [:])
        XCTAssertEqual(r.rows.map(\.name), ["Gul 57", "Röd 49"])
        XCTAssertEqual(r.row(forTee: "Yellow")?.name, "Gul 57"); XCTAssertEqual(r.row(forTee: "red")?.name, "Röd 49")
        XCTAssertNil(r.row(forTee: "Blue"))
    }

    func testADamagedNumberStaysEmptyAndAWrongSumIsSaid() {
        var card = english
        card[1] = card[1].replacingOccurrences(of: "|468|", with: "|46B|").replacingOccurrences(of: "|381|", with: "|3810|")
        card[2] = "Par|S|3|5|4|4|3|4|5|4|36|4|4|3|5|4|4|3|4|4|36|72"
        card[3] = card[3].replacingOccurrences(of: "|17|", with: "|7|")
        let r = CardReader.read(words(card))
        XCTAssertNil(r.par[1], "an S is not made a 5"); XCTAssertEqual(r.par.count, 17)
        XCTAssertNil(r.rows[0].metres[3]); XCTAssertNil(r.rows[0].metres[11]); XCTAssertEqual(r.rows[0].metres.count, 16)
        XCTAssertNil(r.index[1]); XCTAssertNil(r.index[2], "7 was read twice: neither is kept"); XCTAssertEqual(r.index.count, 16)
        XCTAssertTrue(r.notes.contains("The par of holes 10–18 adds up to 35, but the card says 36."), "\(r.notes)")
    }

    func testHalfACardYardsAndNoCardAtAll() {
        // The front of a card for 18: the back nine is not guessed. Yards are not metres.
        let front = CardReader.read(words(["Hole|1|2|3|4|5|6|7|8|9|Out", "Yards|364|161|512|384|407|152|348|498|372|3198", "Par|4|3|5|4|4|3|4|5|4|36"]))
        XCTAssertNil(front.holeCount); XCTAssertEqual(front.par.count, 9); XCTAssertEqual(front.rows, [])
        XCTAssertTrue(front.notes.contains("A row in yards was left out."))
        // Front and back photographed as two pages are one card.
        let back = words(["Hole|10|11|12|13|14|15|16|17|18|In", "Par|4|4|3|5|4|4|3|4|5|36"])
        let both = CardReader.read(pages: [words(["Hole|1|2|3|4|5|6|7|8|9|Out", "Par|4|3|5|4|4|3|4|5|4|36"]), back])
        XCTAssertEqual(both.holeCount, 18); XCTAssertEqual(list(both.par), par)
        XCTAssertTrue(CardReader.read([]).isEmpty)
        XCTAssertTrue(CardReader.read(words(["Milk|2|Bread|1", "Total|3|45"])).isEmpty)
    }

    func testWhatAppleReallyReadsFromTwoInventedCards() {
        // The recogniser found "Gul" and "381" twice in one place: they count once.
        let a = CardReader.read(real(acrossSwedish))
        XCTAssertEqual(a.holeCount, 18)
        XCTAssertEqual(list(a.par), [4, 4, 5, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4, 3, 4, 5])
        XCTAssertEqual(list(a.index), [13, 17, 4, 5, 11, 7, 10, 8, 14, 16, 3, 18, 6, 1, 9, 2, 15, 12])
        XCTAssertEqual(a.rows.map(\.name), ["Gul 57", "Röd 49"])
        XCTAssertEqual(list(a.rows[0].metres), [338, 340, 513, 375, 356, 381, 508, 300, 354, 382, 378, 311, 290, 385, 387, 142, 286, 466])
        XCTAssertEqual(list(a.rows[1].metres), [311, 309, 489, 353, 337, 358, 480, 273, 343, 359, 364, 293, 261, 361, 357, 116, 275, 453])
        // "Hсp" came back with a Russian с.
        let d = CardReader.read(real(downSwedish))
        XCTAssertEqual(list(d.par), [3, 4, 4, 3, 4, 4, 3, 5, 4, 5, 4, 4, 4, 4, 4, 4, 4, 3])
        XCTAssertEqual(list(d.index), [4, 11, 16, 18, 14, 8, 5, 17, 2, 9, 3, 1, 6, 13, 15, 12, 7, 10])
        XCTAssertEqual(d.rows.map(\.name), ["57", "49"])
        XCTAssertEqual(list(d.rows[0].metres), [135, 331, 356, 148, 317, 290, 159, 508, 380, 465, 343, 385, 272, 340, 290, 358, 359, 161])
    }

    func testFillingTouchesOnlyWhatWasReadAndSaysSo() {
        let empty = (1...18).map { Hole(number: $0) }
        let gul = Tee(id: "y", name: "Yellow"), club = Tee(id: "c", name: "Club")
        let f = CardReading.sample.fill(empty, count: 18, tees: [gul])
        XCTAssertEqual(f.sentence, "Read from the photo: par for 18 holes, index for 18, metres for 16. Check every number before you save.")
        XCTAssertEqual(f.holes[0].lengths, ["y": 333]); XCTAssertEqual(f.rowOfTee, ["y": 0])

        // A tee without a row of its name is asked about, never filled; a typed value that was read is replaced.
        var typed = empty; typed[0].par = 5; typed[16].lengths["y"] = 299
        let g = CardReading.sample.fill(typed, count: 18, tees: [gul, club])
        XCTAssertTrue(g.sentence.contains("This replaced what was typed.")); XCTAssertTrue(g.sentence.contains("Choose the row of metres for Club below."))
        XCTAssertEqual(g.holes[0].par, 4); XCTAssertEqual(g.holes[16].lengths["y"], 299, "hole 17 was not read: it keeps what was typed")
        XCTAssertNil(g.holes[0].lengths["c"])
        // The other row after a wrong choice: the two are never mixed.
        let rows = CardReading.sample.rows
        let wrong = CardReading.fill(empty, count: 18, teeID: "c", from: rows[1])
        let right = CardReading.fill(wrong, count: 18, teeID: "c", from: rows[0], instead: rows[1])
        XCTAssertEqual(right[0].lengths["c"], 333); XCTAssertNil(right[17].lengths["c"])

        let none = CardReading().fill(typed, count: 18, tees: [gul])
        XCTAssertEqual(none.holes, typed); XCTAssertEqual(none.sentence, CardReading.nothingRead)
        XCTAssertFalse(CardReader.sameTee("Yellow 57", "Yellow 49")); XCTAssertTrue(CardReader.sameTee("Blå", "blue"))
    }

    private func real(_ text: String) -> [CardWord] {
        text.split(separator: ";").map { w in
            let p = w.split(separator: " "), n = p.dropFirst().map { Double($0)! / 10_000 }
            return CardWord(String(p[0]), x: n[0], y: n[1], width: n[2], height: n[3])
        }
    }

    // What Apple's recogniser really returned for two invented cards (one photographed a little askew), lines of the
    // table read as "|" and all: word, x, y, width, height in ten-thousandths.
    private let acrossSwedish = """
    Lingonbackens 505 1825 1208 766;GK 1727 1781 281 629;Hảl 772 3250 249 458;1 1414 3250 105 458;2 1793 3208 118 417;3 2186 3208 105 417;\
    4 2579 3125 105 500;5 2971 3125 105 417;Gul 664 4067 244 429;57 922 4056 164 420;338 1308 4027 260 425;| 1582 4019 115 417;\
    340 1711 4002 260 425;| 1985 3996 99 416;513 2098 3979 260 425;| 2371 3971 115 417;375 2500 3952 308 428;| 2822 3948 51 413;\
    356 2887 3930 281 432;Gul 681 4083 230 500;57 930 4083 196 500;338 1335 4042 262 500;Röd 668 5000 254 464;49 940 5000 186 464;\
    311 1335 4958 249 458;309 1728 4917 262 458;489 2120 4917 249 417;353 2513 4833 262 458;337 2893 4833 275 458;Par 772 5875 249 458;\
    4 1414 5833 105 458;4 1806 5833 105 417;5 2199 5792 92 417;4 2592 5792 92 375;4 2971 5750 118 417;Hcp 759 6750 275 500;13 1374 6708 183 458;\
    17 1767 6667 196 458;4 2199 6667 105 417;5 2592 6625 105 417;11 2906 6625 249 417;Spelare 641 7708 484 458;6 3351 3083 118 417;\
    7 3743 3042 118 417;8 4136 3042 105 417;9 4516 3000 118 417;Ut 4882 2917 196 458;10 5275 2875 183 458;11 5654 2875 170 417;\
    12 6047 2833 196 458;13 6440 2792 183 458;14 6819 2750 196 458;15 7212 2708 196 500;16 7592 2667 196 500;17 7984 2625 209 542;\
    18 8377 2625 196 458;In 8783 2625 157 417;Tot 9136 2542 236 458;|381 3206 3855 453 466;508 3672 3823 370 454;300| 4054 3791 370 454;\
    354 4437 3761 336 451;3465 4786 3725 420 458;382 5219 3698 303 449;378 5585 3665 336 451;| 5935 3659 53 428;311 6001 3633 303 449;\
    | 6317 3626 70 429;290 6400 3600 286 447;| 6700 3593 70 429;385 6783 3567 303 449;| 7099 3561 53 428;387 7166 3534 303 449;\
    | 7482 3527 70 429;142| 7565 3494 386 456;286 7965 3469 286 447;| 8264 3462 70 429;466 8347 3432 336 451;3027 8697 3399 386 456;\
    649: 9096 3374 282 451;381 3285 3958 236 417;382 5236 3792 249 417;387 7173 3583 275 500;3027 8704 3406 369 510;6492 9090 3417 348 510;\
    358 3285 4833 249 417;480 3678 4792 249 417;273 4071 4750 262 417;343 4463 4750 249 375;3253 4817 4708 327 417;359 5249 4667 249 417;\
    364 5628 4583 275 458;293 6008 4583 275 417;261 6414 4583 236 375;361 6806 4542 236 417;357 7199 4500 249 417;116 7592 4458 236 417;\
    275 7984 4417 249 417;453 8377 4417 236 375;2839 8730 4333 373 467;6092 9120 4325 318 466;4 3377 5708 92 375;5 3770 5667 92 417;\
    4 4162 5625 92 417;4 4542 5625 105 375;38 4895 5542 196 417;4 5327 5542 92 417;4 5720 5500 105 417;4 6113 5458 92 417;4 6505 5458 92 375;\
    4 6885 5417 105 375;4 7291 5375 92 417;3 7670 5375 105 375;4 8076 5292 92 417;5 8469 5292 92 375;36 8809 5250 209 417;74 9202 5167 196 458;\
    7 3377 6583 105 417;10 3730 6542 170 417;8 4162 6542 92 375;14 4516 6458 170 417;16 5301 6417 170 417;3 5733 6417 92 375;\
    18 6086 6375 170 375;6 6518 6333 92 375;1 6898 6292 92 333;9 7291 6292 105 375;2 7696 6250 92 375;15 8050 6208 170 375;12 8442 6167 170 375;
    """
    private let downSwedish = """
    Kråkängens 1064 567 2455 276;GK 3577 567 630 276;Hål 1436 1177 619 203;1 1634 1570 173 174;2 1609 1933 272 189;3 1609 2297 272 203;\
    4 1609 2660 272 203;5 1609 3038 272 189;6 1609 3416 248 174;7 1609 3794 248 174;8 1609 4142 272 189;9 1609 4535 248 174;Ut 1559 4884 421 189;\
    10 1535 5262 446 189;11 1559 5625 347 174;12 1535 6003 421 174;13 1535 6366 421 189;14 1535 6730 446 189;15 1535 7108 446 189;\
    16 1535 7471 446 189;17 1535 7849 446 174;18 1535 8212 421 189;In 1559 8590 371 189;Tot 1485 8953 545 189;57 2970 1177 470 218;\
    135 2871 1555 668 189;331 2896 1919 594 203;356 2871 2297 668 218;148 2871 2660 668 218;317 2871 3023 668 218;290 2871 3401 668 218;\
    159 2896 3779 619 189;508 2896 4142 644 203;380 2871 4520 668 203;2624 2796 4883 843 191;465 2896 5262 644 189;343 2871 5625 644 203;\
    385 2896 6003 644 189;272 2871 6352 668 233;340 2871 6730 668 218;290 2896 7108 644 189;358 2896 7471 619 189;359 2896 7849 619 189;\
    161 2896 8212 594 189;2973 2771 8588 844 207;5597 2771 8952 868 206;49 4579 1177 495 233;125 4530 1555 619 189;310 4505 1919 668 218;\
    337 4505 2282 668 233;132 4505 2660 668 218;307 4480 3038 693 218;270 4505 3401 668 218;146 4530 3779 619 189;490 4480 4142 693 218;\
    354 4505 4506 668 218;2471 4406 4884 817 203;438 4505 5247 644 203;327 4505 5625 668 203;369 4530 6003 619 189;258 4503 6364 647 222;\
    315 4530 6730 619 203;261 4530 7108 594 189;349 4530 7471 619 189;329 4530 7849 619 189;143 4530 8212 619 189;2789 4405 8589 843 206;\
    5260 4429 8952 819 193;Par 6188 1177 594 203;3 6337 1555 272 189;4 6337 1933 248 174;4 6337 2297 272 189;3 6337 2660 272 203;\
    4 6337 3023 272 203;4 6312 3401 297 189;3 6361 3794 223 174;5 6337 4142 272 189;4 6337 4535 248 160;34 6262 4884 446 189;5 6361 5276 223 174;\
    4 6337 5625 272 189;4 6337 5988 272 189;4 6337 6366 272 189;4 6337 6744 248 174;4 6337 7122 248 160;4 6337 7500 248 160;4 6337 7849 272 174;\
    3 6337 8227 248 174;36 6238 8590 470 189;70 6262 8953 446 189;Hсp 7772 1177 668 233;4 7970 1555 272 189;11 7896 1919 371 189;\
    16 7896 2297 421 189;18 7896 2660 446 203;14 7847 3023 495 218;8 7970 3387 272 203;5 7970 3794 248 174;17 7896 4142 421 189;\
    2 7970 4520 272 189;9 7970 5262 272 189;3 7970 5625 272 189;1 8020 6017 149 145;6 7970 6366 272 189;13 7896 6744 421 174;\
    15 7896 7108 421 174;12 7896 7485 421 174;7 7970 7863 223 174;10 7896 8227 421 174;
    """
}
