# Gotchas

What cost time in the app, and the rule that keeps it from happening again. What belongs to a single course
is in `docs/gotchas/<course>.md`: read the one for the course you are about to work on. What the
screen reader needs, in every course, is in `docs/gotchas/voiceover.md`.

## Modules

- **TCP, SQL and Parsers each have their own `CourseModel`, `ContentView`, `Route`.** They don't
  collide because they are `internal`. In the four `Route` types (those three and the one in `CodeUI`) the
  course Overview is `.overview`, with the old `"welcome"` key: it is the one saved in the progress and the
  one `-route` takes. The Welcome page is only the app's (`library`). Anything `public` in `LearnUI` or in
  `LearnCore` can't have the name of something a course declares: an internal `Color(hex:)` in `LearnUI` and another in each course compiled, until the
  `LearnUI` one became public. Before making something public, `grep` the name in the six modules.
- **`Theme` and `TokenPalette` belong to `LearnUI`; each course extends them with what is its own.**
  `LearnUI` holds only the values that are the same in every course that uses them; `accent`, `track` and
  `screenTitle` stay in the extensions. A member with the same name in `LearnUI` and in an extension
  compiles, and the course's one wins without warning. To change a value in one course only, take it out of `LearnUI` and
  put it in the extension of each course that uses it.
- **What `RustUI`, `GoUI` and `ShellUI` use from `CodeUI` is `package`, not `public`.** A new
  screen, type or `init` in `CodeUI` that a course needs to call asks for `package` on the type,
  the `init` and the `body`; without it the error shows up only in the course module. `package` is not
  `public`: none of it leaks outside the package.
- **`PieceUI` has the checkpoint and reading screens of the piece courses, and a course plugs in through
  `PieceCourse`.** The course's `CourseModel` provides the parts (`PiecePart`: book, readings and the
  closing texts of each one), the extra checkpoint action ("View in Network"), the drawing above the
  steps (the Reassembler's tape) and what it stores beyond the common data, in the progress `extras`.
  `PieceUI` already declares `Theme.accent`, `screenTitle(_:)`, `Pill`, `EmptyState`, `CodeBox` and
  `RulesBox` as `package`: a course that imports it doesn't declare them again.
- **A module that declares a type with the name of one in `CodeCore` can't import all of it.**
  During the migration `GoCore` still had its own `Course` and `Diagnostic`: inside it, its own
  won, but in `GoUI` the two names collided. Import only what you need
  (`import struct CodeCore.ProcessResult`) until the old type is gone.
- **Text that differs from one programming course to another goes in `CourseSpec`, not in an `if`.**
  The defaults are those of a compiled language (Rust and Go); Shell replaces almost all of them. Before
  writing "rustc", "go" or "bash" on a `CodeUI` screen, look for the `CourseSpec` field.
- **`HighlightKind` is the sum of the roles of the six languages.** The `switch` in each course's palette
  has `default: text` for the roles its language doesn't produce. A new role in a highlighter
  needs a color in that course's palette, or it comes out in the text color with no compiler warning.
- **Tests that read the source code depend on the folder name.** The TCP interface strings test
  looked for `Sources/BuildYourTCP`. If you rename a folder, search the tests for the old name.

## Command line, language and settings

- **A course doesn't read `UserDefaults` arguments.** The standalone apps each read `-test`, `-anchor`,
  `-scenario`… on their own. Now the app reads the command line once
  (`LaunchOptions`, in LearnCore) and passes it to `CourseEntry.open`. A new argument becomes a field
  there, with a case in `LaunchOptionsTests`, and the course reads it from the `launch` it received.
- **The language, the text scale and the `locale` are put in the environment by the app, once.** A course
  that injects them again at its root creates a second source, which can diverge from the app's. The course
  keeps the language in the model, which changes in `setLanguage`.
- **Language doesn't go in a `@State`.** The Parsers cursor lab kept the language in
  `@State` and wrote the error messages already translated: after switching languages in the menu, the
  log line stayed half in one language, half in the other. What is already on screen and depends
  on the language is stored as data (`CursorLab.Failure`) and translated when drawn.
- **A screen's `.id` doesn't carry the language.** The screen was rebuilt on every switch, and with it went each figure's
  step, the slider and what the student had typed. The reading is the same in both languages, with the same blocks in the same
  order; the code editor, which has one text per language, receives `document:`. `LanguageTests` opens each reading
  in one language, switches, and compares it with the screen opened in the other.
- **The `id` of a sidebar group is not the title.** The title changes with the language, the whole list was rebuilt, and
  `NSOutlineView` threw an exception in the middle of layout: switching languages closed Parsers. The id is the first screen.
- **The example chosen in a figure is its position, and the typed one is a `String?`.** The example's text in a `@State` stays
  in the previous language, and an `.id(lang)` to fix that erases what the student typed.
- **What has no language carries over from one progress to the other on a switch** (`switchFile(to:keeping:)`): the Projector scene, the
  browser page, the pieces in use. What the student marked but didn't answer goes through the session (`takeOver(from:)`).
- **`AppLanguage.current` is only for those with nobody to ask** (SQLCore, in the PostgreSQL
  messages). The app is what writes it. It used to reread `UserDefaults`, where `-lang` beats the
  saved choice: with `-lang en`, switching to Portuguese in the menu didn't change it.
- **The keys of the saved settings are those of the standalone apps.** `textScale` and `showInspector`
  are in `SettingsKey`; renaming them makes the student lose what they chose.

## Menus

- **The menu bar doesn't accept a variable-length list of menus.** `CommandMenu` inside
  `ForEach` doesn't compile in `Commands`. A course's own menus (`courseMenus`) have two
  fixed slots in the app; a third one needs a third `if`.
- **A course's menus come from its state, not from focus.** The app reads `CourseHost.screenMenu` and
  `courseMenus` inside a `Commands`. A `focusedSceneValue` only reaches the menu bar with the app in front: in
  the background the Exercise menu was greyed out. Outside the exercise screen the menu has one disabled item,
  so that ⌘↩ goes through to the editor or to the screen's button. A disabled menu must never gain an enabled item with
  the same shortcut as another screen's.
- **SwiftUI's `NSMenu` only rebuilds the items when the menu opens, and with the app in the background the shortcut
  fires the old item.** Measured in a test app: the ⌘] item kept the page on which the menu had
  been built. That is why an item's action looks up the current item (`MenuContent.current`).
- **⌘[ and ⌘] have a single owner: two fixed items in the screen menu, always enabled, which ask the course for the
  neighbor at the time of the keystroke** (`CourseHost.step`). The shortcut also used to live on the toolbar button, and the toolbar is slow
  to swap the button: measured in a test app, right after changing screens the key landed on the previous screen's button
  (it opened that screen's neighbor, or the screen already open, and looked dead) or on none. An item that
  is disabled on the last page, changes shortcut or only exists on some screens goes stale the same way.
- **A `Commands` block accepts ten items.** The eleventh gives "extra argument in call", which says
  nothing about a limit. Group the new ones in their own `Commands` (`EditorCommands`).

## Code editor

- **Two `NSTextView` in the same window share undo.** Without `undoManager(for:)` on the delegate, the
  window's `UndoManager` applies, and ⌘Z on an SQL card undid what had been typed on another. Each
  `CodeEditor` has its own, in the `Coordinator` (test: `undoStaysInItsOwnEditor`). A new AppKit
  editor needs the same.
- **`NSTextView` merges all contiguous typing into a single ⌘Z step**, new lines, pauses and Run in between included:
  one ⌘Z took away everything the student had written since opening the file. `EditorTextView` is what closes the step
  (`closeUndoStep`), and a new command that changes the text calls it first. The test has to press key by key with
  a turn of the event loop between them (`UndoStepTests`): `insertText` followed by `breakUndoCoalescing` in the
  test itself, as the old ones did, doesn't see the defect.
- **Vim mode is in `docs/vim-mode.md`.** Every text change it makes goes through
  `shouldChangeText` and `didChangeText`, like typing: writing straight to `textStorage` loses
  ⌘Z and highlighting.
- **Changing the selection inside the selection notification fires the notification again.** `VimController` removed the
  selection that ⌘Z leaves behind outside `apply`, the guard against reentry, and the stack overflowed: ⌘Z in
  Normal mode closed the app. Everything the controller changes in the editor goes inside `apply` (test:
  `commandZInNormalModeLeavesNoSelection`).
- **A test run without the "Test run with…" line crashed, it didn't pass.** `swift test` can exit
  without saying "crash". Look for the report in `~/Library/Logs/DiagnosticReports`.
- **A `Grid` with wrapping text, inside side-by-side columns, measures the wrong height** and draws
  over what comes below. In the vim mode sheet the rows are `HStack` with a fixed-width first
  column.
- **An editor with a computed height adds `CodeEditor.vimBarHeight`** when vim mode is on,
  otherwise the bar eats a line of code.
- **Autocomplete is measured against the solutions.** `CompletionCoverageTests` deletes what comes after each
  dot in the solutions and requires the name to be in the list. A new TypeScript course goes in there. With
  `COMPLETION_REPORT=<folder>`, the test writes out the points that failed, with the line of each one. Without
  knowing the type, the list doesn't open: a wrong guess teaches the wrong thing.
- **What gets lost in a migration has to be written down.** The Parsers web playground suggested the
  methods; extracting it into the app removed the sentence from the text and nobody noted the gap, which only showed up
  when the user typed `s.` months later. When porting something, list in the spec what was left out.
- **`updateNSView` reapplies vim mode on every update.** A test that turns on `editor.vim` by hand
  loses it on the next pass: use `.defaultAppStorage` with its own suite, as in
  `CompletionTests`.

- **Output from the student's program only reaches the screen through `OutputText` (or `OutputHead`).** The
  64 KB cap in `ProcessRunner` doesn't protect the screen: `while true; do echo oi; done` fits in it with
  21 thousand lines, and one `Text` per line held the main thread for 12 s. A run cut off by the cap
  (`truncated`) becomes `.printedTooMuch`, not `.failed`: there is nothing to compare.
  `EndlessOutputTests` measures the CPU that the panel and the Playground spend drawing.

## Running and taking screenshots

- **`pkill LearnThings` doesn't stop the SQL course's PostgreSQL.** SIGTERM skips
  `applicationShouldTerminate`. To close the app and the server: `osascript -e 'quit app "Learn
  Things"'`. `build.sh run` uses `pkill`; the leftover server is reused the next time the app
  opens.
- **With the Mac locked, nothing can be captured.** `captura.sh` fails with "could not create image from
  window" and the VMPal VM doesn't resume a suspended session. Check with
  `ioreg -n Root -d1 -a | grep -A1 IOConsoleLocked`.
- **Screenshots in the VM:** the VM screen is 1600×1000 pt in Retina and `vmpal_screenshot` scales it down to
  1280; don't mistake the scaled-down window for a window below the minimum. For real
  screenshots, run `captura.sh` inside the VM (it has the command line tools) and bring them back
  with `vmpal_copy_out`. `osascript` with System Events has no permission there.
- **Many screenshots at once:** running the executable directly through `vmpal_exec` gives no screenshot ("could not
  create image from window"). Open it with `open -n` and an argument of your own (`-shotid <n>`) to find
  the process and close only that one. Always pass `-showInspector`: the value saved by one copy applies
  to the next. Two copies of SQL open together fight over PostgreSQL and one fails: one at a time.
- **With `-showInspector` on the command line, the inspector button and ⌥⌘0 do nothing.** The
  argument sits in the `UserDefaults` argument domain, which beats what `@AppStorage` writes.
  It is not an app defect. To shrink the window without the inspector, open with `-showInspector NO`. For the same
  reason, the first screenshot after shrinking the window can come out without the inspector: the window opens at the
  saved size, narrow, the inspector closes and the argument doesn't reopen it. Take a throwaway screenshot first.
- **`pkill -x "Learn Things"` finds nothing:** the executable is `LearnThings`. Copies opened
  with `open -n` pile up and `captura.sh` captures the window of one of them, the wrong screen, with no
  error. In the VM, close with `pkill -f 'Learn Things.app/Contents/MacOS'` and check that the screenshot has the
  requested language and size.
- **There is only one VM for all sessions.** Whoever is going to use it creates `~/Learn/.vm-lock` (`mkdir`, with an
  `owner` file) and deletes it at the end. Without that, one session's `pkill` closed the other's windows.
- **README screenshots with progress (Review, History, Bookmarks, Search):** no argument creates
  the state. In the VM, write `history.json`, `study-log.json` (with `seededAt`, or the log seeds itself
  again), `notes.json` (one per language: a note is the student's text) and the courses' `progress-en.json` /
  `progresso.json`, with ids taken from `entry.items` and `entry.places`, and copy them again
  before each screenshot. Move the pointer off the window (`vmpal_mouse_move` to the screen edge):
  the row under it comes out highlighted. `-search` opens with the text selected; a right arrow
  through `vmpal_act` leaves just the cursor.
- **`vmpal_send_files` answers before the copy ends.** Moving the folder right away left the app without its
  `Info.plist`. Send one `.tgz` and wait until `tar tzf` reads it to the end.
- **A lab screenshot without `-test starter` shows the VM's state.** The Pocket Browser reopened
  on the last page visited there (`worldwideweb.html`) and the en one came out different from the pt one. The labs'
  `-view` entries in `course.json` carry `-test starter`, which writes progress to a temporary
  file and starts from scratch. The first screenshot after the VM screen sleeps fails ("could not
  create image"): run a throwaway capture before the batch, with `caffeinate -u -t 2`.
- **For a batch of screenshots, use a separate home folder:** `open --env CFFIXED_USER_HOME=<folder>` leaves the VM's
  progress alone and starts from scratch. Rust doesn't find `rustc` there: link `.cargo` and `.rustup` into the folder. The screen
  needs room for the Dock (1760x1100@2x), or the 900-point window comes out shorter. The TCP and
  Database Challenges take up to 90 s; the others, 8.
- **The course covers** (`docs/screenshots/<course>.png`): `tcp/network -step 1`, `sql/chapter:c05`,
  `parsers/chapter:lr`, `rust/exercise:acesso-ocupado -test starter`, `go/exercise:saque -test solution` without the inspector,
  `shell/chapter:arrays`, `database/pocket -scenario demo -test starter` without the inspector, `editor/pocket -test solution`
  (with `ci"blue`, `5j0w` and `ciwblue` typed), `browser/pocket` and `projection/pocket`, with `-test starter`.
- **`open -g` captures the inactive window:** the sidebar comes out grey and the picker loses its blue, even with colored
  traffic lights, and the text in the screenshot is all correct, so it passes review. Before each screenshot, bring the
  copy to the front (`open "<copy>.app"`, without `-n`) and wait a second.
- **A figure that steps is captured after stepping.** Stopped at the first step, it looks empty. `rust/chapter:colecoes`
  takes five `push`; `go/chapter:ponteiros`, three steps (the `*p = 20`); `parsers/chapter:generalizados`, the last
  step. In the first two, scroll until the whole figure fits.
- **`-route` takes the course in front:** `rust/chapter:ownership`, `sql/exercise:estoque-baixo`,
  `library` for the Welcome page. Without the prefix, the app opens on the last course.

## Build

- **`libpq` is opened with `dlopen` by SQLCore (`LibPQ.swift`), not linked.** The app compiles
  and opens without PostgreSQL, and `otool -L` on the executable doesn't show `libpq`. Each `PQ*`
  function that `PGConnection` uses is a `@convention(c)` pointer with the signature from `libpq-fe.h`,
  written by hand: a new function needs its declaration and its `dlsym`, and a wrong type (an `int`
  declared as a 64-bit `Int`) compiles and corrupts silently. The constants (`CONNECTION_OK`,
  `PGRES_TUPLES_OK`) also come from the header, copied into `LibPQ`. Before, weak linking forced you
  to reopen the app after installing PostgreSQL and gave SIGSEGV with the library missing.

## Progress

- **The import of old progress runs as long as the course has no progress here**: when the app
  opens, only if `LearnThings/<course>` has no `.json` at all, and it copies only the top-level
  `.json` files. It used to be "only if the folder doesn't exist", and the SQL server created the folder first: a `swift test`
  before the first launch prevented the import. To import again, remove the `.json` files from the
  new folder; never delete the old folder.
- **Every progress write goes through `ProgressFile`** (LearnCore): it waits 400 ms between
  keystrokes, writes immediately on `flush` (language switch and `saveProgress`, which every course has to
  implement and the app calls before counting the Welcome page summaries and before quitting) and sets
  aside as `progresso.unreadable-<date>.json` a file that doesn't decode, instead of the
  course starting over and overwriting it. Before, a ⌘Q right after typing lost the last edit
  in every course but SQL, and the Welcome card could read the file from before the
  last solved exercise.
- **`solved` means "it passed once", not "the code in the editor passes".** The header said
  "Solved" with the starter code restored. The screen asks the session's `codeState`; progress
  and the counts stick with `solved`. In the pieces, `PieceStatus.isMine` says whether the lab uses the
  student's one, and `.mineEarlier`, that the editor code is already another.
- **An example in the Playground can be the student's choice.** Someone who confirms replacing their own code with an example doesn't want the
  other language's code on top when coming back: `playgroundChosen` records that, and comparing with the example's text is not enough.
- **In tests, hold on to the `CourseModel` until the end** (`withExtendedLifetime`): the sessions keep the app
  in `unowned`, and the compiler releases it at its last use.
- **A test doesn't reach the student's folder even when it forgets to ask for its own.** A `CourseModel` opened without `launch.test`
  wrote a screen into the progress of whoever was running the tests. Warning wasn't enough: in `swift test` programs,
  `LearnResources.applicationSupport` is a temporary folder, and `theTestsNeverReachTheStudentsFolder` enforces it.
- **A test window with a title bar shows up on the monitor of whoever is using the Mac,** even opened at `x: -6000`:
  macOS corrects the position at creation and puts it inside the screen. And its `close` waits for an animation that never ends without the app's
  run loop. One width test left 679 of them in view. Even off the monitor, it still shows up in Mission Control, unless
  it is `.transient`. Use `OffscreenWindow` (`Tests/TestWindows`), which takes care of all three.
- **`UserDefaults(suiteName:)` in a test needs the temporary folder path in the name.** `removePersistentDomain` empties
  the settings but leaves the file, and the tests piled up more than ten thousand in `~/Library/Preferences`. With
  `NSTemporaryDirectory() + "name-\(UUID())"` it is created in the folder the system cleans.
- **In the piece courses, the lab uses `passingCode`, not `code` or `solved`.** It was enough for the
  piece to have passed once (`solved`) for the lab to run whatever was in the editor, and a
  half-done edit broke the Pocket Network, Database, Editor and Browser. The rule lives in one
  place only: `CheckpointProgress.record(run:…)` stores the code that passed everything, and
  `PieceProgressStore.minePieces` reads only that. Older progress has no `passingCode`:
  `confirmSolvedPieces` runs the tests once on the saved code of the solved pieces and only accepts
  what passes; the rest stays on the reference until it passes again. A lab that was already open
  compares the pieces when it appears (`refreshPieces`) and reopens when they changed.

## Tests

- **The SQL tests have their own server**, in `~/Library/Caches/LearnThings/sql-tests`, on
  port 54319, shut down at the end (`atexit`). They used to start PostgreSQL in the course folder and
  recreate `store_grading` with the app open. The template database stays there from one run to the next.

- **An SQL exercise can't depend on a neighboring xid or on what the other connections are
  doing.** The guide was written for PGlite, with a single connection; `guideSolutionsPassTheirChecks`
  graded with four connections at once, and the result grader runs your answer and the reference
  one in separate transactions. `c18-e19` asked about the "current xid minus 1", which
  can belong to another transaction still open, and about its own xid assigned before the query, which
  `pg_visible_in_snapshot` reports as visible if a newer transaction has already finished (the snapshot never
  lists your own xid among the active ones). Imitating the grader (the two runs back to back, on the same
  connection) with other connections writing, 1% to 14% of the pairs disagreed; rare in the test because
  the previous xid is usually that of the run before, already rolled back. Ask about snapshot boundaries
  (`xmin − 1` is always visible, `xmax` never) or about an xid born in the query itself, after
  the snapshot.

- **The tests grade the SQL exercises in a queue, on a single connection, like the app.** With four
  connections on the same copy, `guideSolutionsPassTheirChecks` failed once in a while with
  "deadlock detected" (40P01) on `c03-e19`. Each grading's BEGIN … ROLLBACK writes nothing, but
  holds the rows until the end: the `DELETE` of `c03-e14` (4, 6, 7, 8, 9, 10) and the `UPDATE` of `c03-e13`
  (1, 4, 9, 10) lock `catalog` in table order, and the `MERGE` of `c03-e19`, in the bucket order of the
  `Hash Full Join` (2, 5, 10, 8, 6, 4, 9, 7). Hammering a pair with `GuideGrader.check`, 16 to 148
  deadlocks in 16 thousand gradings; on separate databases, none. Measure on a fresh copy: with the table
  bloated by the gradings the `MERGE` changes plan and starts following table order. The error
  lands on either side, so don't look for the defect only in the accused exercise:
  `postgres.log` in `~/Library/Caches/LearnThings/sql-tests` shows both queries. In the
  wrong-answer tests it is worse, because the deadlock counts as a rejection and the test passes. The queue costs about
  3 s per language; a copy of the database per connection would cost almost the same and 350 MB each.

- **Several `swift test` at the same time (subagents in worktrees) give false reds.** Rust's
  `everyExperimentRunsCleanly` sometimes fails because the cargo build folder in
  `$TMPDIR/LearnThings/rust-cargo-target` is the same for all copies. Only SQL can't
  run in parallel at all (fixed port): whoever works in parallel uses
  `--skip SQLCoreTests`, and the whole suite runs once, alone, after merging. This also applies
  between Claude sessions in different worktrees: two running SQL at the same time give
  `duplicate key value violates unique constraint "pg_database_datname_index"` in
  `DatabaseTests.shared`, and one's `atexit` shuts down the other's server. Before running SQL,
  `ps aux | grep swiftpm-testing-helper` shows whether another copy is in the tests.

- **Content that moves from Swift to `Resources/` is proved equal before deleting the Swift.** A
  temporary test keeps the old code under `legacy…` names, pulled with `sed` from
  `git show HEAD:<file>` instead of copied by hand (if the text is on a screen, add
  the `<X>UI` target as a dependency of the course's test only during the proof) and compares byte by byte
  with what it loads from the files, in both languages. Change one character in a JSON to see the test
  fail, undo only that file (never `git checkout -- .`, which takes the work with it), and
  delete the test and the `legacy…` before the commit.

- **The `Watchdog` deadline is CPU time of the JavaScript thread, not wall-clock time.**
  JavaScriptCore only cuts off after that many seconds of CPU; with the machine loaded (36 `yes` on
  12 cores), the Editor's 5 s became 18 s of wall clock, and the test that required less than 15 s
  failed. In Parsers it was worse, because the product got it wrong: the Swift margin counted on the wall clock,
  expired before the watchdog and marked as stuck a loop it was still going to cut, skipping the
  following tests. Don't measure wall time around the watchdog: give the engine a short deadline and write
  a loop that ends on its own (`Date.now()` + 30 s or more) and returns something else, so that an
  engine that doesn't cut off fails on the assertion instead of hanging. A Swift deadline around JavaScript
  is measured on the thread's CPU (`thread_info`), as `ExerciseRunner` does.
  Around a process (compiler, Rust or Go test), don't measure the total: compilation
  takes whatever the machine lets it. Check the outcome (`.timedOut`) and let the test's `.timeLimit`
  catch the deadline that doesn't cut off; a wall-clock limit, when you need one, sits close to the time the
  defect would spend (the 30 s of a `sleep`), not the normal time.

- **JavaScriptCore inside our own process runs without JIT, and a test's CPU time varies by more than
  3 times.** A loop that takes 50 ms with JIT takes 1.1 s in the app and in `swift test`: without the
  `com.apple.security.cs.allow-jit` entitlement in the signature, there is no JIT. Node's profiler, which has JIT,
  points to the wrong place; use `node --jitless --cpu-prof`. And the deadline being CPU time doesn't protect against a
  full machine: at the start of the suite, an `insert` test that spends 0.2 s on its own reached 0.75 s.
  `PieceRunner` counted the student's piece and the reference one in the same 1 s deadline, and the correct
  solution failed on time once in a while. Now each half has its own deadline. Keep the student's
  half within about 250 ms with the reference.

- **Two sessions running `SQLCoreTests` at the same time fight over port 54319.** Before running,
  take `mkdir ~/Learn/.sql-tests-lock` (with the session name in `owner`) and delete the folder at the end,
  like the VM lock. If the folder exists, run `--skip SQLCoreTests` and leave SQL for later.

- **Grading compares the effect, not the text.** A constraint written another way, an exit code the
  prompt doesn't ask for and the last decimal place of a calculation failed correct answers. Look at what the answer does (the rows it
  accepts, the rounded value) and keep next to the exercise two correct answers different from the official one.
- **Every exercise has a case against the most common wrong answer, and another against what the prompt forbids.** Before
  calling it done, break the solution on purpose (remove a clause, swap an operator, `while` for `if`) and run the
  tests: whatever passes and gives a wrong result becomes a case, not one more sentence in the prompt.

- **Two suites that open reading screens can't run together.** There is a single `ReadingPlace.Open.shared` in the process, and
  one was reading the table of contents of the other's screen ("passou por 2 títulos, e são 0"). `.serialized` only applies within the suite itself:
  `WindowFrameTests` sits inside `PlaceTests` for that reason.
- **A window with an inspector has two split views, one inside the other.** The first one you find divides the screen and the inspector; the
  sidebar one is the one with the `.sidebar` item. Moving the wrong divider opened the inspector and widened it, and the
  toolbar was measured with a 460 pt column. The test checks the window width and the inspector before measuring.
- **A test window only measures the toolbar like the app with `titleVisibility = .hidden`.** The app uses
  `.unified(showsTitle: false)`. With the title visible the toolbar reserves room for it, and the buttons fall into the » sooner.
- **The simulated mouse doesn't reach SwiftUI gestures in an out-of-view window.** Neither `window.sendEvent` nor
  `NSApp.sendEvent`, and spinning the queue with `NSApp.nextEvent` ends the process with code 0 in the middle of the test. Use the
  accessibility actions, with `AXEnhancedUserInterface` on and `accessibilityEnabled` in the environment. Dragging is checked in the
  open app.

## Toolbar and sidebar

- **The toolbar measures each item by its natural width and sends to the overflow menu (») whatever doesn't
  fit.** At the minimum size, the exercise path (220 pt) pushed Test into it, and
  `.frame(minWidth:maxWidth:)` doesn't help: the toolbar never shrinks an item. The path now
  goes through a `Layout` that returns the natural width up to a ceiling, and the title gets an ellipsis. The ceiling is the detail
  minus the buttons the screen puts in the toolbar: each screen lists them in `ScreenButton`, and `PathBar` adds up the widths. A new
  button goes into the list; `WindowFrameTests` is what checks, with the longest title of each course.
- **The toolbar doesn't remeasure an item when only its layout changes.** With the ceiling in a `Layout`
  (or in a `.frame(width:)`), the size stayed that of the first measurement, and the path appeared
  displaced: under the sidebar button at 1440 pt, centered to the right at the minimum.
  `.id(ceiling)`, with the ceiling in 20 pt steps, makes it another view and forces measurement.
- **A `List`'s initial position goes in the first layout, not in a `.task`.** Switching courses rebuilds the sidebar, and in the
  `.task` it appeared at the top and scrolled 0.3 s later. `sidebarAutoScroll` calls `proxy.scrollTo(route)` in an
  `onGeometryChange`, before the first draw; the route is the value of each `NavigationLink`, and that is how
  `ScrollViewReader` finds the row.
- **A student's choice in the sidebar doesn't live in its `@State`.** Every course switch erases it, and the open groups
  came back closed. It stays in the course model.
- **`.inspector` reopens at the `ideal` width when the switch happens inside an AppKit animation,** like that of a
  menu item. `CourseWindow` keeps the last width and passes it as `ideal`.
- **`@AppStorage` doesn't see changes to a key with a dot.** It reads once and keeps the old value. The
  `AdaptiveSplit` keys use a hyphen.
- **After launch the list only scrolls when the row is out of view.** With `anchor: .center` on every route
  change, the list moved with animation right after the click and took the next row out from under the pointer.
- **In a long list the first `scrollTo` stops short of an item near the end.** `List` estimates the
  height of the rows it hasn't drawn yet; in SQL (33 chapters and the exercises) the
  Concurrency lab and the Store schema were out of view. `sidebarAutoScroll`
  scrolls again 300 ms later, with the rows now measured.
- **There is a single inspector button, `InspectorToggle` in LearnUI.** Each course had its own (Parsers with another
  symbol, TCP without the accent color), and in the same window that shows.
  A common piece of the frame goes into LearnUI, never a copy per course. The Overviews of the
  piece courses come out of `PieceUI/PieceOverview.swift` for the same reason.
- **The window has a single `NavigationSplitView`, the one in `CourseWindow`.** Each course brought its own, and
  switching courses swapped the whole split view. AppKit keeps in the toolbar one divider
  per column; when a switch started before the previous split view had entered the window, it removed
  a divider it had not registered and the app crashed ("Cannot unregister separator item because it
  was not previously successfully registered"). It was rare: random use took half an hour to find it, and
  1,700 switches in a row didn't reproduce it. Rule: the course draws the parts (`view(of:)`), and nothing around
  the frame gets an `.id` or an `if` that rebuilds it. `CourseWindowTests` requires the same split view in the ten
  courses and on the Welcome page.
- **For a crash inside AppKit, reproduce it in a minimal app before changing the app.** A hundred-line
  program with two split views swapping each other crashed in 8 of 40 runs, and with just one, no divider
  changed. The full app showed neither one thing nor the other.

## Tables and shortcuts

- **`Link("text", destination:)` and `Button("text")` with `.buttonStyle(.link)` center the second line,** and a
  `.multilineTextAlignment(.leading)` outside changes nothing: the style sets its own inside. The alignment goes on the label's
  `Text`. `.plain` respects the outer one, and so does a `Text` with `AttributedString.link`.

- **The background of a `GridRow` goes to each cell, not to the row.** A cell narrower than the
  column leaves the zebra stripe (and the red of a failed test) stepped. In
  `ResultGrid` each cell fills the column with `.frame(maxWidth: .infinity, maxHeight:
  .infinity, alignment:)`; `SchemaView` uses one `HStack` per row.
- **A `KeyHint(keys: "⌘↩")` does nothing by itself.** The editor (`EditorViews.swift`) only handles
  ⌘↩ when it is first responder, so with focus on the sidebar the button lied. On a screen
  with a single editor, the button takes `.keyboardShortcut(.run)`; on a page with
  several cards (examples, guide exercises), the shortcut stays on each one's editor.
- **A `Text(…).fixedSize()` in a scrolling page widens the whole page.** The piece legend, at 150% in the
  minimum window, cut off the Overview on both sides. A sentence wraps: `fixedSize(horizontal: false, vertical: true)`.
- **A `Text` that is only a link wraps centered.** It needs `.multilineTextAlignment(.leading)`; `ProseText`
  already has it.

## Responsiveness

No fixed width or height for a table, chart or diagram: the size comes from the space the
screen has. The parts are in `LearnUI` and the ceilings, in `Theme`.

- **`\.pane` gives the size of the middle column** (`measuresPane()`, set at the root of each course).
  `pane.width(upTo:margins:)` and `pane.height(_:atLeast:upTo:)` replace the old `240`, `320` and `340`,
  which were too little on a big screen and too much on a small one.
- **Running text stays within `Theme.measure`; only tables, code and drawings go past it**, with
  `.wideBlock(minimum:)`: from the minimum up to the content's ideal width, without exceeding what is offered.
  Text inside a `wideBlock` also asks for width; in SQL it takes `.asksNoWidth()`. In a
  `ViewThatFits`, which reports the ideal width of the first option, `wideBlock` goes on each option.
- **A text table is `FlexTable`:** it wraps the cells before scrolling sideways, and only scrolls when not even
  the longest word of each column fits. **A drawing is `FitDiagram`:** it grows up to the ceiling, shrinks until
  it is still legible and, below that, scrolls.
- **A view that measures its own width needs `frame(minWidth: 0, …)`.** Without it the old
  measurement becomes the minimum width: the window shrinks, the column doesn't, and the page comes out cut off on both
  sides. A fixed-width sibling in the same layout does the same (the calendar squares in
  History, which now use `pane`). A screenshot of a window that already opens small doesn't catch this
  defect: shrink the window with the app open.
- **The same measurement without the zero minimum can freeze the app.** A column that is 40% of the measured width widens the table, which
  widens the measurement: it creeps toward the limit, the fixed scroll bar appears or disappears, the width goes back 17 pt, and it all
  starts over, with the CPU at 100%. It only happens with "Show scroll bars: Always" (or with an ordinary mouse), at certain
  widths and with the inspector open. It was in the `pratt-ternario` exercise of Parsers, at 130%; `ScreenTests` caught it.
- **On a screen that doesn't scroll, `pane.height` can't be a minimum height.** It becomes the window's minimum
  height, which only grows.
- **`HSplitView` ignores the ideal width and, on macOS 26, put the left pane under the
  sidebar.** Use `AdaptiveSplit` (`LearnUI`), which remembers where the student left the divider. In a `VSplitView`, `layoutPriority(1)`
  on one pane closes the other.
- **`.sheet(isPresented:)` builds the content with the window size from when the screen opened.**
  Pass the size through the item of `.sheet(item:)`.
- **A segmented `Picker` keeps the old font when `controlSize` changes.** A new `.id` fixes it.
- **An `.id` is never left loose on a `ViewThatFits` option.** Two options with the same id bring the app down ("child view IDs
  must be unique"), and the id of a control size stays the same when the text grows: `.regular` and `.small` both become
  `.regular` at 130%, and the Pocket Browser crashed on the second ⌘+. The id goes inside a `ZStack`, as in
  `figureControls(rebuilt:)`. The figure tests didn't catch it, because none built a whole screen: `ScreenTests`
  opens all of them, from 100% to 200%, in one process per course.
- **`scrollTo` in `onAppear` runs before the pane has a height.** It goes in a `.task`. Even there the width
  isn't always final: in a narrow pane, scrolling stopped past the end of the content and the screen was
  empty. Repeat the `scrollTo` in the size `onChange` (`TestDetail`).
- **Check at five sizes:** 800×700, 1160 with the inspector open, 1440×900, 1900×760 (wide and
  short) and 2200×1300; plus `-textScale 1.5`.
- **A fixed height is for the drawing, never for the text next to it.** The Bench stack and the Projector legend
  grew with the text inside the old height, and ended up under the neighbor. `OverlapTests` looks for this on every screen.
- **No `ViewThatFits` option carries a `ControlGroup` or a switch.** Both change width after being created: a
  regular `ControlGroup` goes from 79 to 80 points, and the large switch, from 146 to 156. At an exact width the option fits when
  born, stops fitting once it settles and leaves; the next attempt creates it again, and the two take turns until AppKit
  brings the app down ("more Update Constraints in Window passes than there are views"). It was the figures' Play bar,
  at 336 points, in Portuguese and at 130%. Put the control outside, and leave the choice only to what changes (the button label).
  `FigurePlayerTests` goes through all the widths; in a window without a title bar the controls don't change size, and the
  test would see nothing.
- **A `ViewThatFits` builds all the options, with everything inside.** In the figure that steps through the program, each option
  carried the drawing of every step, and enlarging the text stalled the app. If only the arrangement changes, use a `Layout` that
  chooses between side by side and below (`BesideOrBelow`), with the measurements in the `cache` and `explicitAlignment` returning
  `nil`; without the `cache` it is slower than it was. `LetterCostTests` measures it (`COST=1 COURSE=… ROUTE=…`).
- **Don't zero a measurement in the text size `onChange`.** The zero can arrive after the new measurement, and the label ends up with a width
  that isn't its own. Keep the measurement per label and let the new one replace the old one.
- **A `Text` breaks after `$`, a `+`, a `!` and a space inside `[[ ]]`.** `LineGlue` puts there a
  character that doesn't show and doesn't allow a break, in every chunk of up to 24 characters; the line breaks at the spaces of the
  code, and in a path or a compound word also after the slash and the hyphen. Whoever searches or compares that text
  goes through `LineGlue.loosened`: search stopped finding `${nome}` when the glue got in the middle.
- **SwiftUI copies the text it drew, glue included**, and `$(ls)` with it is a syntax error in Terminal. For that reason a
  command with spaces went one round without the glue, breaking after the `$`. `CleanCopy` removes it from the clipboard
  when a menu sends `copy:` (⌘C, Edit › Copy and right-click all go through there). Dragging the selected
  text to another app doesn't.

## Minimum window height

- **Text with `.fixedSize(horizontal: false, vertical: true)` in a fixed band (`safeAreaInset`)
  pushes the whole window.** When computing the minimum height, SwiftUI measures that text at a
  nearly zero width, and it becomes a tall column; with content taller than the window, everything
  is centered and cut off at top and bottom. It was SQL's "PostgreSQL failed to start" notice:
  without the database, the title went under the toolbar, the course picker vanished and the notice itself,
  with "Try Again", was outside the window. In such a band use `.lineLimit(n)`. The error came back
  in the band that reports the server repair: a new band goes into `theFooterNoticesFitTheWindow`.

## Study log and review

- **A "for today" count subtracts what was already done today.** The first review queue
  took the first 15 overdue items and the first 5 new ones; on answering one, the next in the
  list took its place and the sidebar count never went down. That is why the log keeps
  `lastReviewed` and `introduced`, and `StudySchedule.queue` takes today's out of the limits. The session
  queue is drawn once, when the page opens.
- **In review mode, nothing from the exercise goes into progress.** In the sessions, the `didSet` of `code`
  writes to progress: review mode has to skip that write, and going back to the saved code uses a
  flag (`restoring`) so as not to rewrite what was already there. Hints and solution also stay in the
  `ReviewRun`. Checked in the VM by the files' content, not just by the hash: opening an exercise
  changes `lastRoute`, and the hash changes even without a leak.
- **The SQL guide's exercise card keeps its state in the view itself.** Its review draft
  stays in the `CourseModel` (`GuideReview`), and the card starts over when it enters or
  leaves review (`onChange(of: review == nil)`).
- **Predictions and questions can be answered again.** "Answer Again" deletes the saved
  answer: after a correct one, progress no longer shows that the student got it wrong. Only the log keeps
  the mistake, so weak spots can't be computed from progress.
- **A weak spot only exists for an item that comes back in review.** The item leaves the list when it is answered correctly
  twice in review; a TCP checkpoint or a guide exercise without a grader (`.never`)
  never goes into it and would stay there forever. `WeakSpot.list` leaves the `.never` ones out.
- **`StudyLog.key` is `nonisolated`.** `StudyLog` is `@MainActor`, but the key is used by the
  catalogs and by the queue off the main thread.
- **Anderson's app may be open.** Compile with `./build.sh` (without `run`) and check in the VM;
  never close his instance.

## Global search

- **A menu item keeps the values from when the menu was drawn.** The ⌘K closure carried the language, and the search was one
  switch behind; ⌘D would mark the previous screen. The action reads the state when it runs (`library.openPage`).
- **`onKeyPress` doesn't see ↑ and ↓ in a `TextField`.** AppKit's field editor consumes the arrows
  (moves the cursor to the start or end) before SwiftUI receives them. The search panel uses an
  `NSEvent.addLocalMonitorForEvents` while it is open, and removes it in `onDisappear`.
- **The panel list stopped following the keystrokes.** The first version built the rows in a
  `rows(header:content:)` function that handed the content to the `ScrollViewReader` closure: the
  model had the right results (checked with `NSLog` in the VM), but the screen kept those of the
  first letter, and the selection didn't move. A view of its own (`SearchRows`) that receives results,
  recents and selection by value fixed it. When you see a frozen screen, check the model with a log
  before touching the search.
- **`scrollTo` on a freshly created ScrollView gets lost.** In Parsers, `onChange(of: nav.anchor,
  initial: true)` scrolled before the chapter had a layout: coming from another course, search opened the
  chapter at the top. The first request waits 250 ms in a `.task`, as Code's `ChapterView` already
  did; the following ones scroll in `onChange`.
- **An app opened with `nohup` inside `vmpal_exec` dies when the command ends.** To read what
  the app writes to stderr, open it with `open --stdout <file> --stderr <file> <app>`.
- **⌘K with the app behind goes to Finder** ("Connect to Server"). Before sending keys in the VM,
  check that Learn Things is in front.
- **The highlight and the section mark arrive through the environment, not as a parameter.** `RootView` puts
  `searchHighlight`, `sectionMarks` and `bookmarkedRoutes` around `CourseWindow`, and each
  reader reads only what it draws. Text that doesn't go through `highlighting(_:)` isn't highlighted: a new
  code block in a course needs to call it. The highlight uses the `foregroundColor` attribute of
  `AttributedString` (black), which beats the view's `foregroundStyle` only in the highlighted runs.
- **The highlight lasts until the screen changes.** `Library.placeChanged()` discards it when the open route stops
  being the result's; going back to the screen with Back doesn't bring it back. A note opened from search
  isn't highlighted: the searched text is the student's, not the screen's.
- **In the VM, the button that appears on hover sometimes doesn't appear.** After the app opens or
  scrolls on its own (search takes you to the section), the title's `onHover` only fires when the pointer leaves the
  reading area and comes back (go through the top bar first). A click where the button is
  invisible does nothing: at opacity 0, the view doesn't receive the click.

## Streak and history

- **`Color.clear` without a width takes the whole width.** The space above the weekdays, in the
  calendar, was `Color.clear.frame(height:)`: inside an `HStack` it pushed the grid to the
  right of the card. Give a width (`frame(width: 0, height:)`) to every spacer that should only have
  height.
- **`scrollTo` can't reach a row of a `LazyVStack` nested in a `VStack`.** Clicking an old day
  in the calendar scrolled only a few points. The lazy stack has to be the direct child of the
  `ScrollView`, with the header inside it, and the `.id` on the whole `ForEach` element.
- **The history is what decides "only the first reading counts".** The courses always report when
  the end of a chapter is reached (`study.read`); `StudyHistory` ignores a route that is already in
  some day. That way no course keeps new state, and Parsers, which marks "visited" on opening,
  counts like the others.
- **`Date` goes into JSON as a number.** A test `history.json` with a date as text doesn't
  decode, and `ProgressFile` sets it aside as `unreadable-…`. In test files, write
  seconds since 2001 (`787000000.0`).
- **The new VM (December 14, at night) doesn't have the command line tools.** `python3`
  opens the installation request (close it with Cancel), there is no `swiftc`, and `screencapture` has no
  Screen Recording permission. Swift tools are compiled on the Mac and go through the
  `Downloads` shared folder (`/Volumes/My Shared Files/Downloads`); `vmpal_send_files` asks for access
  to the VM's Desktop.

## Bookmarks and notes

- **A toolbar item put by the app around `CourseWindow` goes into the course's toolbar.** The
  bookmark button is a `.toolbar` on `RootView`, not one in each of the four courses:
  SwiftUI merges the items. In the minimum window it goes into the `»` overflow; the popover, opened by
  ⌥⌘N, appears anchored to the `»`.
- **Screen titles only existed after All Courses had appeared.** `places` was read in the
  page's `refreshSummaries`; anyone who opened straight into a course saw the raw route in the popover.
  `Library` now calls `refreshSummaries()` on startup.
- **In the VM, `osascript` to System Events (or to Finder) and `screencapture` ask for
  permission.** The requests (Automation and Screen Recording for VMPal Tools) sit behind the app
  window and go unnoticed; a `vmpal_exec` with `osascript` sits waiting for the answer
  until it times out. To bring the app to the front, `open -a "<path to the .app>"` is enough. Granting is Anderson's decision: decline and don't use those commands.
- **`vmpal_act` coordinates follow the last `vmpal_screenshot`.** After a capture with
  `maxWidth` 1600, a click computed on a 1280 one lands somewhere else.
- **The marked sections use the anchor that already existed in each course.** SQL, the section id
  (`c20-5`); Parsers, the `anchor` of the level 3 heading (the same in both languages, and 5 of the 15
  chapters have none); TCP and code courses, `s1`, `s2`… by the position of the `##`
  (`CourseSection.markdown`). Moving a heading in a Markdown file changes the anchor of the following
  sections: check both languages together.
- **In the VM, `vmpal_exec` can't read `~/Documents`.** macOS asks VMPal Tools for access to the folder, the
  command hangs until the timeout and the request shows on screen. Decline it, and save what the app
  exports in `~/sessoes/<session>` (in the save panel, ⇧⌘G).

## Dependencies on a clean Mac

The VM snapshot "Limpa: sem CLT, Homebrew, Go, Rust e PostgreSQL" is the Mac of someone who just
downloaded the app. Test on it any change to how the app looks for or asks for tools.

- **Finding `rustc` is not enough.** Without the Command Line Tools, the `cc` it calls to link the
  executable is Apple's shim: every example failed with "linking with `cc` failed" and macOS
  opened the installer behind the window. The course declares a `CourseSpec.prerequisite`, and
  `ToolchainState.blocked` shows what is missing with `xcode-select --install`. Go doesn't need the
  CLT (`CGO_ENABLED=0` does without clang); only `-race` does, and `SystemTools` reads that at
  the moment, so it works as soon as they arrive, without reopening.
- **`brew install` is no use to someone without Homebrew.** The installation texts ask
  `SystemTools.hasHomebrew`: without it, Go offers only the official installer and SQL copies the
  Homebrew installer plus `/opt/homebrew/bin/brew install postgresql@18`, on a single line. A
  second line pasted into Terminal stays in the buffer and the Homebrew installer reads it as the password
  or the Return it asks for.
- **PostgreSQL installed with the app open is picked up by "Try Again".** `libpq` is only opened
  when the server starts, from beside the `postgres` found (`<prefix>/opt/postgresql@18/lib/
  postgresql/libpq.5.dylib`), and a failed attempt isn't cached. Before, it was loaded
  when the app opened and the banner asked to "Reopen the app".
- **Opening with `-route` doesn't save `lastCourse`.** In a test opened by route, the next
  launch goes back to All Courses; someone who entered the course from the sidebar goes back into it.
- **The Homebrew installer demands `sudo` from a regular user.** In the VM, a temporary file in
  `/etc/sudoers.d/` with NOPASSWD, added and removed by `vmpal_exec_admin`, avoids typing the
  password. The CLT are installed as root with `softwareupdate -i` after creating
  `/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress`.

## Explain my error

The Mac's model (FoundationModels) explains compile errors and failed tests. The spec
is in `docs/explain-my-error.md`.

- **The VM doesn't have the model.** It answers `deviceNotEligible`, and the button doesn't even appear. In the VM, open
  the screens with `-explain fake` (canned answer, one word at a time) or with one of the states
  `off`, `not-ready`, `language`, `ineligible` and `error`. The real model path is only
  checked by the tests of `SystemExplanationModel.map` and of `problem(for:)`, and on a Mac with
  Apple Intelligence turned on.
- **Every exercise screen runs the tests by itself after editing.** Parsers' "Run on edit"
  comes turned on, and the other courses run again after a run that already passed
  something. Counting those runs in `explainScope` closed the explanation on every keystroke, against the
  decision to keep it while the student fixes things. Only `runTests()` without `automatic` adds to `runs`;
  a test's card stays inside `if !passed`, so it disappears when the automatic run
  fixes it.
- **The card has to be inside a scroll view.** An answer easily exceeds the inspector's height
  in the minimum window. Outside a `ScrollView`, the compile error card pushed the Parsers tabs
  behind the editor and, in TCP, made the test list disappear. Always check at
  `-window 1100x680` with the explanation open. In Parsers, the automatic run doesn't clear the
  `compileError` before the result, so the reading doesn't jump to the top on every edit.
- **Strip the HTML from the prompt without taking the code with it.** A generic `<[^>]+>` ate
  `Vec<String>` and `Option<i32>`. `ExplainPrompt.plain` only removes the HTML tags that the prompts
  use, by name; `<code>` becomes a backtick.
- **Two kinds of model error.** In the macOS 27 SDK, `LanguageModelSession.GenerationError`
  is obsolete and the new `LanguageModelError` only exists on 27. Both are handled, the new one
  behind `#available(macOS 27, *)`. With a macOS 26 target the compiler doesn't warn about the
  deprecation.
- **No cloud model at all.** The SDK also has `PrivateCloudComputeLanguageModel`. A test
  scans `Sources/` and fails if the name shows up: the screen's promise is that nothing leaves the Mac.
- **In TCP, the tape takes up the test panel.** In the checkpoints with `view == .tape`, in the
  1440×900 window, the tape eats almost the whole panel height, and Explain and the steps are below it.
  To check in the VM, drag the divider up slowly: `left_click_drag` with `durationMs`
  of 1500. A fast drag doesn't take.
- **The student's file arrives by id, without `.ts`.** The harness strips the name from the stack
  (`user/bytestream.ts` becomes `bytestream`), and `CompileError` also uses the id.
  `ErrorReport.piece` compared with `checkpoint.fileName` (`bytestream.ts`), and the line never
  reached Explain. Always compare with `checkpoint.id`; `fileName` is only for display.
- **A `Set` written to JSON comes out in a different order on each run.** Swift randomizes the hash
  seed per process, and `PieceState`'s `readings` came out sometimes `["camadas","perda"]`, sometimes
  reversed: the TCP round-trip test failed only in the full suite. Write in order
  (`readings.sorted()`). The `chapters` of CodeUI's `ProgressStore` still writes the `Set` directly.
- **Content review of a piece course: write the wrong answer and see if it passes.** In the
  December 20 review, 12 wrong answers passed in Editor, 36 in Database and 136
  in Browser, with the comparison against Vim, SQLite and WebKit all green: cases recorded from
  a real engine are a sample, and don't replace a direct test per rule of the prompt. In
  Browser the same search found four defects in the reference.
- **The `find` of a wrong answer can't contain a comment**, because each language's solution
  loses the other's comments and the snippet stops existing in one of them.
- **Before reading something that an incomplete piece doesn't create, put in a simple check.** The starter
  code has to fail on an `expect`, not on an exception when reading page 3, which it never allocated.
- **The lab doesn't read a piece's internal field.** The Pocket Database read `IndexCursor.path`, which
  the prompt never asked for: with the student's pieces turned on, every indexed `DELETE` broke. What
  the lab uses from a piece is what its prompt promises.
- **The session's scratch folder is shared among the subagents.** Two that write `m1.json` at its
  root step on each other: each one works in its own subfolder.
- **Text that gets shorter needs a legible minimum, or to disappear.** With large text in the minimum window, the
  file name at the top of the exercise shrank until it became a dash between two dots. Below the width
  at which you can recognize the text, remove the item (`ViewThatFits`).

## Course figures

- **A diagram is a native drawing, not aligned characters.** In the piece courses and in Rust, Go and Shell it is
  a ```` ```figure <id> ```` block with the caption on one line inside (search reads it). The id is a case of a
  `FigureGroup` enum in `<Course>UI/Figures`, listed in `<Course>Figures.swift`. The drawing parts are those in
  `LearnUI/Figures`. In SQL the mark is a `<figure class="x-drawing">` in `tools/sql/sources/guide.html`, and the
  drawing lives in `SQLUI/Figures`. Rust, Go and Shell also have the `memoria`, `cola`, `pastas` and
  `alinhamento` fences. `FigureTests` rejects a fence without a language, a box-drawing stroke, a repeated id and a figure cited in
  only one language.
- **A process is a figure that steps.** `FigureSteps` draws the step, reserves the height of the tallest note and brings the
  transport controls (play, back, forward, ruler); `LanePlayer` does the same for a message exchange. Swapping the
  example of a step figure needs `.id(example)`, or it stays on the step it was on. If the drawing
  changes height, the tallest steps go in `tallest`.
- **A program that steps is a `ProgramPlayer`** (`CodeUI/Figures`): the code with the current line, the memory in the syntax
  of the `memoria` fence and the output, with what changed lit up on its own. `CodeStage` puts something else next to the code,
  `CallStack` draws the calls in progress, and `Lifelines`, the life of owners and references.
- **A call followed by its result in a comment is also a typed diagram.** `direction(30); // [0.866, 0.5]`
  has a language and no drawing stroke: it passed `FigureTests` and `diagramas-de-texto.py`, and came out
  as a list of numbers. If the block shows values, it is a figure with a control, and the colored call goes
  inside it (`LiveCode`). What stays as a block is code that reads as code: a function, a declaration.
- **Every code block has color and is centered in its box.** The piece courses' `CodeBox` picks the highlighting
  from the language on the backticks (`ts`, `sql`, `html`, `svg`, `css`); `text` and `console` come out without color. The test
  `everyCodeFenceHasColor` rejects a language without highlighting.
- **What is narrower than the card is centered.** The card centers the figure; inside it, the
  picker, the drawing and the note are each centered, so that a long note doesn't push the drawing.
  `alignment: .leading` at the root of a figure is almost always a mistake.
- **The screen reader doesn't read Markdown.** `accessibilityLabel(note)` says the backticks and asterisks, and so does the mouse
  tooltip. A drawing is described with `.figureDescription(text)`, which strips the markup and stays quiet when the
  text is the figure's own note; the rest goes through `MarkdownText.plain`. Outside `FigureSteps`, the figure says
  which one is its note with `.environment(\.figureNote, note)`.
- **A `Toggle` with `.switch` and a `TextField` don't tell the screen reader their name.** macOS leaves the label outside the
  switch, and the field's label becomes only the placeholder. Use `.toggleStyle(.namedSwitch)` and an `accessibilityLabel` on the
  field and on a `Stepper` whose label is the value itself.
- **`.accessibilityLabel("xid \(n)")` puts a thousands separator in the number** when the inferred type is
  `LocalizedStringKey`. For an identifier, `Text(verbatim:)`.
- **A count is `lang.many(n, "row", "rows", "linha", "linhas")`** (`LearnCore/Counts.swift`), and `lang.noun` when the
  number is already written. `"\(n) linhas"` only if `n` is never 1. A quantity takes `lang.number`; position, port and
  sequence number go without a separator.
- **A suite that spins the event loop lives in a test target of its own.** Together with `CoursePlacesTests`,
  `SpokenFigureTests` ended the process with code 0 and without the "Test run" line: the suite looked green and half didn't
  run. After running everything, count the "Test run with" lines (one per target), not just the errors.
- **`SpokenFigureTests` listens to the figures of every course.** `COURSE=`, `ONLY=` and `TURNS=25` (works the controls)
  narrow or deepen it, and `SPOKEN=<folder>` writes out what was heard. A button pressed through accessibility outside
  a nested loop stops the process's loop, and the tests finish with code 0 without saying anything.
  `TypedFigureTests` (types into every field) and `SweptFigureTests` (takes the controls to the extremes) live with it;
  with `ONLY=<ids>` and `SWEPT=<folder>` or `TYPED=<folder>`, each state becomes a screenshot, and `WIDE=388`, `BIG=1.5` and `LIGHT=1`
  change the width, the text size and the theme. Everything runs in a single block of the loop: without an `autoreleasepool` per read, the suite
  reached 5 GB, and without a `CFRunLoopWakeUp` at the end it could sleep forever, because the inner loops consume the signal
  that the outer one's deadline has passed.
- **`--filter FigureTests` also runs `SQLCoreTests` tests that start PostgreSQL**, because the files there
  end in `FigureTests`. Just the figures target is `--filter '^FigureTests\.'`.
- **An id repeated in two groups makes a figure disappear with nothing flagging it:** the first one comes out in both places.
- **`photographFigures` only shows the initial state.** `STEPS=0,3,7` captures each step of a `FigureSteps`.
  In a figure with a picker, change the initial value for a moment, capture each state and undo.
  `FIGURES=<folder>`, `COURSE=<course>` and `ONLY=<ids>` choose.
- **Don't paint a rectangle behind a text to cover a line.** The card color changes with the background and the
  appearance, and `.blendMode(.destinationOut)` comes out light in the screenshot. Stop the line before the text (`LaneDiagram`).
- **The enum of a `FigureGroup` is a `View`, bound to the `MainActor`.** Data that a test reads goes in a
  `nonisolated extension`.
- **A `Grid` with `maxWidth: .infinity` and `fixedSize` texts goes a few points past the card width**, and the
  screenshot shows no clipping: compare the margin with that of the other figures, at 150%.
- **`ViewThatFits` on each row mixes two arrangements in the same list.** Put it around the whole list.
- **A narrow column splits the word at 150%**, because the title grows up to 1.6 and the measurements only up to 1.4. Give it
  room, or cap the font.
- **`Text("\(n)")` formats the number by region** (14.336). Position and size use `Text(verbatim:)`.
- **A Markdown table splits the cell at every `|`, even inside code.** Text with `|` goes into
  a `FigureTable`.
- **`swift test --skip-build` after a failed compile runs the old binary and passes.**
- **`FlowLayout` gets back the width it asked for, rounded differently.** Without half a point of slack, the
  last piece moved down to a line with no reserved height and covered what came below.
- **Back belongs to the app, not to the course.** `Library` records where the student has been (`VisitHistory`), with the
  app's pages and the screens of every course in the same queue, and `RootView` puts the button in everyone's toolbar.
  A new course doesn't build its own history: it is enough for the `CourseHost`'s `location` to say which screen is open. The arrows
  to the neighboring exercise are ∧ and ∨.
- **When switching chapters with a section requested, the outgoing screen gets the `onChange` before the incoming one** and
  consumed the request: the new chapter opened at the top. The `jump` of `tracksReading` only applies to the screen whose
  route is open. `ChapterScrollTests` checks that, the return to the reading point and the page let go
  after the jump, on the real screens; on a mock screen the error didn't show.
- **The scroll edge is `.hard`, and `measuresPane` is what sets it.** With `.soft`, a dark panel passed under the
  toolbar in light appearance and the screen name became unreadable. A new screen doesn't choose its own edge.
- **The reading keeps the row, not the distance from the top** (`PagePlace`, in `LearnUI`). Changing the text size, the width or the
  language changes the height of everything above, and `onScrollTargetVisibilityChange` goes quiet after a jump or
  a width change: measure the rows at that moment, don't keep the last notification. A new block on a reading page
  needs `pageRow` or `pageSegment`, with the same name in both languages.
- **The id of a reading block is its position and the chapter, never the text.** With the translated example in the id, the
  language switch tore down the figure and it went back to the beginning, only in Rust, Go and Shell. Position alone won't do either:
  the same id in two chapters took the reading to the wrong row.
- **A translated sample is stored by number, not by text** (`SampleText`, in `ShellUI`). The stored text
  stayed in the old language, and the picker with nothing selected.
- **Test mode writes progress to two files per course, one per language**, like the app: without that, a language
  switch test passes without having read anything from the other.
- **What decides where the line breaks is the `NSTextStorage`** (`lineBreak(before:within:)`), not the layout delegate,
  which only vetoes one break at a time. A Swift subclass turns each character into a bridge and makes typing 10 to 20
  times slower; `CodeStorage` creates the subclass at run time, on top of the system class.
- **A scroll position is set right inside layout, not after it.** Whoever corrects it in a `Task` or a
  `DispatchQueue.main.async` draws one frame in the wrong place first: on every ⌘+ the page flickered to another section. The row
  marker is an `NSView`, and its `layout()` runs with all rows already placed and nothing on screen. A test that only looks at the
  end doesn't see this: `PlaceTests` measures the row after each Core Animation commit.
- **The sidebar and the inspector are glass over the scroll view.** Opening or closing one of them changes the text column, and the
  scroll view's width is still the window's. Whoever waited for the width to change didn't hold the reading, which moved up to 1,450
  points. Ask the rows whether they changed place in the document.
- **The frame of an `NSView` that came back on screen may be the one from when it left.** Read again after layout. And AppKit
  rounds the scroll to a whole point: that isn't the reader scrolling.
- **An `.id` on a `ForEach` row becomes the identity of the whole row.** With the code text in it, switching the
  language swapped the row in Rust, Go and Shell: the figure went back to the beginning and the reading lost its place. Put the `.id` inside
  a stack (`VStack(spacing: 0)`). The old row still stays in the window until the switch finishes: the marker that counts is the
  last one updated.
- **The ceiling of a figure field is a `TypingLimit`, and `LimitedField` is what cuts.** Cutting inside the figure gives the
  verdict of another text: the GLR one read seven tokens and accepted `1+2+3+4+`. Cutting in the `set` of the `Binding` leaves the excess in
  view, and cutting in `onChange` makes the figure compute once with everything: three hundred characters pasted into the GLR one went past
  7 GB. The field writes to a draft, the figure receives only what fit, and the ceiling appears beside it. `TypedFigureTests`
  types into every field of the ten courses, in the 388 pt column, and also flags the figure that a long text widens; the
  verdict against another calculation stays in the course's test.
- **A figure's sentence comes from the state, and has to hold at the edges.** "The window drops to half" raised the window from 1 to 2, and
  "order makes no difference" appeared at 180°. Zero, the two extremes, two equal values and the last step are where it
  lies. `SWEPT=<folder>` with `SweptFigureTests` writes the sentence next to the controls at each stop: read it, put the
  sentence in a function of the model and compare it with the calculation in a test.
- **`cacheDisplay` doesn't draw the scroll edge effect.** An off-screen capture shows the text under
  the toolbar even with `.hard`; the background of `heroUnderToolbar`, which is an ordinary view, appears.
- **The toolbar only rereads an item's label, tooltip and size when its `.id` changes.** A disabled button that
  says what is missing, or a path that shrinks, needs an `.id` made from the text that changes.
- **Long code uses `CodeScroll`, and a title in the toolbar uses `PathFit`.** The first shrinks the font down to a
  floor and then scrolls sideways; the second drops the counter, then the chapter, and only then cuts the title.
- **Path, prompt band and badge are a single part, in `LearnUI`: `PathBar`, `PromptBanner` and `Pill`.** Each course
  had its own copy, and SQL and Parsers drifted apart from the other eight. A new course uses these; what
  it needs beyond them goes in as a parameter, not as a copy.
- **A choice made in a list doesn't scroll the panel away from it.** In the Pocket Browser, clicking a difference took
  the inspector to the element in the tree and hid the two values the student wanted to compare.
- **The header badge and the test panel read the same `savedRun`.** With no run in this session, both talk about the
  saved result; each with its own count, they contradicted each other on reopening or on switching languages.
