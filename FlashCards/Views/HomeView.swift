import SwiftUI
import SwiftData

/// The app root: a searchable, filterable list of formulations that launches
/// card sessions and drills, and hosts the guides and settings.
///
/// Layout note: this is the stock iOS 26 arrangement — filters, search and the
/// primary action share the bottom bar (`DefaultToolbarItem(kind: .search)`, a
/// flexible `ToolbarSpacer`, then the play menu), much as Notes/Reminders/
/// Journal do it, so everything you reach for is in thumb range. The top bar
/// is left to navigation: Settings out of the app's content, Reference across
/// to the guides.
///
/// The port-era note here claimed `.bottomBar` was unusable on iOS 26.4 per
/// FB21958289. That was a misread: the FB is real and still open, but it emits
/// a console *fault* ("Adding 'UIKitToolbar' as a subview…") plus constraint
/// noise while rendering correctly. The one visible symptom — a bottom-bar
/// `Menu` blanking for 1–2s after dismissal — was fixed in iOS 26.2.1, below
/// our 26.4 floor. Expect the log noise; it joins the haptic flood.
struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query private var entries: [Entry]

    @State private var path: [Destination] = []
    @State private var searchText = ""
    @State private var warmthFilter: WarmthFilter = .all
    @State private var categoryFilters: [String: Bool] = [:]
    @State private var showingFilters = false
    @State private var showingSettings = false

    private var filtered: [Entry] {
        // One timestamp for the whole pass, so "cold" can't shift mid-filter.
        let now = Date.now
        let visible = entries.filter { entry in
            switch warmthFilter {
            case .all: true
            case .rusty: Warmth.isRusty(entry)
            case .cold: Warmth.isCold(entry, now: now)
            }
        }
        .filter { categoryFilters[$0.type] ?? true }
        return EntrySearch.rank(visible, query: searchText)
    }

    /// True when the list is narrowed by anything the Filter sheet controls —
    /// drives the filled variant of the toolbar icon so a short list is
    /// explainable at a glance.
    private var filtersActive: Bool {
        warmthFilter != .all || categoryFilters.values.contains(false)
    }

    var body: some View {
        NavigationStack(path: $path) {
            List(filtered) { entry in
                NavigationLink(value: Destination.detail(entry)) {
                    EntryRow(entry: entry)
                }
                // Capture path for the failures that happen out in the world
                // rather than in a session: the phrase wasn't there mid-
                // conversation, so search it up afterwards and flag the row.
                // Deliberately one-way — clearing lives in the entry's own
                // toolbar, which keeps this a verb and not a toggle. `seen` is
                // false: this is a report about the past, not practice.
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        Warmth.markRusty(entry, seen: false)
                        try? context.save()
                    } label: {
                        Label("Rusty", systemImage: "snowflake")
                    }
                    .tint(.orange)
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
            // Warmth fits a scope bar (3 mutually-exclusive options) and shares
            // `warmthFilter` with the Filter sheet, so the two stay in sync.
            // Category stays in the sheet. The scopes earn their keep by
            // composing with sessions — "Rusty" plus Cloze Drill is how you
            // drill only what keeps failing.
            .searchScopes($warmthFilter) {
                Text("All").tag(WarmthFilter.all)
                Text("Rusty").tag(WarmthFilter.rusty)
                Text("Cold").tag(WarmthFilter.cold)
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
            // Toolbar grouping is semantic on iOS 26: items in one group share
            // a glass capsule. The top bar is navigation only — Settings out,
            // Reference across — and everything that acts on *this list* lives
            // in the bottom bar, in thumb range.
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(.grammarHome) } label: {
                        Label("Reference", systemImage: "book")
                    }
                }
                // Bottom bar: filters fused to the search field (both narrow
                // the list, so they share a capsule — no spacer between them),
                // flexible gap, then the primary action. Item/search/spacer/
                // action is the shape Apple's own toolbar docs use.
                ToolbarItem(placement: .bottomBar) {
                    Button { showingFilters = true } label: {
                        Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .symbolVariant(filtersActive ? .fill : .none)
                }
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Menu {
                        Button("Cards", systemImage: "rectangle.stack") {
                            path.append(.session(filtered, .ordered))
                        }
                        Button("Shuffled Cards", systemImage: "shuffle") {
                            path.append(.session(filtered, .shuffled))
                        }
                        Button("Cloze Drill", systemImage: "character.cursor.ibeam") {
                            path.append(.drill(filtered))
                        }
                        // Deliberately `entries`, not `filtered`: the warm-up is
                        // articulation work, so the list filters have no bearing
                        // on it.
                        Button("Warm-up", systemImage: "waveform") {
                            path.append(.warmup(entries))
                        }
                    } label: {
                        Label("Start Session", systemImage: "play.fill")
                    }
                    .buttonStyle(.glassProminent)
                }
            }
            .sheet(isPresented: $showingFilters) {
                FilterView(warmthFilter: $warmthFilter, categoryFilters: $categoryFilters)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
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
