# Learn Things

[Website](https://spider8.github.io/learn-things/) · [Português](README.pt-BR.md)

![All Courses: the courses and their progress](docs/screenshots/library.png)

A native macOS app with ten hands-on programming courses in one window. Each course pairs
reading with a lab where your code runs and gets graded by tests:

| Course | What you build or practice | Lab |
|---|---|---|
| [**Networking**](https://github.com/spider8/build-your-tcp) | a network card's driver, the packets, a TCP/IP stack and an HTTP server, piece by piece, in TypeScript | Full Path, Pocket Network, Sender, Challenges |
| [**SQL**](https://github.com/spider8/learn-sql) | SQL from the relational model to indexes, plans and concurrency, on a real PostgreSQL | runnable examples, plan and concurrency labs |
| [**Tokenizers and Parsers**](https://github.com/spider8/parsers) | a tokenizer written by hand, grammars and the main parsing techniques, from recursive descent to Earley | animated diagrams, parsing bench, scanner library |
| [**Rust**](https://github.com/spider8/learn-rust) | Rust with the compiler at your side | exercises, predictions, a Cargo playground |
| [**Go**](https://github.com/spider8/learn-go) | Go with the compiler at your side | exercises, predictions, a playground |
| [**Shell**](https://github.com/spider8/learn-shell) | shell scripts, from `printf` to functions | exercises, pipelines step by step, a playground |
| [**Database**](https://github.com/spider8/build-your-database) | a relational database, from varints to B-trees, a query planner and a write-ahead log, in TypeScript, in SQLite's file format | Pocket Database, checked with `sqlite3`, and power cuts |
| [**Editor**](https://github.com/spider8/build-your-editor) | a Vim-like text editor, from the text buffer to operators, motions and text objects, in TypeScript, checked against Vim | Pocket Editor, exportable as one HTML page |
| [**Browser**](https://github.com/spider8/build-your-browser) | a browser engine, from the HTML tokenizer to the cascade, line breaking, painting and links, in TypeScript, checked against WebKit | Pocket Browser, beside WebKit, on a bundled site |
| [**3D Projection**](https://github.com/spider8/build-your-3d-projection) | a TypeScript engine that projects points and faces into SVG | Pocket Projector, with a camera, a globe and a CPU ⇄ RAM board |

Each course has a page of its own, in its own repository, with what it covers in detail: click
its name. The text of those pages lives in [`docs/courses`](docs/courses) and is published by
`tools/landing/publish.sh`. The [website](https://spider8.github.io/learn-things/) is built from
the same text by `tools/site/site.mjs` and published by `tools/site/publish.sh`.

The first time, the app opens on **All Courses**, with each course's progress and the next item
to solve. After that it reopens where you left off: the last course you had open, on the screen
you were on, or All Courses if that is where you quit. Each card reads **Start** (opens
the course's Overview, where the first card leads to the first page you haven't read), **Continue**
(reopens the last screen of that course) or **Review** once the course is complete. Inside a
course, the course picker at the top of the sidebar switches to another course or goes back to
All Courses; in the **Course** menu, ⌃⌘0 goes back to All Courses and ⌃⌘1 to ⌃⌘9 open the first
nine courses. **Back**, at the start of the toolbar on every screen (⌃⌘←), returns to the screen before,
even in another course, and a chapter reopens where you stopped reading. Every course is in English and Brazilian Portuguese; the **Language** menu switches all
of them at once.

## Review and weak spots

![The daily review: a Rust prediction, answered with keys 1 to 4](docs/screenshots/review.png)

What you answer and solve comes back in **Review** (⌃⌘R, or the sidebar of All Courses) the next
day, then after 3, 7, 21 and 60 days, then every 120 days. A wrong answer brings an item back the
next day. SQL questions and the predictions of Rust, Go and Shell are answered right on the
review page (keys 1 to 4, Return for the next one). Exercises with a grader open in their course
in review mode: they start from the starter code in a separate draft, and your saved code stays
as it was. Solving one with hints keeps it at the same interval; seeing the solution or giving up
brings it back the next day. A day has at most 15 items, half of them exercises at most, and at
most 5 items you solved before the review existed.

**Weak spots** lists what you solved after opening the solution or hints and the answers you got
wrong, with the worst first. Each row opens the item in its course. An item leaves the list once
you get it right twice in a row in review.

## History

![History: a 15-day streak, a calendar of the year and what was studied today](docs/screenshots/history.png)

**History** (⌃⌘H, in the sidebar of All Courses) shows every day you studied: exercises solved,
questions and predictions answered, chapters read to the end and reviews. Opening a hint or the
solution doesn't count, and a chapter counts only the first time you reach its end. At the top are
your streak (days in a row, ending today or yesterday), your longest streak and the days studied,
then a calendar of as many weeks as fit, up to a year; clicking a day scrolls to it. Each row
opens the item or the chapter in its course. All Courses shows the streak in one line, with what
you did today. Resetting a course doesn't erase its history.

## Bookmarks and notes

![Bookmarks and Notes: bookmarked and annotated pages and sections from eight courses](docs/screenshots/notes.png)

Any course page (a chapter, a reading, an exercise, a checkpoint) can have a bookmark, to come back
to it, and a note, plain text of your own. The bookmark button in the course toolbar opens both;
**Bookmark This Page** (⌘D) and **Note…** (⌥⌘N) are in the **Course** menu. The note saves as you
type, and the same page shows it in both languages. **Bookmarks and Notes** (⌃⌘B, in the sidebar
of All Courses) lists them by course, newest first, with an All/Bookmarks/Notes filter; a row opens
its page, and its context menu removes the bookmark or deletes the note. Search finds your notes
too. Resetting a course keeps them.

A section of a chapter or reading can be bookmarked on its own: hover over its title and click the
bookmark that appears next to it. Bookmarked sections are listed under their page, in the note
popover and on Bookmarks and Notes, and open scrolled to the section. A page with a bookmark, on
the page or on one of its sections, shows one in the course sidebar. **File ▸ Export Bookmarks and
Notes…** (⇧⌘E, also a button on the page) saves everything to a Markdown file, course by course in
course order.

## Search

![Searching "buffer": checkpoints, exercises, readings and sections from Editor, Rust, SQL, Go and Database](docs/screenshots/search.png)

**Search…** (⌘K, in the **Course** menu) searches the ten courses at once: chapter and reading
sections, exercise and checkpoint statements, quiz questions, the Parsers glossary and library,
and the courses themselves with their labs, playgrounds and Overviews. Each word you type matches the start of a word, ignoring case and accents, and a title
counts more than the text. Your notes are searched as well. ↑ and ↓ move through the results, Return opens one at its section,
Esc closes. The page it opens highlights the words you searched for, in the text and in the code,
until you leave it. Starting with a course name or its badge (`3d`, `db`, `vi`) and a colon (`sql: skip locked`, `rust: borrow`) searches
that course only. The name shown in the app works too, in either language (`banco de dados: wal`), or its first three
letters when only one course starts with them, and symbols such as `2>&1` match exactly as typed. With the field empty, the panel shows your last five searches. Hints and
solutions are not searched.

## Explain my error

When an exercise doesn't compile or a test fails, **Explain** next to the error asks the Mac's
on-device model (Apple Intelligence, through the FoundationModels framework) to explain it in
plain words, in the app's language. It gets the statement, your code with line numbers and the
error or the failed test, never the solution or the hints, and it is told to point at the line
and the cause rather than write the fix. The answer streams into a card below the error; **Stop**
keeps what came so far, and **Explain Again** asks for another. Nothing leaves the Mac and
nothing is saved.

It is there in all ten courses: compile errors and failed tests in Rust, Go, Shell, Parsers,
Networking, Database, Editor, Browser and 3D Projection, PostgreSQL errors and wrong rows in SQL practice, and **Check** in the SQL guide. The card
closes when you run the tests again, pick another test, leave the exercise or switch languages;
editing the code, and the rerun an edit starts on its own, leave it open. On a Mac that can't
run the model (Intel, a virtual machine) the button doesn't appear. When Apple Intelligence is
off, the model is still downloading, or it doesn't speak the app's language, the card says so
and what to do.

## Vim mode

**Edit ▸ Vim Mode** (⌥⌘V) turns on Vim keys in the code editors of all ten courses. It starts off.
It has motions, operators with counts and text objects (`d2w`, `ci"`), `.`, `/` search, and visual
mode by character and by line. The caret becomes a block, a line under the code shows the mode and
the command you are typing, and line numbers count from the cursor (**Edit ▸ Relative Line
Numbers** turns that off).

`y` also copies to the Mac clipboard; `d`, `c` and `x` don't, and `"+p` or ⌘V pastes from it. Mac
shortcuts such as ⌘Z and ⌘↩ keep working. There are no macros, marks, named registers, visual
block or `:s`. **Help ▸ Vim Mode Commands** lists what there is.

## Inside the courses

**Networking.** The Full Path follows one exchange from the application down to the card's driver and
the cable, byte by byte, and the Pocket Network replays a scenario between several computers, with your
pieces or the reference ones. Six optional pieces surround the twenty-five checkpoints.

![Networking](docs/screenshots/tcp.png)

**SQL.** Every example runs on the course's own PostgreSQL. Most are rolled back at the end;
check the badge on each block to see whether its changes stay in the course database (*writes to
DB* or *script manages tx*).

![SQL](docs/screenshots/sql.png)

**Tokenizers and Parsers.** Chapters on each technique, with the grammar you are editing in the sidebar.

![Tokenizers and Parsers](docs/screenshots/parsers.png)

**Rust.** An exercise: rustc compiles your file together with the tests.

![Rust](docs/screenshots/rust.png)

**Go.** `go test` checks your file, here a thousand goroutines withdrawing from one balance.

![Go](docs/screenshots/go.png)

**Shell.** Runnable shell blocks run in a temporary folder with the course's sample files. Nothing
fences them in: a script with a full path or `..` in it reaches your own files.

![Shell](docs/screenshots/shell.png)

**Database.** The Pocket Database runs SQL on a file your pieces write, shows each page, tree,
plan and log frame, and opens the same file in `/usr/bin/sqlite3` to check it. Power Failure cuts the
power after any disk write, and the Challenges hold the whole database to a budget of pages read.

![Database](docs/screenshots/database.png)

**Editor.** The Pocket Editor runs the whole editor on your pieces, with the buffer you pick, and
shows the mode, the register, the pieces or the gap, the undo stack and each key as it arrives.

![Editor](docs/screenshots/editor.png)

**Browser.** The Pocket Browser opens the course's own site with your pieces and draws the same
page in WebKit beside it; the inspector shows the tokens, the DOM, the cascade, the boxes and the
lines of the page.

![Browser](docs/screenshots/browser.png)

**3D Projection.** The Overview maps the 13 pieces and leads to the guided path, where you mark a point and
follow the math one step per piece. In the camera step, open **From map to globe**. In the **Pocket
Projector**, drag to orbit, select a vertex or face and export the frame as SVG.

![3D Projection](docs/screenshots/projection.png)

## Download

The app is on the [latest release](https://github.com/spider8/learn-things/releases/latest), as a zip for macOS 26
or later on Apple silicon. Move **Learn Things** to Applications and open it. It is signed but not
notarized by Apple, so the first time macOS says it could not verify the app: click **Done**, open
**System Settings › Privacy & Security**, and click **Open Anyway** under Security. macOS asks for
an administrator's name and password once. Or, before the first launch:

```bash
xattr -dr com.apple.quarantine "/Applications/Learn Things.app"
```

What changed in each version is in the [changelog](CHANGELOG.md).

## Requirements

- macOS 26 or later, Apple silicon
- To build it: Swift 6.2 (Xcode 26 or the matching command line tools)
- Per course, checked when you open it, with the install command on screen:
  - SQL: PostgreSQL 18 from Homebrew (`brew install postgresql@18`)
  - Rust: `rustc` and `cargo` ([rustup](https://rustup.rs))
  - Go: Go 1.25 or later (`brew install go`)
  - Networking, Parsers, Shell, Database, Editor, Browser and 3D Projection use what ships with macOS
- Explain my error: Apple Intelligence turned on, on a Mac that supports it

The app starts without any of them; only the course that needs one asks for it.

## Build and run

```bash
./build.sh run
```

That builds a release `build/Learn Things.app` and opens it. Useful arguments, for checking a
screen without clicking through:

```bash
./build.sh run -route library
./build.sh run -route projection/welcome
./build.sh run -route projection/guide
./build.sh run -route projection/pocket
./build.sh run -route review
./build.sh run -route history
./build.sh run -route notes
./build.sh run -route rust/chapter:ownership -appearance light
./build.sh run -route sql/exercise:estoque-baixo -test solution
./build.sh run -lang pt -window 1100x680
./build.sh run -search "skip locked"
```

`-route` takes `library`, `review`, `weak` (weak spots), `history`, `notes`, or a course (`tcp`, `sql`, `parsers`,
`rust`, `go`, `shell`, `database`, `editor`, `browser`, `projection`) and, after a slash, that course's own route. `-anchor` scrolls the chapter
opened by `-route` to a section. `-test` runs an exercise with its solution or starter code without
touching your progress. `-view` opens a lab on one of its views: `tree`, `wal` or `sqlite` in the Pocket
Database, an inspector tab in the Pocket Browser, a step from 1 to 13 of the 3D Projection guided path, `stages` in a Shell chapter, for its longest pipeline. `-search` opens with the search panel showing those results. `-explain`
stands in for the on-device model: `fake` streams a canned answer, and `off`, `not-ready`,
`language`, `ineligible` and `error` show each state where it can't answer.

## Tests

```bash
swift test
```

Several minutes, most of it the SQL course starting its own PostgreSQL and the Rust, Go and
Shell courses compiling every reference solution and wrong answer.

## Progress

Progress lives in `~/Library/Application Support/LearnThings/<course>/`, one file per language
(`progress-en.json` and `progresso.json`). Code stays in the language it was written in; solved
items, hints and read chapters count in both. SQL keeps a single `progresso.json` for both
languages, next to its PostgreSQL data in `sql/pgdata`. What review and weak spots know (hints,
solutions, misses, and each item's interval) lives in `LearnThings/study-log.json`, one level up; the
first time, it is filled from the progress you already had. The history is `LearnThings/history.json`,
one record per day; it starts with the dates the study log already had. Bookmarks and notes are
`LearnThings/notes.json`, one file for both languages.
The first time Learn Things opens, it copies the progress of the old standalone apps, if there
is any. It copies and never moves: the old apps keep working with what they had.

## Layout

```
Sources/
  LearnCore/    languages, courses, resources, progress import, the study log and review schedule, the history, notes, the search index
  LearnUI/      the course contract, the course picker, shared menus, colors, text scale, what the figures share
  LearnThings/  the app: window, All Courses, review, weak spots, history, bookmarks and notes, search, menus, language
  <X>Core/      each course's engine, without UI (TCPCore, SQLCore, ParsersCore, DatabaseCore, EditorCore, BrowserCore, ProjectionCore)
  <X>UI/        each course's screens (TCPUI, SQLUI, ParsersUI, DatabaseUI, EditorUI, BrowserUI, ProjectionUI)
  PieceCore/, PieceUI/   what Networking, Database, Editor, Browser and 3D Projection share: pieces of TypeScript run against tests, checkpoints, readings
  CodeCore/     the programming courses' shared model and process runner; each language is an engine
  RustCore/, GoCore/, ShellCore/   what is each language's own: format, examples, errors, toolchain, runner
  CodeUI/       the programming courses' shared screens, editor and theme
  RustUI/, GoUI/, ShellUI/   each course's texts (a CourseSpec) and its Playground
Resources/<course>/   course content, in en/ and pt/
tools/<course>/       content tooling (translation checks, generators)
docs/gotchas/         per-course lessons: what cost time and the rule that avoids it
docs/courses/<course>/   each course's own page (en and pt), published to its repository by tools/landing
tools/site/           the website (GitHub Pages, gh-pages branch), from docs/courses and this README
```

## License

MIT. See [LICENSE](LICENSE).
