import SwiftUI
import SwiftData

enum SessionMode: Hashable {
    case single    // view one entry, no swipe
    case ordered   // session, in order
    case shuffled  // session, shuffled
}

/// The card screen. In session modes, tap to flip and flick the card up to
/// move on; a flick down flags the entry rusty on the way past. Single mode is
/// view-only and writes nothing — browsing into an entry from the list is not
/// practice. The toolbar opens the guide behind the entry's category.
struct EntryView: View {
    let mode: SessionMode

    @Environment(\.modelContext) private var context
    @State private var entries: [Entry]
    @State private var index = 0
    @State private var isFlipped = false
    @State private var guideTarget: GuideTarget?
    // Haptic feedback: `markToken` fires the feedback on each flick or toolbar
    // toggle; `lastWasRusty` selects the style.
    @State private var markToken = 0
    @State private var lastWasRusty = false

    init(entries: [Entry], mode: SessionMode) {
        self.mode = mode
        // Shuffled means warmth-weighted, not uniform: the coldest and rustiest
        // tend to the front, so a burst of five cards is spent where it counts
        // while a full pass still covers the pool.
        _entries = State(initialValue: mode == .shuffled ? Warmth.weightedShuffle(entries) : entries)
    }

    private var current: Entry? {
        index < entries.count ? entries[index] : nil
    }

    var body: some View {
        Group {
            if let current {
                cardStack(current)
            } else {
                sessionComplete
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(trigger: markToken) { _, _ in
            lastWasRusty ? .impact(weight: .heavy) : .impact(weight: .light)
        }
        .navigationTitle(mode == .single ? "Entry" : "Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let current {
                    // Single mode has no flick, so the toolbar carries the rusty
                    // control — and it's the only place the flag can be *cleared*,
                    // which is what makes a misfired flick cheap to undo. The
                    // card's chip updates live via observation.
                    if mode == .single {
                        Button {
                            if Warmth.isRusty(current) {
                                Warmth.clearRust(current)
                            } else {
                                Warmth.markRusty(current, seen: false)
                            }
                            try? context.save()
                            lastWasRusty = Warmth.isRusty(current)
                            markToken += 1
                        } label: {
                            Label(
                                Warmth.isRusty(current) ? "Clear Rusty" : "Mark Rusty",
                                systemImage: Warmth.isRusty(current) ? "snowflake.circle.fill" : "snowflake"
                            )
                        }
                    }

                    Button {
                        guideTarget = GuideTarget(link: GuideLink(topic: .category(current.type)))
                    } label: {
                        Label("Reference", systemImage: "book")
                    }
                }
            }
        }
        .sheet(item: $guideTarget) { target in
            GrammarRulesSheet(topic: target.link.topic, scrollTo: target.link.heading)
        }
    }

    /// End-of-session state shown when every card has been marked.
    private var sessionComplete: some View {
        ContentUnavailableView {
            Label("All Done", systemImage: "checkmark.seal.fill")
        } description: {
            Text("You've been through every card in this session.")
        } actions: {
            Button("Start Over") { restart() }
                .buttonStyle(.glassProminent)
        }
    }

    private func restart() {
        withAnimation {
            if mode == .shuffled { entries = Warmth.weightedShuffle(entries) }
            isFlipped = false
            index = 0
        }
    }

    private func cardStack(_ entry: Entry) -> some View {
        FlickCard(
            isEnabled: mode != .single,
            up: FlickIntent(label: "Next", symbol: "arrow.up", color: .green),
            down: FlickIntent(label: "Rusty", symbol: "snowflake", color: .orange),
            onCommit: { direction in
                lastWasRusty = direction == .down
                markToken += 1
            },
            onFinish: { direction in advance(entry, direction) }
        ) {
            EntryCardView(entry: entry, isFlipped: $isFlipped)
                .id(entry.persistentModelID)
        }
        // Intrinsic portrait card centered in the available space, rather than
        // a full-bleed panel with content stranded at the edges.
        .aspectRatio(0.7, contentMode: .fit)
        .frame(maxWidth: 480, maxHeight: 680)
        .padding(mode == .single ? 20 : 16)
    }

    /// Records what the flick meant and steps to the next card. Every card that
    /// goes past counts as exposure — that's the point of a session — while a
    /// downward flick additionally flags what wouldn't come to hand.
    private func advance(_ entry: Entry, _ direction: FlickDirection) {
        switch direction {
        case .up: Warmth.expose(entry)
        case .down: Warmth.markRusty(entry, seen: true)
        }
        try? context.save()
        isFlipped = false
        index += 1
    }
}

/// Wrapper so a guide deep-link drives `.sheet(item:)`.
struct GuideTarget: Identifiable {
    let id = UUID()
    let link: GuideLink
}
