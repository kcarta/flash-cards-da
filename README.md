# Flashkort

An iOS app for **polishing already-fluent Danish** — the advanced edges that
stay cold: idioms, the exact office phrase, which preposition a verb takes, and
the small unstressed particles that make a sentence sound native. Native
**SwiftUI**, iPhone and iPad.

Two notes:

- This is a hobby project, built for an audience of exactly one. It is not
  intended to be a general language-learning app.
- It's a port of my Russian beginner flashcard app, carved down and rebuilt for
  the opposite problem: not *learning* a language, but getting formulations I
  already understand to come to hand fast enough to use mid-conversation.

## The idea

I've thought in Danish for years. What I lack is exposure — the right
formulation is in cold storage and doesn't arrive quickly enough in the moment.
So this app is built for **activation, not learning**:

- **Cards always show the Danish first.** There's no English-first mode. Being
  prompted in English would train recall of the app's own glosses; the point is
  to see and hear the real phrasing often enough that it surfaces unprompted.
- **The one retrieval exercise is a cloze drill** — a real Danish sentence with
  one word blanked out. It never leaves Danish, so there's nothing to game.
- **Register is tracked**, because at this level the expensive mistake is almost
  never grammar. It's a perfectly correct phrase used in the wrong room.

## Content categories

| Category | What it covers |
| --- | --- |
| Idioms | *gøre nogen en bjørnetjeneste* — with the literal image, the real meaning, and when it's safe to use |
| Small talk | *det giver god mening*, *vi tager den derfra* — the expected office and conversational formulation |
| Collocations | *afhænge **af***, *glæde sig **til*** vs. ***over*** — the verb+preposition pairings English keeps corrupting |
| Tricky pairs | *nogle/nogen*, *ligge/lægge*, *hvis/om*, and false friends like *eventuelt* |
| Modal particles | *jo, da, vel, nok, vist, lige* — no dictionary meaning, enormous social weight |

## Features

- Searchable, filterable list of formulations (search Danish or English;
  filter by category, and by what's gone rusty or cold)
- Cards with a three-layer back: what it literally says, what it means, and
  when you'd say it. Flick a card up to move on, down to flag one that
  wouldn't come to hand
- Warmth-weighted sessions — no due dates or review queue, but a shuffled
  session spends its cards on what you haven't seen lately and what keeps
  failing
- Cloze drill over the filtered pool — self-graded, missed cards re-queue until
  answered
- Vocal warm-up — a short read-aloud sequence (vowel ladders, soft d, stød
  pairs, reduction frames) for reactivating Danish articulation after days in
  another language, ending on example sentences drawn from your own entries
- Quick-look reference pages, not tutorials — each is a generated index of
  everything in that category (collocations grouped by the preposition they
  take), plus the odd short table for things the content can't express, like
  false friends and particle placement
- Selectable accent colour

## Adding content

There's no in-app authoring, deliberately. New entries are added by editing the
bundled `FlashCards/Resources/data_*.json` files; the seeder's content sync
delivers them to an already-installed app on next launch, without touching how
warm anything is. The test suite enforces the authoring contract — every
entry needs an example, every idiom a literal gloss, every collocation its
preposition marked.

## Build

Open `FlashCards.xcodeproj` at the repo root; scheme `FlashCards`.

```sh
xcodebuild -scheme FlashCards -destination 'generic/platform=iOS Simulator' build
```

## Backlog

Ideas that haven't earned their way in yet:

- More categories: directional vs. locational adverbs (*op/oppe*, *hjem/hjemme*),
  discourse connectors and softeners (*for resten*, *sådan set*), reflexive
  possessives (*sin/hans/hendes*)
- Cloze cards for idioms and phrases, not just collocations and particles
- A "phrase of the day" widget
- Sorting in the home view (A–Z Danish, A–Z English, category)
