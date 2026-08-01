import XCTest
@testable import FlashCards

/// Tests for `EntrySearch.rank` — the search filter and relevance ordering
/// behind the entry list.
final class EntrySearchTests: XCTestCase {

    @MainActor
    private func entry(_ danish: String, _ english: String) -> Entry {
        Entry(danish: danish, english: english, type: "collocation", icon: "circle")
    }

    /// A headword that *is* the query outranks every phrase containing it —
    /// searching "af" should surface the preposition itself first.
    @MainActor
    func testExactMatchFirst() {
        let entries = [
            entry("afhænge af", "depend on"),
            entry("bestå af", "consist of"),
            entry("af", "of, by"),
        ]
        XCTAssertEqual(
            EntrySearch.rank(entries, query: "af").map(\.danish),
            ["af", "afhænge af", "bestå af"]
        )
    }

    @MainActor
    func testPrefixBeatsSubstring() {
        let entries = [entry("glæde sig til", "look forward to"), entry("tilbage", "back")]
        XCTAssertEqual(
            EntrySearch.rank(entries, query: "til").map(\.danish),
            ["tilbage", "glæde sig til"]
        )
    }

    @MainActor
    func testEnglishTiers() {
        let entries = [
            entry("bestå af", "consist of"),
            entry("tage stilling til", "decide on"),
            entry("passe på", "take care"),
        ]
        // Prefix ("consist of") beats a later-word prefix ("take care").
        XCTAssertEqual(
            EntrySearch.rank(entries, query: "co").map(\.english),
            ["consist of"]
        )
        XCTAssertEqual(
            EntrySearch.rank(entries, query: "care").map(\.english),
            ["take care"]
        )
    }

    /// Diacritic folding reaches å — a vowel with a ring — so a hurriedly
    /// typed "gar" still finds *går*. It deliberately does not reach æ and ø,
    /// which are distinct letters with no diacritic to strip; those must be
    /// typed as themselves. See the note in `EntrySearch`.
    @MainActor
    func testFoldsRingedVowelsButNotAeAndOe() {
        let entries = [entry("gå videre", "move on"), entry("gøre gavn", "do good")]
        XCTAssertEqual(EntrySearch.rank(entries, query: "ga").first?.danish, "gå videre")
        XCTAssertTrue(EntrySearch.rank(entries, query: "gore").isEmpty)
        XCTAssertEqual(EntrySearch.rank(entries, query: "gøre").first?.danish, "gøre gavn")
    }

    @MainActor
    func testCaseInsensitive() {
        let entries = [entry("Det giver god mening", "that makes sense")]
        XCTAssertEqual(EntrySearch.rank(entries, query: "GIVER").count, 1)
    }

    /// A non-matching query returns nothing rather than the whole list.
    @MainActor
    func testNoMatches() {
        let entries = [entry("afhænge af", "depend on")]
        XCTAssertTrue(EntrySearch.rank(entries, query: "zzz").isEmpty)
    }

    /// An empty or whitespace-only query leaves the list untouched.
    @MainActor
    func testEmptyQueryPassesThrough() {
        let entries = [entry("afhænge af", "depend on"), entry("bestå af", "consist of")]
        XCTAssertEqual(EntrySearch.rank(entries, query: "   ").count, 2)
    }
}
