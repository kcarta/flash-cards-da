import SwiftUI
import SwiftData

/// App settings: accent color (the global theme, persisted via `@AppStorage`
/// and applied app-wide as `.tint`) and a destructive reset.
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.blue.rawValue
    @State private var showingResetConfirm = false

    var body: some View {
        NavigationStack {
            form
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }

    private var form: some View {
        Form {
            Section("Accent Color") {
                ThemeSwatches(selection: $themeRaw)
            }

            Section("Data") {
                Button("Reset Entries", role: .destructive) {
                    showingResetConfirm = true
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(
            "Reset all entries to defaults? This clears how warm everything is — what you've flagged rusty, and everything you've seen.",
            isPresented: $showingResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Reset Entries", role: .destructive) { Seeder.reset(context) }
        }
    }
}

/// A wrapping row of tappable color circles, one per ``AppTheme`` case, with a
/// ring on the current selection. Bound to the raw `@AppStorage` string.
private struct ThemeSwatches: View {
    @Binding var selection: String

    private let columns = [GridItem(.adaptive(minimum: 44), spacing: 16)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(AppTheme.allCases) { theme in
                Button {
                    selection = theme.rawValue
                } label: {
                    Circle()
                        .fill(theme.color.gradient)
                        .frame(width: 34, height: 34)
                        .overlay {
                            if theme.rawValue == selection {
                                Image(systemName: "checkmark")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                        .overlay {
                            Circle()
                                .stroke(.tint, lineWidth: theme.rawValue == selection ? 3 : 0)
                                .padding(-4)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.label)
                .accessibilityAddTraits(theme.rawValue == selection ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
