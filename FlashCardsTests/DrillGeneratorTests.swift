import XCTest
@testable import FlashCards

/// Tests for the cloze card generator — the app's only retrieval exercise.
final class DrillGeneratorTests: XCTestCase {

    @MainActor
    private func entry(
        danish: String,
        english: String = "gloss",
        type: String = "collocation",
        example: String = "",
        exampleTranslation: String = "",
        cloze: String = ""
    ) -> Entry {
        Entry(
            danish: danish, english: english, type: type, icon: "circle",
            example: example, exampleTranslation: exampleTranslation, cloze: cloze
        )
    }

    /// The motivating case: blanking the preposition *af* out of a sentence
    /// whose verb *starts* with those letters. A naive substring replacement
    /// would gut "afhænger" and leave an unanswerable prompt.
    @MainActor
    func testBlanksWholeWordsOnly() throws {
        let card = try XCTUnwrap(DrillGenerator.card(for: entry(
            danish: "afhænge af",
            example: "Det afhænger helt af vejret.",
            exampleTranslation: "It depends entirely on the weather.",
            cloze: "af"
        )))
        XCTAssertEqual(card.prompt, "Det afhænger helt \(DrillGenerator.blank) vejret.")
        XCTAssertEqual(card.answer, "af")
        XCTAssertEqual(card.solution, "Det afhænger helt af vejret.")
    }

    /// Only the first occurrence is blanked — a second instance of the token
    /// stays visible, which is deliberate: it keeps the sentence readable and
    /// still tests the slot.
    @MainActor
    func testBlanksFirstOccurrenceOnly() throws {
        let card = try XCTUnwrap(DrillGenerator.card(for: entry(
            danish: "tænke over",
            example: "Jeg har tænkt over det, og hun har også tænkt over det.",
            exampleTranslation: "I've thought it over, and so has she.",
            cloze: "over"
        )))
        XCTAssertEqual(card.prompt.components(separatedBy: DrillGenerator.blank).count - 1, 1)
    }

    /// Case is preserved from the carrier: a sentence-initial token blanks
    /// correctly and reveals with its original capitalization.
    @MainActor
    func testMatchesCaseInsensitivelyButRevealsOriginalCase() throws {
        let card = try XCTUnwrap(DrillGenerator.card(for: entry(
            danish: "ligge / lægge",
            type: "pair",
            example: "Læg bogen på bordet.",
            exampleTranslation: "Put the book on the table.",
            cloze: "læg"
        )))
        XCTAssertEqual(card.answer, "Læg")
        XCTAssertTrue(card.prompt.hasPrefix(DrillGenerator.blank))
    }

    /// Multi-word tokens work: the spaces are matched literally between the
    /// word-boundary anchors.
    @MainActor
    func testMultiWordToken() throws {
        let card = try XCTUnwrap(DrillGenerator.card(for: entry(
            danish: "tage stilling til",
            example: "Vi skal tage stilling til det.",
            exampleTranslation: "We need to decide on it.",
            cloze: "stilling til"
        )))
        XCTAssertEqual(card.answer, "stilling til")
        XCTAssertEqual(card.prompt, "Vi skal tage \(DrillGenerator.blank) det.")
    }

    /// With no example, the headword itself is the carrier.
    @MainActor
    func testFallsBackToHeadwordWhenThereIsNoExample() throws {
        let card = try XCTUnwrap(DrillGenerator.card(for: entry(
            danish: "bestå af", cloze: "af"
        )))
        XCTAssertEqual(card.prompt, "bestå \(DrillGenerator.blank)")
        // Hint falls back to the English gloss when there's no translated example.
        XCTAssertEqual(card.hint, "gloss")
    }

    /// An entry with no cloze token yields no card, and a token that isn't in
    /// the carrier yields no card either (`ContentTests` asserts the bundled
    /// content never hits the second case).
    @MainActor
    func testEntriesWithoutAUsableTokenProduceNoCard() {
        XCTAssertNil(DrillGenerator.card(for: entry(danish: "x", example: "Noget her.")))
        XCTAssertNil(DrillGenerator.card(for: entry(
            danish: "x", example: "Noget her.", cloze: "mangler"
        )))
    }

    /// A session excludes cloze-less entries and honours the cap. Unlike the
    /// Russian app's form drills it does *not* filter on user state — the
    /// caller's filtered list is the pool.
    @MainActor
    func testSessionSkipsClozelessEntriesAndRespectsLimit() {
        var pool = (0..<30).map { index in
            entry(danish: "verb \(index) af", example: "Det virker af \(index).", cloze: "af")
        }
        pool.append(entry(danish: "no token", example: "Ingen markering her."))
        let cards = DrillGenerator.session(from: pool, limit: 20)
        XCTAssertEqual(cards.count, 20)
        XCTAssertFalse(cards.contains { $0.headword == "no token" })
    }

    /// Warmth only *orders* the hand — it never excludes. A just-seen smooth
    /// entry is as eligible as a rusty one, because the pool is the caller's
    /// filtered list and the reader can answer anything on sight.
    @MainActor
    func testSessionIncludesEntriesAtEveryWarmth() {
        let rusty = entry(danish: "afhænge af", example: "Det afhænger af det.", cloze: "af")
        rusty.rust = Warmth.maxRust
        let warm = entry(danish: "bestå af", example: "Den består af to dele.", cloze: "af")
        warm.lastSeen = .now
        XCTAssertEqual(DrillGenerator.session(from: [rusty, warm]).count, 2)
    }

    /// The generated card carries its source entry, which is what lets the
    /// drill write its verdict back as warmth.
    @MainActor
    func testCardCarriesItsSourceEntry() throws {
        let source = entry(danish: "bestå af", cloze: "af")
        let card = try XCTUnwrap(DrillGenerator.card(for: source))
        XCTAssertIdentical(card.entry, source)
    }
}
