import Foundation

/// Search filter + relevance ranking for the entry list. Matches the query
/// against the Danish and the English, ordering exact → prefix → later-word
/// prefix → substring, so searching "af" puts a headword *af* above every
/// phrase that merely contains it. Stable within a tier, which preserves the
/// list's underlying order.
///
/// Folding is diacritic-insensitive on top of lowercasing. That covers **å**
/// (a vowel carrying a ring, so "gar" finds *går*) and accents in loanwords —
/// but *not* **æ** and **ø**, which Unicode treats as letters in their own
/// right rather than decorated vowels, so they have nothing to strip.
///
/// Leaving that gap is deliberate. The reader types Danish natively, and the
/// Russian app's hand-rolled romanization table earned its keep only because
/// Cyrillic needs a script bridge at all; a Danish æ→ae, ø→oe fold would be
/// new machinery serving a keyboard this app isn't used on.
enum EntrySearch {
    static func rank(_ entries: [Entry], query: String) -> [Entry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }
        let folded = fold(trimmed)
        guard !folded.isEmpty else { return entries }
        return entries
            .compactMap { entry in tier(of: entry, folded: folded).map { ($0, entry) } }
            .enumerated()
            .sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }
            .map(\.element.1)
    }

    /// Lowercased and stripped of diacritics (æ → ae is *not* applied — that's
    /// a transliteration, not a fold; `folding` maps æ to itself, so queries
    /// still need the letter for words where it's the only distinguishing mark).
    static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    private static func tier(of entry: Entry, folded: String) -> Int? {
        let danish = fold(entry.danish)
        let english = fold(entry.english)

        if danish == folded || english == folded { return 0 }
        if danish.hasPrefix(folded) || english.hasPrefix(folded) { return 1 }
        if laterWordHasPrefix(danish, folded) || laterWordHasPrefix(english, folded) { return 2 }
        if danish.contains(folded) || english.contains(folded) { return 3 }
        return nil
    }

    /// Whether a word after the first ("depend" in "to depend on") starts with
    /// the query.
    private static func laterWordHasPrefix(_ text: String, _ query: String) -> Bool {
        text.split(separator: " ").dropFirst().contains { $0.hasPrefix(query) }
    }
}
