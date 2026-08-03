import XCTest
@testable import FlashCards

/// Tests for the vocal warm-up sequence. The fixed stages are checked
/// structurally — an editing slip that blanks a line would otherwise ship a
/// card with nothing on it to read.
final class WarmupScriptTests: XCTestCase {

    @MainActor
    private func entry(danish: String, example: String) -> Entry {
        Entry(danish: danish, english: "gloss", type: "idiom", icon: "circle", example: example)
    }

    /// Every fixed stage has a name, something to read, and a hint.
    @MainActor
    func testFixedStagesAreStructurallySound() {
        XCTAssertFalse(WarmupScript.stages.isEmpty)
        for stage in WarmupScript.stages {
            XCTAssertFalse(stage.name.isEmpty)
            XCTAssertFalse(stage.hint.isEmpty)
            XCTAssertFalse(stage.lines.isEmpty, "\(stage.name) has no lines")
            XCTAssertFalse(
                stage.lines.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty },
                "\(stage.name) has a blank line"
            )
        }
    }

    /// A session opens with the fixed stages, in order, one card each.
    @MainActor
    func testSessionLeadsWithTheFixedStagesInOrder() {
        let cards = WarmupScript.session(from: [])
        XCTAssertEqual(cards.count, WarmupScript.stages.count)
        XCTAssertEqual(cards.map(\.stage), WarmupScript.stages.map(\.name))
    }

    /// The read-aloud tail draws only on entries that have an example, and
    /// honours the count.
    @MainActor
    func testReadAloudSamplesOnlyEntriesWithAnExample() {
        let pool = (0..<10).map { entry(danish: "frase \($0)", example: "Sætning nummer \($0).") }
            + [entry(danish: "ingen sætning", example: "")]
        let cards = WarmupScript.session(from: pool, readAloudCount: 5)
        let readAloud = cards.filter { $0.stage == WarmupScript.readAloudStage }

        XCTAssertEqual(readAloud.count, 5)
        XCTAssertTrue(readAloud.allSatisfy { $0.lines.allSatisfy { !$0.isEmpty } })
        XCTAssertTrue(readAloud.allSatisfy { $0.lines.count == 1 })
    }

    /// No entry is dealt twice in one session — five cards, five sentences.
    @MainActor
    func testReadAloudDoesNotRepeatAnEntry() {
        let pool = (0..<10).map { entry(danish: "frase \($0)", example: "Sætning nummer \($0).") }
        let lines = WarmupScript.session(from: pool, readAloudCount: 5)
            .filter { $0.stage == WarmupScript.readAloudStage }
            .flatMap(\.lines)
        XCTAssertEqual(Set(lines).count, lines.count)
    }

    /// A store with fewer usable entries than the cap yields a shorter tail
    /// rather than padding or repeating — and an empty store still gives a
    /// usable session, since the fixed stages don't depend on content.
    @MainActor
    func testReadAloudDegradesGracefullyOnASmallStore() {
        let cards = WarmupScript.session(from: [entry(danish: "en", example: "Kun én sætning.")])
        XCTAssertEqual(cards.filter { $0.stage == WarmupScript.readAloudStage }.count, 1)
        XCTAssertEqual(WarmupScript.session(from: []).count, WarmupScript.stages.count)
    }
}
