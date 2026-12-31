# Global search (⌘K)

⌘K opens, on any screen, a search panel that looks through all six courses at once. Return opens
the course at the passage found. The example that motivated the search: today there is no way to
find where the SQL guide explains `SKIP LOCKED`. It appears in ten sections of six chapters, and
the one that explains it ("NOWAIT, SKIP LOCKED and job queues", `c20-5`) can only be found by
leafing through the Locks chapter.

## What goes into the index

The index is built in the app's language, from the same content the courses already read from
`Resources/`. Each line of the index is a **document**, and each document opens in only one place.

| Course | Documents | How many (en) |
|---|---|---|
| Rust, Go, Shell | a chapter section (`##`); an exercise or prediction (title and statement) | 520 sections, 353 exercises |
| SQL | a guide section; a guide exercise or question; a practice exercise | 356 sections, 34 from practice, plus the guide items |
| Parsers | a chapter section (the course glossary is a chapter, so it goes in too); an exercise; a section of the Scanner Library | 106 sections, 32 exercises |
| TCP | a reading, split into sections; a checkpoint (title and summary) | 7 + 7 readings, 6 + 7 checkpoints (TCP and HTTP) and 3 optional ones |

The four piece-based courses that came later (Database, Text Editor, Browser and 3D Projection) go
in like TCP. The course itself and its screens that aren't for reading or solving (Overview, labs,
Playground) are also documents.

Left out:
- **Solutions, hints and tests.** Search must not become a shortcut to the answer.
- **The code of the Playground examples.**
- **The error glossaries of Rust, Go and Shell.** An entry only appears next to the error it
  explains and has no screen of its own: a result would have nowhere to open.
- **Interface texts.**

Search finds an exercise's statement, but never its solution.

## How search matches and ranks

- **Ignoring case and accents.** "funcao" finds "função", and "skip locked" finds `SKIP LOCKED`.
- **Each typed word must appear in the document**, in any order, matching the beginning of a word:
  "transa" finds "transaction" and "lock" finds "locks", but "lock" doesn't find "unlocked". This
  applies to every word, not only the last one, so that plurals and verb forms don't hide a result.
- **Result order.** Matching in the title is worth more than matching in the section title, and
  that more than matching in the text. A bonus goes to:
  - the whole phrase appearing as typed;
  - the word matching in full (not just as a prefix).

  With equal points, the shorter title comes first ("Goroutines" before "Maps and goroutines"; a
  section before a quiz question, whose title is the whole question), and then the course order: a
  chapter from the beginning comes before one from the end.
- **At most 50 results.** Each one brings a one-line excerpt around the first hit in the text, with
  the words in bold.
- **Course filter**, optional (by id, by the badge's abbreviation, by name or by the first three
  letters of it): starting with `sql:`, `rust:`, `go:`, `shell:`, `tcp:` or `parsers:` limits the
  search to that course.
- **Courses, labs and the Playground are results too**, before the chapters that mention them. They
  come from the screens each course declares (`CourseEntry.places`): a new tool shows up by itself.

## The panel

- **Format.** ⌘K (Course ▸ Search…) opens a floating panel at the top of the window, with the field
  and the list below it, in the style of Xcode's Open Quickly. It is glass, because it is a control
  and not content; the list sits on a discreet surface.
- **Keyboard.**
  - ↑ and ↓ move through the list.
  - Return opens the result and closes the panel.
  - Esc closes the panel.
  - A click opens the result.
- **Each row** shows the course badge, an icon for the type (section, exercise, question, glossary
  entry, reading, checkpoint), the title and the place ("SQL · 18. Concurrency"), with the excerpt
  below.
- **Empty field.** Shows the last 5 searches that opened something; a click repeats the search.
- **First opening.** The index is built off the main thread, once per language, and kept while the
  app runs. If the build hasn't finished, the field already accepts text and the list says
  "Building the index…".
- **Performance.** Each keystroke redoes the search over the whole index: about 1,500 documents and
  a few MB of already folded text. The goal is to stay under 30 ms per search in the release build.
  If it goes over that, the search runs in a `Task` that the next keystroke cancels.

## Opening in the right place

Each document carries a **target**: the route and anchor the course already accepts in `-route` and
`-anchor`. For example:
- `sql`, `chapter:c20`, `c20-5`;
- `rust`, `chapter:ownership`, `Moves`.

So every result can also be opened from the command line, and tests check that each target exists
without drawing any screen.

The contract gains two pieces:

- **`CourseEntry.search: @Sendable (AppLanguage) -> [SearchDocument]`.** Runs off the main thread,
  like `items`. Each course builds the documents with the loaders it already has (`loadCourse`,
  `Guide`, `Catalog`), without opening the screen.
- **`CourseHost.open(route: String, anchor: String?)`.** Does what `-route` and `-anchor` do at
  launch, whether or not the course is already open.
  - SQL and Parsers: `navigator.go(Route(key:), anchor:)`.
  - Code courses: `route` and `readingJump`.
  - TCP: `app.route`, without an anchor; a reading opens at the start.

  A route the course doesn't know changes nothing.

The app opens the course (`Library.show(.course)`) and calls `open`. The anchors that exist today:
- **SQL:** a section is `c01-3` and an exercise is `c01-e3`.
- **Parsers:** the title anchors.
- **Code courses:** the section title text, which is what `readingJump` looks for.
- **TCP:** the readings have no anchor. A search that finds section 4 of a reading opens the
  reading at the start. Adding anchors to the TCP readings is left for later, if needed.

## Where the code lives

- **`LearnCore/Search.swift`:**
  - `SearchDocument` (course, type, title, place, text and target);
  - `SearchIndex`, which folds the text once and keeps the vocabulary in order, with the documents
    and fields of each word; each search word is a range of that vocabulary, found by binary
    search, instead of scanning the text of every document on each keystroke. Measured in the VM,
    in release: from 4 to 12 ms per search, "b" included.

  They are pure functions, with tests.
- **Each `<X>UI` (or the `<X>Core`, where the loader is):** the course documents and
  `open(route:anchor:)`.
- **`LearnThings/SearchPanel.swift`:** the panel, the list and the keyboard. The index and the
  recent searches live in `Library`. The recent searches are saved in `UserDefaults`
  (`recentSearches`).
- **`LearnThings/LearnThingsApp.swift`:** "Search…" ⌘K in the Course menu. ⌘K is free: no course
  uses it.

## Phases

1. **Index:** `SearchDocument`, `SearchIndex`, accent folding and ordering. Tests for matching,
   prefix, phrase, order, course filter and excerpt.
2. **Course documents:** `CourseEntry.search` in the six courses and `CourseHost.open`. Tests:
   - the six courses give documents in both languages;
   - no document has empty text;
   - no solution or hint text goes into the index;
   - each anchor of SQL, Parsers and the code courses exists in the target chapter;
   - "skip locked" brings first section `c20-5` of the SQL guide, which has the words in its title.
3. **Panel:** ⌘K, the keyboard, recent searches and opening in place. Checked in the VM: dark and
   light, English and Portuguese, default and minimum size; a search in each course, opening the
   right passage.
4. **Wrap-up:** README in both languages, with a screenshot of the panel, plus `gotchas.md` and
   `PLAN.md`.

## Out of scope

- **Highlighting the word on the open page.** The page scrolls to the section, but the four readers
  (SQL, Parsers, code courses, TCP) each draw the text their own way, and highlighting requires
  changing all four.
- **Core Spotlight.** Publishing the documents to the Mac's Spotlight costs little once the index
  exists, but it is another decision: Spotlight would show the course content outside the app.
- **Searching both languages at once.**
- **Fuzzy search (typos).**

## Decisions

Approved as recommended, on December 14, 2026.

1. **Exercise statements in the index?** I recommend yes. Often what you remember about an exercise
   is the statement, not the title. Solutions and hints stay out in any case.
2. **Floating panel or page in the sidebar?** I recommend the panel. Search is a shortcut to go
   somewhere else, not a place to stay; a page would change the screen you came from.
3. **Course filter with `sql:`?** I recommend yes: it costs little and keeps SQL, the course with
   the most text, from filling the list.
4. **Recent searches in the empty field?** I recommend 5. With an empty field, the alternative is a
   list with nothing.
