# Changelog

What changed in each version of Learn Things. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org): while the app is on 0.x, the middle number goes up for new
features and the last one for fixes.

## [Unreleased]

### Fixed

- Rust: the Tokio example names both errors the compiler gives without the dependency. E0752, about the
  `async` main, was missing.
- VoiceOver: ⌘K gets the keyboard. Before, what was typed went into the editor underneath, and Return
  and Esc did nothing. ↑ and ↓ now say the row they reach.
- VoiceOver: the result of the tests is spoken in Tokenizers and Parsers and in SQL too, as soon as it
  arrives.
- VoiceOver: whether an answer was right is spoken too, in the predictions, in the SQL questions and
  exercises, in the day's review and in the challenges.
- VoiceOver: section, chapter and screen titles are headings in every course, so VO-⌘H goes through them.
- VoiceOver: a passed test, a read chapter or a ✓ in a figure is no longer announced as "selected", and
  the progress bars no longer say a percentage without saying of what.

## [0.8.0] - 2026-12-31

### Added

- Networking: the course now starts at the network card. Three new parts with 16 pieces, 6 chapters and 7
  figures: Bits and Bytes (optional), The Card and the Driver, and Protocols in Bytes, which goes from the
  checksum to Ethernet, ARP, IPv4, ping, UDP, DNS and the TCP segment.
- Networking: Full Path, a lab that follows one exchange from the application to the cable, on a simulated
  card, with the two rings, the interrupts and every byte of the frame. Six scenarios and four faults, on
  the reference pieces or on yours.
- Tokenizers and Parsers: four chapters on the way from text to tokens (the tokenizer by hand,
  positions and comments, strings and escapes, tokens and context), with five figures: the loop, the
  line table, escapes, recovery and the stack of modes.
- Tokenizers and Parsers: *Your tokenizer*, a module of eight exercises with 337 tests. It starts with
  tokens that know their position and ends with a parser that reads them, going through operators,
  comments, strings, errors, indentation and strings with code inside.

### Changed

- The TCP course is now called Networking (Redes, in Portuguese). Its progress, bookmarks and notes stay
  where they were. The checksum moved from the optional pieces to Protocols in Bytes, and the course now
  counts 25 pieces.
- The Parsers course is now called Tokenizers and Parsers, and its first chapters are grouped as *From
  text to tokens* and *From tokens to tree*. Your progress, notes and bookmarks stay where they were.
- The code of every course has English names in both languages. The Portuguese courses had variables,
  functions, files, tables and columns named in Portuguese; their text, comments and data stay in
  Portuguese.
- SQL: the sample database is `store` (it was `loja`), with tables such as `orders` and `customers`. The
  app builds it again the first time you open the course, and what you had written in the old one goes
  back to the original.
- The answers you had saved get the new names when you open a course, once. The file as it was stays
  beside it, in `progresso.before-english-names.json`.
- The repository's documents are in English, with English file names. The app and the course pages
  keep their two languages.

## [0.7.0] - 2026-12-31

### Added

- All ten courses: about 450 figures you step through or change by hand, inside the chapters, where
  there were still drawings or only text. Move a value and see its owner change in Rust, send into a
  full channel in Go, follow `2>&1` through the descriptor table, split a leaf of a B+tree, order the
  columns of an index, make margins collapse, lose any block of a TCP window.
- 25 new chapters. TCP: congestion control, the way to the internet, caching and cookies, and TLS.
  Parsers: the lexer and how an LR table is built. Rust: traits in practice and `unsafe`. Go: reading
  and writing, concurrency, iterators and the runtime. Shell: processes. Database: pages in memory and
  what a transaction is. Editor: trees of pieces, the screen, and walking the text. Browser: the
  tokenizer, the style sheet, what a change costs, and addresses. 3D Projection: rotation, the depth
  buffer, and the fourth coordinate.
- 108 new exercises: 39 in Go, 21 in SQL, 21 in Shell, 20 in Rust, and 7 in Parsers, on tables and
  automata.
- TCP: a seventh HTTP piece, for several requests on one connection, and three optional pieces outside
  the progress: the checksum, the measured RTO, and congestion control. The Bottleneck scenario of the
  Pocket Network shows what the last one changes.
- Database: two challenges, an answer that comes from the index alone and a range where the index loses.
  The Pocket Database shows how long a command has been running and has a *Stop* button (⌘.).
- Editor: the final challenge went from six to ten steps.
- 3D Projection: an Overview like the other courses', with the map of your pieces. The guided path is
  one click away.
- Rust and Go: more compiler errors explained in plain words, 75 in Rust (there were 31) and 108 in Go
  (there were 51).
- Search finds the courses themselves, their labs, playgrounds and Overviews, and three letters of a
  course's name are enough to search only that course.

### Changed

- All ten courses: the theory was rewritten where it gave a rule without the reason, and its facts were
  checked against the real tools: the compilers, PostgreSQL, SQLite, Vim, WebKit, and the shell.
- The first card of an Overview, *Start*, now opens the first chapter you haven't read, and not the
  first exercise. In the courses where you build pieces, *Go straight to the piece* is the second card.
- ⌘[ and ⌘] go to the previous and the next page in sidebar order, chapters included, in every course.
  In SQL and Parsers they still go back and forward on the other screens, but the Back and Forward items
  of the Navigate menu no longer have a shortcut; ⌃⌘← goes back from anywhere.
- All ten courses: stricter tests again, with cases for the most common wrong answers, and many right
  answers that were refused are now accepted. An exercise you had already solved may fail if you run its
  tests again; it stays solved in your progress.
- SQL: the store database goes back to its original state the first time you open the course in this
  version. What you had written in it is lost; your answers and your progress stay.
- SQL: `BEGIN`, `COMMIT`, `ROLLBACK`, savepoints and isolation levels in your script count, where they
  used to be ignored. A script that can't be undone, such as one with `VACUUM`, runs on a copy of the
  store.
- Changing the text size, the width of the window or the language, and opening or closing the sidebar or
  the panel, keeps the line you were reading. Changing the language also keeps the option you marked, the
  figures and the labs as they were.
- Rust, Go and Shell: the Playground's code follows the app's language while you haven't changed the
  other language's copy, and in Rust the file tabs scroll in a narrow window.
- The window stays the way you left it. The divider between the editor and the results, the width of the panel
  and the open groups of the sidebar no longer go back to the default when you change course or exercise, and
  the divider and the panel come back as they were when you open the app again. A double-click on the divider
  takes it back.
- A long title gets shorter before a button of the toolbar goes into the overflow menu.
- *Reset Progress…* is on the right-click menu of the progress at the foot of the sidebar in every course,
  not only in Parsers.
- SQL: coming back from another course no longer waits for the server to start again.
- The labs say when your pieces are saved in the other language.
- Figures shrink to fit a narrow window with large text. For VoiceOver, each one describes itself in a
  sentence, and every control has a name.
- Numbers use the separators of the app's language: 16,383 in English and 16.383 in Portuguese.

### Fixed

- The app closed when the Pocket Browser opened with the text at 150%, and it could close in Parsers
  when the language changed.
- The app could close when you changed course again before the window had finished changing to the
  previous one.
- In the code editor, one ⌘Z undid everything typed since the file was opened. It now goes back one step at
  a time: a new line, a pause, moving the cursor, deleting, and running each start a new step.
- SQL: `COPY … TO STDOUT` locked the course database until the app was reopened. Its lines are shown
  now, and *Cancel Running Query* always works.
- SQL: a command such as `DROP DATABASE postgres`, or a setting PostgreSQL can't start with, locked the
  course for good. The app now repairs its own server when the course opens, and *Reset the loja Database…*
  works even while PostgreSQL doesn't start.
- SQL: the Concurrency scenarios keep the current step in view.
- SQL: labels, messages and code comments that were still in Portuguese in the English course.
- SQL: two exercises refused the official solution on some Macs, and constraints were compared as text,
  so an equivalent `CHECK` failed.
- Parsers: some exercises said *Solved* to parsers with mistakes, such as one that computed `8/4/2` wrong.
- TCP: the challenges counted a retransmission once per link it crossed.
- Editor: a `.` that failed in the Pocket Editor typed the rest of the change as commands.
- Editor: the official gap buffer erased text when the gap was full and you typed somewhere else, also in the
  Pocket Editor.
- Editor: the Pocket Editor could open with its text scrolled out of sight, and its panel showed the answer to
  the second step of the final challenge.
- With the text at its largest in the smallest window, the previous-chapter card cut its label, a long
  title and the notes of a folder tree broke in the middle of a word, and the stack and heap drawings of
  Rust and Go showed only the stack.
- Browser and Editor: a loop without an end in one of your pieces no longer freezes the lab.
- In the code editor, a long line of nested code broke in the middle of a word at 150%. It now breaks at a
  space or a symbol, and deep indentation shrinks so the code keeps its room.
- 3D Projection: a correct piece was called wrong because of the last decimal of a tie in depth.
- Wrong statements in the chapters, among them when a `LEFT JOIN` becomes an anti-join, what a reader of
  the write-ahead log can see, `abs` of the smallest `i32`, and what Go says about `if x = 2`.
- Shell: the guide promised that `rm` in the Playground could not reach your files. It can, with a full
  path or `..`, and the guide says so.
- Short pieces of code in a sentence could break between a symbol and what it belongs to, as in `n=$(ls)`.
- SQL: a chapter reopened in the middle showed another part of itself for a moment, and could jump when an example
  above it finished running.
- Numbered lists in the SQL and Parsers chapters were shown with bullets.
- Figures where you type answer for all the text in the field, and the field says how much it takes. In
  Parsers, the GLR figure read seven tokens of `1+2+3+4+` and called it accepted, and the LL(1) and LR
  tables took a typed `$` for the end of the input.
- The note under a figure could be false at the end of a slider or after a few clicks. In TCP, one damaged
  bit of the checksum hid the next mistakes; in Parsers, *Build it* called a state new when it was already
  in the drawing; in 3D Projection, two cameras half a turn away were said to see the same.
- The Exercise menu and the page shortcuts followed the window in front and went gray or opened the
  neighbor of another page.
- Several hundred smaller problems found by going through the app screen by screen, as a student would.

## [0.6.0] - 2026-12-23

### Added

- **Back** on every screen, also from one course to another, and chapters reopen where you stopped
  reading.
- Rust, Go, Shell: a running program can be stopped, and an exercise with a `main` opens in the
  Playground.
- SQL: previous and next exercise arrows in the toolbar (⌘[ and ⌘]), a plan for INSERT, UPDATE and
  DELETE, and an opening paragraph in the 12 chapters that had none.

### Changed

- All ten courses: one layout for exercises. The toolbar has the section and the title, and the prompt
  and the hints are in the panel on the right, with a banner on top while it is closed. In SQL they
  used to be in the middle of the screen.
- All ten courses: solved items, hints and read chapters count in both languages. Progress you already
  had in each language is added up.
- All ten courses: stricter tests where an answer could pass with the mistake the exercise warns about,
  and right answers that were refused are now accepted. An exercise you had already passed may fail if
  you run its tests again.
- A chapter counts as read only at its end, loading the solution asks first, and *Solved* no longer
  describes code that has not been tested.
- Rust and Go: a failed test shows the test's code.
- 3D Projection: 19 new interactive drawings replace the lists of calls and results in the chapters.
  Turn a direction around the circle, drag two points and read the vector, raise a box, tilt a light,
  move the camera, clip a triangle, and turn the globe until two places share a pixel.
- TCP, Database, Browser, Text editor and 3D Projection: code in chapters and statements is now colored
  and centered in its box.
- Parsers: the sidebar counts exercises instead of showing a percentage.

### Fixed

- Rust, Go and Shell: *Open in Playground* asks before it replaces your code.
- Editor: the Pocket Editor keeps its text, undo and registers when you leave the screen.
- Parsers: a `<` in the Pratt demo no longer freezes the app.
- Database: the Pocket Database refuses column constraints it does not enforce, which left a file that
  SQLite called malformed.
- SQL: *Roll back* in the query editor holds even when the script has a COMMIT.
- Vim mode: `.` and counts no longer paste pieces of the file after you move the caret while
  inserting. Counts now work on `ge`, on paragraphs, words and brackets (`d2ap`, `d3aw`, `d2i(`) and as a
  percentage (`50%`), checked against Vim with thousands of random commands.
- Browser: picking a difference from WebKit keeps the list of differences in view.
- Several hundred smaller problems found by going through every screen and exercise of the app.

## [0.5.0] - 2026-12-22

### Changed

- Editor: the chapters and the command reader's statement now explain with drawings instead of text
  diagrams. You can type into a gap buffer, watch a piece table being cut, follow a command through
  the pieces, and see the text before and after each of Vim's exceptions.
- TCP, Database, Browser and 3D Projection: every text diagram in the chapters and checkpoints is now
  a drawing. Turn the bits of a byte on and off, insert rows into a page, follow a search down a
  B-tree, step through a query plan, see where each envelope of a packet ends, and pick a destination
  to watch the longest prefix win.
- Browser: the *DOM* and *Boxes* tabs of the Pocket Browser draw the tree.
- Parsers: an error is marked on the character where the parser stopped, and the Pratt lab draws the
  tree of calls.
- SQL: the extended protocol is a sequence diagram, and a plan exercise shows the plan as a tree.
- Shell and Go: cheat sheets are tables, and folder trees and struct layouts are drawings.
- Editor: the Pocket Editor's panel draws the gap and the pieces of the buffer.

### Fixed

- Shell: a word ending in a backslash no longer closes the app while you type.
- Parsers: the mark of an error no longer drifts away from its character when the input wraps or has an
  emoji, and the Pratt trace no longer repeats a number in parentheses in the outer call.
- SQL: the plan of an exercise no longer shows the second input of a join as a child of the first.
- Browser, Database and 3D Projection: three passages corrected. The cascade chapter counts four
  declarations and three candidates, the names of a table's columns live in the `sql` column of
  `sqlite_schema`, and the perspective proportion is seen from above, not from the side.

## [0.4.0] - 2026-12-22

### Added

- TCP, Parsers, Database, Editor, Browser and 3D Projection: suggestions after a dot in the
  TypeScript editor. Type `s.` and a list shows the methods with an explanation of each one. Tab or
  Return accepts, Esc closes, and ⌃Space or ⌥Esc opens the list again.

### Changed

- All ten courses: a full review of the content, in both languages. Technical errors and imprecise
  claims were corrected against the real tools and the specifications, statements now say what their
  tests ask for, and simplifications made by the course are named as such.
- All ten courses: stricter tests. Plausible wrong answers that used to pass are now refused, so a
  piece or an exercise you had already passed may fail if you run its tests again.
- 3D Projection: clearer drawings in every step. Labels no longer sit on the edges they name, the
  side views show the numbers the lesson divides by, and the camera step gains a view of its
  elevation.
- Database: the *Tree* view of the Pocket Database draws the tree, with a line from each page to its
  children and the path of the last command highlighted. A tree too wide for the panel is listed by
  parent.
- Go: the channels chapter ends with a section on `context`.
- Go: the race detector no longer needs the Command Line Tools.
- SQL: guide exercises are also checked with data the store does not have, such as a tie, an empty
  table or a price right on the limit. An answer that only works with the store's data is refused,
  and the message says in which case it fails.
- SQL: an exercise that asks for an error also checks which statement raised it, so the same error
  coming from another table or command is refused.
- Rust, Go, Shell and SQL: when a statement asks for a certain tool, an answer that gets the result
  without it is refused, and the exercise lists what it must have.
- Search: a course filter also takes the name shown in the app, in both languages
  (`banco de dados: wal`), and symbols such as `2>&1`, `:=` and `&mut` are found as typed.
- Switching languages keeps you in the section you were reading.
- The last piece of a part says which pieces are left, or opens the next part or the lab.
- Rust, Go and Shell: a failed test shows every comparison that failed, not only the first, and a
  `go vet` refusal is called a likely bug instead of a compile error.
- Go: a data race marks the line that holds no lock and names both lines. The glossary explains
  five more errors, and Rust's gains E0594.
- Shell: tests tell a file the script deleted from one it never created, show the files a passing
  test left, and explain Windows line endings.
- SQL: messages say when the column they name belongs to the verification query, and explain a query
  stopped by the time limit. Code inside `DO` blocks and functions is highlighted.
- Database: *Power Failure* shows its progress while it cuts at every point.
- Parsers: `calc.gram` gives unary minus its own rule, so the grammar matches the trees the bench
  builds. A grammar you edited is kept. The bench calls its third technique *Shift-reduce* and no
  longer has the *Lookahead* control, which only changed a highlight.
- 3D Projection: the two rules for the far side of the globe are named *Single deadline* and *A
  deadline per point*.

### Fixed

- Browser: the reference engine now agrees with WebKit on margins through empty blocks, `inherit` in
  borders, invalid shorthands, the margin of `html` and invalid hosts, and the Style panel lists the
  rules in cascade order.
- Database: a first `CREATE TABLE` of almost 4,000 letters failed instead of moving to a page of its
  own, and the type affinity and ALTER TABLE checkpoints opened the wrong lab.
- Text Editor: half an emoji in a test stopped the whole checkpoint from running.
- Browser: the outline of a selected block grew with the text that overflows it.
- Database: an index cursor that had reached the end could start moving again.
- Text Editor: `ci(` in an empty `f()` typed at the cursor instead of between the parentheses.
- Go: *average of three* refused a correct answer because of rounding.
- Rust: the bank project in the Playground overflowed on very large deposits.
- SQL: labels cut off or crossed by arrows in 16 figures of the guide. In the store diagram, the
  arrows were almost invisible in dark mode and the one from `clientes.indicado_por` was missing.
  The checkpoint figure said full-page images start at the checkpoint record; they start at redo.
- Shell: *Stages* on a block with two pipelines also showed the output of the first one in every
  stage.
- TCP: in *Sender & Retransmission*, the line that marks the current moment crossed the labels, and
  a lost segment had no × in the time and sequence chart.
- Text Editor: a long row of pieces ran out of its panel.
- Rust and Go: memory diagrams broke a word in two (`String`, `closure`) and could scroll sideways
  with room to spare.
- Parsers: the LR(1) example in the grammar map was cut off.
- Parsers: syntax diagrams of long rules were wider than the exercise panel. A list such as
  `expr { "," expr }` is now drawn as one loop, with the separator on the way back.
- TCP: in *Rush hour*, sequence and acknowledgment numbers showed up in the billions.
- Rust: the `BufReader` and trait object memory diagrams used variables that no example had.
- SQL: the hierarchy figure left out one category, so its intervals disagreed with the examples.
- SQL: after *Check*, the verdict could stay below the results, out of sight. It now comes right under
  the buttons and the page scrolls to it.
- SQL: superscripts and subscripts were printed as plain text (`10<sup>18</sup>` read as 1018), and
  definition lists showed `<code>` tags.
- Shell, Rust and Go: a program that prints without end froze the window. It is now stopped with a
  message that says so, and the panel shows how the output starts.
- Rust, Text Editor and Parsers: correct answers that the tests of *variables*, *shadowing*, `ranges`,
  `cursor` and the calculator refused are now accepted.
- All courses: titles, buttons, counters, tables and drawings that were cut in narrow windows or with
  larger text. A long line of code in an editor now continues under its own indentation.
- Piece courses: a misspelled variable no longer counts as the error a test expects, an empty file no
  longer passes a test, and restoring the starter code clears the old result, here and in Rust, Go
  and Shell.
- Rust: an exercise that prints without end says so instead of only timing out, and errors no longer
  point at a line you do not have.
- Database: the Pocket Database missed pages and splits of large commands, and its console could
  disappear in a small window.
- Browser: with scroll bars always visible, a narrow page showed false differences, and the list of
  differences was partly in English.
- Text Editor: the Pocket Editor grew past the window with the final challenge open.
- 3D Projection: the clipping step painted the triangle red with no corner behind the plane.
- Parsers: with large text in a small window, a long statement pushed the page under the toolbar.
- SQL: when PostgreSQL cannot start, the app shows its message. Examples in English no longer print
  labels in Portuguese.
- TCP: in *Pocket Network*, bursts of packets covered each other and the router.

## [0.3.1] - 2026-12-21

### Fixed

- Piece courses (TCP, Database, Editor, Browser and 3D Projection): a correct piece could be stopped
  for running over one second when the Mac was busy, because the reference solution that runs beside
  it used the same second. Now each one has its own. Seen in checkpoint 6 of the Database course, the
  insert.

## [0.3.0] - 2026-12-21

### Added

- **3D Projection**, the tenth course, in English and Portuguese. In 13 checkpoints you write a small
  TypeScript engine that turns 3D points into SVG: the drawing plane, the isometric view, boxes with
  hidden faces and light, a camera with perspective and clipping, and a signal that travels between
  a CPU and a RAM on a board. Each step starts with a bet on what the drawing will do.
- 3D Projection: the **Pocket Projector**, a lab where you orbit the board, select vertices and faces
  to see their numbers, and export the frame as SVG. From the camera step, **From map to globe**
  uses the same pieces to draw a globe.
- Database: Part 5, *closer to SQLite*, with checkpoint 17, **Affinity**. You write SQLite's five
  rules that turn a declared type into an affinity, the conversions on the way in and before a
  comparison, and what a `STRICT` table refuses. A new reading, *Types the SQLite way*, says what
  the pocket database still leaves out.
- Database: part 5 continues with `ALTER TABLE` (checkpoint 18). You write
  `RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` and `DROP COLUMN` as SQLite does them, by editing the
  `CREATE TABLE` text in `sqlite_schema`; old rows read the new column's `DEFAULT`, and only
  `DROP COLUMN` rewrites rows. The Pocket Database runs all four, and a new reading explains why.
- Database: part 5 ends with checkpoint 19, the shared index. You write the
  `-shm` in SQLite's format: the hash tables of frames, the header written twice, and read marks.
- Database: **Two Processes**, a lab screen where this database and `/usr/bin/sqlite3` open one file
  at the same time. Three scripts run step by step and show the locks, the `-shm` header, the read
  marks and the `-wal` after each step.
- Vim mode in every code editor: **Edit ▸ Vim Mode** (⌥⌘V), off by default. Motions, operators,
  text objects, counts, `.`, search and visual mode, with a block caret, a line that shows the mode,
  and relative line numbers. **Help ▸ Vim Mode Commands** lists the commands.

### Changed

- Database: `CREATE TABLE` without `STRICT` now makes an ordinary SQLite table. It keeps any
  declared type (`VARCHAR(20)`, `DECIMAL(10, 2)` or none) and converts values by affinity, as
  `sqlite3` does. `STRICT` tables also take `INT`, `BLOB` and `ANY`. The catalog of checkpoint 9
  now records whether a table is `STRICT`. The console shows numbers from `REAL` columns with their
  point (`21.0`). `ALTER TABLE … ADD COLUMN` converts its `DEFAULT` the same way, and only a
  `STRICT` table refuses one that does not fit.
- Database, Browser, Editor and TCP: with **My pieces**, a lab runs the last version of each piece
  that passed all its tests, not the code in the editor. Editing a piece no longer breaks the lab
  halfway; the new code goes in once it passes again, and the test panel says the lab keeps the
  last passing version. Pieces solved before this change are checked once against their tests.
  In TCP, the network and the challenges used every piece you had started; now they use only
  pieces that pass.

### Fixed

- SQL: ⌘Z in one code card no longer undoes what you typed in another card of the same page.
- Browser and Editor: a piece that passes again with new code reaches a lab that was already
  open, the next time it is shown, as the Pocket Database already did.
- Database: *Check with SQLite* no longer repeats the last query after a later command changed the
  table; it compares the counts only, so a correct file is no longer reported as different.

## [0.2.0] - 2026-12-20

### Added

- Database: parts 3 and 4. The course grows from 8 to 16 pieces. Part 3, *the query*, adds the
  catalog, operators, joins and a planner. Part 4, *the crash*, adds the write-ahead log, recovery,
  checkpoints and snapshots.
- Database: **Power Failure**, a lab screen that cuts the power at any point of a script, or at
  every point, and checks what survives with `sqlite3`.
- Database: **Challenges**, five tasks on 100,000 customers, each with a budget of pages read.
- Database: a Log view in the Pocket Database that shows every frame of the `-wal` file.
- Browser: differences on the page. When your engine and WebKit disagree, each difference is
  outlined on both sides, and clicking one selects it. A button in the address bar turns the
  outlines on and off.
- The `-view` launch option opens a lab or chapter on one of its views, for example `-view wal`,
  `-view style` or `-view stages`.

### Changed

- Database: *Check with SQLite* in the Pocket Database also compares the last query.

### Fixed

- Parsers: exercise time limits count CPU time, so a busy Mac no longer fails a correct answer.
- Shell: `-view stages` scrolls to the pipeline, not just to the section heading.

## [0.1.0] - 2026-12-20

The first downloadable build: nine hands-on programming courses in one native macOS app, in English
and Portuguese.

### Added

- TCP: a TCP/IP stack and an HTTP server, piece by piece, in TypeScript.
- SQL: from the relational model to indexes, plans and concurrency, on a real PostgreSQL.
- Parsers: grammars and the main parsing techniques, from recursive descent to Earley.
- Rust and Go: each language with its compiler at your side.
- Shell: shell scripts, from `printf` to functions.
- Database: parts 1 and 2, the file and the tree, in SQLite's file format.
- Editor: a Vim-like text editor in TypeScript, checked against Vim.
- Browser: a browser engine in TypeScript, checked against WebKit.
- Review and weak spots, history, bookmarks and notes, search across courses, and *Explain my
  error* with the on-device model.

[Unreleased]: https://github.com/spider8/learn-things/compare/v0.8.0...HEAD
[0.8.0]: https://github.com/spider8/learn-things/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/spider8/learn-things/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/spider8/learn-things/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/spider8/learn-things/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/spider8/learn-things/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/spider8/learn-things/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/spider8/learn-things/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/spider8/learn-things/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/spider8/learn-things/releases/tag/v0.1.0
