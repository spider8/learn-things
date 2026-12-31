# What was left out of scope

Four things that earlier specs left out, now done:

1. PostgreSQL installed while the app is open works without reopening the app;
2. the word searched in ⌘K shows up highlighted on the screen the result opens;
3. section bookmarks, and the bookmark in each course's sidebar;
4. exporting bookmarks and notes.

A fifth, publishing the courses to the Mac's Spotlight, was proposed and turned down (see
Decisions). The order of the phases is in "Phases".

## 1. PostgreSQL without reopening the app

Today libpq is weakly linked (`-weak-lpq` in `Package.swift`) and only loads at launch. Whoever
installs PostgreSQL while the app is open sees the "PostgreSQL is already installed" banner with
"Reopen the App" (`PostgresServer.Failure.installedAfterLaunch`, `AppRelaunch` in LearnUI).

**What changes:** SQLCore loads libpq with `dlopen` when the server starts, instead of dyld doing
it when the app launches. After `brew install postgresql@18`, "Try Again" starts the database.

- **`SQLCore/Postgres/LibPQ.swift`:** opens
  `<prefix>/opt/postgresql@18/lib/postgresql/libpq.5.dylib`, with the same two prefixes as
  `PostgresServer.candidates` (`/opt/homebrew` and `/usr/local`). It gets with `dlsym` the 24
  functions `PGConnection` uses (`PQconnectdbParams`, `PQexec`, `PQgetvalue`…), each one as
  `@convention(c)`. It also declares in Swift the constants the code uses (`CONNECTION_OK`,
  `PGRES_TUPLES_OK`…).
- **When it loads:** once it has worked, the library stays loaded until the app quits (never
  `dlclose`). When it didn't work, nothing is kept, and each "Try Again" looks again.
- **The `CLibPQ` module goes away,** which included Homebrew's `libpq-fe.h`, and so do SQLCore's
  `linkerSettings`. With that:
  - the app builds on a Mac without PostgreSQL;
  - the `ld` warning about libpq "built for newer version" disappears from the build;
  - `otool` no longer shows `LC_LOAD_WEAK_DYLIB`.
- **The reopen path goes away:**
  - `Failure.installedAfterLaunch`;
  - `DatabaseService.needsRelaunch` and the banner's "Reopen the App" button;
  - `PostgresServer.isLibpqLoaded`;
  - `LearnUI/Relaunch.swift` (`AppRelaunch`), which only SQL uses.
- **Messages:** the "then reopen the app" of `.noHomebrew` and `.notInstalled` becomes "then click
  Try Again".
- **New error:** with `postgres` installed and libpq missing (the case that used to give SIGSEGV),
  a dedicated error states the path where the library was looked for.
- **Tests:**
  - every function is found in the installed libpq;
  - a prefix without the library gives the error, without crashing the app;
  - the whole SQL suite passes through libpq loaded this way.

## 2. The searched word highlighted on screen

When a ⌘K result is opened, the open screen highlights every occurrence of the searched words.

**Why it can be done just once:** the four readers draw text in different ways, but underneath all
of them is a `Text(AttributedString)` built in a few pieces:

| Course | Prose | Code |
|---|---|---|
| SQL, Parsers | `RichTextView` (LearnUI) | each one's `CodeBlock` |
| Rust, Go, Shell, TCP | `MarkdownText` (LearnUI) | CodeUI's `CodeBlock`; TCP's text box |

**How it works:**

- **An environment value, `searchHighlight`, in LearnUI:** the search words, already folded. The
  app puts it around `CourseWindow`, as it already does with the bookmark button.
- **A single function, in LearnCore, says where to highlight.** It takes the words and a text and
  returns where they fall in it. It uses the same rule as the search: ignoring case and accents,
  each word matching the beginning of a word in the text. It comes out of `SearchIndex.snippet`,
  which already does this for the bold in the panel's excerpt, and gets tests of its own.
- **A function in LearnUI applies the highlight** to an `AttributedString`. The pieces that build
  text call this function: `RichTextView`, `MarkdownText`, the four `CodeBlock`s and TCP's code
  box.

**Appearance:** `NSColor.findHighlightColor` background (the yellow of Find in Safari and Xcode)
with black text, in dark and light. Light text on yellow can't be read.

**What gets highlighted:**

- Included: prose, titles, lists, tables, inline `code` and code blocks. The search index includes
  the code in the blocks, and a word found there has to show up highlighted.
- Not highlighted: figures, diagrams, editors and the SQL result grid.

**How long the highlight stays:**

- It stays until you leave the screen, that is, until the course route changes, until you open
  another course or another page of the app, or until a new search.
- Going back to the screen later doesn't bring the highlight back.
- A note result highlights nothing, because the text found is in the note, not on the page.

**Anchors in the TCP readings:** today a result in section 4 of a reading opens the reading at the
top, and the highlight would be out of view.

- `ReadingView` already scrolls to a title through `readingJump`, which the table of contents uses.
- The TCP search documents now carry the section title as the anchor, as in the code courses.
- `TCPHost.open(route:anchor:)` now uses that anchor.
- A request made before the page exists waits for layout, as in CodeUI's `ChapterView`.

## 3. Section bookmarks and the bookmark in the sidebar

Today a bookmark covers the whole screen. Now a **section** of a chapter or reading can also be
bookmarked. Bookmarked screens and sections show up in each course's sidebar.

### A section's anchor

The anchor has to be the same in both languages, because `notes.json` is a single file for both.

| Course | Anchor | Example |
|---|---|---|
| SQL | the section id, which is already the same in both languages | `c20-5` |
| Parsers | the title's `id` in the chapter's HTML | what the search already uses |
| Rust, Go, Shell, TCP | the position of the `##` on the page | `s4` |

- In the code courses and in TCP, the search anchor is the title text, which changes with the
  language. So the bookmark uses the title's position on the page.
- The code courses' parity test already guarantees the same number of titles in both languages.
  The TCP readings get the same test.
- Each course translates the position into the title text to scroll to the section.

### On screen

- **On the title:** hovering over a section title shows, to its right, a button with the
  `bookmark` symbol.
  - With the section bookmarked, the button stays visible, as `bookmark.fill` in the accent color.
  - One click turns the bookmark on and off.
  - The button is also in the accessibility rotor, with the label "Bookmark Section".
- **Readers:** the title is drawn by each reader's piece:
  - SQL's `SectionTitle`;
  - the title of Parsers' `ChapterBlockView`;
  - the title of `MarkdownText`, for the code courses and TCP.

  The button is a single view in LearnUI. The bookmarks arrive through the environment, by the
  same route as the highlight.
- **⌘D still bookmarks the screen.** The toolbar button's popover gains, below the note, the list
  of the screen's bookmarked sections. Clicking one scrolls to the section.
- **A section only has a bookmark, without a note of its own.** The note still belongs to the
  screen.

### In each course's sidebar

- A row (chapter, reading, exercise, checkpoint) whose screen is bookmarked or has some bookmarked
  section shows a small `bookmark.fill`, in the secondary color. It sits to the right of the title,
  before the done mark.
- A note alone puts nothing on the row, so the sidebar doesn't fill up with symbols.
- There are four sidebars: SQL, Parsers, CodeUI (Rust, Go and Shell) and TCP. All four ask the
  environment the same question: "does this route have a bookmark?".

### On disk

A bookmarked section lives in the screen's entry, in a new field:

```json
"sql/chapter:c20": { "bookmarked": false, "sections": ["c20-5"], "text": "", … }
```

- An old `notes.json`, without the field, still reads the same.
- A screen stays in the file while it has a bookmark, a note or a bookmarked section.

### On the Bookmarks and Notes page

- Each bookmarked section is a row, under its screen, with the section title and "20. Locks" as
  the place.
- One click opens the screen already at the section.
- On right-click, "Remove Bookmark".
- The Bookmarks filter shows bookmarked screens and sections.
- The count in the app sidebar adds up both.
- **Section titles** come from the places catalog. `CoursePlace` gains the sections of each screen
  (anchor and title in the language), built with the same loaders as the search.
- An anchor the screen no longer has stays in the list with the raw id in gray, as already happens
  with an unknown screen.

## 4. Exporting bookmarks and notes

- **Where:** File ▸ "Export Bookmarks and Notes…" (⇧⌘E) and a button with `square.and.arrow.up`
  on the toolbar of the Bookmarks and Notes page. Both are disabled when there is nothing to
  export.
- **The save panel:** an `NSSavePanel` with the suggested name "Learn Things — bookmarks and notes
  2026-12-14.md".
- **Format:** a Markdown file in the app's language.
  - One `##` per course, in course order.
  - Within the course, one `###` per screen, in course order, not edit order: whoever reads the
    file wants to follow the course.
  - Under each screen come:
    - "Bookmarked", if the screen has a bookmark;
    - the bookmarked sections, as a list;
    - the note as a quote (`> `), with the text as written;
    - the date of the last edit.
  - A screen the course no longer knows appears with the raw id.
- **The piece:** `NotesExport.markdown(...)` in LearnCore, a pure function with tests:
  - the order;
  - a note with several lines and with `#` and `>` at the start of a line;
  - unknown screen;
  - both languages;
  - nothing to export.
- **Left out:** importing the file back. `notes.json` in Application Support is already the backup
  you can copy.

## Phases

Each phase ends with:

- `swift build` with no new warnings;
- the whole `swift test`;
- a check in the VM, on the screens that changed, in dark and light, at the default size and at
  the minimum, in English and Portuguese;
- commit and push to `main`.

1. **libpq with `dlopen`** (item 1).
   - The code: `LibPQ.swift`; remove `CLibPQ` and the flags from `Package.swift`; remove the
     reopen path; the new messages.
   - In the VM:
     1. Open the app on SQL with PostgreSQL installed.
     2. Quit the app, run `brew uninstall postgresql@18`, open the app and see the install banner.
     3. With the app open, run `brew install postgresql@18` and click "Try Again": the database
        has to start without reopening the app.
     4. Run a query.
     5. Leave PostgreSQL installed at the end.
   - Also: the app builds without `libpq-fe.h`, and `otool` doesn't show libpq.
2. **Search highlight and TCP anchors** (item 2).
   - The tests: the where-to-highlight function; the TCP anchors exist in the readings.
   - In the VM, a search in each of the six courses, with the highlight seen in the text, in a code
     block (SQL and Rust) and in a title. Also: the highlight disappears when switching screens,
     and a TCP result opens at the section.
3. **Section bookmarks and sidebar** (item 3).
   - The tests: `PageNotes` with sections (writing, reading an old file, screen with only a
     section); the section anchors exist in both languages in every course; the section titles in
     the catalog.
   - In the VM:
     - bookmark a section in each of the four readers;
     - switch language and see the same bookmark;
     - the symbol in the sidebar of the four sidebar types;
     - the page with the sections, open one, remove one;
     - the popover with the list of sections.
4. **Export** (item 4).
   - The `NotesExport` tests.
   - In the VM: export from the menu and from the button, and open the file to read it.
5. **Wrap-up:**
   - README in both languages: highlight, sections, export;
   - `gotchas.md` with what cost time;
   - `PLAN.md`;
   - this skill's "Out of scope" lists (`trabalho-em-andamento.md`).

## Out of scope

- **Highlighting any passage of the text**, with free selection, like a marker pen. The section is
  the smallest unit that can be bookmarked.
- **Notes per section.**
- **Importing the exported file.**
- **Exporting to PDF or JSON.**
- **Spotlight.** Turned down on December 14, 2026 (decision 3).

## Decisions

Approved as recommended on December 14, 2026, except 3: Spotlight won't be done.

1. **libpq through `dlopen` and the end of "Reopen the App"?** I recommend yes, also removing
   `CLibPQ` and the Homebrew header from the build. It leaves one file with 24 function
   declarations, in exchange for not having to reopen the app and for building on a Mac without
   PostgreSQL.
2. **Highlight:**
   - **Highlight inside code blocks too?** I recommend yes, because the search finds words inside
     them.
   - **How long does the highlight stay?** I recommend until you leave the screen.
3. **Spotlight?** I recommended building it as an option, off by default in the app menu, without
   the notes. **Turned down:** Anderson preferred not to do it.
4. **Section bookmarks:**
   - **Anchor by title position** (`s4`) in the code courses and TCP? I recommend yes, because the
     title text changes with the language.
   - **The button that appears on hovering over the title?** I recommend yes.
   - **Only a bookmark, no note per section?** I recommend only a bookmark.
5. **Sidebar:**
   - **The symbol for a bookmarked screen and for a screen with a bookmarked section?** I recommend
     yes.
   - **A symbol for a note alone?** I recommend no.
6. **Export:**
   - **In Markdown, in course order?** I recommend yes, because it can be read and pasted
     anywhere.
   - **Import?** I recommend no.
