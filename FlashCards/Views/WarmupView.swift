import SwiftUI

/// Vocal warm-up session: a short fixed read-aloud sequence that re-activates
/// Danish articulation after days spent in another language, ending on the
/// reader's own example sentences.
///
/// The third session type, next to cards and the cloze drill — and the only
/// one that isn't retrieval. Nothing here is answered, graded, or persisted:
/// there is no back face, and the flick advances in *either* direction because
/// there is no verdict to encode — reading a line aloud is not an exposure of
/// the material, so warmth is untouched. Everything the reader needs is on the
/// front, because the exercise *is* reading it aloud.
struct WarmupView: View {
    let pool: [Entry]

    @State private var cards: [WarmupScript.Card]
    @State private var index = 0
    // Light impact per advance, matching the other two session views.
    @State private var advanceToken = 0

    init(pool: [Entry]) {
        self.pool = pool
        _cards = State(initialValue: WarmupScript.session(from: pool))
    }

    private var current: WarmupScript.Card? {
        index < cards.count ? cards[index] : nil
    }

    var body: some View {
        Group {
            if let current {
                VStack(spacing: 12) {
                    Text("\(index + 1) of \(cards.count)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    card(current)
                }
            } else {
                warmupComplete
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: advanceToken)
        .navigationTitle("Warm-up")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var warmupComplete: some View {
        ContentUnavailableView {
            Label("Warmed Up", systemImage: "checkmark.seal.fill")
        } description: {
            Text("You've been through the whole sequence.")
        } actions: {
            Button("Start Over") { restart() }
                .buttonStyle(.glassProminent)
        }
    }

    /// Resamples: the fixed stages come back identical, the read-aloud tail is
    /// drawn fresh from the store.
    private func restart() {
        withAnimation {
            cards = WarmupScript.session(from: pool)
            index = 0
        }
    }

    private func card(_ card: WarmupScript.Card) -> some View {
        // No intent banner: both directions simply move on, so there is
        // nothing to label.
        FlickCard(
            onCommit: { _ in advanceToken += 1 },
            onFinish: { _ in index += 1 }
        ) {
            WarmupCardView(card: card)
                .id(card.id)
        }
        .aspectRatio(0.7, contentMode: .fit)
        .frame(maxWidth: 480, maxHeight: 680)
        .padding(16)
    }
}

/// One warm-up card: the same three-region layout and themed front as the
/// other cards, minus the flip — there is no back, so no `rotation3DEffect`
/// and (per CLAUDE.md) no glass anywhere near it.
private struct WarmupCardView: View {
    let card: WarmupScript.Card

    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.blue.rawValue

    private let cornerRadius: CGFloat = 28
    private var themeColor: Color { AppTheme.resolve(themeRaw).color }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(card.stage)
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.2), in: Capsule())
                Spacer()
            }

            Spacer(minLength: 16)

            // Each line is a group to be read straight through, so they get
            // even weight and generous spacing rather than list styling. The
            // stød stage runs to six short lines and needs the tighter gap.
            VStack(spacing: card.lines.count > 4 ? 14 : 20) {
                ForEach(Array(card.lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.5)
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 16)

            Text(card.hint)
                .font(.callout)
                .italic()
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .background(RoundedRectangle(cornerRadius: cornerRadius).fill(themeColor.gradient))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

#Preview {
    NavigationStack {
        WarmupView(pool: [Entry.sample])
    }
}
