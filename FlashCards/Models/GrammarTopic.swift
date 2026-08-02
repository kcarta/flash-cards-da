import Foundation

/// The reference catalog — the single source of truth for which pages exist
/// and how they present (display name, SF Symbol, bundle resource).
///
/// These are **quick-look references, not explanatory guides**. The reader is
/// an expert on Danish grammar and has better material for actual study; what
/// this app owes him is a fast lookup. So each page is built the other way
/// round from a textbook: a generated index carries everything derivable from
/// the content, and the markdown holds only the handful of facts the data
/// *can't* express. Several categories therefore ship no markdown at all.
///
/// A page is either per-category (the trouble categories, each backed by a
/// generated index and an optional `<type>.md`) or a cross-cutting *concept*
/// page (`concept_*.md`, markdown-only).
nonisolated enum GrammarTopic: Hashable, Identifiable {
    case category(String)
    case concept(Concept)

    /// Cross-cutting reference pages — the ones that aren't about a single
    /// category. Deliberately few: a concept earns a page only when it's
    /// pure lookup material that no category's index would carry.
    /// `prepositions` covers the *literal* temporal and spatial uses; the
    /// verb-bound ones live on the Collocations page, generated from the
    /// content, so the two never overlap.
    enum Concept: String, CaseIterable, Identifiable {
        case prepositions

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .prepositions: "Prepositions of Time & Place"
            }
        }

        var symbolName: String {
            switch self {
            case .prepositions: "clock.badge.questionmark"
            }
        }

        /// Markdown bundle resource. The `concept_` prefix is load-bearing:
        /// the synchronized file group flattens resource subdirectories into
        /// the bundle root, so concept files must never collide with the
        /// `<type>.md` category pages.
        var resourceName: String {
            switch self {
            case .prepositions: "concept_prepositions"
            }
        }
    }

    // MARK: Catalog

    /// The trouble categories, in browse order — grouped by the size of the
    /// unit they're about: whole phrases, then verb patterns, then single
    /// words, then the two systematic sets. This list is also the authority on
    /// which `type` values the bundled data may use; the tests assert the data
    /// never ships a category the catalog doesn't know.
    static let categoryNames = [
        "idiom", "smalltalk", "connector", "understatement",
        "collocation", "particleverb",
        "particle", "intensifier", "pair",
        "time", "direction",
    ]

    static let categories: [GrammarTopic] = categoryNames.map(GrammarTopic.category)

    /// Concept pages whose markdown has shipped. Filtering on the bundle keeps
    /// the catalog honest: a concept appears the moment its `concept_*.md`
    /// lands, and — since concept pages have no generated half to fall back
    /// on — a listed-but-blank page can't happen.
    static let concepts: [GrammarTopic] = Concept.allCases
        .filter { Bundle.main.url(forResource: $0.resourceName, withExtension: "md") != nil }
        .map(GrammarTopic.concept)

    // MARK: Presentation

    var id: String { resource }

    var displayName: String {
        switch self {
        case .category(let type): Self.pluralName(type)
        case .concept(let concept): concept.displayName
        }
    }

    var symbolName: String {
        switch self {
        case .category(let type): Self.icon(type)
        case .concept(let concept): concept.symbolName
        }
    }

    /// The guide's markdown bundle resource (loaded with extension "md").
    var resource: String {
        switch self {
        case .category(let type): type
        case .concept(let concept): concept.resourceName
        }
    }

    // MARK: Category display info

    /// Display names and icons for the category strings in the data. Unknown
    /// types degrade to a capitalized name and a generic symbol rather than
    /// rendering blank.
    static func pluralName(_ type: String) -> String {
        switch type {
        case "idiom": "Idioms"
        case "smalltalk": "Small Talk"
        case "connector": "Connectors"
        case "understatement": "Understatement"
        case "collocation": "Collocations"
        case "particleverb": "Particle Verbs"
        case "particle": "Modal Particles"
        case "intensifier": "Intensifiers"
        case "pair": "Tricky Pairs"
        case "time": "Time Expressions"
        case "direction": "Direction & Place"
        default: type.capitalizedFirst + "s"
        }
    }

    /// Short label for the card's category chip and the filter sheet.
    static func shortName(_ type: String) -> String {
        switch type {
        case "smalltalk": "small talk"
        case "pair": "tricky pair"
        case "particleverb": "particle verb"
        default: type
        }
    }

    static func icon(_ type: String) -> String {
        switch type {
        case "idiom": "quote.bubble"
        case "smalltalk": "bubble.left.and.bubble.right"
        case "connector": "link"
        case "understatement": "arrow.down.right.circle"
        case "collocation": "arrow.triangle.branch"
        case "particleverb": "arrow.up.forward.square"
        case "particle": "sparkles"
        case "intensifier": "bolt"
        case "pair": "arrow.left.arrow.right"
        case "time": "clock"
        case "direction": "location.north.line"
        default: "questionmark.circle"
        }
    }
}

/// A deep-link into a guide: which topic, and optionally the heading to land
/// on. Headings are matched by substring (`GrammarGuideView.headingLine`), so
/// guide headings need distinct, stable names — renaming one silently breaks
/// its links.
struct GuideLink: Hashable {
    let topic: GrammarTopic
    var heading: String?
}

extension String {
    /// Capitalizes only the first character, leaving the rest untouched
    /// (unlike `capitalized`, which lowercases the remainder).
    ///
    /// `nonisolated`: a pure string transform, called from `GrammarTopic`
    /// (itself nonisolated) under the target's MainActor default isolation.
    nonisolated var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
