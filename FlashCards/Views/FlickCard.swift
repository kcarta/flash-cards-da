import SwiftUI

/// Which way a flick resolved. Up is always "onward", down is always "that one
/// wasn't there" — the meaning is fixed across every session type so the
/// gesture never has to be re-learned.
enum FlickDirection {
    case up, down
}

/// What one direction means on a given screen, shown as a banner that fades in
/// behind the card as the drag travels. `nil` suppresses it — the warm-up
/// decides nothing, so it shows none.
struct FlickIntent {
    let label: String
    let symbol: String
    let color: Color
}

/// The card container the session screens share: the card follows the finger,
/// a hard enough flick throws it off the top or bottom of the screen, and the
/// next one springs up into its place.
///
/// Vertical is the entire gesture language. Horizontal drag is tolerated so
/// the throw feels loose rather than railed — it tilts the card and snaps
/// back — but it never commits to anything, because the app has no
/// left/right verdict left to give.
///
/// The container owns only motion, never controls: per CLAUDE.md a glass
/// button inside the card's `rotation3DEffect` feeds NaN geometry to the glass
/// layer and crashes, so anything tappable belongs to the owning screen.
struct FlickCard<Content: View>: View {
    var isEnabled = true
    var up: FlickIntent?
    var down: FlickIntent?
    /// Fired the instant the flick commits, while the card is still leaving —
    /// the honest moment for haptics, a fifth of a second before the state
    /// change lands.
    var onCommit: (FlickDirection) -> Void = { _ in }
    /// Fired once the card is off-screen: the caller advances here, and the
    /// content it hands back is dealt in as the new card.
    let onFinish: (FlickDirection) -> Void
    @ViewBuilder var content: Content

    /// Travel needed to commit on distance alone.
    private let commitDistance: Double = 120
    /// Predicted travel needed to commit on velocity — a short, fast flick.
    private let flickDistance: Double = 320

    @State private var drag: CGSize = .zero
    /// 0 the moment a card is dealt, 1 once it has settled.
    @State private var entrance: Double = 1

    var body: some View {
        ZStack {
            if isEnabled, up != nil || down != nil {
                intentBanner
            }
            content
                .scaleEffect(scale)
                .offset(x: drag.width, y: drag.height + (1 - entrance) * 28)
                .rotationEffect(.degrees(drag.width / 25))
                .shadow(
                    color: .black.opacity(0.22 * lift),
                    radius: 26 * lift,
                    y: 12 * lift
                )
                .gesture(isEnabled ? flick : nil)
        }
    }

    /// How far the card has been pulled, 0...1 — drives the banner, the shadow
    /// and the shrink together so the whole card reacts as one object.
    private var lift: Double {
        min(abs(drag.height) / commitDistance, 1)
    }

    private var scale: Double {
        let thrown = 1 - min(abs(drag.height) / 2000, 0.06)
        return thrown * (0.92 + 0.08 * entrance)
    }

    /// The banner sits behind the card, so it shows on the side the card is
    /// uncovering: flicking *up* reveals the bottom edge, and that's where the
    /// "onward" label belongs.
    private var intentBanner: some View {
        let goingUp = drag.height < 0
        let intent = goingUp ? up : down
        return RoundedRectangle(cornerRadius: 28)
            .fill(intent?.color ?? .clear)
            .overlay(alignment: goingUp ? .bottom : .top) {
                if let intent {
                    Label(intent.label, systemImage: intent.symbol)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(20)
                }
            }
            .opacity(lift)
    }

    private var flick: some Gesture {
        DragGesture()
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let travelled = value.translation.height
                // A quick flick that barely moves still counts: the projected
                // end of the gesture carries the velocity the finger had when
                // it left the glass.
                let projected = value.predictedEndTranslation.height
                let reference = abs(travelled) > commitDistance ? travelled : projected
                if abs(travelled) > commitDistance || abs(projected) > flickDistance {
                    thrown(reference < 0 ? .up : .down)
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { drag = .zero }
                }
            }
    }

    private func thrown(_ direction: FlickDirection) {
        onCommit(direction)
        // The card keeps the sideways drift it was thrown with, so the exit
        // continues the arc the finger drew instead of snapping to vertical.
        withAnimation(.easeOut(duration: 0.22)) {
            drag = CGSize(width: drag.width * 2.5, height: direction == .up ? -1000 : 1000)
        } completion: {
            // Resetting the offset and advancing in the same turn swaps the
            // content while the frame is off-screen — the new card is never
            // seen at the old card's exit position.
            drag = .zero
            entrance = 0
            onFinish(direction)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.7)) { entrance = 1 }
        }
    }
}
