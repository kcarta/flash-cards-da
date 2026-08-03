import SwiftUI
import SwiftData

/// The app root: a searchable, filterable list of formulations that launches
/// card sessions and drills, and hosts the guides and settings.
///
/// Layout note (carried over from the Russian app): filter/play stay in the top
/// toolbar and search stays on the system default (bottom-placed on iOS 26).
/// Moving them into `.bottomBar` with `DefaultToolbarItem(kind: .search)` hits
/// a confirmed framework bug on iOS 26.4+ (FB21958289 — any bottomBar item
/// breaks the UIKit toolbar hierarchy), and a hand-rolled `safeAreaInset` bar
/// fights the list's content/hit-testing. Revisit once Apple fixes the FB.
struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query private var entries: [Entry]

    @State private var path: [Destination] = []
    @State private var searchText = ""
    @State private var knownFilter: KnownFilter = .all
    @State private var categoryFilters: [String: Bool] = [:]
    @State private var showingFilters = false
    @State private var showingSettings = false
    @State private var showingSession = false

    private var filtered: [Entry] {
        let visible = entries.filter { entry in
            switch knownFilter {
            case .all: true
            case .known: entry.isKnown
            case .unknown: !entry.isKnown
            }
        }
        .filter { categoryFilters[$0.type] ?? true }
        return EntrySearch.rank(visible, query: searchText)
    }

    /// True when the list is narrowed by anything the Filter sheet controls —
    /// drives the filled variant of the toolbar icon so a short list is
    /// explainable at a glance.
    private var filtersActive: Bool {
        knownFilter != .all || categoryFilters.values.contains(false)
    }

    var body: some View {
        NavigationStack(path: $path) {
            List(filtered) { entry in
                NavigationLink(value: Destination.detail(entry)) {
                    EntryRow(entry: entry)
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        entry.isKnown.toggle()
                        try? context.save()
                    } label: {
                        Label(
                            entry.isKnown ? "Not Known" : "Known",
                            systemImage: entry.isKnown ? "circle" : "checkmark.circle.fill"
                        )
                    }
                    .tint(entry.isKnown ? .gray : .green)
                }
            }
            .overlay {
                if filtered.isEmpty {
                    if !searchText.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    } else {
                        ContentUnavailableView(
                            "Nothing Here",
                            systemImage: "line.3.horizontal.decrease.circle",
                            description: Text("No entries match the current filters.")
                        )
                    }
                }
            }
            // Inline, not large: the list is the point of this screen, and the
            // title is context the user already has.
            .navigationTitle("Flashkort")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search Danish or English")
            // Known status fits a scope bar (3 mutually-exclusive options) and
            // shares `knownFilter` with the Filter sheet, so the two stay in
            // sync. Category stays in the sheet.
            .searchScopes($knownFilter) {
                Text("All").tag(KnownFilter.all)
                Text("Known").tag(KnownFilter.known)
                Text("Not Known").tag(KnownFilter.unknown)
            }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .detail(let entry):
                    EntryView(entries: [entry], mode: .single)
                case .session(let list, let mode):
                    EntryView(entries: list, mode: mode)
                case .drill(let list):
                    DrillView(pool: list)
                case .warmup(let list):
                    WarmupView(pool: list)
                case .grammarHome:
                    GrammarHomeView()
                case .grammarGuide(let topic):
                    GrammarGuideView(topic: topic)
                        .navigationTitle(topic.displayName)
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { showingSettings = true } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { path.append(.grammarHome) } label: {
                        Label("Reference", systemImage: "book")
                    }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { showingFilters = true } label: {
                        Label(
                            "Filters",
                            systemImage: filtersActive
                                ? "line.3.horizontal.decrease.circle.fill"
                                : "line.3.horizontal.decrease"
                        )
                    }
                    Button { showingSession = true } label: {
                        Label("Start Session", systemImage: "play.fill")
                    }
                }
            }
            .sheet(isPresented: $showingFilters) {
                FilterView(knownFilter: $knownFilter, categoryFilters: $categoryFilters)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .confirmationDialog("Start a Session", isPresented: $showingSession, titleVisibility: .visible) {
                Button("Cards") { path.append(.session(filtered, .ordered)) }
                Button("Shuffled Cards") { path.append(.session(filtered, .shuffled)) }
                Button("Cloze Drill") { path.append(.drill(filtered)) }
                // Deliberately `entries`, not `filtered`: the warm-up is
                // articulation work, so the list filters have no bearing on it.
                Button("Warm-up") { path.append(.warmup(entries)) }
            } message: {
                Text("Cards show the Danish first. The drill blanks one word out of a phrase for you to fill in. The warm-up is a short read-aloud sequence for getting your Danish voice going.")
            }
            // Top-up rather than one-shot: on first launch this view can appear
            // before the seed saves, and the content sync can ship new
            // categories later — either way, newly seen categories default to
            // visible without clobbering existing toggles.
            .onChange(of: entries, initial: true) {
                for type in Set(entries.map(\.type)) where categoryFilters[type] == nil {
                    categoryFilters[type] = true
                }
            }
        }
    }
}

enum Destination: Hashable {
    case detail(Entry)
    case session([Entry], SessionMode)
    case drill([Entry])
    case warmup([Entry])
    case grammarHome
    case grammarGuide(GrammarTopic)
}
