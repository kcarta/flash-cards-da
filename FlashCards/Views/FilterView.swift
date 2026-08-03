import SwiftUI

/// How the list narrows by user state. "Rusty" is anything flagged as not
/// coming to hand; "Cold" is anything a session hasn't touched lately (see
/// `Warmth`).
enum WarmthFilter: Hashable {
    case all, rusty, cold
}

/// Sheet for filtering the list by warmth and category. The same filters shape
/// the pool a session or drill draws from — that's how sessions are sized in
/// this app, rather than a per-session card cap.
struct FilterView: View {
    @Binding var warmthFilter: WarmthFilter
    @Binding var categoryFilters: [String: Bool]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Warmth") {
                    Picker("Warmth", selection: $warmthFilter) {
                        Text("All").tag(WarmthFilter.all)
                        Text("Rusty").tag(WarmthFilter.rusty)
                        Text("Cold").tag(WarmthFilter.cold)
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
