import XCTest
@testable import FlashCards

/// Tests for the scheduling model. Sampling bugs are invisible in use — a
/// slightly wrong weight still produces a plausible-looking session — so the
/// rules are pure functions and checked here rather than eyeballed.
final class WarmthTests: XCTestCase {

    @MainActor
    private func entry(_ danish: String = "afhænge af", daysAgo: Double? = nil, rust: Int = 0) -> Entry {
        Entry(
            danish: danish, english: "gloss", type: "collocation", icon: "circle",
            lastSeen: daysAgo.map { Date(timeIntervalSinceNow: -$0 * 86_400) },
            rust: rust
        )
    }

    // MARK: Weight

    @MainActor
    func testWeightRisesWithTimeSinceSeen() {
        let fresh = Warmth.weight(of: entry(daysAgo: 1))
        let stale = Warmth.weight(of: entry(daysAgo: 10))
        XCTAssertGreaterThan(stale, fresh)
    }

    @MainActor
    func testWeightRisesWithRust() {
        let smooth = Warmth.weight(of: entry(daysAgo: 5, rust: 0))
        let rusty = Warmth.weight(of: entry(daysAgo: 5, rust: Warmth.maxRust))
        XCTAssertEqual(rusty, smooth * Double(1 + Warmth.maxRust), accuracy: 0.001)
    }

    /// Never-seen is the coldest state there is: nothing that has actually been
    /// exposed can outrank it at equal rust, however long ago that was.
    @MainActor
    func testNeverSeenOutranksAnythingSeen() {
        let never = Warmth.weight(of: entry())
        XCTAssertGreaterThanOrEqual(never, Warmth.weight(of: entry(daysAgo: 400)))
        XCTAssertGreaterThan(never, Warmth.weight(of: entry(daysAgo: 20)))
    }

    /// The recency term is capped, so a store left alone for a year doesn't
    /// arrive with every entry at an indistinguishable enormous weight.
    @MainActor
    func testRecencyTermIsCapped() {
        XCTAssertEqual(
            Warmth.weight(of: entry(daysAgo: 60)),
            Warmth.weight(of: entry(daysAgo: 600)),
            accuracy: 0.001
        )
    }

    /// A just-seen entry keeps a floor weight rather than dropping out of the
    /// draw entirely — sessions stay varied.
    @MainActor
    func testJustSeenKeepsNonZeroWeight() {
        XCTAssertGreaterThan(Warmth.weight(of: entry(daysAgo: 0)), 0)
    }

    // MARK: Sampling

    @MainActor
    func testWeightedShuffleIsAPermutation() {
        let pool = (0..<40).map { entry("phrase \($0)", daysAgo: Double($0), rust: $0 % 4) }
        var generator = SeededGenerator(seed: 99)
        let shuffled = Warmth.weightedShuffle(pool, using: &generator)
        XCTAssertEqual(shuffled.count, pool.count)
        XCTAssertEqual(Set(shuffled.map(\.danish)), Set(pool.map(\.danish)))
    }

    @MainActor
    func testWeightedShuffleIsDeterministicForASeed() {
        let pool = (0..<20).map { entry("phrase \($0)", daysAgo: Double($0)) }
        var first = SeededGenerator(seed: 7)
        var second = SeededGenerator(seed: 7)
        XCTAssertEqual(
            Warmth.weightedShuffle(pool, using: &first).map(\.danish),
            Warmth.weightedShuffle(pool, using: &second).map(\.danish)
        )
    }

    /// The point of the whole model: a cold, rusty entry should usually lead
    /// the hand, without ever being guaranteed to. Asserted statistically
    /// because a weighted draw that *always* put it first would be a plain
    /// sort, not a shuffle.
    @MainActor
    func testColdRustyEntryUsuallyLeadsTheHand() {
        let cold = entry("cold one", rust: Warmth.maxRust)
        let warm = (0..<20).map { entry("warm \($0)", daysAgo: 0) }
        var generator = SeededGenerator(seed: 2026)

        var leads = 0
        for _ in 0..<200 where Warmth.weightedShuffle([cold] + warm, using: &generator).first?.danish == "cold one" {
            leads += 1
        }
        // Its share of total weight is ~120/130; uniform would be ~1/21.
        XCTAssertGreaterThan(leads, 140)
        XCTAssertLessThan(leads, 200)
    }

    // MARK: Updates

    @MainActor
    func testExposeStampsAndWearsRustDown() {
        let subject = entry(rust: 2)
        Warmth.expose(subject)
        XCTAssertEqual(subject.rust, 1)
        XCTAssertNotNil(subject.lastSeen)
    }

    @MainActor
    func testExposeClampsRustAtZero() {
        let subject = entry(rust: 0)
        Warmth.expose(subject)
        XCTAssertEqual(subject.rust, 0)
    }

    /// Flagging a row from the list is a report about a failure out in the
    /// world, not practice — it must not pretend the entry was just seen, or
    /// the flag would push the entry *down* the draw it should be climbing.
    @MainActor
    func testMarkRustyUnseenLeavesLastSeenAlone() {
        let subject = entry(daysAgo: 30)
        let before = subject.lastSeen
        Warmth.markRusty(subject, seen: false)
        XCTAssertEqual(subject.rust, Warmth.maxRust)
        XCTAssertEqual(subject.lastSeen, before)
    }

    @MainActor
    func testMarkRustySeenStampsExposure() {
        let subject = entry()
        Warmth.markRusty(subject, seen: true)
        XCTAssertEqual(subject.rust, Warmth.maxRust)
        XCTAssertNotNil(subject.lastSeen)
    }

    @MainActor
    func testClearRustIsImmediate() {
        let subject = entry(rust: Warmth.maxRust)
        Warmth.clearRust(subject)
        XCTAssertEqual(subject.rust, 0)
    }

    @MainActor
    func testResolveDrillClampsRustAtMaximum() {
        let subject = entry(rust: Warmth.maxRust)
        Warmth.resolveDrill(subject, missed: true)
        XCTAssertEqual(subject.rust, Warmth.maxRust)
        XCTAssertNotNil(subject.lastSeen)
    }

    /// Either outcome counts as exposure — the card was in front of the reader
    /// either way.
    @MainActor
    func testResolveDrillAlwaysStampsLastSeen() {
        let missed = entry(rust: 0)
        Warmth.resolveDrill(missed, missed: true)
        XCTAssertEqual(missed.rust, 1)
        XCTAssertNotNil(missed.lastSeen)

        let cleared = entry(rust: 2)
        Warmth.resolveDrill(cleared, missed: false)
        XCTAssertEqual(cleared.rust, 1)
        XCTAssertNotNil(cleared.lastSeen)
    }

    // MARK: Cold

    @MainActor
    func testColdness() {
        XCTAssertTrue(Warmth.isCold(entry()), "Never seen is the coldest state")
        XCTAssertTrue(Warmth.isCold(entry(daysAgo: Warmth.coldAfterDays + 1)))
        XCTAssertFalse(Warmth.isCold(entry(daysAgo: 1)))
    }
}

/// SplitMix64 — a seeded generator so the weighted draw can be asserted on.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
