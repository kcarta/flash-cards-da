import SwiftUI

/// User-selectable accent color for the app, persisted in `@AppStorage` under
/// ``storageKey`` and applied app-wide as `.tint`. The palette is limited to
/// saturated system colors that stay legible with white foreground text on the
/// themed flashcard front. Read it anywhere with
/// `@AppStorage(AppTheme.storageKey)` and map through ``init(rawValue:)``.
enum AppTheme: String, CaseIterable, Identifiable {
    case blue, indigo, purple, pink, red, orange, teal, green

    /// Shared `UserDefaults`/`@AppStorage` key so every reader stays in sync.
    static let storageKey = "appThemeColor"

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .teal: .teal
        case .green: .green
        }
    }

    /// Decodes a stored raw value, falling back to `.blue` for unknown/missing.
    static func resolve(_ raw: String) -> AppTheme { AppTheme(rawValue: raw) ?? .blue }
}
