import SwiftUI

/// The reference index. Lists the catalog — the cross-cutting pages first,
/// then one per category — each row pushing its page. The contextual sheet
/// from the card toolbar stays as the quick path; this is the browse path.
struct GrammarHomeView: View {
    var body: some View {
        List {
            if !GrammarTopic.concepts.isEmpty {
                Section("General") {
                    ForEach(GrammarTopic.concepts) { topic in
                        row(topic)
                    }
                }
            }
            Section("By category") {
                ForEach(GrammarTopic.categories) { topic in
                    row(topic)
                }
            }
        }
        .navigationTitle("Reference")
    }

    private func row(_ topic: GrammarTopic) -> some View {
        NavigationLink(value: Destination.grammarGuide(topic)) {
            Label(topic.displayName, systemImage: topic.symbolName)
        }
    }
}
