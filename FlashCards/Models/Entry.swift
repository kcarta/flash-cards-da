import Foundation
import SwiftData

/// The runtime store's single entity: one Danish formulation worth keeping
/// warm — an idiom, a small-talk phrase, a verb+preposition collocation, a
/// confusable pair, or a modal particle.
///
/// Uniqueness is enforced in the seeding logic (see `Seeder`), deliberately
/// *not* via `@Attribute(.unique)`, to avoid SwiftData's rough
/// unique-constraint upsert semantics.
///
/// Optional prose fields are stored as `""` rather than `nil` — every one of
/// them is rendered with an `isEmpty` check, and a single representation of
/// "absent" keeps the content-sync comparison in `Seeder` trivial.
@Model
final class Entry {
    /// The Danish formulation. Always the card's front face: the app exists to
    /// put real phrasing in front of the reader, never to quiz recall of an
    /// English gloss (see CLAUDE.md, "Product decisions").
    var danish: String
    /// English meaning — the *idiomatic* one, not a word-for-word rendering.
    var english: String
    /// Trouble category: "idiom", "smalltalk", "collocation", "pair",
    /// "particle". `GrammarTopic` owns display names and icons for these.
    var type: String
    /// SF Symbol name.
    var icon: String
    var example: String
    var exampleTranslation: String
    /// Word-for-word rendering of a figurative phrase ("bear-favour"), shown
    /// above the meaning so the image behind the idiom stays visible. "" when
    /// the phrase isn't figurative.
    var literalGloss: String
    /// When and with whom to use it — the note that makes a phrase safe to
    /// deploy, and the discriminating rule for a confusable pair. "" when the
    /// meaning is self-explanatory.
    var usage: String
    /// Register chip: "formal", "casual", "neutral", "written". "" when the
    /// phrase carries no particular register.
    var register: String
    /// The token the cloze drill hides. It must appear verbatim in `example`
    /// (preferred, for context) or in `danish`; "" opts the entry out of
    /// drills entirely. See `DrillGenerator`.
    var cloze: String
    /// User state: when a session last put this entry in front of the reader,
    /// or `nil` for never — the coldest state there is. Together with `rust`
    /// it's the only thing the bundle does not own. See `Warmth`.
    ///
    /// The declaration-level defaults on both fields are what let SwiftData
    /// migrate an installed store forward automatically — an added attribute
    /// with no default is the usual reason lightweight migration refuses.
    var lastSeen: Date? = nil
    /// User state: how badly this one fails to come to hand, 0...3. Zero is
    /// smooth; 3 is "reached for it and it wasn't there". Raised by the rusty
    /// flick and by drill misses, worn back down one step per clean exposure,
    /// and it multiplies the entry's sampling weight.
    var rust: Int = 0

    init(
        danish: String,
        english: String,
        type: String,
        icon: String,
        example: String = "",
        exampleTranslation: String = "",
        literalGloss: String = "",
        usage: String = "",
        register: String = "",
        cloze: String = "",
        lastSeen: Date? = nil,
        rust: Int = 0
    ) {
        self.danish = danish
        self.english = english
        self.type = type
        self.icon = icon
        self.example = example
        self.exampleTranslation = exampleTranslation
        self.literalGloss = literalGloss
        self.usage = usage
        self.register = register
        self.cloze = cloze
        self.lastSeen = lastSeen
        self.rust = rust
    }

    /// Natural identity used to de-duplicate on (re)seed. Includes `english`
    /// so that one Danish form carrying genuinely distinct senses can ship as
    /// separate entries (e.g. `lige` = "just now" vs. the softening particle);
    /// only exact `type:danish:english` duplicates collapse.
    var seedKey: String { "\(type):\(danish):\(english)" }

    /// The phrase the cloze drill blanks its token out of: the example
    /// sentence when there is one (context is the point), else the headword.
    var clozeCarrier: String { example.isEmpty ? danish : example }

    /// Dictionary-style chips for the card header. Just the register today —
    /// the field exists so the card has one quiet metadata line, as the
    /// Russian app's grammar chips did.
    var chips: [String] { register.isEmpty ? [] : [register] }

    /// Unattached sample for SwiftUI previews.
    static var sample: Entry {
        Entry(
            danish: "afhænge af",
            english: "to depend on",
            type: "collocation",
            icon: "arrow.triangle.branch",
            example: "Det afhænger helt af vejret.",
            exampleTranslation: "That depends entirely on the weather.",
            usage: "Always **af** — never *på*, which is the English pattern leaking in.",
            register: "neutral",
            cloze: "af"
        )
    }
}
