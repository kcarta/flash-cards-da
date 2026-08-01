import XCTest
@testable import FlashCards

/// Tests for the guide renderer's block parser (`MarkdownBlock` in
/// `Views/GrammarGuideView.swift`) — pipe-table grouping and the line-index
/// contract the heading deep-links rely on.
final class MarkdownBlockTests: XCTestCase {

    /// Contiguous pipe rows collapse into one table: separator row dropped,
    /// cells trimmed, header first; prose on either side stays line blocks.
    @MainActor
    func testTableGrouping() {
        let markdown = """
        Intro line.
        | Aspect | Past |
        | --- | --- |
        | Imperfective | читал |
        | Perfective | прочитал |
        After.
        """
        XCTAssertEqual(MarkdownBlock.parse(markdown), [
            .line(index: 0, text: "Intro line."),
            .table(index: 1, rows: [
                ["Aspect", "Past"],
                ["Imperfective", "читал"],
                ["Perfective", "прочитал"],
            ]),
            .line(index: 5, text: "After."),
        ])
    }

    /// Lines after a table keep their *source* index — the scroll-target IDs
    /// `GrammarGuideView.headingLine` computes from the raw text must keep
    /// matching the rendered blocks' IDs after table rows collapse.
    @MainActor
    func testHeadingIndicesSurviveTableGrouping() {
        let markdown = """
        # Title
        | a | b |
        | --- | --- |
        | 1 | 2 |
        ## Genitive
        """
        let blocks = MarkdownBlock.parse(markdown)
        let rawIndex = markdown.components(separatedBy: "\n")
            .firstIndex { $0.hasPrefix("## ") }
        XCTAssertEqual(rawIndex, 4)
        XCTAssertTrue(blocks.contains(.line(index: 4, text: "## Genitive")))
    }

    /// Hard-wrapped prose joins into one paragraph block keyed to its first
    /// line, so guide sources can be wrapped like every other file in the
    /// repo. Blank lines, headings and bullets end a paragraph.
    @MainActor
    func testSoftWrappedProseJoinsIntoParagraphs() {
        let markdown = """
        ## Heading
        A sentence that runs on
        across two source lines.

        A second paragraph.
        - a bullet that also
          wraps
        - another bullet
        """
        XCTAssertEqual(MarkdownBlock.parse(markdown), [
            .line(index: 0, text: "## Heading"),
            .line(index: 1, text: "A sentence that runs on across two source lines."),
            .line(index: 3, text: ""),
            .line(index: 4, text: "A second paragraph."),
            .line(index: 5, text: "- a bullet that also wraps"),
            .line(index: 7, text: "- another bullet"),
        ])
    }

    /// Prose adjacent to a table is not folded into it, and the line after a
    /// table starts a fresh paragraph rather than continuing the one before.
    @MainActor
    func testTablesInterruptParagraphs() {
        let markdown = """
        Before the table.
        | a | b |
        | 1 | 2 |
        After the table.
        """
        XCTAssertEqual(MarkdownBlock.parse(markdown), [
            .line(index: 0, text: "Before the table."),
            .table(index: 1, rows: [["a", "b"], ["1", "2"]]),
            .line(index: 3, text: "After the table."),
        ])
    }

    /// An em-dash cell (defective paradigm slot, e.g. no perfective present)
    /// is content, not a separator row; blank lines split adjacent tables.
    @MainActor
    func testSeparatorDetectionAndTableSplitting() {
        let markdown = """
        | x | y |
        | --- | --- |
        | a | — |

        | p | q |
        | --- | --- |
        | b | c |
        """
        let blocks = MarkdownBlock.parse(markdown)
        XCTAssertEqual(blocks, [
            .table(index: 0, rows: [["x", "y"], ["a", "—"]]),
            .line(index: 3, text: ""),
            .table(index: 4, rows: [["p", "q"], ["b", "c"]]),
        ])
    }
}
