import Foundation
import SwiftData

/// Seeds the SwiftData store from the bundled `data_*.json` content files.
///
/// Design notes (SwiftData is still maturing — verify against Apple docs before
/// changing any of this):
/// - Trigger is "store is empty", not a UserDefaults flag or a per-item count.
///   All entries are inserted then saved in a *single* transaction, so a crash
///   before `save()` persists nothing and the next launch simply retries. This
///   is self-healing and avoids partially-seeded states.
/// - Uniqueness is enforced here, by `seedKey`, instead of `@Attribute(.unique)`.
@MainActor
enum Seeder {
    static let dataFiles = [
        "data_idioms", "data_smalltalk", "data_connectors", "data_understatement",
        "data_collocations", "data_particleverbs",
        "data_particles", "data_intensifiers", "data_pairs",
        "data_time", "data_direction",
    ]

    /// Seeds only if the store has no entries yet; an already-populated store
    /// instead gets the content sync (content additions and corrections ship in
    /// app updates, but the seed's empty-store trigger never re-fires).
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Entry>())) ?? 0
        guard count == 0 else {
            syncContentIfNeeded(context)
            return
        }
        seed(context)
    }

    /// Keeps a populated store in line with the bundle: refreshes any content
    /// field that changed, inserts entries the store doesn't have yet, and
    /// removes rows the bundle no longer ships (all matched by `seedKey`, so a
    /// respelled headword swaps cleanly instead of leaving a stale duplicate).
    /// The bundle owns the entry list and every field except `lastSeen` and
    /// `rust` — the only user state — which are never touched on surviving
    /// rows.
    ///
    /// This is the delivery mechanism for new content: entries are authored by
    /// editing the bundled JSON (there is no in-app authoring), and the sync
    /// hands them to an already-installed app on next launch. Cheap (a few
    /// hundred rows), idempotent, and saves in one transaction only when
    /// something actually differed.
    private static func syncContentIfNeeded(_ context: ModelContext) {
        guard let entries = try? context.fetch(FetchDescriptor<Entry>()), !entries.isEmpty else { return }
        let entriesByKey = Dictionary(entries.map { ($0.seedKey, $0) }, uniquingKeysWith: { first, _ in first })

        var seenKeys = Set<String>()
        var changed = false
        for file in dataFiles {
            for seed in (try? load(file)) ?? [] {
                let incoming = makeEntry(seed)
                guard !incoming.danish.isEmpty, seenKeys.insert(incoming.seedKey).inserted else { continue }
                if let entry = entriesByKey[incoming.seedKey] {
                    if sync(entry, from: incoming) { changed = true }
                } else {
                    context.insert(incoming)
                    changed = true
                }
            }
        }
        // seenKeys is empty only when every bundle file failed to load — bail
        // rather than treat that as "the bundle ships nothing" and wipe the store.
        if !seenKeys.isEmpty {
            for entry in entries where !seenKeys.contains(entry.seedKey) {
                context.delete(entry)
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    /// Copies changed content fields from a freshly-decoded bundle entry onto
    /// the stored one; returns whether anything differed.
    private static func sync(_ entry: Entry, from incoming: Entry) -> Bool {
        var changed = false
        func sync<Value: Equatable>(_ path: ReferenceWritableKeyPath<Entry, Value>) {
            if entry[keyPath: path] != incoming[keyPath: path] {
                entry[keyPath: path] = incoming[keyPath: path]
                changed = true
            }
        }
        // danish/english/type form the seedKey, so they can't differ on a match.
        sync(\.icon)
        sync(\.example)
        sync(\.exampleTranslation)
        sync(\.literalGloss)
        sync(\.usage)
        sync(\.register)
        sync(\.cloze)
        return changed
    }

    /// Wipes all entries and reseeds from the bundle.
    static func reset(_ context: ModelContext) {
        try? context.delete(model: Entry.self)
        try? context.save()
        seed(context)
    }

    private static func seed(_ context: ModelContext) {
        var seenKeys = Set<String>()
        for file in dataFiles {
            let seeds: [SeedEntry]
            do {
                seeds = try load(file)
            } catch {
                assertionFailure("Missing or malformed content resource: \(file).json — \(error)")
                continue
            }
            for seed in seeds {
                let entry = makeEntry(seed)
                guard !entry.danish.isEmpty, seenKeys.insert(entry.seedKey).inserted else { continue }
                context.insert(entry)
            }
        }
        do {
            try context.save()
        } catch {
            assertionFailure("Seed save failed: \(error)")
        }
    }

    /// Decodes one bundled `data_*.json` into typed entries. Throws on a
    /// missing resource or any structural/field mismatch, so drift is caught at
    /// load (see `assertionFailure` in `seed`, and the round-trip guard in the
    /// tests).
    static func load(_ file: String) throws -> [SeedEntry] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "json") else {
            throw ContentLoadError.missingResource(file)
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([SeedEntry].self, from: data)
    }

    private static func makeEntry(_ seed: SeedEntry) -> Entry {
        Entry(
            danish: seed.danish,
            english: seed.english,
            type: seed.type,
            icon: seed.icon,
            example: seed.example ?? "",
            exampleTranslation: seed.exampleTranslation ?? "",
            literalGloss: seed.literalGloss ?? "",
            usage: seed.usage ?? "",
            register: seed.register ?? "",
            cloze: seed.cloze ?? ""
        )
    }
}

enum ContentLoadError: Error, CustomStringConvertible {
    case missingResource(String)

    var description: String {
        switch self {
        case .missingResource(let file): return "Missing bundled resource \(file).json"
        }
    }
}
