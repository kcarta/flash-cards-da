# CLAUDE.md

Native **SwiftUI** app (**iOS only**) for polishing already-fluent Danish.
Hobby project, audience of one; the README has the user-facing description.

Ported 2026-08 from a Russian *beginner* flashcard app by carving that codebase
down — the shell (SwiftData + seeder/content-sync, search, theming, sessions,
guide renderer) survived; the Russian grammar machinery, the stress-mark layer,
speech recognition, and the whole macOS target were deleted rather than
generalized. The port plan has been retired into this file; where its
port-era rules differ from the decisions below (binary learned state, TTS,
learned-only drill pool), this file wins.

**There will never be a third language.** Do not propose generalizing anything
into a plug-and-play language platform.

## Build & run

The Xcode project lives at the **repo root** (`FlashCards.xcodeproj`) — open
this. Single app target `FlashCards`; scheme `FlashCards`. The target and
scheme keep the old name deliberately (renaming them means painful pbxproj
surgery for no gain); only the *display* name is Flashkort, via
`INFOPLIST_KEY_CFBundleDisplayName`. Bundle id `kcarta.Flashkort`; the test
targets are `kcarta.FlashkortTests` / `kcarta.FlashkortUITests` — keep them
distinct from the Russian app's `kcarta.FlashCards*` ids, or the two apps' test
runners overwrite each other on a shared device.

Deployment target iOS 26.4; Xcode 26, Swift 6 language mode (full strict
concurrency — the codebase builds clean under it). Default actor isolation is
**MainActor**.

```sh
xcodebuild -scheme FlashCards -destination 'generic/platform=iOS Simulator' build
xcodebuild test -scheme FlashCards -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:FlashCardsTests
```

The signing team is not in the project file: `Config/Signing.xcconfig` (the
project's base configuration) optionally includes the git-ignored
`Config/Local.xcconfig`, which sets `DEVELOPMENT_TEAM` — copy
`Config/Local.xcconfig.example` on a fresh checkout. Never add
`DEVELOPMENT_TEAM` back to `project.pbxproj`; if Xcode's Signing UI writes it
there, move the value to `Local.xcconfig` instead.

## Layout

Sources live under `FlashCards/` (a **synchronized file group** — see gotchas):

- `FlashCardsApp.swift` — entry; builds the SwiftData `ModelContainer`,
  applies the theme `.tint`, seeds on launch, shows `HomeView`. No platform
  fork — there is only one platform.
- `Models/Entry.swift` — the single `@Model`. One Danish formulation plus its
  gloss, example, literal gloss, usage note, register, and `cloze` token, and
  the two user-state fields `lastSeen`/`rust`. Optional prose fields are `""`,
  never `nil`. `Entry.sample` for previews.
- `Models/SeedEntry.swift` — `Codable` decode-time mirror of one object in a
  bundled `data_*.json`; everything past the core four is optional.
- `Models/GrammarTopic.swift` — the reference catalog registry: a page is
  either `category(String)` (generated index + optional `<type>.md`) or
  `concept(Concept)` (markdown-only `concept_*.md`). Also owns category
  display names, short names, and icons, and is the authority on which `type`
  values the data may use. `GuideLink` lives here.
- `Services/Seeder.swift` — loads the bundled JSON into SwiftData.
- `Views/` — `HomeView` (root: list/search/filter/sessions), `EntryRow`,
  `EntryView` (card session), `EntryCardView`, `DrillView` (cloze drill +
  its private card), `WarmupView` (vocal warm-up + its private card),
  `FlickCard` (the shared throw gesture + card motion, used by all three
  session screens), `FilterView`, `GrammarHomeView` (browsable reference
  index), `GrammarGuideView` (page rendering: `MarkdownBlock` parser, heading
  scroll targets, the generated `CategoryIndex`, pipe tables as aligned grids),
  `GrammarRulesSheet`, `SettingsView`.
- `Helpers/` — `EntrySearch` (search filter + relevance ranking), `Warmth`
  (the whole scheduling model: weight, weighted shuffle, and every mutation
  of `lastSeen`/`rust`), `DrillGenerator` (cloze cards), `WarmupScript`
  (warm-up stages + sampler), `InlineMarkdown` (shared inline-markdown
  `Text`), `SymbolHelper` (SF Symbol fallback), `AppTheme` (accent palette).
- `Resources/` — `data_*.json` content + `grammar_rules/*.md` reference pages
  (per-category `<type>.md`, **optional**, and cross-cutting `concept_*.md`).
- `docs/app-icon.svg` — app-icon design reference: a bold white **Æ** on the
  theme blue gradient.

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
  controls use `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)`.
- **Never place a glass button inside the card's `rotation3DEffect`** — the flip
  feeds NaN geometry into the glass layer and crashes (`CALayerInvalidGeometry`).
  Any per-card control belongs to the owning screen (e.g. a
  `.safeAreaInset(edge: .bottom)` bar, as the since-removed speak bar was);
  the card itself has only tap + swipe.
- **Color comes from the theme, never hardcoded.** `AppTheme` (8 saturated
  colors, all legible under white text) is persisted via
  `@AppStorage(AppTheme.storageKey)` and applied as `.tint` at the app root.
- **The card gesture is a vertical flick, and it means the same thing
  everywhere.** Up advances, down means "that one wasn't there" (rusty in a
  card session, missed in the drill; the warm-up decides nothing, so both
  directions simply advance). Horizontal drag tilts the card and snaps back
  but never commits — there is no left/right verdict left in the app. All of
  this lives in `FlickCard`; don't hand-roll a second drag gesture.
- **Toolbar buttons use `Label`**, not bare `Image`.
- **Toolbar grouping is semantic on iOS 26**, and it's the whole layout API:
  adjacent items fuse into one glass capsule, and `ToolbarSpacer` is what
  breaks them apart. `HomeView` splits by *what the control acts on*: the top
  bar is navigation only (Settings top-leading, Reference top-trailing), and
  everything acting on the list itself is in the **bottom bar** — Filters fused
  to `DefaultToolbarItem(kind: .search, placement: .bottomBar)` in one capsule,
  a `ToolbarSpacer(.flexible)`, then the play menu. Item/search/spacer/action
  is the shape Apple's toolbar docs use, and the bottom placement exists for
  thumb reach: the primary action belongs in the bottom-trailing corner, not
  the top.
  - `.bottomBar` logs a console fault ("Adding 'UIKitToolbar' as a subview…")
    plus constraint noise on iOS 26.4 — **FB21958289, open, and cosmetic**: the
    UI renders correctly. Don't re-defer the bottom bar over these logs; the
    port-era note here did exactly that, on a misread of the message. The one
    real symptom (a bottom-bar `Menu` blanking 1–2s after dismissal) was fixed
    in iOS 26.2.1, below our deployment floor.
  - **A menu of choices is not a confirmation dialog.** `confirmationDialog` is
    for confirming an action, mostly destructive (`SettingsView`'s reset is the
    correct use). Session choice is a `Menu`, which anchors to its own button —
    a dialog attached to the wrong view is what made the old sheet appear to
    float randomly mid-screen.
  - The screen's primary action earns `.buttonStyle(.glassProminent)`; nothing
    else on the screen does.
- **Card layout is a single three-region `VStack`** (header / flexible content /
  footer) per face — don't reintroduce independently-pinned ZStack layers; they
  overlap under long phrases / large Dynamic Type. Text is style-relative with
  `minimumScaleFactor`, never fixed point sizes.
- **App icon:** a bold white Æ on the theme blue. `docs/app-icon.svg` is the
  design *reference*; the shipped PNG is drawn with ImageMagick, which can't
  render SVG text. Render the glyph, **trim it to its true bounding box and
  re-center** — Æ has uneven side bearings, so em-box centering leaves it
  visibly off to one side. The iOS 1024 must have **no alpha** (App Store rule):

  ```sh
  magick -background none -fill white -font '/System/Library/Fonts/Supplemental/Arial Black.ttf' \
    -pointsize 800 label:'Æ' -trim +repage glyph.png
  magick glyph.png -resize 640x640 -background none -gravity center -extent 1024x1024 centered.png
  magick -size 1024x1024 gradient:'#3EA0FF-#0A63E6' centered.png -composite -alpha off \
    PNG24:FlashCards/Assets.xcassets/AppIcon.appiconset/icon-1024.png
  ```

Deferred (with reasons):

- **Concentric corners** (`ConcentricRectangle` / `rect(corners:)`) — iOS 27
  APIs, absent from the iOS 26.4 SDK. Card keeps a fixed 28pt radius.
- **Markdown renderer** stays minimal and purpose-built (`MarkdownBlock` in
  `GrammarGuideView`): headings, bullets, inline emphasis, soft-wrapped
  paragraph joining, and pipe tables — including **headerless** tables, where
  an all-empty header row (`| | |`) suppresses the label strip and divider.
  **No link syntax** — `[Foo]` renders literally, so cross-references between
  pages are written as plain prose. No third-party markdown library; extend
  the parser only when a page actually needs it.
- ~~**Bottom-bar search/filters**~~ — **shipped 2026-08**, see below.

## Current-state gotchas

- **Synchronized file groups.** Files dropped into `FlashCards/` are
  auto-added to the target — no `.xcodeproj` editing for sources. But resource
  subdirectories are **flattened into the bundle root**: load guides as
  `Bundle.main.url(forResource: type, withExtension: "md")` with no
  `grammar_rules/` path. This is why concept guides need the `concept_` prefix —
  they share the bundle root with the `<type>.md` category guides.
- **The bundle owns every field except `lastSeen` and `rust`.** The seed only
  fires on an empty store, so `Seeder` runs a **content sync** on populated
  stores every launch: fields that differ from the bundle are refreshed,
  newly-shipped entries inserted, withdrawn ones deleted (all matched by
  `seedKey`). This is the delivery mechanism for new content — never treat
  stored content fields as user data.
  `ContentTests.testContentSyncPreservesUserState` guards both user fields.
- **`lastSeen`/`rust` carry declaration-level defaults** (`= nil`, `= 0`), and
  that is load-bearing: an added attribute with no default is what makes
  SwiftData refuse lightweight migration, and an installed app then hits the
  `fatalError` in `FlashCardsApp`'s container. Any future user-state field
  needs the same treatment.
- **`cloze` must occur as a whole word in the entry's carrier phrase**
  (`example` if present, else `danish`). `DrillGenerator.tokenRange` matches on
  `\b` boundaries so blanking *af* doesn't gut *afhænger*.
  `ContentTests.testEveryClozeTokenResolvesToACard` fails the suite on a typo,
  rather than letting the drill pool silently shrink — this is the Danish
  analogue of the Russian app's stress-mark invariant, and the main reason the
  test suite exists.
- **Categories in the data must exist in `GrammarTopic.categoryNames`** —
  asserted. A category's `<type>.md` is **optional**: its page is built from
  the generated `CategoryIndex`, and markdown is added only where there's
  something the content can't express (currently just `collocation`, `pair`,
  `particle`). Missing markdown renders nothing, not an error banner. Concept
  pages *are* markdown-only, so those are asserted to exist.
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
  construction. No typed- or spoken-answer checking; self-graded, tap to
  reveal, missed cards re-queue within the session. Ordering and the re-queue
  are session state, but the *outcome* is not: when a card finally clears the
  hand it writes back through `Warmth` (a session with any miss adds rust, a
  clean pass wears rust down). This reverses the port-era "never persisted"
  rule — that rule existed because a drill result had nowhere useful to go
  when `isKnown` was the only sink. The drill is the one place in the app
  that measures something real, so its verdict is the best signal available.
- **The warm-up is articulation, not retrieval** (shipped 2026-08). Four fixed
  stages — vowel ladders, soft d, stød minimal pairs, reduction frames — then
  five example sentences sampled from the store to read aloud, so it ends
  inside the app's own formulations. Nothing is answered, graded, or
  persisted: no flip, no back face, and the flick advances either way because
  there is no verdict to encode. Reading a sampled sentence aloud is **not**
  an exposure — it doesn't touch warmth. Three consequences worth keeping
  straight:
  - It draws on the **whole store, not the filtered pool** — the inverse of
    the drill's rule, because filters shape *what to practise* and this
    practises the mouth, not the material.
  - Its static content lives in `WarmupScript.swift`, **not** `data_*.json`:
    fixed pedagogy, no user state, nothing for the content sync to deliver.
  - Card lines are grouped so a wrap can't split a contrast — one stød pair
    per line, one vowel series per line. Packing several onto a line looks
    tidier until it breaks *between* the halves of a pair.
- **Drills draw from the caller's filtered pool; warmth orders it but never
  gates it.** (This inverts the Russian app's rule, where drilling declensions
  of unmet words was pointless. Here every entry is answerable on sight, so
  excluding on user state would hide exactly the material worth practising.)
  Filters are how the pool gets shaped — there is no per-session card cap
  beyond the drill's 20.
- **User state is warmth, not known/not-known** (shipped 2026-08, replacing the
  binary the port inherited). The reader knows every formulation, so "learned?"
  was never the question — retrieval *speed* is, and it decays with time away
  and varies by phrase. Two fields carry it: `lastSeen` and `rust` (0–3).
  Sampling weight is their product, so shuffled sessions and the drill's hand
  both spend their cards on what's gone cold or stayed rusty. Consequences
  worth keeping straight:
  - **There is no due date, queue, or backlog.** Weighting decides *which*
    cards a session spends, never *whether* one is owed. Full SRS (Leitner,
    SM-2, FSRS) was considered and rejected: it optimises retention under a
    review contract and retires easy cards to long intervals — the opposite of
    keeping a fluent speaker's phrasing warm — and its due dates turn an
    opportunistic burst into homework.
  - **A weighted shuffle, not a sort.** `Warmth.weightedShuffle` keeps every
    entry in the draw, so a full pass still covers the pool.
  - **Rust is raised from three places** — the downward flick in a card
    session, a drill miss, and the list's leading swipe. That last one is the
    capture path for failures that happen *out in the world*: it passes
    `seen: false`, because flagging a row is a report about the past and must
    not stamp the entry as just practised. Clearing lives only in the entry's
    own toolbar, which keeps the swipe a verb rather than a toggle.
  - **Browsing is not practice.** Opening an entry from the list (`.single`
    mode) writes nothing.
  - No streaks, charts, or store-temperature dashboards; no per-word history
    beyond those two fields. `EntryRow` deliberately shows **no** warmth
    indicator — warmth is a scheduling input, not something to audit row by
    row — and the card face shows a chip only when an entry is flagged.
- **iOS only.** No macOS, no iPad-specific UI, no Android/web. The Russian
  app's macOS reference role was dropped in the port.
- **No audio at all — no TTS, no speech recognition, no pronunciation test.**
  TTS shipped in the port but was removed (2026-08): the da-DK system voices,
  enhanced included, weren't worth hearing, and the reader already knows how
  everything is pronounced. Don't re-propose speech features.
- **No in-app authoring.** New content is added by editing `data_*.json` in
  this repo (typically via agent chat) and reaches installs through the content
  sync. Don't build tooling to make this easier — the workflow is the point.
- **Single-user app: no accessibility work for its own sake.** Keep the
  zero-cost habits of idiomatic SwiftUI (`Label` in toolbars, Dynamic Type
  scaling); don't add dedicated accessibility features.
- **Reference pages are quick-look, never explanatory.** The reader is an
  expert on Danish grammar with better study material than this app will ever
  have; he is not to be *taught* concepts here. Long-form explanation was
  written once and rejected — no essays, no "how V2 works", no register
  tutorials. Tables, contrast lists, and generated indexes only. If a page
  can't be scanned in a few seconds it's the wrong shape.
- **Generated reference content beats hand-written tables.** Where the content
  can power a page (`CategoryIndex`), generate it — generated views can't
  drift, and they grow by themselves as entries are added. Markdown is the
  fallback for facts the data can't express (false friends, the particle
  placement rule, literal time/place prepositions), not the default.

Exploratory ideas that never graduated live in the README backlog. If one is
picked up, write a short spec first, and retire it into this file when it ships.
