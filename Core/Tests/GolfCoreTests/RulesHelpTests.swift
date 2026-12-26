import XCTest
@testable import GolfCore

// Rules help is read on the course: a few short one-sentence lines a situation, what it costs first, and a link
// to the official rule. Its marks stand for nothing else in the app.
final class RulesHelpTests: XCTestCase {
    func testEverySituationIsShortAndLinksToItsOfficialRule() {
        XCTAssertEqual(RulesHelp.situations.count, 17)
        XCTAssertEqual(Set(RulesHelp.situations.map(\.id)).count, RulesHelp.situations.count)
        XCTAssertEqual(Set(RulesHelp.situations.map(\.symbol)).count, RulesHelp.situations.count, "one mark a situation")
        for s in RulesHelp.situations {
            XCTAssertFalse(s.title.isEmpty); XCTAssertFalse(s.cost.isEmpty)
            XCTAssertTrue((3...4).contains(s.lines.count), "\(s.title): \(s.lines.count) lines")
            for line in s.lines {
                XCTAssertLessThanOrEqual(line.count, 130, "too long: \(line)")
                XCTAssertTrue(line.hasSuffix("."), "one sentence: \(line)")
            }
            // "18.2" → the page of Rule 18 at The R&A.
            let whole = s.rule.split(separator: ".").first.map(String.init) ?? ""
            XCTAssertNotNil(Int(whole), "\(s.title): rule \(s.rule)")
            XCTAssertEqual(s.link, "https://www.randa.org/en/rog/the-rules-of-golf/rule-\(whole)")
            XCTAssertNotNil(URL(string: s.link))
            XCTAssertEqual(RulesHelp.situation(s.id), s)
        }
        XCTAssertEqual(RulesHelp.officialPage("18.2"), "https://www.randa.org/en/rog/the-rules-of-golf/rule-18")
        XCTAssertNil(RulesHelp.situation("nothing"))
        // One mark, one meaning: a situation's mark is not one of the app's signs (the tick, the star, the arrows …)
        // nor a mark another screen uses for something else (putts, fairway, the hole's flag, How it works).
        let taken = Set(Guide.signs.map(\.symbol) + Guide.parts.map(\.symbol)
                        + ["smallcircle.filled.circle", "road.lanes", "flag.fill", "flag.checkered", "book.fill", "sparkles",
                           "lifepreserver.fill", "gearshape.fill", "mappin.and.ellipse", "trash", "pencil", "note.text", "calendar",
                           "arrow.triangle.2.circlepath", "plus", "minus", "chevron.right"])
        for s in RulesHelp.situations { XCTAssertFalse(taken.contains(s.symbol), "\(s.symbol) already means something else") }
        XCTAssertTrue(Guide.parts.contains { $0.id == "rules" }, "How it works has the part")
        XCTAssertTrue(Guide.signs.contains { $0.hex == Guide.Hex.rules }, "Signs in this app names the brown")
    }

    func testSearchFindsTheSituationsThatHoldEveryTypedWord() {
        let ids = { (text: String) in RulesHelp.search(text).map(\.id) }
        XCTAssertEqual(RulesHelp.search("").count, 17)
        XCTAssertEqual(RulesHelp.search("   "), RulesHelp.situations)
        XCTAssertTrue(ids("BUNKER").contains("bunker"))
        XCTAssertFalse(ids("bunker").contains("lost"))
        XCTAssertTrue(ids("penalty area").contains("water"))
        XCTAssertEqual(ids("flagstick  accident"), ["hits"], "every word, wherever it stands")
        XCTAssertEqual(ids("búnker sand"), ids("bunker sand"), "accents do not matter")
        XCTAssertEqual(ids("someone\u{2019}s"), ["hits"], "the iPhone's curly apostrophe")
        XCTAssertEqual(ids("zzzz"), [])
    }
}
