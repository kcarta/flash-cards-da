import SwiftUI
import SwiftData

enum SessionMode: Hashable {
    case single    // view one entry, no swipe
    case ordered   // session, in order
    case shuffled  // session, shuffled
}

/// The card screen. In session modes, swipe right to mark known / left to mark
/// not-known and advance; tap to flip. Single mode is view-only. The toolbar
/// opens the guide behind the entry's category.
struct EntryView: View {
    let mode: SessionMode

    @Environment(\.modelContext) private var context
    @Environment(TTSService.self) private var tts
    @State private var entries: [Entry]
    @State private var index = 0
    @State private var isFlipped = false
    @State private var drag: CGSize = .zero
    @State private var guideTarget: GuideTarget?
    // Haptic feedback: `markToken` fires the feedback on each mark;
    // `lastKnown` selects the style (success vs. a light impact).
    @State private var markToken = 0
    @State private var lastKnown = false

    init(entries: [Entry], mode: SessionMode) {
        self.mode = mode
        _entries = State(initialValue: mode == .shuffled ? entries.shuffled() : entries)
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
        // Bottom-pinned bar: thumb-reachable during card sessions.
        .safeAreaInset(edge: .bottom) {
            if let current { controlBar(current) }
        }
        .sensoryFeedback(trigger: markToken) { _, _ in
            lastKnown ? .success : .impact(weight: .light)
        }
        .navigationTitle(mode == .single ? "Entry" : "Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let current {
                    // Single mode has no marking swipe, so the toolbar carries
                    // the known toggle. The card's checkmark updates live via
                    // observation.
                    if mode == .single {
                        Button {
                            current.isKnown.toggle()
                            try? context.save()
                            lastKnown = current.isKnown
                            markToken += 1
                        } label: {
                            Label(
                                current.isKnown ? "Mark Not Known" : "Mark Known",
                                systemImage: current.isKnown ? "checkmark.circle.fill" : "circle"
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
            if mode == .shuffled { entries.shuffle() }
            isFlipped = false
            drag = .zero
            index = 0
        }
    }

    /// Speak controls for the current entry. Owned by the screen (not the card)
    /// so the glass buttons stay out of the card's 3D flip. Two buttons where
    /// there's an example: the phrase on its own, and the phrase *in* the
    /// sentence — hearing the formulation land in real prosody is a large part
    /// of what makes it come back later. Neither is gated on the flip: the
    /// front is Danish, so nothing here can give away an answer.
    private func controlBar(_ entry: Entry) -> some View {
        HStack(spacing: 24) {
            Button {
                tts.speak(entry.danish)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.title2)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .accessibilityLabel("Speak phrase")

            if !entry.example.isEmpty {
                Button {
                    tts.speak(entry.example)
                } label: {
                    Image(systemName: "text.bubble.fill")
                        .font(.title2)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .accessibilityLabel("Speak example sentence")
            }
        }
        .padding(.bottom, 8)
    }

    private func cardStack(_ entry: Entry) -> some View {
        ZStack {
            // Swipe intent background (session modes only). The whole layer
            // fades in with the drag distance, so at rest (drag == 0) it's
            // invisible and never shows as a rim behind the card.
            if mode != .single {
                let progress = min(Double(abs(drag.width)) / 120, 1)
                RoundedRectangle(cornerRadius: 28)
                    .fill(drag.width >= 0 ? Color.green : Color.red)
                    .overlay {
                        HStack {
                            Label("Known", systemImage: "checkmark")
                                .opacity(drag.width > 0 ? 1 : 0)
                            Spacer()
                            Label("Not yet", systemImage: "xmark")
                                .opacity(drag.width < 0 ? 1 : 0)
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding()
                    }
                    .opacity(progress)
            }

            EntryCardView(entry: entry, isFlipped: $isFlipped)
                .id(entry.persistentModelID)
                .offset(x: drag.width, y: 0)
                .rotationEffect(.degrees(Double(drag.width) / 20))
                .gesture(mode == .single ? nil : swipeGesture)
        }
        // Intrinsic portrait card centered in the available space, rather than
        // a full-bleed panel with content stranded at the edges.
        .aspectRatio(0.7, contentMode: .fit)
        .frame(maxWidth: 480, maxHeight: 680)
        .padding(mode == .single ? 20 : 16)
    }

    private var swipeGesture: some Gesture {
        DragGesture()
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let threshold: CGFloat = 120
                if abs(value.translation.width) > threshold {
                    mark(known: value.translation.width > 0)
                } else {
                    withAnimation(.spring) { drag = .zero }
                }
            }
    }

    private func mark(known: Bool) {
        guard let entry = current else { return }
        entry.isKnown = known
        try? context.save()
        lastKnown = known
        markToken += 1
        // Fly the card off, then advance when that animation actually finishes
        // — tying the step to the animation rather than a hard-coded delay.
        withAnimation(.easeOut(duration: 0.2)) {
            drag.width = known ? 600 : -600
        } completion: {
            isFlipped = false
            drag = .zero
            index += 1
        }
    }
}

/// Wrapper so a guide deep-link drives `.sheet(item:)`.
struct GuideTarget: Identifiable {
    let id = UUID()
    let link: GuideLink
}
