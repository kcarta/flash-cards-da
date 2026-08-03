import Foundation

/// The whole scheduling model, in one place: how warm an entry is, how likely
/// a session is to deal it, and what each session outcome does to it.
///
/// The reader already knows every formulation, so the question was never
/// "learned or not" — it's *retrieval speed*, which decays with time away and
/// varies by phrase. Two fields carry that: `lastSeen` (recency) and `rust`
/// (how badly it fails to come to hand). Sampling weight is their product, so
/// a session naturally spends its cards on what's gone cold or stayed rusty.
///
/// Deliberately **not** spaced repetition: no intervals, no due dates, no
/// review queue, no backlog. SRS optimises retention under a review contract
/// and retires easy cards to long intervals — the exact opposite of keeping a
/// fluent speaker's phrasing warm. A session whenever the reader feels like
/// one is always valid here; weighting only decides *which* cards it spends.
@MainActor
enum Warmth {
    /// Days without exposure after which an entry reads as cold in the list
    /// filters.
    static let coldAfterDays: Double = 14
    static let maxRust = 3

    /// Bounds on the recency term. The floor keeps a just-seen entry in the
    /// running rather than dropping it to zero weight; the ceiling stops
    /// long-untouched entries from starving everything else once the store has
    /// sat idle for months.
    private static let minWeightDays: Double = 0.5
    private static let maxWeightDays: Double = 30

    // MARK: Reading warmth

    /// Sampling weight: recency in days times rust. A never-seen entry takes
    /// the recency ceiling, so nothing that has actually been seen can
    /// outrank it at equal rust.
    static func weight(of entry: Entry, now: Date = .now) -> Double {
        let days = entry.lastSeen.map { now.timeIntervalSince($0) / 86_400 } ?? maxWeightDays
        let recency = min(max(days, minWeightDays), maxWeightDays)
        return recency * Double(1 + min(max(entry.rust, 0), maxRust))
    }

    /// Never exposed, or not exposed in ``coldAfterDays``.
    static func isCold(_ entry: Entry, now: Date = .now) -> Bool {
        guard let lastSeen = entry.lastSeen else { return true }
        return now.timeIntervalSince(lastSeen) >= coldAfterDays * 86_400
    }

    static func isRusty(_ entry: Entry) -> Bool { entry.rust > 0 }

    // MARK: Sampling

    /// A shuffle biased by ``weight``: coldest and rustiest tend to the front,
    /// but every entry keeps a real chance, and the full result is still a
    /// permutation — so a long session covers everything while a short burst
    /// hits what needs warming.
    ///
    /// Efraimidis–Spirakis: key each entry by `U^(1/w)` and sort descending.
    /// One pass, no rejection loop, and taking a prefix is a correct weighted
    /// sample without replacement — which is what the drill's capped hand is.
    static func weightedShuffle<R: RandomNumberGenerator>(
        _ pool: [Entry],
        now: Date = .now,
        using generator: inout R
    ) -> [Entry] {
        pool.map { entry -> (entry: Entry, key: Double) in
            let uniform = max(Double.random(in: 0..<1, using: &generator), .leastNormalMagnitude)
            return (entry, pow(uniform, 1 / weight(of: entry, now: now)))
        }
        .sorted { $0.key > $1.key }
        .map(\.entry)
    }

    static func weightedShuffle(_ pool: [Entry], now: Date = .now) -> [Entry] {
        var generator = SystemRandomNumberGenerator()
        return weightedShuffle(pool, now: now, using: &generator)
    }

    // MARK: Writing warmth

    /// A clean exposure: the entry was shown and came out fine. Stamps it warm
    /// and wears one step off the rust.
    static func expose(_ entry: Entry, now: Date = .now) {
        entry.lastSeen = now
        entry.rust = max(0, entry.rust - 1)
    }

    /// Flags the entry as not coming to hand. `seen` distinguishes the
    /// in-session flick (the card was just in front of the reader, so it
    /// counts as exposure) from flagging a row in the list after a failure out
    /// in the world, which is a report about the past and must not pretend the
    /// entry was just practised.
    static func markRusty(_ entry: Entry, seen: Bool, now: Date = .now) {
        entry.rust = maxRust
        if seen { entry.lastSeen = now }
    }

    /// Clears the flag outright — the undo for a misfired flick, so a mistake
    /// doesn't take three clean exposures to walk back.
    static func clearRust(_ entry: Entry) {
        entry.rust = 0
    }

    /// A drill card that has finally cleared the hand. The drill is the only
    /// place in the app that measures something real — you either produced the
    /// token or you didn't — so its verdict is the best rust signal available.
    static func resolveDrill(_ entry: Entry, missed: Bool, now: Date = .now) {
        entry.lastSeen = now
        entry.rust = missed ? min(maxRust, entry.rust + 1) : max(0, entry.rust - 1)
    }
}
