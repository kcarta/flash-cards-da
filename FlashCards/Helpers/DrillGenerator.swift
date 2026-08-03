import Foundation

/// Generates cloze drill cards from the content — zero new authoring beyond
/// the `cloze` token each entry already carries: the token is blanked out of
/// the entry's carrier phrase ("Det afhænger helt ___ vejret." → *af*).
///
/// A cloze, rather than a translation prompt, is the whole point: it keeps the
/// exercise inside Danish, so what gets practised is producing the real
/// formulation instead of recalling our English gloss (see CLAUDE.md,
/// "Product decisions").
enum DrillGenerator {
    /// The visible gap. Three em-width underscores read as a blank at any
    /// Dynamic Type size without the run-together look of "___".
    static let blank = "＿＿＿"

    /// One generated cloze card.
    ///
    /// Identity is the generated `id` alone — deliberately, since a missed card
    /// is re-queued as a second copy of itself and the two must stay
    /// interchangeable to the view and to the missed set.
    struct Card: Identifiable, Hashable {
        let id = UUID()
        /// The entry this came from, so the drill's verdict can be written back
        /// as warmth when the card clears the hand.
        let entry: Entry
        /// The carrier phrase with the token replaced by ``blank``.
        let prompt: String
        /// English rendering of the carrier, shown under the prompt so an
        /// ambiguous gap is still answerable.
        let hint: String
        /// The hidden token — what the reader has to produce.
        let answer: String
        /// The carrier phrase intact, revealed on the back.
        let solution: String
        /// The headword the card came from, shown small on the back.
        let headword: String
        /// Guide deep-link for the rule behind the card; nil when the
        /// category ships no guide. Deliberately points at the *category*
        /// guide rather than the prepositions index — the index lists
        /// collocations by preposition and would hand over the answer.
        let link: GuideLink?

        static func == (lhs: Card, rhs: Card) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    /// A drill session capped to a manageable hand.
    ///
    /// Unlike the Russian app's form drills — which quizzed declensions and so
    /// drew only from words already met — this pool is simply the caller's
    /// *filtered* list, minus entries with no cloze token. The reader is a
    /// fluent speaker for whom every entry is answerable on sight, so gating on
    /// user state would only hide the material most worth practising; the
    /// filters are how the pool gets shaped (see CLAUDE.md).
    ///
    /// Within that pool the hand is warmth-weighted rather than uniform, so the
    /// capped twenty are spent on what has gone cold or stayed rusty. Weighting
    /// the *entries* before mapping to cards keeps the sample honest: the
    /// compactMap preserves order, so the prefix is the top of the weighted
    /// draw and not a re-shuffle of it.
    static func session(from entries: [Entry], limit: Int = 20) -> [Card] {
        Warmth.weightedShuffle(entries)
            .compactMap(card(for:))
            .prefix(limit)
            .map { $0 }
    }

    /// The card for one entry, or nil when it has no cloze token or that token
    /// doesn't occur in its carrier phrase. The second case is an authoring
    /// error, not a runtime condition — `ContentTests` asserts every
    /// cloze-bearing entry produces a card, so a typo fails the test suite
    /// rather than silently shrinking the drill pool.
    static func card(for entry: Entry) -> Card? {
        guard !entry.cloze.isEmpty else { return nil }
        let carrier = entry.clozeCarrier
        guard let range = tokenRange(of: entry.cloze, in: carrier) else { return nil }

        let hint = entry.example.isEmpty || entry.exampleTranslation.isEmpty
            ? entry.english
            : entry.exampleTranslation

        return Card(
            entry: entry,
            prompt: carrier.replacingCharacters(in: range, with: blank),
            hint: hint,
            answer: String(carrier[range]),
            solution: carrier,
            headword: entry.danish,
            link: GuideLink(topic: .category(entry.type))
        )
    }

    /// Range of `token` in `text` as a whole word — so blanking *af* out of
    /// "Det afhænger helt af vejret" hits the preposition and not the prefix
    /// of the verb. Multi-word tokens ("sig til") work too: the spaces are
    /// matched literally between the boundary anchors.
    static func tokenRange(of token: String, in text: String) -> Range<String.Index>? {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: token) + "\\b"
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive])
    }
}
