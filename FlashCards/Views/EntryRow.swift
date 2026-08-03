import SwiftUI

/// One entry-list row: icon, the Danish formulation, English + category tag.
///
/// Carries no warmth indicator on purpose. Warmth is a scheduling input, not
/// something to audit row by row, and the trailing space it would occupy is
/// better spent letting the English gloss run before it truncates.
struct EntryRow: View {
    let entry: Entry
    /// Hide the category capsule where it's redundant (a single-category list).
    var showsCategory: Bool = true

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: SymbolHelper.resolve(entry.icon))
                .frame(width: 28)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.danish)
                    .font(.headline)
                HStack(spacing: 8) {
                    Text(entry.english)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if showsCategory {
                        Text(GrammarTopic.shortName(entry.type))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }
                }
            }
            Spacer()
        }
    }
}
