import Foundation

/// The vocal warm-up sequence: four fixed articulation stages followed by a
/// handful of the reader's own example sentences to read aloud.
///
/// Every language parks the mouth in a characteristic setting; time spent in
/// English or Russian moves it. These four stages walk it back through what
/// other languages overwrite first — the crowded vowel space, the soft d,
/// stød, and reduction prosody — and the last stage lands that back on real
/// entries, so the warm-up doubles as exposure.
///
/// The static material lives here rather than in `data_*.json` on purpose: it
/// is fixed pedagogy, not synced content. It never changes per install, has no
/// user state, and doesn't belong in SwiftData.
enum WarmupScript {
    /// One fixed stage of the sequence — rendered as a single card.
    struct Stage {
        /// Shown in the card's header capsule.
        let name: String
        /// One rendered row each; a row is a group meant to be read straight
        /// through, not a list of separate items.
        let lines: [String]
        /// Terse direction in the card footer. A cue, not a lesson — the
        /// reader knows Danish phonology better than this app does.
        let hint: String
    }

    /// One card of a session. Structurally identical for fixed and read-aloud
    /// stages, so the view renders a single shape.
    struct Card: Identifiable, Hashable {
        let id = UUID()
        let stage: String
        let lines: [String]
        let hint: String
    }

    /// Separator between items on a line. The mid dot keeps items distinct
    /// without the visual weight of a comma at display type sizes.
    static let separator = " · "

    static let readAloudStage = "Read aloud"

    /// The fixed stages, in order. Each escalates: isolated vowels, then a
    /// single consonant across words, then a contrast that needs the larynx,
    /// then whole sentences at speed.
    static let stages: [Stage] = [
        // The Danish vowel space is the first thing English collapses. One
        // line per series — front unrounded, back, then the rounded vowels
        // English has no use for — so a wrap can never split a series.
        Stage(
            name: "Vowels",
            lines: [
                ["mile", "mele", "mæle", "male"].joined(separator: separator),
                ["mule", "mole", "måle"].joined(separator: separator),
                ["byde", "bøde", "både"].joined(separator: separator)
            ],
            hint: "Twice through, unhurried."
        ),
        // Blødt d is the articulation English most aggressively hardens, back
        // toward a stop. The phrase is d-dense on purpose.
        Stage(
            name: "Soft d",
            lines: [
                ["gade", "mad", "hedder", "bløde"].joined(separator: separator),
                ["brød", "tid", "ved", "hvad"].joined(separator: separator),
                "hvad hedder det der med det bløde d"
            ],
            hint: "Every d here is soft."
        ),
        // Stød is laryngeal, not segmental, so it's the piece that goes stale
        // fastest. One pair per line: packing several onto a line lets a wrap
        // break *between* the halves of a pair, which is exactly the contrast
        // the card exists to show. Every pair is ordered plain first, stød
        // second — hence the hint. The last two are homographs, so they carry
        // a disambiguator.
        Stage(
            name: "Stød",
            lines: [
                "hun / hund",
                "man / mand",
                "mor / mord",
                "bønner / bønder",
                "anden (other) / anden (duck)",
                "tanken (idea) / tanken (tank)"
            ],
            hint: "Stød on the second of each pair."
        ),
        // Spelled in full: the reduction is the reader's job, not the card's.
        // Rhythm is the last thing to come back after time away.
        Stage(
            name: "Reductions",
            lines: [
                "det kan godt være",
                "skal vi ikke bare tage den derfra",
                "det er ikke sikkert",
                "hvad har du gang i"
            ],
            hint: "Conversational speed, fully reduced."
        )
    ]

    /// A session: the fixed stages, then `readAloudCount` example sentences
    /// sampled fresh from the store.
    ///
    /// The pool is the whole store rather than the caller's filtered list —
    /// unlike the drill, this is articulation work, so the category and known
    /// filters have nothing to say about it. Entries without an example are
    /// skipped: the headword alone is a phrase, not something to read aloud.
    static func session(from entries: [Entry], readAloudCount: Int = 5) -> [Card] {
        let fixed = stages.map {
            Card(stage: $0.name, lines: $0.lines, hint: $0.hint)
        }
        let readAloud = entries
            .filter { !$0.example.isEmpty }
            .shuffled()
            .prefix(readAloudCount)
            .map {
                Card(
                    stage: readAloudStage,
                    lines: [$0.example],
                    hint: "Conversational speed."
                )
            }
        return fixed + readAloud
    }
}
