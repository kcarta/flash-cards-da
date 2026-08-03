# Flashkort — port plan (Russian beginner app → Danish polishing app)

> **Status (2026-08-01).** Steps 1–2 are done and step 3 has a first pass: the
> repo is re-initialized, retargeted to iOS-only as *Flashkort*, the Russian
> subsystems are carved out, and the app builds, seeds, runs and passes its
> tests with ~31 real entries across five categories. **The live work is step 3
> — reviewing and growing that content**, which is where the remaining
> uncertainty is. Steps 4–6 are mostly done incidentally (see "Sequencing").

This repo is a copy of the Russian FlashCards app, being carved into
**Flashkort**: an iOS-only app for polishing already-fluent Danish. Git history
will be re-initialized. This is a **copy-and-carve port, not a rewrite** — the
shell (SwiftData + seeder/content-sync, search, theming, sessions, guide
renderer) transfers nearly wholesale; the Russian-specific grammar machinery is
deleted, not generalized.

## Design premise

The user is fluent (thinks in Danish); the gap is **retrieval speed of exact
formulations** in the moment — prepositions, idioms, register-appropriate
phrases. The app's job is *activation through exposure*, not learning.

- **Danish-first, always.** Card front = the Danish formulation; back =
  meaning, literal gloss, usage/register note, example. The point is seeing
  the real phrase often. There is **no reversed mode** — EN→DA prompting would
  train recall of our English glosses, not the Danish phrase. Delete the
  `reversed` toggle from the port.
- **Cloze drills are the retrieval practice.** A blank keeps the exercise
  entirely inside Danish ("afhænge ___ noget" → *af*). Reveal-and-judge
  self-grading, learned-words-only pool, re-queue of misses — all carried
  over from `DrillGenerator`'s session rules; only the card generation is new
  (blank the entry's marked slot instead of quizzing declensions).

## Settled decisions (don't re-propose)

- **No third language, ever.** No generic plug-and-play abstraction.
- **iOS only.** The macOS reference app is dropped entirely.
- **Danish-first exposure**; no reversed/production flashcard direction.
- **Learned state stays a plain binary** (inherited; here it means "warm").
- **No in-app authoring.** New content is added by editing the bundled JSON
  via agent chat in this repo; the seeder's content sync delivers it to the
  installed app. No tooling needed to make this easier.
- Drills stay **self-graded**; no typed/spoken answer checking.
- **TTS only** (da-DK). No STT, no pronunciation test.

## Content model

`type` changes from parts of speech to **trouble categories**, one
`data_*.json` file each. Shared fields carry over (`danish` — renamed from
`russian` — `english`, `type`, `icon`, `example`, `exampleTranslation`).
Category-specific optional fields:

| Category | Extra fields |
|---|---|
| Idioms & faste udtryk | `literalGloss` ("bear-favor"), when-to-use note |
| Small talk & office phrases | situation cue, register note (formal/casual) |
| Verb+prep collocations | marked preposition slot (drives the cloze drill), contrast note ("glæde sig **til** = anticipate, **over** = be pleased about") |
| Tricky pairs | both members + the discriminating rule (nogen/nogle, hvis/om, ligge/lægge) |

Candidate additional categories, to brainstorm together (modal particles is
the strongest — arguably v1):

- **Modal particles** — jo, da, vel, nok, nu, vist, godt. Cloze-able
  (marked slot), nearly untranslatable, maximally native-sounding.
- **Directional vs. locational adverbs** — op/oppe, ud/ude, hjem/hjemme,
  hen/henne.
- **Discourse connectors & softeners** — "for resten", "i øvrigt",
  "sådan set", "Kunne du ikke lige…".
- **sin/hans/hendes** reflexive possessives.

Model changes: rename `russian` → `danish`; add the optional fields above;
**drop** `formsJSON` and the whole `Grammar.swift` case/gender/aspect
apparatus. Fresh app — no migration concerns.

## What transfers / dies / is new

**Transfers as-is:** app entry, Seeder + content sync (bundle-owns-content is
perfect for the agent-chat authoring workflow), `WordSearch` ranking,
`AppTheme`, guide renderer (`GrammarGuideView`/`MarkdownBlock`),
`GrammarTopic` registry pattern, filters/sessions, settings sheet.

**Deleted:**
- Everything macOS: `ReferenceHomeView`, the root platform fork, the
  `Settings` scene, `FlashCards.entitlements`, `FormsTable` pivot, all
  `#if os(macOS)` branches, macOS build destination. Target becomes iOS-only.
- `StressMark` + toggle + placement-invariant tests; stress stripping in
  `seedKey` / search / drills.
- `Transliteration` (replaced by a trivial lowercase fold — user types æøå
  natively).
- `STTService`, `PronunciationTestView`, the `.playAndRecord` audio-session
  handling (TTS keeps `.playback` only).
- `Grammar.swift`, `WordFormsSheet`, `FormsPresenter`, `WordFormHelper`,
  form-based `DrillGenerator` logic, the `reversed` session option.

**New/rewritten:**
- The category data files — drafted by Claude (~40 entries each), pruned and
  corrected together. **Start with 5 sample entries per category** to lock
  entry shape and difficulty before scaling up.
- Cloze drill generator (marked-slot blanking) + drill card UI text.
- Card back layout for the three-layer idiom display (literal / meaning /
  usage).
- Guides: prepositions of time/place (i/på/om/til), a **generated** verb+prep
  index from the data (generated beats hand-written), word order/inversion,
  per-pair guides, modal particles.
- App icon rework from `docs/app-icon.svg`.
- Tests: keep seed/dedupe/search suites (they derive counts from the bundle);
  replace stress invariants with content invariants — every idiom has a
  `literalGloss`, every collocation/particle entry has a marked slot, every
  entry has an example, category values valid.
- CLAUDE.md and README rewritten for Flashkort.

## Sequencing

1. ~~**Repo mechanics**~~ — done. Git re-initialized; display name
   **Flashkort**, bundle id `kcarta.Flashkort`, internal target/scheme still
   `FlashCards`; macOS and visionOS stripped from supported platforms.
2. ~~**Carve**~~ — done. Subsystems above deleted, model rebuilt
   (`Word`→`Entry`, `russian`→`danish`, `isLearned`→`isKnown`), builds green.
3. **Content shape lock** — *first pass shipped, this is the live work.* Five
   categories are populated with 6 entries each (~31 total) that are real
   rather than filler. Next: review them for level and correctness, then scale
   to ~40 per category.
4. ~~**Views**~~ — done. Danish-first card with the three-layer back, category
   filters, cloze drill with the answer highlighted on reveal.
5. ~~**Guides + generated index + tests + docs**~~ — done. Eight guides, the
   generated by-preposition `CollocationIndex`, 32 passing tests, CLAUDE.md and
   README rewritten.
6. ~~**Device check**~~ — overtaken by events. The device check happened
   (2026-08) and the verdict was that even the enhanced da-DK voices weren't
   worth keeping; TTS was removed from the app entirely.

## Open items

- **Review the seeded content** — level, correctness, and whether the usage
  notes are pitched right. This is the main thing needing the user's eye.
- **Category list.** Modal particles were included on the strength of the
  argument for them; confirm. Candidates still unbuilt: directional vs.
  locational adverbs, discourse connectors/softeners.
- **App icon** is still the Russian app's art (`docs/app-icon.svg`).
- Whether idioms and small-talk phrases should get cloze tokens too
  ("gøre nogen en ___tjeneste"), or whether the gap only makes sense where the
  missing word is genuinely contested (collocations, particles).
- Personal signing vs. anything App Store-shaped.
