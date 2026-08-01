# CLAUDE.md

Native **SwiftUI** app (**iOS only**) for polishing already-fluent Danish.
Hobby project, audience of one; the README has the user-facing description.

Ported 2026-08 from a Russian *beginner* flashcard app by carving that codebase
down — the shell (SwiftData + seeder/content-sync, search, theming, sessions,
guide renderer) survived; the Russian grammar machinery, the stress-mark layer,
speech recognition, and the whole macOS target were deleted rather than
generalized. `PORT_PLAN.md` records that plan and what remains of it.

**There will never be a third language.** Do not propose generalizing anything
into a plug-and-play language platform.

## Build & run

The Xcode project lives at the **repo root** (`FlashCards.xcodeproj`) — open
this. Single app target `FlashCards`; scheme `FlashCards`. The target and
scheme keep the old name deliberately (renaming them means painful pbxproj
surgery for no gain); only the *display* name is Flashkort, via
`INFOPLIST_KEY_CFBundleDisplayName`. Bundle id `kcarta.Flashkort`.

Deployment target iOS 26.4; Xcode 26, Swift 6 language mode (full strict
concurrency — the codebase builds clean under it). Default actor isolation is
**MainActor**.

```sh
xcodebuild -scheme FlashCards -destination 'generic/platform=iOS Simulator' build
xcodebuild test -scheme FlashCards -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:FlashCardsTests
```

## Layout

Sources live under `FlashCards/` (a **synchronized file group** — see gotchas):

- `FlashCardsApp.swift` — entry; builds the SwiftData `ModelContainer`, injects
  `TTSService` via `.environment`, applies the theme `.tint`, seeds on launch,
  shows `HomeView`. No platform fork — there is only one platform.
- `Models/Entry.swift` — the single `@Model`. One Danish formulation plus its
  gloss, example, literal gloss, usage note, register, and `cloze` token.
  Optional prose fields are `""`, never `nil`. `Entry.sample` for previews.
- `Models/SeedEntry.swift` — `Codable` decode-time mirror of one object in a
  bundled `data_*.json`; everything past the core four is optional.
- `Models/GrammarTopic.swift` — the guide catalog registry: a guide is either
  `category(String)` (`<type>.md`) or `concept(Concept)` (`concept_*.md`).
  Also owns category display names, short names, and icons, and is the
  authority on which `type` values the data may use. `GuideLink` lives here.
- `Services/Seeder.swift` — loads the bundled JSON into SwiftData.
- `Services/TTSService.swift` — `@MainActor @Observable` wrapper over
  `AVSpeechSynthesizer`, da-DK, at the *system default* rate.
- `Views/` — `HomeView` (root: list/search/filter/sessions), `EntryRow`,
  `EntryView` (card session), `EntryCardView`, `DrillView` (cloze drill +
  its private card), `FilterView`, `GrammarHomeView` (browsable guide index),
  `GrammarGuideView` (guide rendering: `MarkdownBlock` parser, heading scroll
  targets, generated `CollocationIndex`, pipe tables as aligned grids),
  `GrammarRulesSheet`, `SettingsView`.
- `Helpers/` — `EntrySearch` (search filter + relevance ranking),
  `DrillGenerator` (cloze cards), `InlineMarkdown` (shared inline-markdown
  `Text`), `SymbolHelper` (SF Symbol fallback), `AppTheme` (accent palette).
- `Resources/` — `data_*.json` content + `grammar_rules/*.md` guides
  (per-category `<type>.md` and cross-cutting `concept_*.md`).
- `docs/app-icon.svg` — app-icon design source. **Still the Russian app's
  art** — regenerating it is outstanding work.

Test targets: `FlashCardsTests/` (unit) and `FlashCardsUITests/` (UI).

## Architecture notes

- **State.** Services are `@Observable`, injected through the environment. View
  state is `@State`; the store is SwiftData via `@Query`. No app-wide store.
- **Persistence is SwiftData** (still maturing — verify non-trivial predicate /
  migration / concurrency code against Apple docs). Seed runs once, triggered by
  an **empty store**, inserting all entries then saving in a single transaction
  (self-healing: a crash before save reseeds next launch). Uniqueness is
  enforced in `Seeder` by a `type:danish:english` key, **not**
  `@Attribute(.unique)`.

## Design conventions

Inherited from the Russian app's Liquid Glass modernization (HIG + WWDC 2026):

- **Liquid Glass is for controls, never content.** The card is content: solid
  theme-gradient front / `.regularMaterial` back, no `.glassEffect`. Transient
  controls (speak) use `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)`.
- **Never place a glass button inside the card's `rotation3DEffect`** — the flip
  feeds NaN geometry into the glass layer and crashes (`CALayerInvalidGeometry`).
  That's why `EntryView`/`DrillView` own the speak bar
  (`.safeAreaInset(edge: .bottom)`) and the card has only tap + swipe.
- **Color comes from the theme, never hardcoded.** `AppTheme` (8 saturated
  colors, all legible under white text) is persisted via
  `@AppStorage(AppTheme.storageKey)` and applied as `.tint` at the app root.
- **Toolbar buttons use `Label`**, not bare `Image`.
- **Card layout is a single three-region `VStack`** (header / flexible content /
  footer) per face — don't reintroduce independently-pinned ZStack layers; they
  overlap under long phrases / large Dynamic Type. Text is style-relative with
  `minimumScaleFactor`, never fixed point sizes.
- **App icon:** design source is `docs/app-icon.svg`; PNGs generated with
  ImageMagick (IM can't render SVG text — draw natively with `-annotate` and an
  explicit font path). The iOS 1024 must have **no alpha** (App Store rule).

Deferred (with reasons):

- **Concentric corners** (`ConcentricRectangle` / `rect(corners:)`) — iOS 27
  APIs, absent from the iOS 26.4 SDK. Card keeps a fixed 28pt radius.
- **Guide markdown renderer** stays minimal and purpose-built (`MarkdownBlock`
  in `GrammarGuideView`): headings, bullets, inline emphasis, soft-wrapped
  paragraph joining, and pipe tables. **No link syntax** — `[Foo]` renders
  literally, so cross-references between guides are written as plain prose.
  No third-party markdown library; extend the parser only when a guide needs it.
- **Bottom-bar search/filters** — `DefaultToolbarItem(kind: .search)` in
  `.bottomBar` hits a confirmed framework bug on iOS 26.4+ (FB21958289: any
  bottomBar item breaks the UIKit toolbar hierarchy). Revisit when Apple fixes it.

## Current-state gotchas

- **Synchronized file groups.** Files dropped into `FlashCards/` are
  auto-added to the target — no `.xcodeproj` editing for sources. But resource
  subdirectories are **flattened into the bundle root**: load guides as
  `Bundle.main.url(forResource: type, withExtension: "md")` with no
  `grammar_rules/` path. This is why concept guides need the `concept_` prefix —
  they share the bundle root with the `<type>.md` category guides.
- **The bundle owns every field except `isKnown`.** The seed only fires on an
  empty store, so `Seeder` runs a **content sync** on populated stores every
  launch: fields that differ from the bundle are refreshed, newly-shipped
  entries inserted, withdrawn ones deleted (all matched by `seedKey`). This is
  the delivery mechanism for new content — never treat stored content fields as
  user data. `ContentTests.testContentSyncPreservesUserState` guards `isKnown`.
- **`cloze` must occur as a whole word in the entry's carrier phrase**
  (`example` if present, else `danish`). `DrillGenerator.tokenRange` matches on
  `\b` boundaries so blanking *af* doesn't gut *afhænger*.
  `ContentTests.testEveryClozeTokenResolvesToACard` fails the suite on a typo,
  rather than letting the drill pool silently shrink — this is the Danish
  analogue of the Russian app's stress-mark invariant, and the main reason the
  test suite exists.
- **Categories in the data must exist in `GrammarTopic.categoryNames`**, and
  every category needs its `<type>.md`. Both are asserted.
- **Guide heading anchors are substring-matched**
  (`GrammarGuideView.headingLine`), so headings need distinct, stable names —
  renaming one silently breaks its deep-links.
- **Search folds diacritics but not æ/ø.** Unicode treats those as letters, not
  decorated vowels, so there's nothing to strip; å *does* fold. Deliberate —
  see the note in `EntrySearch` before "fixing" it.
- **Simulator logs a `CHHapticPattern`/`hapticpatternlibrary.plist` flood** when
  the keyboard appears (search focus) — the Simulator runtime lacks the haptic
  library file. Harmless, device-absent noise; not the app's `.sensoryFeedback`.

## Product decisions

How the app is used (design against these): the reader is **fluent** — he has
thought in Danish for years — and the gap is *retrieval speed of exact
formulations* under conversational pressure, not comprehension. Usage is short
bursts on iPhone plus occasional longer reading of the guides. Design for
**activation through exposure**, not for teaching.

Settled decisions — don't re-propose these:

- **Danish always faces front. There is no reversed / English-first mode.**
  Prompting in English would train recall of our own glosses instead of the
  Danish phrase. This was considered explicitly and rejected.
- **The cloze drill is the only retrieval exercise.** It stays inside Danish by
  construction. No typed- or spoken-answer checking; self-graded, tap to reveal,
  missed cards re-queue within the session. Session state only, never persisted.
- **Drills draw from the caller's filtered pool, not from `isKnown` entries.**
  (This inverts the Russian app's rule, where drilling declensions of unmet
  words was pointless. Here every entry is answerable on sight, so gating on
  `isKnown` would hide exactly the material worth practising.) Filters are how
  the pool gets shaped — there is no per-session card cap beyond the drill's 20.
- **Known state stays a plain binary.** No SRS, no Leitner boxes, no review
  scheduling, no per-word history.
- **iOS only.** No macOS, no iPad-specific UI, no Android/web. The Russian
  app's macOS reference role was dropped in the port.
- **No speech recognition and no pronunciation test.** TTS only.
- **No in-app authoring.** New content is added by editing `data_*.json` in
  this repo (typically via agent chat) and reaches installs through the content
  sync. Don't build tooling to make this easier — the workflow is the point.
- **Single-user app: no accessibility work for its own sake.** Keep the
  zero-cost habits of idiomatic SwiftUI (`Label` in toolbars, Dynamic Type
  scaling); don't add dedicated accessibility features.
- **Generated reference content beats hand-written tables.** Where the content
  can power a guide (`CollocationIndex`), generate it — generated views can't
  drift.

Exploratory ideas that never graduated live in the README backlog. If one is
picked up, write a short spec first, and retire it into this file when it ships.
