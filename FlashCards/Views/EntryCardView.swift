import SwiftUI

/// The card. Tap to flip (3D Y-axis rotation with the back face
/// counter-rotated so its text isn't mirrored).
///
/// **The front is always Danish.** There is no reversed mode: the app's job is
/// putting the real formulation in front of the reader often enough that it
/// comes to hand unprompted, and an English-first card would train recall of
/// our gloss instead (see CLAUDE.md, "Product decisions"). The back carries the
/// three layers a phrase needs — what it literally says, what it actually
/// means, and when you'd say it.
///
/// The card owns exactly one gesture — tap to flip — and no controls; the
/// flick that advances a session belongs to the enclosing `FlickCard`. (Glass
/// buttons must not sit on the card: inside the `rotation3DEffect` flip they
/// produce NaN layer geometry and crash.)
///
/// Layout is a single `VStack` of three regions per face — header / centered
/// content / footer — so the regions divide the space and can't overlap. Text
/// is Dynamic-Type-relative with scale-to-fit, never fixed point sizes. Per the
/// HIG, Liquid Glass is *not* used on the card — it's content.
struct EntryCardView: View {
    let entry: Entry
    @Binding var isFlipped: Bool

    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.blue.rawValue

    private let cornerRadius: CGFloat = 28
    private var themeColor: Color { AppTheme.resolve(themeRaw).color }

    var body: some View {
        ZStack {
            front.opacity(isFlipped ? 0 : 1)
            back
                .opacity(isFlipped ? 1 : 0)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.4)) { isFlipped.toggle() }
        }
    }

    // MARK: Front — the Danish

    private var front: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 16)
            frontContent
            Spacer(minLength: 16)
            footer
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .background(RoundedRectangle(cornerRadius: cornerRadius).fill(themeColor.gradient))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(GrammarTopic.shortName(entry.type))
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.2), in: Capsule())
                Spacer()
                // Only shown when flagged: smooth is the normal case and says
                // nothing, so the chip appearing at all means something. This
                // is also where "Clear Rusty" visibly takes effect.
                if Warmth.isRusty(entry) {
                    Label("Rusty", systemImage: "snowflake")
                        .font(.footnote.weight(.semibold))
                        .textCase(.uppercase)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.2), in: Capsule())
                }
            }
            if !entry.chips.isEmpty {
                Text(entry.chips.joined(separator: " · "))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    private var frontContent: some View {
        VStack(spacing: 12) {
            Text(entry.danish)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.5)
                .lineLimit(3)
                .multilineTextAlignment(.center)
            if !entry.example.isEmpty {
                Text(entry.example)
                    .font(.title3)
                    .italic()
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var footer: some View {
        Image(systemName: SymbolHelper.resolve(entry.icon))
            .font(.system(size: 40))
            .symbolRenderingMode(.hierarchical)
            .accessibilityHidden(true)
    }

    // MARK: Back — literal, meaning, usage

    private var back: some View {
        VStack(spacing: 0) {
            // Header region: what the phrase literally says. Above the meaning
            // on purpose — for an idiom the image comes first and makes the
            // real sense memorable ("bear-favour" → a favour that harms).
            Group {
                if entry.literalGloss.isEmpty {
                    Color.clear.frame(height: 1)
                } else {
                    Text("literally: \(entry.literalGloss)")
                        .font(.subheadline)
                        .italic()
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                Text(entry.english)
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.5)
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                if !entry.usage.isEmpty {
                    InlineMarkdown.text(entry.usage)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .lineLimit(5)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 12)

            Group {
                if entry.exampleTranslation.isEmpty {
                    Color.clear.frame(height: 1)
                } else {
                    Text(entry.exampleTranslation)
                        .font(.footnote)
                        .italic()
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: cornerRadius).fill(.regularMaterial))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

#Preview {
    @Previewable @State var flipped = false
    EntryCardView(entry: .sample, isFlipped: $flipped)
        .aspectRatio(0.7, contentMode: .fit)
        .padding()
}
