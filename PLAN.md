# Learn Things: the merge plan

A native macOS app that brings together the six courses that today are separate apps (TCP from
scratch, SQL in depth, Parsers, Learn Rust, Learn Go, Learn Shell) into a single app: one window,
one course switcher, one language, shared menus and everyone's progress on one screen. **Each course
keeps the best it has**: where its mechanics call for a different screen and that gives a better
experience (TCP's pocket network and checkpoints, SQL's examples that run on the database, Parsers'
animated diagrams and workbench, Rust's prediction and Playground with Cargo), its screen stays.
What the courses do the same way becomes a single piece.

The merge ended at step 12. Today the app has ten courses; the steps after it cover the features
and courses that came later.

Decided with Anderson on December 13, 2026:

- **Name** Learn Things, folder `~/Learn/learn-things`, bundle `local.learn.learn-things`.
- **Monorepo.** The code of the six apps is copied here; the six repositories stay frozen as they
  are. Work continues only here.
- **Unify what is the same, keep the best of each course in the rest.** The first request was full
  unification; the same day Anderson adjusted it: a course with its own mechanics that gives a
  better UX keeps its interface.
- **Same window.** A welcome screen with all courses; a switcher at the top of the sidebar changes
  course without opening another window.
- **Out of this step:** spaced review, daily queue, cards. No new functionality beyond what the
  merge requires.

## Modules

```
LearnCore        no UI: language, courses (CourseID), command-line options
                 (LaunchOptions), resources and progress on disk, JSONValue, watchdog, rich text
                 of the guides, memory drawing, highlight types, the editing style of each
                 language, TypeScript highlighting and the Vim mode engine (LearnCore/Vim)
<X>Core          each course's engine, no UI, almost as it was in its app
                 (TCPCore, SQLCore, ParsersCore, DatabaseCore, EditorCore, BrowserCore,
                 ProjectionCore)
CodeCore         the model of the programming courses (course, chapter, exercise, prediction,
                 tests, diagnostic, run), the ProcessRunner and the engine protocols
                 (CodeLanguage, CodeToolchain, CodeRunner)
PieceCore        the mechanics of the piece courses (TCP, Database, Text Editor, Browser and
                 3D Projection): checkpoint and checkpoint book, reading, the runner of the
                 TypeScript tests with the reference in the shadow (PieceRunner and the harness in
                 shared/js), the error report, the progress file format and the last version of
                 each piece that passed all tests, which is what the labs run under "My pieces"
RustCore, GoCore, ShellCore   only each one's language: format, highlighting, examples,
                 glossary, the tool and who compiles, runs and tests (and Cargo, the pipeline)
LearnUI          the course contract (CourseHost), the course switcher, the menus a course
                 provides (MenuContent), the order of a course's pages (CourseSteps), what the
                 figures share, adaptive colors,
                 panel glass, text scale, the keys of the shared settings (SettingsKey),
                 rows, label and progress footer of the sidebar, the base theme (colors, radii and
                 types equal in all courses, the code colors, card, label, action bar,
                 shortcut), the code editor (each course provides the language and the palette,
                 made from its theme), the guides' text (MarkdownText of TCP and of the
                 programming ones, RichTextView of the HTML of SQL and Parsers; each course
                 provides the code block and, for HTML, its RichTextStyle), and the keys and
                 status bar of Vim mode (VimController, VimStatusBar)
<X>UI            each course's screens, as they were (TCPUI, SQLUI, ParsersUI), and what the
                 course theme has of its own (DatabaseUI: the Pocket Database, the page map and
                 the tree; EditorUI: the Pocket Editor in a WKWebView and the gap buffer and piece
                 table figures; BrowserUI: the Pocket Browser, with the student's engine and
                 WebKit side by side, and the inspector; ProjectionUI: the Pocket Projector, with
                 the spinning plate and the map that turns into a globe)
CodeUI           the shared screens of the programming courses: chapter, exercise, prediction,
                 test panel, what their theme has of its own, sidebar, Overview,
                 single-file Playground
PieceUI          the shared screens of the piece courses: checkpoint (editor, tests, panel),
                 reading and its panel, the Checkpoint menu, progress; the course provides the
                 PieceCourse (parts, texts, extra action, the drawing above the steps); and what
                 the overview of the two has in common (shortcut card, header, status badge)
RustUI, GoUI, ShellUI   only each course's CourseSpec (the texts where it differs) and its
                 Playground (Rust's, with several files and Cargo, is its own)
LearnThings      the app: window, welcome screen with all courses, shared menus, language, routes,
                 the command line (read once) and the common environment of the courses
```

**TCP, SQL and Parsers** keep their own chapter, exercise and lab screens, and their own menus
(Network in TCP; Navigate in Parsers; Navigate and Database in SQL).

**Rust, Go and Shell** have been a single family since step 8: the screens are in `CodeUI`, and each
course declares a `CourseSpec` and its Playground. Where the three versions diverged, the best of
each stayed; the step's commits say which and why. The code editor and the base theme are one and
the same for the six courses, in `LearnUI`; each course extends the `Theme` with what is its own
(the accent color, the rail, the screen titles) and only where the value differs.

What more than one course reads from disk is in `Resources/shared/js`: sucrase, which strips the
types from TypeScript in Parsers and in the piece courses, and `harness.ts`, which runs the piece
tests.

## The contract of a course

Each `<X>UI` hands the app a `CourseEntry`: how to open the course (a `CourseHost`) and how to
summarize its progress for the welcome screen without opening it. The `CourseHost` draws the whole
course split view, changes the language, opens the confirmation to reset progress, provides the
items of the Help menu, writes at once the progress that is waiting on the delay (`saveProgress`,
which the app calls before counting the summaries and before quitting) and closes what it needs to
before the app quits (`prepareToQuit`: SQL's PostgreSQL; in the other courses, nothing). The course
provides the menu of the open screen (`screenMenu`) and its own menus (`courseMenus`), and the app
puts them in the menu bar, without depending on focus. `path` gives the readings and exercises in
sidebar order: ⌘[ and ⌘] go to the neighboring page in every course, and outside that path only SQL
and Parsers go back and forward in history (`stepsThroughHistory`).

The app reads the command line once, into `LaunchOptions`, and opens each course with
`open(language, screen, launch)`: the screen is what `-route` asked of that course, without the
prefix, and `launch` carries the rest (`-test`, `-anchor`, `-scenario`, `-step`, `-toolchain`,
`-shellcheck`). `-lang`, `-appearance` and `-window` stay with the app. No course reads arguments
from `UserDefaults`.

The language has a single source, the app's `Library`. It puts it in the environment
(`\.appLanguage` and `\.locale`) at the root of the window and passes it to each open course
(`setLanguage`), which keeps it in its model. Text scale also enters once, at the root of the open
course; all ten courses follow it, and `scalesText` is only false on the screen of a course that did
not open. `AppLanguage.current` mirrors the app's language only for SQLCore, which builds PostgreSQL
messages where nobody passes it the language. The settings of all courses stored in `UserDefaults`
(`textScale`, `showInspector`) have their key in `SettingsKey`, with the names from the standalone
apps; those of a single course (TCP's `checkpointPanel`, Parsers' `grammarView`) stay in its screen.

For review and weak spots (`docs/spaced-review.md`), the `CourseEntry` also provides, without
opening the course, what the old progress already knew (`seed`), the catalog of items with title,
place and form of review (`items`) and, in courses with questions or predictions, a `ReviewDeck`
that draws the card. The course tells the diary (`CourseStudy`) when an item is solved, gotten
wrong, or solved with hints or the solution. The `CourseHost` shows an item by id (`reveal(item:)`)
and opens an exercise to redo in review mode (`review(item:run:)`), without touching progress.

For global search (`docs/global-search.md`), the `CourseEntry` provides the course's documents in
a language (`search`), read from the resources without opening the course: sections, statements and
questions, never hints or solutions. The `CourseHost` opens a result at its route and section
(`open(route:anchor:)`).

## Progress

Each course keeps its own progress format, now in
`~/Library/Application Support/LearnThings/<course>/`. When the app opens, for each course that has
no `.json` in that folder yet, the `.json` files of the old app (`TCPdoZero`, `SQLaFundo`,
`Parsers`, `LearnRust`, `LearnGo`, `LearnShell`) are **copied**, never moved: the old apps keep
working with what they had. SQL's database (`pgdata`) is not copied; the course creates its own on
first opening, as the old app did.

## Dependencies per course

The app always opens. Each course checks what it needs when it is opened and shows what is missing
with the install command: Rust (`rustc`), Go (`go` 1.25+), SQL (PostgreSQL 18 from Homebrew). The
others use what comes with macOS: Database checks the file with `/usr/bin/sqlite3`, and Browser and
Text Editor use WebKit. `libpq` is opened with `dlopen` when the SQL server starts: the app compiles
and opens without PostgreSQL, and whatever is installed while it is open already works.

## Steps

1. Done: package, `LearnCore`, `LearnUI` and the app frame with the course contract.
2. Done: Learn Rust, Learn Go and Learn Shell as courses (three modules until step 8).
3. Done: Parsers, with its screens.
4. Done: TCP from scratch, with its screens.
5. Done: SQL in depth, with its screens.
6. Done: welcome screen, course switching, progress import, menus and routes.
7. Done: build, all tests, the seven screens in light and dark, at the default and minimum sizes,
   in English and in Portuguese, and the first opening in the VM without `libpq` and without Go.
8. Done: `CodeCore` and `CodeUI`, joining Rust, Go and Shell into a single family, with the best of
   the three: one `ProcessRunner`, the shared model with each language as an engine, the shared
   screens and a single-file Playground for Go and Shell. The sidebar scrolls to the open item and
   Test no longer goes to the overflow menu in a narrow window.
9. Done: the first cleanup after the review of December 13, 2026. The courses are now called just
   TCP, SQL, Parsers, Rust, Go and Shell. Each course's Overview reads title and subtitle from the
   `CourseID` and no longer has the language picker of the standalone apps. The texts that said "of
   the app" where they meant "of the course" were fixed, as was the data path in chapter 22 of SQL.
   All progress is written by `ProgressFile`, which writes when the app quits and sets an unreadable
   file aside. The SQL tests use a server of their own, and the SQL tools run again.
10. Done: the common kit. The TCP and Parsers content tools run again over `Resources/`, and the
    inherited `docs/gotchas/*.md` became per-course gotchas. A code editor, a base theme, the
    guides' text (Markdown and HTML), navigation history, the sidebar footer, TypeScript
    highlighting and `sucrase.js` now exist only once. The command line is read once by the app and
    handed to the courses; language and text scale enter the environment once. In the same pass:
    the welcome screen summaries come off the main thread and read only what the card shows; a
    course with missing content opens an error screen instead of bringing the app down; stopping
    PostgreSQL no longer freezes the window; the errors of the Rust examples point at the right
    line; the Parsers demos keep the result, have an input limit and a time limit; the parity,
    leftover and content tests of Rust, Go and Shell exist once (`CodeCoursesTests`).
11. Done: SQL and Parsers follow the text size (⌘+, ⌘−, ⌘0) like the other courses; the Parsers
    demos and diagrams and the SQL labs stay at the size they were drawn at. Pending progress is
    written before counting the welcome screen summaries.
12. Done: the names left over from the standalone apps and the content that was in Swift. Each
    course's model is called `CourseModel` (it was `AppModel` in TCP, SQL, Parsers and `CodeUI`).
    Each course's opening screen is the Overview in the code too: `Route.overview`, `OverviewView`,
    `OverviewInspector` (they were `welcome`/`Welcome…`); the `"welcome"` key stayed, because it is
    stored in progress and it is the `-route` one. The comments that said "the app" meaning the
    course, and the old Go notice, now speak of the course. Kept on purpose: the standalone apps'
    folders in `CourseID.legacySupportFolder` (the import reads from them), the `UserDefaults` keys,
    the progress files, each course's `ContentView` (generic SwiftUI name, without "app") and the
    `app` variable that holds the `CourseModel` in the screens (some 2000 uses).
    The content moved from Swift to `Resources/<course>/<language>/`: the Rust Playground projects
    (`playground/`, one folder per project with the real files; the first is the code the
    Playground opens with), the Rust, Go and Shell error glossaries (`glossary.json`; the patterns
    and the order stay in Swift), the Go and Shell Playground examples (`playground/`), the scripts
    and free mode of the SQL concurrency lab (`concurrency.json`, the English generated by
    `tools/sql/i18n.mjs`), the challenges and the texts of TCP's scenarios, stack map and panels
    (`challenges.json`, `scenarios.json`, `screens.json`, and `role` and `chapter` in each
    `checkpoint.json`), and the Scanner Library page, the grammar classes, the choice of technique
    and the recovery strategies of Parsers (`library-page.json` and `demos.json`, written by hand;
    `library.json` is still generated). Each change was proven byte for byte equal to the old Swift
    by a temporary test. What is built from a state (plan reading, grading, Pratt traces, network
    events), the `CourseSpec` and the captions of Parsers' interactive diagrams stay in Swift.
    Reading these files in the programming courses happens in one place, in `CodeCore`: the
    glossary (`GlossaryEntry.load`; `MessageGlossary` picks the explanation by the message text in
    Go and Shell, with the excerpts each course provides) and the Go and Shell Playground examples
    (`PlaygroundSamples`).
13. Done: the study diary, weak spots and the daily review (the spec is in
    `docs/spaced-review.md`). `LearnCore` has the diary (`StudyLog`, in `study-log.json`), the
    ladder and the queue (`StudySchedule`, pure functions with tests) and the weak spots; the app
    has the Review page (⌃⌘R, `-route review`) and Weak Spots (`-route weak`) and their sections in
    All Courses.
14. Done: global search (the spec is in `docs/global-search.md`). `LearnCore` has the index
    (`SearchIndex`, with the vocabulary in order and tests of matching, ordering, filtering and
    excerpt) and the plain text of Markdown (`SearchText`); each course core builds its own
    documents, with tests that the anchors exist and that hints and solutions do not leak. The app
    has the panel (⌘K, `-search`), with the last five searches and the `curso:` filter.
15. Done: streak and history (the spec is in `docs/streak-history.md`). `LearnCore` has the history
    (`StudyHistory`, in `history.json`, which the diary feeds), the streak math (`StudyStreak`) and
    the assembly of the days (`HistoryTimeline`), with tests. The contract gained
    `CourseEntry.places`, each course's screens by route, with a test that every route opens
    (`CoursePlacesTests`), and `CourseStudy.read`, which the courses call on reaching the end of a
    chapter. The app has the History page (⌃⌘H, `-route history`) and the streak line in All
    Courses.
16. Done: bookmarks and notes (the spec is in `docs/notes-bookmarks.md`). `LearnCore` has
    `PageNotes`, in `notes.json`, with tests, and `SearchIndex.merge`, which adds the notes to the
    course results. The contract gained `CourseHost.location`, the route of the open screen. The app
    puts the bookmark button in each course's toolbar, with the note popover, the ⌘D and ⌥⌘N
    commands, and the Bookmarks and Notes page (⌃⌘B, `-route notes`).
17. Done: Explain my error (the spec is in `docs/explain-my-error.md`). `LearnCore` has
    `ErrorReport`, `ExplainPrompt` and the `ErrorExplainer`, which talks to the Mac's model through
    FoundationModels (or with the `-explain` script), with tests of the request, the availability
    and the flow. `LearnUI` has the `ExplainButton` and the `ExplanationCard`. Each core converts
    its failures into an `ErrorReport` (`CodeCore`, `SQLCore`, `ParsersCore`, `TCPCore`), and the
    button is on the compile errors and failed tests of the six courses and on Check in the SQL
    guide.
18. Done: the seventh course, Database (the spec is in `docs/database-from-scratch.md`). The
    student writes in TypeScript the pieces of a relational database that writes in the SQLite file
    format: varint, record, page and pager (part 1), cursor, insert, delete and index (part 2), with
    six readings. The Pocket Database runs SQL on the student's pieces or the reference ones, shows
    the page map, each page in bytes and each tree, steps back through what the last command
    touched, and checks the file with `/usr/bin/sqlite3`. The mechanics are TCP's: `PieceCore` and
    `PieceUI` gained what the two overviews have in common.
19. Done: the eighth course, Text Editor (the spec is in `docs/editor-vim.md`), a Vim-like editor
    starting from the text buffer: four parts, 16 pieces and 8 readings. The Pocket Editor runs in a
    `WKWebView` with the student's pieces or the reference ones, and real Vim is the judge of the
    pieces (`tools/editor/conform.mjs`).
20. Done: the ninth course, Browser (the spec is in `docs/browser-from-scratch.md`), a rendering
    engine with no network and no JavaScript: four parts and 12 pieces, from the HTML tokenizer to
    the CSS cascade, to the boxes, the lines, the painting and the clicks. WebKit is the judge, in
    the recorded test cases (with those of html5lib-tests and WPT) and live in the Pocket Browser,
    which shows both pages side by side on a site that ships with the app and marks each difference.
21. Done: the whole Database. Part 3 (the query: catalog, operators, joins and planner), part 4 (the
    crash: write-ahead log, recovery, checkpoints and snapshots) and part 5 (closer to SQLite: type
    affinity, `ALTER TABLE` and the shared `-shm` index) took the course to 19 pieces and 13
    readings. New labs: Power Failure, Challenges and Two Processes, in which this database and
    `/usr/bin/sqlite3` open the same file. The part 5 specs are in
    `docs/database-from-scratch-{types,alter,processes}.md`.
22. Done: "My pieces" now runs, in every piece lab, the last version of each piece that passed all
    tests, not the editor code. Touching a piece no longer breaks the lab halfway.
23. Done: the tenth course, 3D Projection (the spec is in `docs/3d-projection.md`), an engine in
    TypeScript that takes 3D points to SVG: 13 pieces, from the drawing plane to the isometric view,
    to boxes with hidden faces and light, and to the camera with perspective and clipping. Each
    step starts with a bet on what the drawing will do. The Pocket Projector spins the plate, shows
    the vertex and face numbers, exports the frame as SVG and, from the camera, goes from the map to
    the globe.
24. Done: Vim mode in every code editor (the spec is in `docs/vim-mode.md`), ported from Rede Lab
    with no new commands and off by default (⌥⌘V). Before it, each editor got its own undo history.
25. Done: versions and publishing. The app follows SemVer, with `CHANGELOG.md` in the Keep a
    Changelog format, and each version goes out on GitHub Releases as a zip (0.1.0 to 0.8.0, from
    December 20 to 31, 2026). Each course has a page (`docs/courses`, published in its repository by
    `tools/landing`), and the site on GitHub Pages is built from them and the README (`tools/site`).
26. Done: the full review of the ten courses (the summary is in `docs/review-2026-12.md`). Every
    claim in the texts and every exercise was checked, the still drawings became figures you can
    move, grading now rejects the most common mistakes and accepts more correct answers, and the
    whole app was used the way a student would use it. 3D Projection got the Overview of the other
    piece courses; TCP got the persistent connection and three optional pieces.
27. Done: TCP became Networking (the spec is in `docs/networking.md`), merged with the Rede Lab
    prototype: the driver of a simulated card, the protocols in bytes and the Full Path, under the
    stack and the HTTP server the course already had. No Linux and no virtual machine in this version.
