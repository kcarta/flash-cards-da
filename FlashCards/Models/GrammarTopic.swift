import Foundation

/// The guide catalog — the single source of truth for which guides exist and
/// how they present (display name, SF Symbol, bundle resource). A guide is
/// either per-category (the `<type>.md` files, one per trouble category) or a
/// cross-cutting *concept* guide (`concept_*.md` — prepositions, word order,
/// register). The grammar home and deep-link resolution both consume this
/// registry; views never enumerate guides on their own.
nonisolated enum GrammarTopic: Hashable, Identifiable {
    case category(String)
    case concept(Concept)

    /// The cross-cutting concept guides, in reading order. Defined ahead of
    /// their content: a concept only enters the visible catalog
    /// (`GrammarTopic.concepts`) once its markdown ships.
    enum Concept: String, CaseIterable, Identifiable {
        case prepositions, wordOrder, register

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .prepositions: "Prepositions"
            case .wordOrder: "Word Order"
            case .register: "Register & Tone"
            }
        }

        var symbolName: String {
            switch self {
            case .prepositions: "arrow.triangle.branch"
            case .wordOrder: "text.word.spacing"
            case .register: "dial.medium"
            }
        }

        /// Markdown bundle resource. The `concept_` prefix is load-bearing:
        /// the synchronized file group flattens resource subdirectories into
        /// the bundle root, so concept files must never collide with the
        /// `<type>.md` category guides.
        var resourceName: String {
            switch self {
            case .prepositions: "concept_prepositions"
            case .wordOrder: "concept_word_order"
            case .register: "concept_register"
            }
        }
    }

    // MARK: Catalog

    /// The trouble categories, in browse order. This list is also the
    /// authority on which `type` values the bundled data may use — the tests
    /// assert the data never ships a category the catalog doesn't know.
    static let categoryNames = ["idiom", "smalltalk", "collocation", "pair", "particle"]

    static let categories: [GrammarTopic] = categoryNames.map(GrammarTopic.category)

    /// Concept guides whose markdown has shipped. Filtering on the bundle
    /// keeps the catalog honest while the guides are written one at a time —
    /// a concept appears the moment its `concept_*.md` lands, and a
    /// listed-but-missing guide can't happen.
    static let concepts: [GrammarTopic] = Concept.allCases
        .filter { Bundle.main.url(forResource: $0.resourceName, withExtension: "md") != nil }
        .map(GrammarTopic.concept)

    /// Browse order for the guide index: concepts first, then categories.
    static let all: [GrammarTopic] = concepts + categories

    /// The prepositions concept guide, or nil while its markdown hasn't
    /// shipped — collocation deep-links target it when present and fall back
    /// to the category guide otherwise.
    static let prepositionsGuide: GrammarTopic? =
        concepts.contains(.concept(.prepositions)) ? .concept(.prepositions) : nil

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
        case "collocation": "Collocations"
        case "pair": "Tricky Pairs"
        case "particle": "Modal Particles"
        default: type.capitalizedFirst + "s"
        }
    }

    /// Short label for the card's category chip and the filter sheet.
    static func shortName(_ type: String) -> String {
        switch type {
        case "smalltalk": "small talk"
        case "pair": "tricky pair"
        case "particle": "particle"
        default: type
        }
    }

    static func icon(_ type: String) -> String {
        switch type {
        case "idiom": "quote.bubble"
        case "smalltalk": "bubble.left.and.bubble.right"
        case "collocation": "arrow.triangle.branch"
        case "pair": "arrow.left.arrow.right"
        case "particle": "sparkles"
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
