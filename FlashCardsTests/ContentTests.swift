import XCTest
import SwiftData
@testable import FlashCards

/// Guards the bundled content and the seed path.
///
/// This suite is the Danish app's equivalent of the Russian app's stress-mark
/// invariants: the place where an authoring slip in a `data_*.json` file fails
/// the build instead of quietly degrading the app. Counts are derived from the
/// bundle, so adding or removing entries never requires touching test code.
final class ContentTests: XCTestCase {

    /// Which category each bundled file is expected to contain.
    private static let expectedType: [String: String] = [
        "data_idioms": "idiom",
        "data_smalltalk": "smalltalk",
        "data_connectors": "connector",
        "data_understatement": "understatement",
        "data_collocations": "collocation",
        "data_particleverbs": "particleverb",
        "data_particles": "particle",
        "data_intensifiers": "intensifier",
        "data_pairs": "pair",
        "data_time": "time",
        "data_direction": "direction",
    ]

    // MARK: Structure

    /// Every bundled content file parses as a non-empty array of objects.
    @MainActor
    func testAllDataFilesParse() throws {
        for file in Seeder.dataFiles {
            let url = try XCTUnwrap(
                Bundle.main.url(forResource: file, withExtension: "json"),
                "Missing bundled resource \(file).json"
            )
            let data = try Data(contentsOf: url)
            let array = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            XCTAssertNotNil(array, "\(file).json is not a JSON array of objects")
            XCTAssertFalse(array!.isEmpty, "\(file).json is empty")
        }
    }

    /// Every file decodes into the typed `SeedEntry` model with its required
    /// fields populated and a `type` matching its filename. This is the
    /// decode-time guard: a mistyped key trips it here rather than silently
    /// becoming an empty string at runtime.
    @MainActor
    func testTypedDecodeAndRequiredFields() throws {
        for file in Seeder.dataFiles {
            let expected = try XCTUnwrap(Self.expectedType[file], "Unmapped data file \(file)")
            let seeds = try Seeder.load(file)
            XCTAssertFalse(seeds.isEmpty, "\(file).json decoded to no entries")
            for seed in seeds {
                XCTAssertEqual(seed.type, expected, "\(seed.danish) in \(file) has type \(seed.type)")
                XCTAssertFalse(seed.danish.isEmpty, "Entry in \(file) has no Danish")
                XCTAssertFalse(seed.english.isEmpty, "\(seed.danish) has no English")
                XCTAssertFalse(seed.icon.isEmpty, "\(seed.danish) has no icon")
            }
        }
    }

    /// Categories in the data must be ones the catalog knows — otherwise the
    /// entry renders with a fallback icon and a guessed plural name, and its
    /// guide link lands on a missing page.
    @MainActor
    func testEveryCategoryIsInTheCatalog() throws {
        for file in Seeder.dataFiles {
            for seed in try Seeder.load(file) {
                XCTAssertTrue(
                    GrammarTopic.categoryNames.contains(seed.type),
                    "\(seed.danish) uses category '\(seed.type)', which GrammarTopic doesn't list"
                )
            }
        }
    }

    /// Every declared concept has its markdown shipped (loaded by basename —
    /// the synchronized group flattens the bundle). Concept pages are
    /// markdown-only, so a missing file leaves a genuinely blank page.
    ///
    /// Categories are deliberately *not* asserted here: they render a
    /// generated index and ship markdown only where there's something the
    /// content can't express, so most have none. See `GrammarTopic`.
    @MainActor
    func testMarkdownExistsForEveryConcept() {
        for concept in GrammarTopic.Concept.allCases {
            XCTAssertNotNil(
                Bundle.main.url(forResource: concept.resourceName, withExtension: "md"),
                "Missing concept page \(concept.resourceName).md"
            )
        }
    }

    /// Every category page has something to show: a generated index needs
    /// entries in that category, so a category listed in the catalog with no
    /// content and no markdown would push a blank page.
    @MainActor
    func testEveryCategoryPageHasContent() throws {
        var populated = Set<String>()
        for file in Seeder.dataFiles {
            for seed in try Seeder.load(file) { populated.insert(seed.type) }
        }
        for type in GrammarTopic.categoryNames {
            let hasMarkdown = Bundle.main.url(forResource: type, withExtension: "md") != nil
            XCTAssertTrue(
                populated.contains(type) || hasMarkdown,
                "Category '\(type)' has neither entries nor a \(type).md — its page would be blank"
            )
        }
    }

    // MARK: Content invariants

    /// Every entry ships an example sentence with a translation. The example
    /// is what the reader is actually here to absorb — a bare headword gives
    /// no sense of how the phrase sits in a sentence — and it's also the
    /// carrier the cloze drill blanks a word out of.
    @MainActor
    func testEveryEntryHasAnExample() throws {
        for file in Seeder.dataFiles {
            for seed in try Seeder.load(file) {
                XCTAssertFalse(
                    (seed.example ?? "").isEmpty,
                    "\(seed.danish) has no example sentence"
                )
                XCTAssertFalse(
                    (seed.exampleTranslation ?? "").isEmpty,
                    "\(seed.danish) has an example but no translation"
                )
            }
        }
    }

    /// Idioms carry the literal reading. The card back shows it above the
    /// meaning on purpose — an idiom sticks as an image — so an idiom without
    /// one is a half-built card.
    @MainActor
    func testIdiomsHaveALiteralGloss() throws {
        for seed in try Seeder.load("data_idioms") {
            XCTAssertFalse(
                (seed.literalGloss ?? "").isEmpty,
                "Idiom \(seed.danish) has no literalGloss"
            )
        }
    }

    /// Collocations must mark the preposition: it drives both the cloze drill
    /// and the generated by-preposition index, so an unmarked collocation is
    /// invisible to the two features built for this category.
    @MainActor
    func testCollocationsMarkTheirPreposition() throws {
        for seed in try Seeder.load("data_collocations") {
            XCTAssertFalse(
                (seed.cloze ?? "").isEmpty,
                "Collocation \(seed.danish) has no cloze token"
            )
        }
    }

    /// The load-bearing authoring invariant: wherever an entry names a cloze
    /// token, that token must actually occur as a whole word in the phrase the
    /// drill blanks it out of. A typo here would silently shrink the drill
    /// pool instead of failing, so it is asserted rather than tolerated.
    @MainActor
    func testEveryClozeTokenResolvesToACard() throws {
        for file in Seeder.dataFiles {
            for seed in try Seeder.load(file) {
                guard let cloze = seed.cloze, !cloze.isEmpty else { continue }
                let entry = Entry(
                    danish: seed.danish,
                    english: seed.english,
                    type: seed.type,
                    icon: seed.icon,
                    example: seed.example ?? "",
                    exampleTranslation: seed.exampleTranslation ?? "",
                    cloze: cloze
                )
                let card = DrillGenerator.card(for: entry)
                XCTAssertNotNil(
                    card,
                    "Cloze token '\(cloze)' does not occur as a whole word in: \(entry.clozeCarrier)"
                )
                // And the gap must actually replace something.
                if let card {
                    XCTAssertTrue(
                        card.prompt.contains(DrillGenerator.blank),
                        "\(seed.danish) produced a card with no visible gap"
                    )
                    XCTAssertNotEqual(card.prompt, card.solution)
                }
            }
        }
    }

    // MARK: Seeding

    /// Seeding yields one row per distinct bundle entry.
    @MainActor
    func testSeedingCount() throws {
        let container = try inMemoryContainer()
        Seeder.seedIfNeeded(container.mainContext)
        let entries = try container.mainContext.fetch(FetchDescriptor<Entry>())
        XCTAssertEqual(entries.count, try bundledEntryCount())
    }

    /// Re-running the seed on a populated store is a no-op (empty-store trigger),
    /// and the content sync that runs instead must not duplicate rows.
    @MainActor
    func testSeedIsIdempotent() throws {
        let container = try inMemoryContainer()
        Seeder.seedIfNeeded(container.mainContext)
        let first = try container.mainContext.fetchCount(FetchDescriptor<Entry>())
        Seeder.seedIfNeeded(container.mainContext)
        let second = try container.mainContext.fetchCount(FetchDescriptor<Entry>())
        XCTAssertEqual(first, second)
    }

    /// The content sync refreshes bundle-owned fields but never touches
    /// `lastSeen` or `rust` — the only user state in the store.
    @MainActor
    func testContentSyncPreservesUserState() throws {
        let container = try inMemoryContainer()
        let context = container.mainContext
        Seeder.seedIfNeeded(context)

        let entry = try XCTUnwrap(try context.fetch(FetchDescriptor<Entry>()).first)
        let key = entry.seedKey
        let seen = Date(timeIntervalSince1970: 1_700_000_000)
        entry.lastSeen = seen
        entry.rust = 2
        entry.usage = "stale text that the bundle should overwrite"
        try context.save()

        Seeder.seedIfNeeded(context)

        let refreshed = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Entry>()).first { $0.seedKey == key }
        )
        XCTAssertEqual(refreshed.lastSeen, seen, "Content sync clobbered lastSeen")
        XCTAssertEqual(refreshed.rust, 2, "Content sync clobbered rust")
        XCTAssertNotEqual(refreshed.usage, "stale text that the bundle should overwrite")
    }

    /// `seedKey` includes the English, so one Danish form can ship twice with
    /// genuinely distinct senses without the two collapsing.
    @MainActor
    func testSeedKeyDistinguishesSenses() {
        let a = Entry(danish: "lige", english: "just (softener)", type: "particle", icon: "circle")
        let b = Entry(danish: "lige", english: "straight", type: "particle", icon: "circle")
        XCTAssertNotEqual(a.seedKey, b.seedKey)
    }

    // MARK: Helpers

    @MainActor
    private func bundledEntryCount() throws -> Int {
        var keys = Set<String>()
        for file in Seeder.dataFiles {
            for seed in try Seeder.load(file) {
                keys.insert("\(seed.type):\(seed.danish):\(seed.english)")
            }
        }
        return keys.count
    }

    @MainActor
    private func inMemoryContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Entry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
