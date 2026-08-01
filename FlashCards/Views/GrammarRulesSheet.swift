import SwiftUI

/// Sheet presenting a guide — the contextual peek from the card screen.
struct GrammarRulesSheet: View {
    let topic: GrammarTopic
    /// Optional heading text to jump to.
    var scrollTo: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GrammarGuideView(topic: topic, scrollTo: scrollTo)
                .navigationTitle(topic.displayName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Close") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
