import SwiftUI
import SwiftData

@main
struct FlashCardsApp: App {
    let modelContainer: ModelContainer = {
        let schema = Schema([Entry.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    @State private var tts = TTSService()
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.blue.rawValue

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(tts)
                .tint(AppTheme.resolve(themeRaw).color)
                .task { Seeder.seedIfNeeded(modelContainer.mainContext) }
        }
        .modelContainer(modelContainer)
    }
}
