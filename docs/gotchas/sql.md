# SQL course gotchas

What cost time in the SQL course (some of it while it was still a separate app) and the rule that
keeps it from happening again. Also read the root `gotchas.md`, which applies to every course.

## Visuals

- **The course follows the Liquid Glass of macOS 26, not the old look.** The first version drew
  buttons and cards by hand, with fixed colors, and looked like a legacy app next to the Language
  Model Builder. Rule: buttons with `.glass`/`.glassProminent`, button groups in `ActionBar`
  (`GlassEffectContainer`), glass only on the control layer and content on quiet surfaces with
  concentric corners (`Theme.cardRadius`/`innerRadius`). No custom `ButtonStyle`.
- **`.primaryAction` toolbar items don't go to the right when there is an inspector.** They stick to
  the title. Rule: the pane button lives in the `.toolbar` of the inspector content (with
  `ToolbarSpacer(.flexible)`); with the pane closed, it goes back to the main toolbar.
- **`safeAreaInset` on the sidebar `List` leaves the list text under the footer.** The scroll edge
  effect doesn't apply to `List`. Rule: footer in a `VStack` below the list.
- **The right pane has to be attached to the `NavigationSplitView`, not to the detail.** Attached to
  the detail, it sits below the toolbar and with the dark background of the content, unlike the
  reference app. Rule: `.inspector` on the split view, with a `BehindWindowMaterial()` background.
  That alone gives the full-height column.
- **`.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)` turns off the scroll edge
  effect.** One version of this file recommended it for the pane; with it, the text of any
  scrolling screen passed sharp beneath the path in the toolbar. Rule: don't use it. The toolbar
  keeps the background the system draws, and the effect style
  is `.hard` on every screen, set by `measuresPane`.
- **A fixed background color disappears badly in the translucent pane.** Rule: inside the pane and in
  inline code, `Theme.fill`, `Theme.inlineCode`, and `Theme.selection` (white with opacity).
- **Titles in the system font, serif only in body text.** `Theme.pageTitle`, `sectionTitle`,
  `screenTitle`; reading column `Theme.measure` centered, and cards, figures, tables, and code go
  beyond it up to `Theme.wideMaxWidth` (`wideBlock`; see Responsiveness in `gotchas.md`).
- **`.clipped()` on the `ScrollView` is not a cure for glass showing behind the toolbar.** The
  symptom (a card's glass buttons sharp behind the toolbar controls) came from the toolbar with its
  background hidden, and the clipping only disguised it, also cutting the content that should scroll
  under the toolbar, blurred. Rule: no `.clipped()` on a page `ScrollView`. The only one left is in
  the Overview header, where it clips the blurred glow that spills past the band itself.
- **Since macOS 14, `NSView` doesn't clip its own drawing (`clipsToBounds = false`).** The editor's
  line number margin drew a line up to the top of the window. Rule: the margin is no longer an
  `NSRulerView` (see `docs/gotchas/parsers.md`), and its view turns on `clipsToBounds`.
- **`ScrollView([.horizontal, .vertical])` centers content smaller than itself.** The result grid
  sat in the middle of the pane. Rule: `.defaultScrollAnchor(.topLeading)`.
- **A button with only `Image(systemName:)` gets the symbol name from VoiceOver, sometimes wrong**
  ("Go to end" on the go-back-to-start button). Rule: `Label("…", systemImage:)` with
  `.labelStyle(.iconOnly)`.
- **An `NSScrollView` inside the page traps the mouse wheel.** Rule: the editors use
  `PassthroughScrollView`, which passes vertical scrolling on when it has nothing to scroll.
- **A control repeated in the inspector and on the screen is noise.** The inspector explains; the
  controls live in one place only.
- **A field with HTML drawn with `Text(field)` shows the tag, and a tag `RichText` doesn't know
  vanishes silently.** The definition terms showed `<code>`, and `10<sup>18</sup>` became `1018`.
  Rule: a guide field with HTML goes through `GuideText` or `GuideText.line`; `everyTagIsDrawn`
  (`GuideMarkupTests`, without PostgreSQL) flags the new field and the new tag.
- **The system serif draws `¹⁸` and `⁺` crooked and with a gap after.** Rule: `RichTextView` sets them
  in the system font. What Unicode lacks (`e^(−kn/m)`) is raised by baseline offset, with the
  `^(` and the `)` invisible in the text, so copying and VoiceOver don't read another number.
- **The verdict comes before the result, next to the buttons.** Below 34 rows it was off screen, and
  whoever got it wrong saw no warning. What is born out of view arrives with `pageScroll.reveal`,
  without an anchor, which only scrolls what is missing.

## PostgreSQL

- **The guide was written on PGlite: no parallel workers, no JIT, and no autovacuum.** With a
  server's defaults, exercise plans came out different (`Gather Merge`, an extra `Sort`,
  `Nested Loop` in place of `Hash Join`). Rule: `PostgresServer.configure()` applies these settings
  with `ALTER SYSTEM`, including on a server that was already running.
- **`synchronous_commit = off` keeps a VACUUM right after an INSERT from marking pages as
  visible.** Without the commit written to the WAL, the hint bit isn't set, the page doesn't become
  all-visible, and an Index Only Scan exercise fails. Rule: don't use asynchronous commit.
- **Rolled back writes also bloat tables, and the planner estimates rows from the file size.** After
  many gradings, `customers` had 3 pages instead of 1 and the plan switched algorithms. Rule:
  graders run in `store_grading`, replaced by a fresh copy of the template after each grading
  (`DatabaseService.grade`). Run all the tests of one click in one `grade`.
- **LSNs recorded in the chapter 22 setup expire with WAL recycling.** `refreshWALRanges` rewrites the
  range after each template copy, but each check spends a 16 MB segment, and the 256 MB of
  `wal_keep_size` ran out in about 17. Rule: before each script, `hasLostWALRanges` checks whether the
  first file of the range still exists, and only then is it rewritten. A slot or a larger
  `wal_keep_size` would keep WAL on the student's disk forever.
- **Copying the template with the default strategy (WAL_LOG) pushes ~350 MB through the WAL.** Rule:
  `STRATEGY FILE_COPY`, half a second.
- **Changed the way the template is built? Bump `StoreDatabase.buildVersion`.** The marker in
  `COMMENT ON DATABASE` stores the version and a fingerprint of the content; without that, the old
  database stays valid.
- **`ANALYZE;` without a table, in a chapter setup, reanalyzes the whole database.** Fifteen setups
  ended like that, and the chapter 16 one deliberately leaves a table with stale statistics: the next
  setup fixed them and exercise c16-e23 accepted the empty answer. Rule:
  `StoreDatabase.statements(ofSetup:schema:)` replaces the bare `ANALYZE` with one that only goes
  through the chapter schema and `public`.
- **Chapter schemas share the same database and repeat table names** (`events` is in eight).
  `pg_class` or `pg_stats` filtered only by `relname`/`tablename` also brings the rows of the other
  chapters. Rule: `oid = 'events'::regclass`, or add `schemaname`.
- **The source text describes PGlite, not this server.** `standalone backend`, `fsync = off`,
  "no lz4", "timeouts don't fire", "a single connection": all false here, and already replaced in
  `tools/sql/sources/guide.html`. Rule: check the fact on the course server before writing
  (`psql -h "$HOME/Library/Application Support/LearnThings/sql/run" -p 54318`), and run
  `guideExamplesRunAsAnnounced`, which executes every example.
- **The guide is edited in `tools/sql/sources/guide.html` itself, and the playground exercises in the
  `exercises.mjs` next to it.** Until 0.7.0 the imported HTML stayed untouched, and `native.mjs` and
  `chapters/cNN.mjs` patched it on every build; when names moved to English the edits went into the
  HTML. Before accepting a review finding, look for the passage in the HTML: two "errors" were only
  losses from the converter to text (a `2¹⁴` and a warning box).
- **`lc_time`, `lc_numeric`, and `lc_monetary` came from the locale of the `initdb` machine.** The
  guide says all three are `C` (chapters 3, 6, and 13); they were `en_US.UTF-8` here and would be
  `pt_BR` on another Mac. Rule: `configure()` pins all three to `C`.
- **A grader that only looks at the final state accepts "doing nothing" when the setup already leaves
  the right state.** Rule: `guideChecksRejectDoingNothing` tries, on every exercise, the editor as
  it came, a `SELECT 1`, and the solution without its first line.
- **A statement that asks for order needs `data-ordered="1"` and a tie-breaker.** c17-e16 asked "from
  largest to smallest", but the solution had no `ORDER BY` and grading ignored order; MG and RS
  tie. Rule: the statement says the tie-breaker, the solution sorts by it, and the wrong answer that
  proves it goes in `WrongAnswers.guide` (`plausibleWrongGuideAnswersAreRejected`).
- **An exercise only enforces the rule its data exercises.** `DISTINCT ON … created_at DESC` passed
  without the `DESC` because no customer changed between orders, and an `UPDATE` without the product
  `WHERE` passed because `verify` only looked at that product. Rule: run the solution without each
  clause of the statement; if it still passes, show the row that decided it or make `verify` look at
  the whole table.
- **A rule the store data doesn't exercise goes to `tools/sql/checks/cNN.json`.** The guide grader
  compares with the solution only on that data, and more than a hundred exercises accepted an answer
  without the statement's clause, a constraint the wrong way round, or the right SQLSTATE coming from
  another table. Each exercise declares there the `cases` (extra data or verification), the
  `expectOn` of the error, and examples of what to reject and accept; the format is in
  `tools/sql/checks.mjs`, and `guideChecksHoldTheirOwnExamples` enforces the examples. Rule:
  constraint, index, and permission are checked by effect, never by name.
- **The error message doesn't say which statement caused it.** An `INSERT` with a three-letter UF
  passed the exercise that asks for an `UPDATE`, and 59 of the error exercises only looked at the
  SQLSTATE. Rule: a `check: error` exercise declares `expectOn` (what the message says) or `expectIn`
  (what the failing statement contains), with a wrong answer in `rejects`;
  `errorExercisesSayMoreThanTheCode` enforces it.
- **The student's `BEGIN`, `COMMIT`, and `ROLLBACK` mean what they wrote, and even so nothing
  stays.** `NestedTransaction` carries them out with savepoints inside the transaction the app rolls
  back. Only `CALL`, `VACUUM`, `CREATE INDEX CONCURRENTLY`, and the others in `needsNoTx` run raw:
  in an exercise, on the `store_grading` copy, thrown away afterwards; in an example, on the store,
  with the warning and the restore button. Rule: never skip a transaction statement without saying
  so. The extra case of a raw exercise finds what the previous run created: in `verify`, a procedure
  goes inside a `DO`, and `setup` cleans up first.
- **Role, slot, `ALTER ROLE … SET`, `ALTER SYSTEM`, tablespace, and another database don't go away
  with the copy.** They belong to the server. `ServerState` lists each one with the command that
  removes it and the one that puts it back: the copy compares before and after, and "Reset the store
  Database…" returns to the state saved in the template's comment. A new shared catalog
  (`pg_class.relisshared`) goes into `itemsSQL` and into the `ServerStateTests` list. Whoever changes
  the text of these commands bumps `buildVersion`: the saved state is compared by it, and with the
  old text everything looks like leftovers.
- **The administration connection doesn't inherit what the student saved.** An
  `ALTER ROLE postgres SET` can even block login; the connection's startup options win over it, and a
  `NOLOGIN` only comes off with `postgres --single`. The grader uses `connectToGrade`, which resets
  the changed parameters.
- **The student is a superuser and can lock up the server.** A card with `DROP DATABASE postgres`
  closed the course forever: administration came in through that database. `ServerRepair` fixes it in
  steps, from the ordinary command to `postgres --single`, which ignores role, password, and
  `ALLOW_CONNECTIONS`, and to the configuration folder redone by a separate `initdb`. Rebuilding the
  server (`destroy`) only on Reset, and only in the course folder. A new state that locks things up
  goes into `ServerRepairTests`.
- **On macOS PostgreSQL accepts `shared_buffers = '7000GB'`, and the whole Mac stops.** The memory
  is only taken when read, and a `TRUNCATE` or a checkpoint reads all of it. What tells beforehand
  what it will ask for is `postgres -C shared_memory_size`, without starting anything. A memory test
  uses `PostgresServer.memoryLimit` plus a little, never a large number.
- **In libpq's chunked mode, the command tag comes in the last chunk of rows.** The final result
  arrives with no rows and an empty tag, and it erased the `SELECT 6`: the Editor's History said "no
  statements" on every query.
- **`pg_file_settings` stops at the first syntax error in `postgresql.conf`.** What is in
  `postgresql.auto.conf` isn't even read: removing the student's setting isn't enough when the main
  file can't be read either.
- **A subscription (`CREATE SUBSCRIPTION`) blocks `DROP DATABASE`, even with `FORCE`.**
  `StoreDatabase.drop` removes it first.
- **The Editor has its own connection.** On the guide's one, a `SET SESSION CHARACTERISTICS` saved in
  the Editor changed the cards.
- **A faked COMMIT doesn't change the xid or `now()`, and doesn't end an `ON COMMIT` table, a cursor,
  or a lock.** `CommitGap` only shows up when the script looks at that afterwards; then the card runs
  again on the copy, with the real COMMIT.
- **In Swift's Regex, `\b` doesn't split `accounts.xmin`.** The default is the Unicode word boundary.
  Use `.wordBoundaryKind(.simple)` to search in SQL.
- **The lab pane can't query from inside a transaction with no query yet.** The read takes the
  snapshot, and the student's `SET TRANSACTION` gives 25001. `probe` picks where to read from.
- **In a `check: result` exercise, a case's `verify` doesn't run.** Only the result is compared, and a
  skipped step that doesn't change the result passes. Rule: the case's `setup` makes the step show up
  in the result (trigger, role with RLS, `current_query()`). And `OFFSET … FOR UPDATE` also locks the
  rows it skips: it is no proof that another batch was locked first (c20-e6).
- **The detail of a test in the practice exercises shows as plain text** (`TestResultsView`): no
  `<code>` or `<b>`, although `i18n.mjs` checks it as HTML.
- **The concurrency lab changes the real `store` database (COMMIT).** It puts the values back at the
  end of the script and on restart; on quit, Learn Things' `applicationShouldTerminate` calls the
  course's `prepareToQuit`, which waits for that restore (`concurrencyLab.finish()`) before stopping
  the server, for at most 3 s. `willTerminate` won't do: it is synchronous.
- **Reviewing content with many subagents at once blows the usage limit.** One group of two or three
  chapters at a time, asking before the next.

## Swift

- **`internal` is a reserved word**: `if let internal = …` doesn't compile.
- **A `defer` that changes the returned value doesn't change the copy already returned.** Rule: adjust
  before the `return`.
- **`actool` resolves relative paths in another process's folder.** It hands the work to a shared
  daemon, and with another session compiling an icon at the same time the error named another
  project's folder. Rule: `Icon/compile.sh` passes only absolute paths and checks that the
  `Assets.car` came out.
- **Reading `@Environment` outside the hierarchy crashes the app.** `TestNotices.hasContent` is called
  on a copy of the view, outside the tree; when it started reading `app.language` to build the error
  title, the app stopped with `EXC_BREAKPOINT` when opening an exercise with an error. Rule: a
  function called from outside `body` returns data, and the text is built in `body`.

## Testing in the open course

- To open on a screen: `./build.sh run -route sql/<route>`. Routes (`Sources/SQLUI/Navigation.swift`):
  `welcome` (the Overview), `chapter:c01` … `chapter:c33`, `exercise:<id>` (the ids are in
  `Resources/sql/pt/exercises.json`), `editor`, `plan`, `concurrency`, `schema`. With
  `-anchor c01-3` (section) or `-anchor c01-e3` (example, exercise, or question) the chapter scrolls
  there. `-appearance light|dark|light-hc|dark-hc` forces the appearance; `-window 1160x680` opens at
  the minimum size.
- `-test` shows what needed a click, without touching the student's progress (it goes to a temporary
  file): on an exercise, `-test starter|solution|file.sql` runs the tests; in the editor,
  `-test run` executes; in the concurrency lab, `-test 4` advances four steps. The README
  screenshots are taken like that, in dark mode, with `-window 1440x900`, scaled down to 1440 wide.
- **The reading sequence is not the chapter list.** It includes Plan and Concurrency (⌘→ goes through
  them), and the toolbar said "15 of 35" while the Overview said 33. The "N of M" counts only
  chapters.
- **A fixed-width column in a table crushes the flexible column at the minimum window.** In the plan
  tree the node name became "H…"; below 520 pt the time bar goes away and the rows column shrinks.
- **The window minimum is the sum of the columns.** Sidebar (ideal 260) + content (minimum 560) +
  pane (ideal 340) = 1160 (the `.frame(minWidth: 1160)` in `SQLCourse.swift`). With
  `minWidth: 1100` SwiftUI shrank nothing: it pushed 30 pt of the sidebar off the window. An
  `HStack` of controls with `.fixedSize()` wider than the column overflows on both sides;
  `ViewThatFits` with the stacked version solves it.
- The screenshot comes out at 1x (1440×900 px) when the window is on an ordinary display; don't assume
  Retina when cropping.
- The SQL tests take ~5 min (both languages), almost all of it in plan gradings and in the guide
  examples, each on a new copy of the database.
- **The pane is available on every screen, the Overview too.** With `isPresented` equal to
  `showInspector && !overview`, SwiftUI returned `false` through `set` on entering the Overview, and
  that saved the preference. A screen without its own pane gets one; don't turn the pane off by route.
- **Also check with the system's "Increase contrast" on**, not only with `-appearance light-hc`: the
  selection blue darkens and the soft scroll edge disappears. Colored icons and badges in the sidebar
  use `rowTint`, which turns white on the selected row (`backgroundProminence == .increased`).
- **In dark mode with "Increase contrast"**, the system leaves the selected row's text and icon in a
  faded light blue. Every sidebar row label takes `whiteWhenSelected()`, and so does the icon: it
  doesn't inherit the `Label` style, nor obey `.tint`. Outside the selection the modifier touches
  nothing, so the system color stays in effect. It only shows with the VM's system in dark mode;
  `-appearance dark` alone shows the same defect.

## Two languages

- **There is only one database, with names in English and data in Portuguese, in both languages.**
  Tables, columns, indexes, functions, aliases, and JSON keys are in English; what is a value
  (`'entregue'`, `'pago'`, cities, products) and the SQL comments in Portuguese stay in Portuguese,
  and the Schema screen says in English what each value means. One database per language was already
  tried: the SQL stopped being the same and grading needed two copies of everything. Rule: the SQL is
  byte-for-byte identical across languages (only comments and literals that are text shown to the
  student change). Progress is also a single one: `LearnThings/sql/progresso.json`.
- **A new table, column, or exercise name doesn't change without going into `renames.json`.** The
  saved answer uses the previous name; `CodeRenames` only replaces the ones in
  `Resources/<course>/renames.json`, and once per file.
- **The English doesn't come out of the extractor.** `node tools/sql/extract.mjs` writes
  `Resources/sql/pt/` and then runs `tools/sql/i18n.mjs build`, which assembles `Resources/sql/en/`
  with the structure of the Portuguese and the text from `tools/sql/translations/en/`. Each entry
  stores the sha1 of the Portuguese passage; if it changed, the build stops and
  `node tools/sql/i18n.mjs stale` lists what to retranslate. `englishWasBuiltFromThisPortuguese`
  (`LanguageTests`) fails if the English `guide.json` was built from another version of the
  Portuguese.
- **`node tools/sql/i18n.mjs check` before committing content or interface text.** It checks for
  missing, stale, or orphan translations, SQL identical apart from comments, matching tags and
  `<code>`, Portuguese left in the English, and the `t("en", "pt")` pairs in Swift
  (`Sources/SQLCore` and `Sources/SQLUI`) both ways. A Portuguese proper name quoted on purpose takes
  `"allow": "portuguese"` in the entry (in Swift,
  `tools/sql/translations/en/allowed-portuguese.json`).
- **SQL without comments passes unchanged into the English, with labels and messages in Portuguese.**
  `check` doesn't complain. An example that prints its own text (`'tabela inteira'`, `RAISE NOTICE`)
  needs an entry with `"allow": "literals"`; text that is only `<code>` with a generic name, one with
  `"allow": "code"`.
- **The concurrency lab text is content, not Swift.** The scripts (`scenarios`) and the free mode
  (`free`: title, summary, outcome per level, and the pane help) live in
  `Resources/sql/pt/concurrency.json`, written by hand (`extract.mjs` doesn't touch it); the English
  comes from it through `i18n.mjs build`, with the text of
  `tools/sql/translations/en/concurrency.json` and the SQL of the steps copied. New script or changed
  text: edit the Portuguese, `node tools/sql/i18n.mjs source concurrency <file>`, translate,
  `adopt concurrency <file>`, and `build`. The script stores only the chapter id; the "Read chapter"
  button shows the guide title. What stays in Swift is the interface labels, what is assembled from
  the state, and the SQL the free mode editors open with (`defaultFreeSQL`, the same in both
  languages). `concurrencyScenariosHaveTheSameShape` and `concurrencyFreeModeHasTheSameShape`
  (`LanguageTests`) check both languages.
- **The order of the question options isn't that of the source HTML.** In the original the right one
  was B in 81 of 142. `placeCorrectOption` (`extract.mjs`) puts the right one at position
  (chapter + question number) % 4 and keeps the others in order; the `key` remains the original's
  letter, and it is what progress stores and what keys the translation (`options/A`…). The letter on
  screen comes from the position (`GuideQuiz.letter(at:)`). Rule: a question explanation doesn't
  cite an option by letter or position ("the third one"); cite the content.
- **The displayed numbering isn't the id from c33 on.** c33 shows as chapter 25 and c25…c32 show as
  26…33. When checking "see chapter N" in the text, use the displayed number.
- **System menus follow `AppleLanguages`, not Learn Things' language.** `AppLanguage.save()`
  (`LearnCore`) writes `AppleLanguages` along with `appLanguage`, and `-lang` puts it in the argument
  domain; the Edit, Window, and Help menus only change on reopening the app, the rest changes right
  away.
- **A code block whose `lang` contains `psql`, `sql`, or a dialect is treated as SQL** by the checker;
  when translating the label ("sql (já rodou no setup)"), keep the word.
- **A view cache needs to know about the language.** Chapter rows sat in a cache by id; on a language
  switch the old screen still redrew once with the previous language's chapter and saved that text
  under the same id, and the chapter body stayed in English with the rest in Portuguese. Rule: the
  cache keeps the source value and checks that it is the same one.
- **The toolbar measures the item when it goes in.** Changing a `ToolbarItem`'s text from short to
  long left the path cut off ("Funda… › The rel…"). To change shape according to width, use two items
  in `if/else`, not one item with changing text.
- **At minimum width, check both languages.** English and Portuguese break in different places: the
  size "104 kB" and "SESSION A · XID" only got cut in one of them.
- **Text outside `en/` and `pt/` doesn't go through translation.** The leftover Portuguese tests only
  look at `en/`. What shows on screen, even when stored in `database.json` or inside an SVG, comes
  per language.
- **Cut off or struck-through text in a figure shows up in no test.** `tools/figures/check.swift`
  measures the letters of each SVG in a JSON and points out text outside the figure, over other text,
  or crossed by a stroke. Run it in both languages after touching a figure in `guide.html`: the
  translation may be wider than the original.
- **`d-line-muted` is a border color, not an arrow color.** In dark mode it almost vanishes into the
  background, and the foreign keys in the store diagram couldn't be seen. A stroke that carries
  information uses `d-line`.
- **The chapter's figure and examples use the same data.** The chapter 12 tree omitted Audio, and the
  Electronics interval didn't match the example's. When cutting a node from a figure, redo the
  numbers or say something is missing.
- **The path's width cap in the toolbar comes from the buttons the screen shows.** An item that
  doesn't fit goes whole into the », without an ellipsis. A new toolbar button goes into the path's
  `buttons` (`ScreenButton`).
- **The verification query isn't the student's.** A message about its result uses
  `source: .verification` in `ResultCompare`, otherwise it quotes a column they never wrote.
- **An error shown with `localizedDescription` needs to be `LocalizedError`.** Without that the screen
  only says "SQLCore.PGError erro 1".
- **The Overview has a path in the toolbar, as in the other courses.** If scrolled text shows under
  it, the fix is in `heroUnderToolbar`, which belongs to all of them, and not removing the path from
  one course.
- **A native drawing in the guide is a `drawing` block.** In `guide.html` it is the marker
  `<figure class="x-drawing" data-drawing="id" data-title="…">`, and `SQLUI/Figures` draws it.
- **"Roll back" is a promise, not a default.** The executor switched on its own to the no-transaction
  mode when it saw a `COMMIT`, and the editor committed a `DELETE` with Roll back on. Rule: whoever
  shows "rolled back" calls `ScriptRunner.run` with `alwaysUndo`. The as-it-came mode is only for
  what is born controlling the transaction: setups, examples with `BEGIN` in the original, and open
  experiments.
- **A write plan is measured with the write undone.** Running the `DELETE` and then the
  `EXPLAIN ANALYZE` measures a table without the rows. `tryRun` opens the savepoint before the
  statement and returns to it before measuring.
- **Fewer rows below a `Limit` is not an estimation error.** The node stopped being read. It only
  makes sense to compare what was read to the end, such as what feeds a `Sort`.
- **The store as it is rarely separates the right answer from the almost right one.** Nine exercises
  accepted the mistake the statement itself warns about (the `BETWEEN` boundary, the forgotten year,
  the sum that happens to match). When writing an exercise, write the wrong answer it wants to avoid
  in `rejects` and create the case where it fails.
- **`relfilenode` repeats across databases.** The grading copy is born from the store, with the same
  numbers, and `pg_buffercache` is server-wide: every query on it filters by `reldatabase`.
- **A case that measures the answer needs to say what it measured.** A `verify` with columns such as
  `reads_only_what_it_needs` or `created_index` rejected correctly and explained badly: the student
  read "1 expected row is missing" about a column they never saw. Whoever measures declares `says` in
  the case (`tools/sql/checks.mjs`), with the measured value in the text, and the output shows only
  the student's statements.
- **`ROLLBACK` doesn't undo everything.** `PREPARE` and the `pg_advisory_lock` session locks stay on
  the connection, which is the same for every card. `ScriptRunner` clears both after each rolled back
  run.
- **Table and index names repeat across chapters.** There are eight `events` tables in the database.
  A query on `pg_class` by `relname` compares `oid` with `'name'::regclass`, which follows
  `search_path`.
- **`ScrollPosition.scrollTo(id:)` pins the page to the target.** While nobody scrolls with the
  trackpad, any layout change returns to it, even after a scroll made by code or by accessibility.
  The chapter only uses it to open at the right position and releases it afterwards. `proxy.scrollTo`
  doesn't keep the target.
- **A jump in the lazy stack is checked by measuring, not at a set time.** It only estimates the
  height of what was never drawn. Two scrolls 150 ms apart landed right on an idle Mac and stopped
  short of the title on a busy one. `SectionJump` scrolls until the target's measurement says it is
  at the top.
- **A content change in the same pass in which the lazy stack corrects the position doesn't reach the
  screen.** The page opened on the saved card, a table above it changed height 0.1 s later, and the
  card's "waiting", set at that instant by the automatic run, stayed stale until the next change. The
  body had been evaluated with the new value. Rule: what starts on its own when the page opens waits
  for `SectionJump.hasSettled`. Don't wait for the jump to end: until then `PagePlace.pin` holds the
  row when the result of an example above pushes it, and without it the figure dropped as far as
  800 pt. The test only sees the first part with `Task.sleep` (`screen.wait` forces layout and
  separates the two passes) and with the window toolbar on top (`bar: true`).
- **Two owners discount the same push, and the page jumps twice as far.** The example above the figure
  grew 803 pt: the stack discounted it, `ScrollPosition`, which still held the opening target,
  discounted it again, and the page sat 803 pt lower until the next measurement. The target is
  released as soon as the page stops on it, and from then on only `PagePlace` holds it. A test that
  looks at the position at the end doesn't see this: `theExampleAboveTheSavedRowDoesNotPushIt` looks
  at every frame.
- **Returning to the course isn't opening the course.** The screen's `.task` runs on every return.
  Calling `start()` there threw away the sessions and dimmed Run Tests for 1.2 s with the server
  ready. `ensureRunning` checks behind the scenes, in the grading queue (between one grading and the
  next the copy doesn't exist), and only restarts if the server doesn't answer.
- **Text that cites a number from the database needs the database in that state.** The concurrency
  script said "stock ends at 10", and the student had already saved another value. The script sets
  the `watch.start` values before beginning and gives the student's back at the end.
- **`SQLCoreTests` uses a single server, and two processes knock each other down.** Whoever finishes
  first stops it in `atexit`, and the other fails with "server closed the connection unexpectedly",
  sometimes while preparing the database, which looks like a setup defect. `DatabaseTests.shared`
  holds `tests.lock`: the second process waits.
- **The last result of `GuideVerdict.user` isn't always the student's.** `tail` says whether it was
  the verification or the plan's JSON, and `inCase`, that the rows come from an extra case's data.
  The screen and Explain check both before showing the rows as "your result".
- **One connection for all cards calls for a queue.** `DatabaseService.run` serves in order, and
  `QueryTicket` says who waits and cancels only its own request. Cancelling by the connection knocked
  down another card's query.
- **A figure's sheet can't measure `NSApp.keyWindow`.** With the app behind another it is `nil`, the
  sheet opened at the column's size and "Zoom" didn't enlarge. Use the main window.
- **`pg_partition_tree` of an ordinary table comes back empty.** Summing the size through it gives
  null outside partitioned ones; `SchemaCatalog` falls back to the table's own size.
- **New text in the store calls for the English row in `StoreGlossary`.** The data stays in
  Portuguese in both languages, and the glossary test requires the store's fixed texts.
- **The chapter is a lazy stack, and a card's `@State` is lost when it leaves view.** The verdict and
  the output vanished on scrolling. What the card shows lives in `ChapterCards`, created by the page.
- **The page's initial position goes in the `ScrollPosition` `init`, not in a jump after appearing.**
  In a long chapter the top showed first. The jump in `onChange` is for someone already on the page.
  Even so the first frame comes out at the estimated height, hundreds of points out of place: the page
  only appears when the row's `NSView` is at the top (`PagePlace.isAtTop`). SwiftUI's measurement
  won't do, it says it arrived before the rows above have grown.
- **pageinspect shows the dead tuples of previous runs.** The lab saves the next xid on starting and
  hides what died before it. The order comes from `age(t_xmin)`, because the `lp` is reused.
- **The passages grading looks for in the plan are not text for the student.** "on stores" is a piece
  of an EXPLAIN line; every plan rejection goes through `GuideGrader.planTerm`.
- **libpq's ready-made notice mixes languages.** "WARNING" comes from the server, in English, and
  "DICA" the library translates according to the system. `NoticeBox` builds the text from the result
  fields, with labels in English.
- **Code 57014 is either the timeout or the Stop button.** `PGError.timedOut` and
  `PGError.interrupted` tell them apart; what the student stopped is not their error, and it doesn't
  mark a line or turn red.
- **An answer that depends on the session time zone calls for a case in UTC.** The app's connection
  opens in Brasília time, and a direct `::date` passed as if the time zone were in the code.
- **A new block in the middle of a section shifts its translations.** The key carries the block
  position (`c25-10/16`): renumber the following ones in `cNN.json` before `build`, otherwise they all
  show as changed.
- **`expect: "Index Scan"` in a plan rejects `Index Only Scan`.** And the word SubPlan never appears
  in the lines grading reads (`guideLines`). To require the subquery to become a join, ask for the
  join node (`Hash Join`).
- **A new exercise in the middle of a chapter changes the number of the following ones, not the id.**
  Progress goes by id; the sentences that cite “Exercise N” need checking in both languages.
- **`FigureSteps(tallest:)` draws the tallest step along with it, and `matchedGeometryEffect` finds
  two owners.** Rule: computed position (`.position`) when the piece moves between steps.
- **A `BEGIN` in the middle of a submission with several statements swallows the earlier ones.** The
  `ROLLBACK` also undoes what came before it in the same submission. Rule: preparation and
  transaction in two `execNow` calls.
- **`lang.cents` takes cents.** A price in reais comes out a hundred times smaller, with no error.
- **`MERGE` with an unreachable clause is rejected with `42601`.** A `WHEN MATCHED` without a
  condition before another one isn't ignored: the statement doesn't even run.
- **The guide exercise total is pinned in `ContentTests.guideLoads`.** Whoever merges two fronts adds
  both increases.
- **Each figure is cited only once in the guide.** `everyDrawingIsUsedOnce` rejects the second.
  Another chapter points to the section with a link, or creates its own id over the same piece.
- **An `ORDER BY` on an indexed column may have no `Sort`.** `pull-one-row` sorted by `id`, and the
  plan became `Index Scan` with a small `LIMIT`: the figure lied. A figure about `Sort` sorts by a
  column without an index, and the test checks the plan.
- **A plan shown in a figure depends on statistics.** A table created in the setup without `ANALYZE`
  gives one cost before autovacuum and another after.
- **An aborted transaction without a savepoint holds nothing.** Locks, xid, and snapshot are released
  at the moment of the error, not at `ROLLBACK`. With a savepoint, what came before it stays held.
- **A transaction forgotten open hangs the test's `DROP SCHEMA`, and the test lock with it.**
  `Sessions.close()` rolls all of them back before dropping the schema.
- **An `UNLOGGED` table comes back empty after a crash.** It is no good for showing what the WAL
  recovers.
- **A free space map page also gets an image in the WAL when there are checksums.** Counting images
  without filtering the fork counts extra pages. So do the catalog pages the planner marks with hint
  bits: how many there are changes between runs, and the text promises no number.
- **Each figure appears only once in the guide.** Another chapter that needs it puts a link to the
  section.
- **A test that creates an index or table in `store_grading` runs inside a rolled back transaction.**
  Without that, what is left changes the plan of the following tests. And `RESET ALL` also resets
  `search_path`.
- **`Text("\(number)")` groups thousands in the Mac's language.** For an id or a block, use
  `Text(verbatim:)`.
- **`chartPlotStyle` with `padding` moves the axes out of place from the drawing on top.** Give the
  slack in the scale domain.
- **A block put before `<section>` disappears without warning.** It is outside any section and the
  extractor ignores it. Put it before the previous `</section>` and look for the id in `guide.json`.
- **Several statements in one `exec` are a single transaction.** `VACUUM` and
  `CREATE INDEX CONCURRENTLY` go on their own.
- **`c33.catalog_written()` counts by the xid of the top transaction.** What a savepoint wrote doesn't
  show up.
- **`t_infomask & 64` doesn't prove a `FOR UPDATE`.** `FOR SHARE` sets that bit and 16: compare
  `& 80 = 64`.
- **A `CREATE DATABASE` carries on after the app closes.** The server stays up, and the database only
  appears in `pg_database` at the end: the reopened app tried to create the same one and stopped on a
  `23505`. Whoever creates or drops a database uses `StoreDatabase.administrator()`, which holds an
  advisory lock until the connection closes.
- **The translation `check` didn't see Portuguese inside code.** A label in a `SELECT`, the message of
  a `RAISE`, a comment in Go passed into the English. Now it compares each passage with the words
  only the Portuguese text uses. Labels and messages are translated with `allow: literals`; table data
  goes into `data`, in `allowed-portuguese.json`.
- **A made-up name inside a sentence is also translated.** `GROUP BY nome_do_alias` and
  `pg_input_is_valid(texto, tipo)` are places to fill in, and they passed into the English because
  `<code>` has to be the same in both. `check` now rejects, in inline code, a standalone block, and a
  comment, a name with a Portuguese word that is neither in the store nor in the chapter. Translate
  with `allow: code`; what is a real object or a false positive goes into `names`, in
  `allowed-portuguese.json`. It doesn't see a placeholder that happens to be a database column, such
  as `nome` or `valor`: those are found by reading.
- **node-postgres keeps only the first word of a command's response.** The recordings said `ALTER`
  where the server says `ALTER TABLE`. The extractor completes it, and stops if a command it doesn't
  know shows up.
- **Two figures with the same id give no error.** The second chapter shows the first one's figure.
  `GuideDrawingTests` now checks; with example and exercise ids, search for the id before creating.
- **The chapters' `find` is text, not regex, and counts across the whole guide.** A sentence that
  repeats in another chapter matches twice: take more context. And a `drawing` caption is HTML:
  `<code>`, not backticks.
- **An answer with `CONCURRENTLY`, `VACUUM`, or `DO … COMMIT` persists in the grading database.** The
  app renews the copy afterwards. In a test, each raw answer calls for a new copy.
- **To know whether a step came in another transaction, compare `xmin`.** That of `pg_constraint`
  changes on `VALIDATE`, and that of `pg_index`, at each phase change of `CONCURRENTLY`. Equal to the
  creation one, it all happened in a single step.
- **`ANALYZE` samples at random, and the cost of a small fraction moves by more than 12% between
  runs.** A test that compares costs uses `SET LOCAL default_statistics_target = 1000` first, and the
  sample becomes the whole table (up to 300 thousand rows).
- **`accessibilityValue` on a `Slider` only fills the description (`AXValueDescription`).** The value
  remains the position, "3" instead of "10,000 customers", and some readers only look at the value.
  Use `StopSlider`, `ValueSlider`, or `.spoken(name, value)`.
- **Every exercise that forbids something needs a test that fails when the student does it.** "No
  `enable_*`", "no recounting", and "no injection" were just sentences: the opposite answer passed.
  Put the forbidden answer in `rejects`.
- **Where two plans cost almost the same, the `ANALYZE` sample decides which one comes out.** In 12
  databases built from scratch, the official solution of c05-e19 was rejected in 1 and that of c08-e24
  in 2, in the app and in the tests, by the same path. `StoreDatabase` makes the `ANALYZE` of chapters
  5, 7, and 8 read the whole table. A new plan exercise calls for several builds (`store_template`
  redone), and not several gradings on the same database. From 13 on, sampling is the subject of the
  lessons.
- **`COPY … TO STDOUT` leaves libpq waiting for someone to read the rows.** Without `PQgetCopyData`
  to the end, `PQgetResult` returns the same state forever, and not even cancelling releases it.
  `COPY … FROM STDIN` needs `PQputCopyEnd` with an error.
- **`LEFT JOIN … WHERE p.id IS NULL` doesn't become an anti-join on 18.** The planner only converts it
  when the tested column appears in the `ON` (`p.cliente_id IS NULL`). With the primary key the plan
  is an outer join with a `Filter`, and the result is the same.
- **An answer that forgets a piece of the statement passes when the store lacks the row that disproves
  it.** Month boundary (`< '2026-01-01'`), tie-breaker, and quantity were the worst: the orders stop
  in December, and there are almost no ties. Swap pieces of the solution on purpose and see what still
  passes; whatever isn't equivalent calls for a case.
- **A tie only fails whoever forgot the tie-breaker if the stored order is the opposite one.** An
  `UPDATE` on the row with the smaller id moves it to the end of the table, and the incomplete
  `ORDER BY` returns the other one first.
- **Comparing a constraint's text rejects people who got it right.** `pg_get_constraintdef` returns
  `num_nonnulls(a, b)` differently for each order, and `>= 1` differently from `> 0`. `verify` inserts
  rows that must pass and rows that must fail, each in a rolled back subtransaction, and the result is
  the list of acceptances and rejections.
- **With `enable_*` off, any index becomes an answer.** An exercise that asks for an index gets a case
  that does a `RESET` of the parameters and asks for the plan again. Whoever accepts `Index Only Scan`
  needs it even more: with seq scan off, an index that only contains the columns is read whole and
  passes. On 18, an index with the filter column in second place also works: it is the skip scan.
- **`Actual Rows` greater than the estimate isn't always an error.** The inner side of a Merge Join
  counts each reread, `BitmapAnd` shows 0, a BRIN bitmap counts pages × 10, and whatever sits under a
  semi-join, an `EXISTS`, or a full `LIMIT` stops before the end. The rules are in the `Builder` of
  `Plan.swift`, with measured plans in the test.
- **EXPLAIN hangs the CTE on the upper node, and its time is inside whoever reads it.** Subtracting
  the child from the parent, as with other nodes, counts the CTE time twice.
- **A chapter's height is an estimate that moves by tens of thousands of points.** If it shrinks to
  less than the page has already scrolled, the column goes blank with the bar at the end. A distance
  from the top is not a place: `PagePlace` keeps the row and the screen height where it was, and
  gives both back, measuring again until the page stops.
- **What says what is on screen is the view, at that moment.** `onScrollTargetVisibilityChange` goes
  silent after jumps and width changes, and whoever kept the last notice took reading to an old row
  (three fixes patched that notice). Each row has a `RowMarker`, and `PagePlace` measures its frame.
  A row that left the screen stays in the tree, hidden and with the old frame: only a marker without
  `isHiddenOrHasHiddenAncestor` counts.
- **In an offscreen test, `withAnimation { proxy.scrollTo }` doesn't move.** A window without a
  display doesn't get the animation frames. To check scrolling, remove the animation.
- **A card that shrinks a lot leaves the lazy stack, and the ids inside it disappear.** `scrollTo` to
  a lab step does nothing; scroll first to the row's id, which the stack always knows.
- **Counting indexes or tables in `verify` rejects a correct answer with `CONCURRENTLY`.** The grader
  runs that script outside a transaction, and what it created is still there when the solution runs
  later. `verify` looks only at the object the statement asks for.
- **`reloptions`, `amname`, `pg_get_viewdef`, and the whole `pg_locks` list reject what the statement
  didn't fix.** One more option, an `INCLUDE`, or the `AccessShareLock` of a `SELECT` change the text.
  Compare the column the exercise teaches, and write in `accepts` two solutions different from the
  official one.
- **The student's BEGIN inside the app's transaction doesn't mean what they wrote.**
  `NestedTransaction` opens a real transaction as long as the script has written nothing, and only
  then moves to savepoints. The level that can't apply goes to `unmetModes`, and the app runs again on
  the copy or says so. A new transaction statement goes into the `TransactionTests` table, which runs
  each script on the raw connection and in the app and compares result, error, and state.
- **After a `DatabaseService.grade`, the grading copy is still swapped in the background.** The next
  test found `store_grading` half done and failed with `08006` or `08001`. A test that grades through
  the app ends with `resetStore()`. One that has its own server and stops it at the end waits for
  `db.gradingQueue?.value` first: the swap knocked down the next test once in twenty.
- **The grader also talks to the server.** The `NOTICE`s and `WARNING`s of the preparation and of
  `verify` are not the student's.
- **The continuation indent of a wrapped line has a ceiling.** `CodeWrap.continuation` serves the
  editor and the card height calculation; with the full indent, at 150% there was one letter left per
  line.
- **The previous jump's row still measures after the target changes.** `SectionJump.measure` only
  accepts the current target's.
