import SwiftUI

/// Renders a line of inline markdown (bold, italic, code) as `Text`.
///
/// Usage notes and guide prose are authored with `**emphasis**` on the word
/// that actually matters — the preposition, the distinguishing letter — so
/// they need real inline markdown rather than a plain string. Shared by the
/// card backs, the drill card, and the guide renderer so all three treat
/// authored emphasis identically.
enum InlineMarkdown {
    static func text(_ markdown: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
        }
        return Text(markdown)
    }
}
