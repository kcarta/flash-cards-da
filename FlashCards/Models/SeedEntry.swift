import Foundation

/// Typed, `Codable` mirror of one object in a bundled `data_*.json` file.
///
/// The runtime store's entity is `Entry`; this is the *decode-time* shape, kept
/// separate so the seed path validates structure and field names at load
/// instead of reaching into an untyped `[String: Any]` (where a mistyped key
/// silently becomes an empty string). `Seeder` decodes `[SeedEntry]` and maps
/// each to an `Entry`.
///
/// Every field beyond the core four is optional: a small-talk phrase has no
/// literal gloss, a pair has no cloze token. Absent decodes to `nil` here and
/// is flattened to `""` when the `Entry` is built.
struct SeedEntry: Codable, Sendable {
    let danish: String
    let english: String
    let type: String
    let icon: String
    let example: String?
    let exampleTranslation: String?
    let literalGloss: String?
    let usage: String?
    let register: String?
    let cloze: String?
}
