import SwiftUI
import SwiftData

/// A rendered reference page.
///
/// Two parts, either of which may be absent: the topic's markdown (loaded from
/// the bundle, flattened to the bundle root by the synchronized group, so no
/// subdirectory), and — for a category — the generated index of everything in
/// that category. Most categories ship no markdown and are index-only; see
/// `GrammarTopic` for why the split falls where it does.
///
/// `scrollTo` jumps to the first heading containing the given text; no match
/// means no scroll.
struct GrammarGuideView: View {
    let topic: GrammarTopic
    var scrollTo: String?

    var body: some View {
        let markdown = loadMarkdown()
        ScrollViewReader { proxy in
            ScrollView {
                // Cap the measure so lines stay readable on iPad; the capped
                // column centers in the remaining space.
                VStack(alignment: .leading, spacing: 20) {
                    if !markdown.isEmpty {
                        MarkdownText(markdown: markdown)
                    }
                    if case .category(let type) = topic {
                        CategoryIndex(type: type)
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding()
            }
            .onAppear {
                if let target = scrollTo, let line = headingLine(in: markdown, containing: target) {
                    // Land the heading a bit below the top edge — at `.top` it
                    // slides under the sheet's title bar and can't be seen.
                    proxy.scrollTo(line, anchor: UnitPoint(x: 0, y: 0.12))
                }
            }
        }
    }

    /// Index of the first markdown heading containing `target`, matching the
    /// per-line IDs `MarkdownText` assigns.
    private func headingLine(in markdown: String, containing target: String) -> Int? {
        let needle = target.lowercased()
        return markdown.components(separatedBy: "\n").firstIndex {
            let trimmed = $0.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("#") && trimmed.lowercased().contains(needle)
        }
    }

    /// The topic's markdown, or "" when it ships none. Absent markdown is a
    /// normal state for an index-only category, not an error — the caller
    /// simply renders nothing for that part of the page.
    private func loadMarkdown() -> String {
        guard
            let url = Bundle.main.url(forResource: topic.resource, withExtension: "md"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        return text
    }
}

/// Everything in one category, straight from the store — the substance of a
/// reference page. Generated rather than written, so it can't drift from the
/// content and grows by itself as entries are added.
///
/// Collocations group by the preposition they take (the `cloze` token *is* the
/// preposition for that category), which makes the page answer "which verbs
/// take *af*?" at a glance. Every other category is one flat alphabetical
/// list. A second line appears where the category has something short worth
/// showing under the headword: the literal reading for an idiom, the example
/// for a particle.
struct CategoryIndex: View {
    private let type: String
    @Query private var entries: [Entry]

    init(type: String) {
        self.type = type
        _entries = Query(filter: #Predicate<Entry> { $0.type == type }, sort: \Entry.danish)
    }

    private var groupsByPreposition: [(preposition: String, entries: [Entry])] {
        Dictionary(grouping: entries.filter { !$0.cloze.isEmpty }, by: \.cloze)
            .map { (preposition: $0.key, entries: $0.value) }
            .sorted { $0.preposition < $1.preposition }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if type == "collocation" {
                ForEach(groupsByPreposition, id: \.preposition) { group in
                    card(heading: group.preposition, group.entries)
                }
            } else if !entries.isEmpty {
                card(heading: nil, entries)
            }
        }
    }

    /// The second line under a headword, or nil where the category has none.
    private func detail(_ entry: Entry) -> String? {
        switch type {
        case "idiom": entry.literalGloss.isEmpty ? nil : "lit. \(entry.literalGloss)"
        case "particle": entry.example.isEmpty ? nil : entry.example
        default: nil
        }
    }

    private func card(heading: String?, _ entries: [Entry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let heading {
                Text(heading)
                    .font(.headline)
                    .foregroundStyle(.tint)
            }
            // Headword and gloss share a two-column row so the page scans
            // vertically; the detail line spans both columns underneath rather
            // than sitting in column one, where a long example would starve
            // the gloss of width and wrap it to ragged fragments.
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 20, verticalSpacing: 6) {
                ForEach(entries) { entry in
                    GridRow {
                        Text(entry.danish)
                            .font(.body.weight(.semibold))
                            .gridColumnAlignment(.leading)
                        Text(entry.english)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .gridColumnAlignment(.leading)
                    }
                    if let detail = detail(entry) {
                        GridRow {
                            Text(detail)
                                .font(.caption)
                                .italic()
                                .foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 4)
                                .gridCellColumns(2)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Minimal markdown renderer: headings, bullet lists, inline bold/italic (via
/// `AttributedString`), and pipe tables rendered as aligned grids. Each plain
/// line carries its source line index as a scroll-target ID for heading
/// deep-links (tables keep their first line's index, so heading indices are
/// unaffected by the grouping).
private struct MarkdownText: View {
    let markdown: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(MarkdownBlock.parse(markdown)) { block in
                switch block {
                case .line(let index, let text):
                    line(text).id(index)
                case .table(let index, let rows):
                    MarkdownTableView(rows: rows).id(index)
                }
            }
        }
    }

    @ViewBuilder
    private func line(_ raw: String) -> some View {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            Color.clear.frame(height: 4)
        } else if trimmed.hasPrefix("### ") {
            Text(String(trimmed.dropFirst(4))).font(.headline).padding(.top, 4)
        } else if trimmed.hasPrefix("## ") {
            Text(String(trimmed.dropFirst(3))).font(.title3.bold()).padding(.top, 6)
        } else if trimmed.hasPrefix("# ") {
            Text(String(trimmed.dropFirst(2))).font(.title.bold()).padding(.top, 8)
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            HStack(alignment: .top, spacing: 8) {
                Text("•")
                InlineMarkdown.text(String(trimmed.dropFirst(2)))
            }
        } else {
            InlineMarkdown.text(trimmed)
        }
    }
}

/// One renderable chunk of guide markdown: a plain line, or a contiguous run
/// of `|` rows collapsed into a table. `id` is the block's first source line
/// index, preserving the per-line scroll-target IDs headings rely on.
/// Internal (not private) so the parsing contract is unit-testable.
enum MarkdownBlock: Equatable, Identifiable {
    case line(index: Int, text: String)
    case table(index: Int, rows: [[String]])

    var id: Int {
        switch self {
        case .line(let index, _), .table(let index, _): index
        }
    }

    /// Splits markdown into blocks.
    ///
    /// - Contiguous pipe rows group into one `table` (cells trimmed,
    ///   `| --- |` separator rows dropped — the first surviving row is the
    ///   header).
    /// - Consecutive prose lines join into one paragraph, so guides can be
    ///   hard-wrapped in the source the way every other file in this repo is.
    ///   A blank line, heading, bullet, or table ends the paragraph; a wrapped
    ///   bullet's continuation lines fold back into the bullet.
    /// - Everything else passes through as `line` with its source index.
    ///
    /// A merged block keeps its *first* line's index, exactly as tables do, so
    /// the heading scroll-target IDs stay aligned with the raw line numbers
    /// `GrammarGuideView.headingLine` computes.
    static func parse(_ markdown: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        // Whether the previous block can absorb a following prose line.
        var lastAcceptsContinuation = false

        for (index, raw) in markdown.components(separatedBy: "\n").enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("|") {
                lastAcceptsContinuation = false
                let cells = cells(trimmed)
                guard !isSeparator(cells) else { continue }
                if case .table(let start, let rows) = blocks.last {
                    blocks[blocks.count - 1] = .table(index: start, rows: rows + [cells])
                } else {
                    blocks.append(.table(index: index, rows: [cells]))
                }
                continue
            }

            if isProse(trimmed), lastAcceptsContinuation,
               case .line(let start, let text) = blocks.last {
                blocks[blocks.count - 1] = .line(index: start, text: text + " " + trimmed)
                continue
            }

            blocks.append(.line(index: index, text: raw))
            lastAcceptsContinuation = isProse(trimmed) || isBullet(trimmed)
        }
        return blocks
    }

    /// A body line that can start or continue a paragraph — anything that
    /// isn't blank, a heading, a bullet, or a table row.
    private static func isProse(_ trimmed: String) -> Bool {
        !trimmed.isEmpty && !trimmed.hasPrefix("#") && !isBullet(trimmed) && !trimmed.hasPrefix("|")
    }

    private static func isBullet(_ trimmed: String) -> Bool {
        trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ")
    }

    /// Splits one `| a | b |` row into trimmed cell strings. The leading and
    /// trailing pipes produce empty edge fragments, which are dropped.
    private static func cells(_ row: String) -> [String] {
        var parts = row.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.first?.isEmpty == true { parts.removeFirst() }
        if parts.last?.isEmpty == true { parts.removeLast() }
        return parts
    }

    /// The `| --- | :-: |` header/body divider row. (An em-dash "—" cell is
    /// content, not a separator.)
    private static func isSeparator(_ cells: [String]) -> Bool {
        !cells.isEmpty && cells.allSatisfy { cell in
            !cell.isEmpty && cell.allSatisfy { $0 == "-" || $0 == ":" }
        }
    }
}

/// A parsed pipe table as an aligned grid: emphasized header row over a
/// divider, body cells with inline markdown, in a card treatment.
///
/// A table whose header cells are all empty (`| | |`) renders headerless — no
/// label row, no divider. The reference pages lean on that: a two-column
/// lookup of term against gloss needs no column titles, and an empty labelled
/// strip above it is just noise.
private struct MarkdownTableView: View {
    let rows: [[String]]

    /// Whether the first row carries any actual label.
    private var header: [String]? {
        guard let first = rows.first, first.contains(where: { !$0.isEmpty }) else { return nil }
        return first
    }

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 8) {
            if let header {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        Text(cell)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                    }
                }
                Divider()
            }
            ForEach(Array(rows.dropFirst().enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        InlineMarkdown.text(cell)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}
