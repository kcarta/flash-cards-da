import SwiftUI

/// The browsable guide index, for the longer sit-down: someone opens the app
/// *to read*, not only to flip cards. Lists the registry's catalog (concepts
/// first, then categories), each row pushing its guide. The contextual guide
/// sheet from the card toolbar stays — that's the quick path; this is the
/// browse path.
struct GrammarHomeView: View {
    var body: some View {
        List {
            if !GrammarTopic.concepts.isEmpty {
                Section("Concepts") {
                    ForEach(GrammarTopic.concepts) { topic in
                        row(topic)
                    }
                }
            }
            Section("Categories") {
                ForEach(GrammarTopic.categories) { topic in
                    row(topic)
                }
            }
        }
        .navigationTitle("Guides")
    }

    private func row(_ topic: GrammarTopic) -> some View {
        NavigationLink(value: Destination.grammarGuide(topic)) {
            Label(topic.displayName, systemImage: topic.symbolName)
        }
    }
}
