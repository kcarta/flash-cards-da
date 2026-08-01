import SwiftUI

enum KnownFilter: Hashable {
    case all, known, unknown
}

/// Sheet for filtering the list by known status and category. The same filters
/// shape the pool a session or drill draws from — that's how sessions are
/// sized in this app, rather than a per-session card cap.
struct FilterView: View {
    @Binding var knownFilter: KnownFilter
    @Binding var categoryFilters: [String: Bool]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Status") {
                    Picker("Status", selection: $knownFilter) {
                        Text("All").tag(KnownFilter.all)
                        Text("Known").tag(KnownFilter.known)
                        Text("Not Known").tag(KnownFilter.unknown)
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    // Catalog order, not alphabetical — the categories have a
                    // deliberate browse order (`GrammarTopic.categoryNames`),
                    // and anything the data ships outside the catalog is
                    // appended so it can still be toggled.
                    ForEach(orderedCategories, id: \.self) { type in
                        Toggle(GrammarTopic.pluralName(type), isOn: Binding(
                            get: { categoryFilters[type] ?? false },
                            set: { categoryFilters[type] = $0 }
                        ))
                    }
                } header: {
                    HStack {
                        Text("Category")
                        Spacer()
                        Button("All") { setAll(true) }
                        Button("None") { setAll(false) }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var orderedCategories: [String] {
        let known = GrammarTopic.categoryNames.filter { categoryFilters[$0] != nil }
        let extra = categoryFilters.keys.filter { !GrammarTopic.categoryNames.contains($0) }.sorted()
        return known + extra
    }

    private func setAll(_ value: Bool) {
        for key in categoryFilters.keys { categoryFilters[key] = value }
    }
}
