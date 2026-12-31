# Database course gotchas

What cost time in the "Database" course (a relational database from scratch) and the rule that
keeps it from happening again. Read the root `gotchas.md` too, which applies to every course.

## JavaScriptCore and Node

- **A top-level `class` in a script is not a property of the global object, but it is a variable in
  the global scope.** In Node, `ctx.Disk` gave `undefined` in `tools/database/conform.mjs`; the way
  out was to evaluate `var __api = { Database, Disk, ... }` and read `ctx.__api`. The same rule is
  what lets the Pocket Database swap pieces: a later script assigns `Page = __user[i].Page`, and
  `insertRow`, declared earlier, starts using the student's `Page`.
- **`spawnSync` overflows with large output.** The check against `sqlite3` with 20 thousand rows
  gave `ENOBUFS`; `conform.mjs` passes `maxBuffer: 1 << 28`.
- **In the test snapshots, what Swift reads is plain JSON.** `view: "page"` is
  `{ start, header, pointers, free, cells }` in bytes, adding up to 4096; `view: "tree"` is
  `{ levels: [[{ page, leaf, keys, index? }]] }`. A test checks both shapes.

## SQLite format

- **The cursor is no good for finding where to insert.** The cursor's `next()` jumps to the
  following leaf; `insertRow` and `deleteRow` use `findLeaf`, which returns the real path.
- **The pager writes nothing before the end of the statement** (no-steal): only clean pages leave
  the cache. So undoing a failed statement is throwing the cache away and reopening the same disk.
- **Compare texts by code point, without building arrays.** The first version of DELETE rebuilt
  the whole index and compared strings with `Array.from`, and `conform.mjs` went past 10 minutes.
  Today removal takes the entry out of the leaf when it is not the last one, and only rebuilds the
  index in that case.
- **Every schema change bumps the schema cookie (byte 40)** and every write bumps the change
  counter (byte 24) and the version-valid-for (byte 92). Without that `sqlite3` reads an old schema
  from its own cache.
- **The start of the `-journal` stays zeroed until the first sync.** The first 12 bytes, the
  signature and the count, are only written after the old pages are safe. A test that copies the
  journal before the commit to imitate a crash has to write them, or SQLite treats it as empty.
- **The busy timeout does not wait for a transaction that has already read.** SQLite refuses right
  away, because its view will already be stale. To measure the wait, the second connection cannot
  have read anything.
- **Removing cannot just skip the level that emptied.** The first version replaced an internal page
  with no cells by its only child, directly in the grandparent, and the leaf ended up one level
  above its siblings: `integrity_check` says `Child page depth differs`. The empty page borrows a
  child from a sibling or merges with it; the test "Leaves stay at one depth while deleting from
  the left" reads the tree every 10 removals.
- **An empty leaf that is not the root breaks SQLite's reads**, not just writes: it still finds a
  row by rowid, but `SELECT count(*)` gives `database disk image is malformed`.
- **Splitting into two halves is not always enough.** A 4,000-byte row in the middle of a leaf full
  of small rows leaves one half larger than the page. The split fills as many pages as needed.
- **A `Page` object does not survive another pager read.** With a one-page cache, `allocate`
  changed page 1, read the trunk (which evicted page 1 from the cache) and marked dirty a re-read
  page 1, without the change. Keep the object and mark that same object.
- **The pieces ignore the reserved bytes (byte 20).** macOS's `/usr/bin/sqlite3` creates files with
  12 reserved bytes at the end of each page; a page rebuilt from scratch in one of those files puts
  cells there, and `integrity_check` says `Offset 4088 out of range 1945..4080`. That is why the
  scenarios where SQLite writes start from the course's empty file. Fixing it means teaching the
  `page` piece to read byte 20; that was not done.
- **A record can have fewer values than the table has columns.** After an `ADD COLUMN`, the old
  rows end earlier, and only `tableRow` fills in with the `DEFAULT`. Code that reads a column from
  a raw record (`record()[position]`) gets `undefined`: `createIndex` read it that way and indexed
  `undefined` on the old rows.
- **SQLite only checks the type of the `DEFAULT` when the table has rows.** On an empty table,
  `ADD COLUMN c INTEGER DEFAULT 'x'` passes, and the error only shows up on the `INSERT` that uses
  the default. A rejection test with an empty table passed on ours and failed on `sqlite3`.

- **Page 1 has 100 bytes less, and a cell can fit in every leaf but it.** The first schema row
  longer than 3,950 characters threw a `TypeError` in the split. As in SQLite, the root keeps zero
  cells and a rightmost child, and `deleteRow` accepts that root: it does not pull up a child that
  does not fit, and becomes a leaf again when the child empties. Scenario 10 of `conform.mjs` goes
  through this with `ALTER TABLE` and with removals in every order.
- **A plain `BEGIN` does not take the snapshot in SQLite**: the first read does. The lab takes it
  at `BEGIN`, and the `leitores` reading states the difference.
- **Apple's `sqlite3` reserves 12 bytes at the end of each page** (header byte 20), and the cell
  positions come out 12 below those of a course file. The tests that read a page through
  `sqlite_dbpage` add that byte.
- **A round real in a REAL column goes to disk as an integer.** `typeof()` says `real`, and the
  serial type is that of an integer: do not deduce one from the other.

## Content and tests

- **The `find` of a wrong answer cannot have a comment.** The solution of each language loses the
  comments of the other (`// en:`, `// pt:`), and a snippet with a comment exists in only one of
  them: the `wrongAnswerFailsSomeTest` test fails because it does not find the snippet.
- **The starter code has to fail on a check, not on an exception.** A test that reads page 3 right
  after a split throws `page(3): the database has 2 pages` with a piece that does not split yet.
  Put a `t.expect('pageCount', …)` before reading a page that may not exist.
- **A test that checks which page each cell ended up on uses cells of the same size**, with the
  math in the step label (`39 × 107 = 4,173 bytes, and half is 2,086.5`). With varied sizes nobody
  checks the math in their head, not even whoever wrote the test.
- **The rare branches of removal do not show up by inserting and removing rows.** For the sibling
  that lends, the one that merges and the parent that splits, the tests build the tree page by page
  (`grove`, `plant`, `wide`); with `insertRow` and `deleteRow` the tree almost never gets there.
- **"Changes nothing" includes not dirtying a page.** A `markDirty` before the `return false` or the
  `throw` passed every test. The way to catch it: `flush()` before the rejected statement, and then
  check `isDirty`.
- **The SQL layer only uses from the pieces what the statement asks for.** `DELETE` read
  `cursor.path`, a private field of the reference; in the Pocket Database the cursor may be the
  student's. When in doubt, turn on My pieces with a solution written another way.
- **A new rule in the statement calls for a wrong answer that breaks it.** Run the mutation against
  the previous tests: if it passes, the rule was not being enforced.
- **The numbers in the readings come from `sqlite3`, not from memory.** macOS's `/usr/bin/sqlite3`
  creates files with 12 reserved bytes per page, which changes the overflow limits; to measure
  limits, create the file with the course engine and open it with `sqlite3`.
- **The error type only goes into the statement if the test looks at the name.** The out-of-range
  position tests accept any error; those of `rewrite`, `insertRow` and `indexInsert` check for
  `RangeError`. The statement says "throws an error" in the first case and `RangeError` in the
  second.
- **A piece throws messages in English, like SQLite.** The catalog used `tr(en, pt)`, and the
  English solution came out with Portuguese inside (`solutionsKeepOnlyTheirLanguageComments`
  catches it). The messages the student writes stay in English, and `localize` in `sql.ts`
  translates them in the lab.
- **Every plan line expected in the planner tests was checked in `sqlite3`.** On a tie SQLite uses
  the index created last, and `IS NULL` uses an index (`name=?`); from memory, both came out wrong
  in the first version.
- **The course planner is not SQLite's when two things compete.** With `age = 20 AND id < 50`
  SQLite uses the index with `(age=? AND rowid<?)`, and an `ORDER BY` on another column can make it
  drop a range. The fixed order is a simplification stated in the `plano` reading; do not write "the
  same plan here and there". The test lines that diverge have a comment.
- **Rowid 1 takes no byte in the record, rowid 2 takes one.** A test of the index cell limit that
  swaps the rowid changes the size by 1 byte: the "1,003 bytes" case had 1,004, and a limit off by
  one passed. Use rowid 1 on both sides of the limit.
- **`open()` starts over even without `close()`.** The join opens the inner side again on every
  row, so the test that reopens has to stop in the middle, and not after exhausting and closing.
- **A round real does not exist in JavaScript.** `3.0` and `3` are the same number, and SQLite
  treats them differently: in a TEXT column it stores `'3.0'`, and STRICT says `REAL value`.
  Scenario 9 of `conform.mjs` failed five times just because of a `3.0`. The type tests and
  scenarios use reals with a fractional part (`-2.25`), and the `tipos` reading states the
  simplification.
- **Changing what a `CREATE TABLE` without `STRICT` does changes old tests.** Scenario 5 of
  `conform.mjs` expected rejections from a table without `STRICT`, which used to be always STRICT.
  When touching SQL semantics, run the whole `conform.mjs`, not just the new scenario.
- **`Number(text)` is not the test for "is a number".** It accepts `''`, `'0x10'` and `'Infinity'`,
  which SQLite leaves as text. Affinity checks the shape with a regular expression first, and there
  is a wrong answer that uses `Number` alone.
- **Page, frame and rowid numbers in a test go past 9.** JavaScript's `sort()` with no comparator
  orders text, and with 1, 2 and 3 it works out. The tests use 2, 9, 10 and 11, and keys near 2^53.
- **To test the order of two writes, the test disk records the state at `sync`.** Checking only
  the end does not set apart code that zeroes the log before syncing the database. The fake disk
  keeps the frames, the pages and the salts at that instant.

## Screens

- **Header controls need a real stacked variant.** Power Failure had a `ViewThatFits` whose second
  option put the same four `fixedSize` controls in an `HStack` inside a `VStack`: at the minimum
  window nothing fit, and the whole screen became wider than the window, cut off on the right. Each
  option of `ViewThatFits` has to be narrower than the previous one (pieces on one line, script and
  mode on the other, then one per line). Shoot at the minimum window (`-window 100x100`) with the
  sidebar and the panel open.
- **The Power Failure lab and the Challenges share the Pocket Database engine.** The power failure
  challenge records the scripts and erases the recording at the end; that is why `CrashLab` records
  again when a cut returns `nil`, and everything that shows a result is redone when
  `PocketLab.generation` changes (other pieces, other language).

- **The Pocket Database engine opens once with the student's pieces.** Solving or changing a piece
  after that did not reach the lab: Power Failure kept the old piece, and the "Your pieces in use"
  strip, which reads progress on the spot, already said the new one was there. `PocketLab` keeps
  the pieces it opened with (`openedWith`), and `loadIfNeeded`, which every lab screen calls on
  appearing, reopens the same file when they have changed. To check on screen, change a solved
  piece and go back to Power Failure without touching Reference and My pieces.
- **Check with SQLite only compares the query that still holds.** It ran the last `SELECT` again,
  even with an `INSERT` or an `ALTER TABLE` after it, and `sqlite3` reported "not the same" on a
  correct file (found when removing a column in the VM). Today a statement that succeeded after the
  query leaves the check with just the counts; `DatabaseLabCheckTests` enforces it.
- **A view with `aspectRatio` inside a `ViewThatFits` measures wrong.** The measurement comes with
  zero width, and the wide option either loses its turn or goes over what comes below. Give the
  wide option an `idealWidth` (`index-descents`) or fixed width and height (`page-size-tradeoff`).
- **What moves in a `StageView` needs the same `id` in both steps.** A page that leaves the disk
  and enters the cache is the same `id`; the one that stays in its place is another. A copy waiting
  to leave sits on top of the original: leave it with no text and no color, otherwise the color
  doubles.

## Two processes

- **POSIX locks belong to the process.** Two connections in the same process never block each
  other, and closing any descriptor of the file releases all of its locks. That is why the other
  side of Two Processes is always `/usr/bin/sqlite3` in a subprocess, and never `import SQLite3`
  inside the app.
- **Apple's `sqlite3` creates databases with 12 reserved bytes per page** (it is compiled with
  `SQLITE_HAS_CODEC`). The course engine does not handle that: the Two Processes database is born
  from our engine and only then does `sqlite3` open it.
- **Other cores see the writes in the `-shm` out of order.** On an ARM, a reader may see the new
  header before the entries it announces. `Shm.barrier()` sits around `shmWriteHeader` and
  `shmReadHeader`, in the engine and not in the student's piece. A C program with the same byte
  pattern found the old entry in 3% of the reads without the barrier; through JavaScriptCore this
  never showed up, and that is why the test enforces the order of the calls, and not the race.
- **`Process.waitUntilExit()` hung in a cooperative pool task** after `sqlite3` had already exited,
  and the test stayed stuck forever. `SQLiteShell` uses `posix_spawn` with
  `POSIX_SPAWN_CLOEXEC_DEFAULT` and its own `waitpid`: the end belongs to this code, and the child
  inherits no descriptors from the app.
- **The ordering with `sqlite3` comes from a marker, never from timing.** Each command is followed
  by `.print @@learn-things-N@@`, and reading stops at it; `.timeout 0` makes every busy lock turn
  into `Error: database is locked` right away (in `-batch` mode the error comes out without
  "Runtime error near line").
- **An `@Observable` calls the `didSet` of a property assigned in `init`.** `ProcessesLab` had
  `scenarioID` with a `didSet` that restarted the run; `-scenario` in `init` fired a second run at
  step 0 that beat the one from `-step`. Switching scripts now goes through `sync()`.
- The `-shm` is mapped with `mmap` and handed to JavaScript without a copy; on macOS `mmap` is
  coherent with `pread` and `pwrite`, so what `sqlite3` writes shows up immediately to the piece.

## Figures checked against SQLite

- **A file created by macOS's SQLite ruins the page math.** To check a size (the 4,061-byte limit
  in the cell, the pages of a table), start from a file of our engine, like the `pocketFile` of
  `OverflowFigureTests`. The system library ships `dbstat`.
- **`anchorPreference` on a parent erases the children's anchors.** When the box and a part of it
  send the same key, the outer one uses `transformAnchorPreference`.
- **On a small table the cache hides the cost of the index.** `accessCostFollowsSQLite` uses
  `PRAGMA cache_size = 10`; with the default, each page would only be read once.

## Verifying

- `node tools/database/check.mjs <checkpoint>` runs a checkpoint's tests with the solution and with
  the starter code, in both languages; `node tools/database/wrong.mjs` runs the wrong answers;
  `node tools/database/conform.mjs` compares the engine with `/usr/bin/sqlite3` in nine scenarios,
  with `integrity_check`.
- `-route database/processes -scenario writers -step 3` opens Two Processes with three steps run;
  the tests in `ProcessTests.swift` run the three scripts against the real `sqlite3`.
- In the app, `-route database/pocket -scenario demo` opens the Pocket Database with a table, an
  index and some statements already run, and `-test solution` turns on My pieces with the
  solutions. `-scenario types` runs affinity: a table without `STRICT` converting, and a `STRICT`
  one refusing.
- **The VM screen goes dark, and the capture fails with "could not create image from window".**
  Move the pointer in the VM before shooting. A two-hour `caffeinate -d` was not enough in a
  four-minute run; what held it was a `caffeinate -u -t 3` before each `open` and each shot, which
  counts as use and lights the screen. Run `fotos.sh` in the foreground: in the background
  `vmpal_exec` kills the process when it finishes. For the 2200×1300 window to fit, the VM screen
  has to be fixed and larger (`2560x1440@1x`); set `window` back at the end.
- **`vmpal_send_files` does not overwrite: a zip with the same name arrives as `name 2.zip`.**
  Unzipping the fixed name opens the old app, and a whole round of screenshots showed text that had
  already changed. Delete the zip from the VM's desktop after unzipping, or always open the newest
  one.
- **The tree levels come without the parents.** The `levels` JSON brings only the pages of each
  level; `TreeBox` deduces the parent from the count of keys + 1 and, if the math does not add up,
  draws no link at all. A list without lines is better than a line to the wrong parent
  (`TreePictureTests`).
- **The trace list has a cap; no count comes from it.** The console counted pages and splits over
  the 600 steps that reach the screen, and a large `.fill` said less than it did. `splits` and
  `touched` are counted in `trace()`, before the cut.
- **Inside a `ScrollView`, a scrolling panel asks for the height of its whole content.** In the
  narrow Pocket Database, the history and the map use `fillsHeight(atLeast:)`, which gives equal
  minimum and ideal: they split the leftover height and, when it runs short, the screen is what
  scrolls.
- **A segmented picker does not shrink below its labels and invades its neighbor.** Measure the
  label in Portuguese before fixing a panel's width (`Theme.crashResultMin`). Inside a
  `ViewThatFits` it asks for more than it needs and loses its turn too early.
- **A new drawing in the readings fits in 53 columns.** That is what the 800 point window shows;
  the rest only appears by scrolling sideways. Old blocks in other readings still go past that.
- **A test of rejections only passes with the empty file**, because calling a missing piece also
  throws. Start it with a case that is valid (`emptyFilePassesNoTest`).
- **A log that starts over has 0 `frames` and a full file.** The WAL tests only started from a new
  `Wal`, in which both are 0, and accepted writing the header when the file is empty: after a
  checkpoint the old salts stayed in the header, and the next commit vanished on read.
- **An ordering test needs numbers of different widths and a text that looks like a number.** With
  text keys, ordering by `String(key)` and by `compareKeys` gives the same; 9, 10, 100 and `'10'`
  set the two apart.
- **A figure checked in the engine: load only `kernel.ts` and `pieces.ts`.** `reference.ts` cites
  the pieces of all parts, and without them throws an exception that shows up as invalid JSON.
- **When drawing the execution of a query, walk `built.root` in a test.** `buildSelect` always
  places a `Filter` with the whole `WHERE`, even when the index has already narrowed the range; the
  old diagram skipped it.
- **A lookup whose row is the last of the leaf also reads the next leaf.** Compare the start of the
  events, not the set of pages touched.
- **The parser accepts a constraint as part of the type.** `TEXT UNIQUE` becomes a two-word type,
  and that is how a SQLite file with constraints opens. Whoever writes to the schema has to refuse
  it (`refuseConstraints`): a `UNIQUE` without the automatic index leaves the file "malformed" for
  sqlite3.
- **Reopening the engine takes the database and the `-wal`.** With only the database bytes,
  switching pieces or language lost everything still in the log. `PocketEngine.file()` returns both
  from the same moment.
- **A page that is all the same has the same checksum in both byte orders.** A test of the WAL
  checksum order needs different bytes within the same word; with `pageOf(n)` the wrong answer
  passed.
- **`trace()` is not in the statements.** A lab that depends on it to light up pages stays dark
  with the student's piece: `openPager` counts the page from the outside.
- **`integrity_check` does not judge values.** A cut without a log can lose money in a file it
  approves.
- **An exception in a ready-made function may come without the student's line.** In strict mode,
  `return getVarint(b, at)` takes the student's function off the stack. The harness then gives the
  name of the ready-made function (`readyFunction`).
- **A "changes nothing" test passes with the starter code.** Start it with a check that requires
  the piece to work. `starterFailsOnAnExpectationInBothLanguages` enforces that no test passes.
- **A word the parser does not know can become an alias.** `a LEFT JOIN b` ran as a plain join,
  with `LEFT` as an alias. The SQL words the database does not have are in `UNSUPPORTED` and
  `NOT_ALIAS`, in `sql.ts`.
- **The page drawing reads the student's bytes.** With garbage in the header the areas run past the
  page: `PageLayout` cuts at 4,096 bytes and warns.
- **The read mark in the `-shm` does not limit what the reader reads.** It reads up to the
  `mxFrame` in the header, even with a lower mark; the mark only tells the checkpoint where to
  stop. The course text said the opposite, and the engine did not.
- **On a `Slider`, `accessibilityValue` is only the description.** The value the screen reader gets
  is the binding's: with an exponent in it, 50% becomes 1.7. Use `LogSlider`. In a group, the value
  does not arrive: put the text in the name.
- **An exception that goes to the screen goes through `errorText` (TypeScript) or
  `EngineErrors.text` (Swift).** JavaScriptCore and the ready-made functions speak English, and
  `\(e)` put that in the middle of a Portuguese sentence.
- **The Pocket Database deadline grows with the work.** A large `.fill` on a slow Mac went past the
  20 seconds with no loop at all. `extraTime` counts the rows requested and the pages in the file.
- **An unclosed quote swallows the `SQLiteShell` marker.** The statement first goes through
  `sqlite3_complete`; what does not close is refused without reaching the process.
- **JavaScriptCore does not let itself be stopped from another thread.** The `Watchdog` with a
  `StopSignal` arms the deadline in slices of 0.1 s of CPU, and the Stop button is served at the
  end of one of them. Calling `JSContextGroupSetExecutionTimeLimit` from outside waits for the
  statement to finish.
- **UPDATE and DELETE have no covering index.** They change the whole row, and SQLite's plan says
  `SCAN t` or `SEARCH t USING INDEX`. The `SELECT` with the same WHERE may say `COVERING`.
- **A page of equal bytes hides the byte order of the checksum.** With `fill(7)`, the `-wal`
  checksum gives the same in big-endian and little-endian, and a `walChecksum` with the wrong order
  passed. A test page for a checksum has different bytes within a 4-byte word.
