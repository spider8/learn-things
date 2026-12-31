# Notes and bookmarks

Any screen of a course (chapter, reading, exercise, checkpoint) can get a **bookmark**, to come
back later, and a **note**, free text of your own. A **Bookmarks and Notes** page gathers
everything from the six courses, and the ⌘K search now finds the text of the notes.

Today there is nowhere to keep "come back here" or "I got this wrong because of X". The closest
thing is the weak spots, which the app computes by itself.

## What can be marked

The unit is the **screen**: the route the course already uses in `-route` and in search
(`chapter:c20`, `exercise:variaveis1`, `reading:camadas`, `checkpoint:reassembler`). A screen has
at most one bookmark and one note.

- Routes are the same in both languages, so a note made in English shows up on the same screen in
  Portuguese. The text stays as written.
- Bookmarking a **section** within a chapter, or highlighting a passage, is left out (see Out of
  scope): each of the four readers draws text its own way, and the Rust/Go/Shell anchors are the
  title text, which changes with the language.

## On the course screen

A button on each course's toolbar, on the right, with the `bookmark` symbol:

- Empty when the screen has nothing; `bookmark.fill` with a bookmark; a dot beside it when there is
  a note.
- Clicking opens a popover:

```
┌──────────────────────────────────────────┐
│ 20. Locks                         SQL    │
│ [■] Bookmark                             │
│ ┌──────────────────────────────────────┐ │
│ │ Reread SKIP LOCKED before the queues │ │
│ │ test. The lab example is the best.   │ │
│ └──────────────────────────────────────┘ │
│ edited today, 4:40 PM       Delete Note  │
└──────────────────────────────────────────┘
```

- The text is saved as you type (with the same delay as progress), with no Save button. A note
  erased until empty ceases to exist.
- **Course menu:** "Bookmark This Page" (⌘D) turns the bookmark on and off; "Note…" (⌥⌘N) opens
  the popover. Both are disabled on the app's pages (All Courses, Review…), which aren't course
  screens.
- Screens that are neither chapter nor exercise (the Overview, the Playground, TCP's Pocket
  Network) can also be bookmarked: their route already exists (`welcome`, `playground`,
  `network`).

## The Bookmarks and Notes page

An app page in the sidebar: **Bookmarks and Notes** (⌃⌘B, `-route notes`), visible when there is
any. The count next to it is the total.

- At the top, a selector: All · Bookmarks · Notes.
- The list is grouped by course, in course order, and within each course the most recent first.
  Each row: the bookmark symbol (if there is one), the screen title and where it is, the first two
  lines of the note and when it was edited.
- Clicking opens the screen in the course. Right-click: Remove Bookmark, Delete Note. Deleting a
  note with text asks for confirmation, which says it can't be undone.
- Nothing yet: an empty state that explains ⌘D.

## In the ⌘K search

Notes enter search with a new type, **Note** (`note.text` symbol). The title is the screen's; the
text, the note's. Unlike the course index, built once per language, notes are searched separately
on each keystroke (there are few) and mixed into the results with the same scoring, so that a new
note shows up without rebuilding the index.

## On disk

`Application Support/LearnThings/notes.json`, a single file for both languages:

```json
{ "pages": {
    "sql/chapter:c20": { "bookmarked": true, "text": "Reler SKIP LOCKED…",
                         "created": 787520400, "modified": 787520470 }
} }
```

- **Resetting a course's progress** doesn't erase bookmarks or notes: they are yours, not progress.
- A screen the course no longer knows (an id that changed) stays on the page, with the raw id in
  gray, so the note isn't lost; clicking opens nothing, and it can be deleted.

## Titles

Titles come from the places catalog `CourseEntry.places(language)`, created by the streak and
history feature (`docs/streak-history.md`): route, title and place of each screen, in the current
language. The popover and the page use the same catalog.

Dates are seconds since 2001, as `JSONEncoder` writes a `Date`.

## Where the code lives

- `LearnCore/PageNotes.swift`: the file, `PageNote` and `PageNotes` (`@Observable`: bookmark,
  write, delete, list), with tests.
- `CourseHost.location: String?`: the route of the screen open now; `nil` in a course that hasn't
  opened.
- `LearnThings/NoteButton.swift`: the button and the popover. The app puts it in a `.toolbar`
  around `CourseWindow`, and SwiftUI merges it into the course toolbar: a single place, instead of
  a button in each of the four courses (changed in phase 2).
- `LearnThings/NotesView.swift`: the page. The commands live in the Course menu
  (`LearnThingsApp.swift`); notes enter `GlobalSearch` through `SearchIndex.merge`.

## Phases

1. **Notes on disk:** `PageNotes` with tests (write and read, empty note disappears, bookmark
   without note, both together, route with `/` and `:`).
2. **On the course screen:** `location` in the four hosts, the button in the four toolbars and the
   Course menu. In the VM: bookmark and annotate a chapter and an exercise in each course, switch
   language and see the same note, ⌘D and ⌥⌘N; dark and light, default and minimum.
3. **The page and search:** the page with the selector, open, remove bookmark, delete with
   confirmation; a note found through ⌘K.
4. **Wrap-up:** README in both languages with a screenshot, `gotchas.md`, `PLAN.md`.

## Out of scope

- Bookmarking a section within a chapter, or highlighting a passage.
- Formatting in notes (Markdown, images). The text is plain.
- Showing the bookmark in each course's sidebar, next to the chapter: those are four different
  sidebars. The page and the button already show it.
- Exporting the notes.

## Decisions

Approved as recommended, on December 14, 2026.

1. **Bookmark the whole screen, not a section?** I recommend the screen. The section requires
   changing all four readers and doesn't survive a language switch in Rust/Go/Shell.
2. **Bookmark and note on the same screen, or only one of the two?** I recommend both, independent:
   bookmarking is "come back here"; a note is "what I thought here".
3. **Notes in the ⌘K search?** I recommend yes: it is the way to find a note by what you wrote in
   it.
4. **Does resetting a course erase its notes?** I recommend no.
5. **Does deleting a note ask for confirmation?** I recommend yes when it has text; removing a
   bookmark, no (you can bookmark again).
