# Relational database from scratch

Proposal of December 15, 2026. Approved on December 19 with a cut: only parts 1 and 2 (the file and
the tree). Parts 3 and 4 (the query and the crash) were requested on December 20 and are designed
below, with the decisions taken for them at the end.

A course in which the student builds a relational database, piece by piece, in TypeScript: from the
bytes of a row to a table with an index, stored in B+trees inside a file; then the query that runs
on top of them and the log that makes the file survive a power failure. It is TCP's sibling: each
piece has a statement, starter code and tests, and the finished piece replaces the reference one in
a lab where the whole database runs.

What the course has of its own: **the file the student's database writes is a real SQLite file.**
The `sqlite3` that ships with macOS opens it, checks it and queries it. The proof that the piece
works is not only the app's test: it is a database that runs on billions of devices accepting the
student's file.

## Why it is not the SQL course again

SQL teaches how to use PostgreSQL and, in chapters 14, 15 and 19 to 24, how to *read* what it does
inside (`EXPLAIN`, `pageinspect`, MVCC). There the student observes; here the student writes. Where
the subject touches, the reading points to the other course's chapter instead of repeating it:

| Built here | Already explained there |
|---|---|
| page and row in bytes | SQL 22 (storage) |
| B+tree, page split | SQL 14 and 23 |
| index page, key + rowid | SQL 14 and 23 |

There is also a contrast that teaches: PostgreSQL keeps the row in a heap and the indexes point to
it; SQLite keeps the row in the table's own B+tree, by the `rowid` key. Whoever takes both courses
sees two answers to the same problem.

## What the code has today

Checked at revision `35d3b82`:

- **TCP already has the "pieces" mechanics.** 12 checkpoints (6 of TCP, 6 of HTTP), each with
  `checkpoint.json`, `starter.ts` and `tests.ts`; the solution comes from a single reference file
  (`stack.ts`, `http.ts`). `harness.ts` runs each test with the student's piece and with the
  reference one, and the screen compares the two step by step.
- **This mechanics is tied to TCP.** `PieceTests.swift` is an extension of `NetworkRunner`,
  `harness.ts` names the 15 pieces, and `CheckpointSession`, `CheckpointView`, `TestPanel`,
  `CheckpointInspector`, `ReadingView` and `ProgressStore` are internal to `TCPUI` (about 1,700
  lines). Only three points are really about networking: the Reassembler tape, "View in network"
  and the `isHTTP` branch.
- **TypeScript runs without installing anything**: the `sucrase.js` in `Resources/shared` strips the
  types and the system's JavaScriptCore executes, with a time limit enforced by the `Watchdog`.
- **Registries**: `CourseID` has six cases and `legacySupportFolder` does not accept a course
  without an old app.

### What was proven before this text

A throwaway engine of about 100 lines (outside the repository), checked with `/usr/bin/sqlite3`
3.54.0 on this Mac:

| Question | Result |
|---|---|
| Does SQLite accept a B+tree written by JavaScript, with splits? | Yes: 20,000 rows, 258 pages, `integrity_check` = `ok`, correct lookup by key |
| Does it accept an index of ours and use it? | Yes, with one leaf: `SEARCH t USING INDEX i (b=?)`. An index with a split has not been tested yet |
| Does it recover a transaction from our WAL? | Yes; and with the WAL cut 50 bytes before the end, it ignores the incomplete transaction |
| Does a half-empty leaf after `DELETE` cause trouble? | No |
| And a completely empty leaf? | **Yes**: it finds a row by rowid, but `SELECT count(*)` and any query that walks the table stop with `database disk image is malformed` (checked on December 19). The `DELETE` piece has to take the empty leaf out of the tree and give the page back |
| Is it fast enough? | 20,000 insertions in 0.14 s with JIT and 1.8 s without, in the system `jsc`. Still to measure inside the app |

`JSContext` has no `TextEncoder`: the conversion to UTF-8 comes ready in the engine.

## The course

Four parts, 16 pieces and 10 readings. Each piece uses only the previous ones, and those the student
has not done yet are the reference ones: you can start with any of them.

### Part 1: The File

Readings: *What a database promises* (what a CSV lacks), *Bytes, bits and hexadecimal* (what the
pieces ask of low-level JavaScript, with a number done by hand for each idea) and *Pages, not rows*.

| # | Piece | What the student writes |
|---|---|---|
| 1 | `varint` | integers from 0 to 2⁵³ − 1 in 1 to 8 bytes, round trip |
| 2 | `record` | the row in bytes: header of types and values, with `NULL`, integer, real and text |
| 3 | `page` | the 4 KB page: pointers grow from one side, cells from the other; insert, remove, compact |
| 4 | `pager` | read and write pages with limited memory: cache, dirty page, who leaves when it fills; allocate and free pages through the free list |

### Part 2: The Tree

Readings: *Why a B+tree* and *An index is another tree*. (Until December 20 this part ended with
*What a real database adds*; the reading moved to the end of part 4, with the same id.)

| # | Piece | What the student writes |
|---|---|---|
| 5 | `cursor` | go down from the root to the leaf, find a key, walk in order |
| 6 | `insert` | insert and split; the root grows without changing its number |
| 7 | `delete` | remove, take the empty leaf out of the tree and give the page back to the free list |
| 8 | `index` | the order between values of different types and the index tree, which keeps entries in internal pages too |

**Simplifications, stated on the screen where they appear:** a row fits in one page (no overflow
pages: up to 4,061 bytes in the table and 1,002 in the index), integers up to 2⁵³ − 1, no merging of
half-empty pages, no `VACUUM`. Without a log, `flush` writes the pages straight to the file; part 4
shows what that costs in a crash and adds the log.

### Part 3: The Query

Readings: *From text to plan* (from SQL to the command tree, the catalog that lives in the file
itself, and the planner that chooses where to read from by counting pages) and *One row at a time*
(the iterator model, the three-valued logic of `NULL`, joins and grouping).

| # | Piece | What the student writes |
|---|---|---|
| 9 | `catalog` | `CREATE TABLE` and `CREATE INDEX` as rows of `sqlite_schema`: allocate the root, write the row, bump the schema version, and read the columns back from the stored SQL |
| 10 | `operators` | `evaluate` with three-valued logic, and the `Filter`, `Project`, `Sort` and `Limit` iterators, all with `open`, `next` and `close` |
| 11 | `join` | nested loop join (`NestedLoopJoin`) and hash join (`HashJoin`), and grouping (`GroupBy`) with `count`, `sum`, `min`, `max` and `avg` |
| 12 | `planner` | `planAccess`: scan, seek by rowid or use an index (and when the index covers the query and when it makes sorting unnecessary); `planJoin`: rowid, index, hash or loop for the inner table |

The parser comes ready (`sql.ts`): tokens, commands and expressions by precedence, returning a tree
that the pieces receive with each column already replaced by its position in the row. The accesses
the reading pieces make (scan through the `Cursor`, a rowid range, an index range through the
`IndexCursor`, one lookup per row) also come ready: the planner chooses, they execute.

**The SQL the database understands from here on:** `CREATE TABLE`, `CREATE INDEX`, `INSERT`,
`SELECT` (columns and expressions, `JOIN … ON`, `WHERE` with `AND`, `OR`, `NOT`, `IS NULL`,
comparisons and arithmetic, `GROUP BY` with the five aggregates, `ORDER BY` with `ASC` and `DESC`,
`LIMIT`), `UPDATE`, `DELETE`, `EXPLAIN QUERY PLAN`, and in part 4 `BEGIN`, `COMMIT`, `ROLLBACK` and
two `PRAGMA`s.

**Simplifications of part 3:** inner joins only and in `FROM` order (SQLite reorders); no
subqueries, `HAVING`, `DISTINCT`, outer joins or functions beyond the five aggregates; comparisons
between types by the format's order (`NULL`, numbers, text), without affinity conversions; `ORDER BY
… DESC` always sorts, because the cursor does not walk backwards; the planner follows rules in the
order of SQLite without statistics, and does not estimate cost.

### Part 4: The Crash

Readings: *What the disk promises* (write cache, `fsync`, torn page, rollback journal versus WAL),
*Many readers, one writer* (snapshots, the single writer, why the checkpoint stops at the oldest
reader) and *What a real database adds* (the reading that closed part 2, rewritten: what is still
missing after the four parts).

| # | Piece | What the student writes |
|---|---|---|
| 13 | `wal` | the WAL checksum (32-bit words, big-endian or little-endian) and `walAppend`: the 32-byte header, a frame of 24 + 4,096 bytes per page, the last one marked as commit, and the `sync` at the end |
| 14 | `recovery` | `walOpen`: read the WAL after a crash, check header, salt and checksum of each frame, and keep only up to the last whole commit; `walFind`: the newest frame of a page up to a limit |
| 15 | `backfill` | `walCheckpoint`: copy the WAL pages back to the database file up to a limit, `sync` the database, and restart the WAL when everything was copied and nobody is reading |
| 16 | `snapshot` | `beginRead`, `endRead`, `beginWrite`, `endWrite` and `checkpointLimit`: each reader sees the database as of when it began, only one writes, the second gets "database is locked", and the checkpoint does not pass the oldest reader |

The WAL is SQLite's, byte for byte: `sqlite3` opens the database with the `-wal` the student wrote
and recovers the same thing the recovery piece recovers, and the recovery piece reads a WAL that
`sqlite3` itself wrote. The WAL index (SQLite's `-shm`) stays in memory; `sqlite3` rebuilds it from
the `-wal`.

**Simplifications of part 4:** a single process, with the connections inside it; the checkpoint
copies as far as it can and restarts the WAL when everything was copied (the `PASSIVE` and `RESTART`
modes together); inside an explicit transaction, a command that fails undoes the whole transaction,
not just the command; the no-log mode still exists, because it is what parts 1 and 2 use and because
it is what the Power Failure screen breaks.

## The Pocket Database

The equivalent of the Pocket Network. A command console on top and the file below: the page map, the
tree of the chosen table or index, and the bytes of the open page, with each region identified
(header, pointers, free space, cells). After each command, the student steps page by page and sees
which ones were read, written, split and freed. A picker switches between "reference" and "my
pieces".

The commands are a small SQL, run by a reference layer that is not a student piece: `CREATE TABLE`
(`STRICT` tables, `INTEGER`, `REAL` and `TEXT` types), single-column `CREATE INDEX`, `INSERT`,
`SELECT` with `WHERE` by equality or range on the key or on an indexed column, and `DELETE` with the
same `WHERE`. There is also `.fill <table> <n>`, which inserts `n` sample rows at once, to watch the
tree grow without typing a thousand commands.

- **Check with SQLite** opens a copy of the file with the system's SQLite, runs `integrity_check`
  and compares the result of the same query in both databases.
- **Export…** writes the `.db`, to open in Terminal or in another program.

### What the Pocket Database gains with parts 3 and 4

- **The part 3 SQL**, run by the `catalog`, `operators`, `join` and `planner` pieces (the student's
  with My pieces on). The plan appears in lines, like `sqlite3`'s `EXPLAIN QUERY PLAN`.
- **Check with SQLite** now also runs the last query in `sqlite3` and compares the rows (in order,
  when there is `ORDER BY`; as a set, when there is none), and takes the `-wal` along with the file.
- **`PRAGMA journal_mode = WAL`** turns the log on; `PRAGMA journal_mode = OFF` copies everything
  back and turns it off; `PRAGMA wal_checkpoint` copies what it can. The map marks the pages that
  have a newer version in the WAL, and a third view, **WAL**, lists the frames: page, commit, salt,
  checksum, and which ones have already been copied back.
- **Two connections, A and B**, in WAL mode: a picker in the console chooses who runs the command.
  `BEGIN` in one and `INSERT` in the other show the snapshot; two writers show "database is locked".
- **Export…** also writes the `-wal` next to it, when it has frames.

## Power Failure

A new screen (route `crash`). One of three ready scripts (three transfers between accounts, fifty
insertions that split pages, transfers with a checkpoint in the middle) runs with the disk recording
every operation: write a database page, append a frame to the WAL, `sync` of each file. The list of
operations appears in order; the student chooses after which one the power goes out, whether the
writes that have not yet gone through a `sync` are lost (the disk cache) and whether the last write
arrives only halfway. The database reopens with the pieces in use, and the screen says how many
transactions had been committed, whether the database reopened at the last of them (or one ahead,
with the one in flight whole) and whether nothing halfway showed up; `sqlite3` says whether the
files are intact.

The same script runs in no-log mode and in WAL mode: in the first, some cut points leave broken
trees, an index out of step with the table or money that vanished; in the second, none. **Every
cut** runs each cut with each choice and counts how many survive. The disk is a deterministic model:
nothing depends on the clock or on luck.

## Challenges

Another new screen (route `challenges`). The whole database, with the student's pieces, against a
budget of pages read, which is deterministic, rather than of time. Each challenge builds the data
with the reference, empties the cache and measures only the student's part:

1. **One row among 100 thousand**: `WHERE id = …` in up to 4 pages read (cursor and planner).
2. **By name**: the same search by an indexed column, in up to 8.
3. **The first ten**: `ORDER BY id LIMIT 10` without reading the whole table (the planner skips the
   sort and `Limit` stops asking for rows).
4. **A join that reads each table once**: an equality join without an index, in up to the pages of
   both tables plus one (the hash join, chosen by the planner).
5. **Survive every cut**: the Power Failure script, at every cut point, with the student's WAL,
   recovery and checkpoint.

## How it is built

- `DatabaseCore` and `DatabaseUI`, course `database` at the end of `CourseID` (⌃⌘7), title
  "Database" and "Banco de dados", badge `DB`.
- **The pieces mechanics leaves TCP for a shared place** (`PieceCore` and `PieceUI`), as `CodeCore`
  and `CodeUI` did with Rust, Go and Shell. TCP starts using it without changing appearance; the
  tape and "View in network" become slots that each course fills. Copying would leave two versions
  of the test panel in the same window.
- The engine lives in `Resources/database/js`: the disk (`kernel.ts`), which is an array of pages in
  memory with the record of each read, write and `sync`, and the WAL file; the reference pieces, one
  part per file (`pieces.ts` for parts 1 and 2, `query.ts`, `wal.ts`); the ready parser and
  execution (`sql.ts`); the command layer (`commands.ts`); and what the screens ask (`lab.ts`). The
  step-by-step of the Pocket Database reads that record; nothing is animated by hand.
- SQLite comes in through the system library (`import SQLite3`), in the app and in the tests.
  Nothing to install.
- The repository tests check, beyond what TCP already requires (solutions, wrong answers, language
  parity): every file written by the reference passes `integrity_check`, including after many
  insertions and removals in random order, and every query gives the same result in our database and
  in SQLite.
- The checkpoints do not come back in spaced review (`.never`), as in TCP: each one takes hours.
- Search, bookmarks, notes, history, Explain and both languages come in through the `CourseHost`
  contract.

## Phases

Each one closes with the suite green, a check in the VM, commit and push.

1. **Extraction.** `PieceCore` and `PieceUI` with TCP on top, with no visible change. Before and
   after screenshots.
2. **Engine and piece 1.** The reference database of the two parts and the command layer, checked
   against SQLite (split index and removals included). The course registered in the app, with
   `varint` and the first reading: the tone template for the others.
3. **Pocket Database prototype** in Claude Design. It is the only pause: Anderson sees it before
   the screen is built.
4. **Part 1** (`record`, `page`, `pager`) and the Pocket Database with the map and the page bytes.
5. **Part 2** (`cursor`, `insert`, `delete`, `index`) and the tree in the Pocket Database.
6. **Closing.** READMEs, screenshots, `PLAN.md`, gotchas and the texts that say "six courses".

Parts 3 and 4, requested on December 20, with no pause between phases (each closes with `swift
build`, tests and commit; the VM at the end, with all the new screens):

7. **Engine.** `sql.ts` (parser and execution), the eight reference pieces in `query.ts` and
   `wal.ts`, the disk with `sync` and operation record, and the command layer redone on top of the
   pieces, checked against `sqlite3` (results, plans, WAL in both directions).
8. **Part 3**: the four checkpoints, the two readings and the wrong answers.
9. **Part 4**: the four checkpoints, the three readings (the last one rewritten) and the wrong
   answers.
10. **Screens**: the Pocket Database (plan, WAL, connections, query check), Power Failure and
    Challenges, with launch arguments for each state.
11. **Closing**: course page, READMEs, gotchas, and the check in the VM.

## Out of scope

Server, waiting on locks (busy timeout, blocking locks) between processes, `VACUUM`, overflow pages,
LSM, the rollback journal as a piece (the reading explains it; the piece is the WAL), outer joins,
subqueries and planner statistics (`ANALYZE`). Of the types, blob values, `typeof()`, `CAST` and
collations beyond `BINARY` are left out; affinity and `STRICT` came in with part 5.

## Decisions

Approved on December 19, 2026, with the scope reduced to parts 1 and 2:

1. **File format:** SQLite.
2. **Language of the pieces:** TypeScript, running in the app.
3. **TCP mechanics:** extracted into `PieceCore` and `PieceUI`, in phase 1.
4. **Pocket Database prototype:** yes, before the screen; it is the only pause.
5. **Size:** parts 1 and 2.

Taken afterwards, because of the cut (to check in the prototype): without part 3, the Pocket
Database accepts a small SQL run by the reference, so the student sees their pieces working with
real commands; the last reading tells what parts 3 and 4 would add. With parts 3 and 4, both
changed: SQL goes through the part 3 pieces, and the last reading closes the course.

### Parts 3 and 4 (December 20)

1. **The parser comes ready; the catalog is a piece.** The proposal had both. Reading SQL is writing
   a precedence parser, which the Parsers course teaches in depth (Pratt), and SQL syntax is more
   noise than idea. The catalog is what makes a file a database: the schema kept as rows of its own
   `sqlite_schema` and read back through the SQL that created it, which is what SQLite does on
   opening.
2. **Four pieces per part**, as in parts 1 and 2. The proposal had five in part 3 and two in part 4;
   part 4 ended up with four because the WAL has four ideas that separate well (write, recover, copy
   back, isolate), each with its own test against `sqlite3`.
3. **Hash join, not SQLite's automatic index.** SQLite, without an index on the column, builds a
   temporary index (`AUTOMATIC COVERING INDEX`). The hash table teaches the same thing (read the
   inner table only once) with half the code; the plan line is ours and the reading says so.
4. **The table order is the `FROM` order.** Reordering joins is the most expensive subject of a
   planner and would ask for statistics. The course's planner chooses the access of each table, the
   method of each join and whether sorting can be skipped; in single-table plans, the lines come out
   equal to `sqlite3`'s, and a test checks that.
5. **WAL, not the rollback journal.** `sqlite3` recovers our WAL (proven before the proposal), and
   the same mechanism gives atomic commit and readers that do not wait for the writer. The rollback
   journal stays in the reading *What the disk promises*.
6. **The WAL writes checksums big-endian and reads both orders.** SQLite writes in the machine's
   order (on the Mac, little-endian, magic `0x377f0682`); the format accepts both. Writing
   big-endian keeps the whole course in a single order; reading both lets recovery open a WAL that
   `sqlite3` wrote.
7. **No-log mode stays the default.** Parts 1 and 2 and the existing Pocket Database write straight
   to the file, and changing that would change what the student sees in the pieces already done. The
   WAL turns on with the same `PRAGMA` as SQLite, and Power Failure compares the two modes side by
   side.
8. **Connections in the same program.** Two connections in the console show the snapshot and the
   single writer without processes or file locks. The repository test runs the same script with two
   connections of real SQLite and compares.
9. **The Power Failure disk is a model.** Each write goes to a cache and only reaches the disk with
   `sync`; a cut can lose what did not go through `sync` and tear the last write. It is the model
   SQLite assumes of the file system, without clock or luck, and so each cut point always gives the
   same result.
10. **Challenges by pages read, not by time.** Time depends on the machine; pages read do not. Each
    challenge's budget is what the reference solution reads with a small margin, and a solution that
    works but reads too much (the loop join, the unnecessary sort) goes over budget.
11. **The last reading changes parts.** *What a real database adds* closed part 2 by telling what
    parts 3 and 4 would bring; now it closes the course, with the same id (progress and bookmarks
    store the id), and tells what is still left out.

## Content review (December 20)

A pass over the 8 pieces and the readings, in both languages, with three questions: does the
statement say everything the tests require, do the tests require everything the statement says, and
does what the text claims about SQLite match this machine's `sqlite3` or the format documentation.

- **Tests.** 38 new wrong answers (from 45 to 83). 36 of them passed all the previous tests: a
  `getVarint` that read a ninth byte of 7 bits, a `removeCell` that did not check the position, a
  `flush` that emptied the cache, a split that cut by number of cells and not by bytes, an empty
  internal page that merged with its sibling even when the sibling could lend a child. The new tests
  check which page each cell ended up on, build three-level trees by hand for removal and look at
  the dirty pages after a rejected command.
- **Pocket Database.** `DELETE` on a table with an index read the `path` field of the index cursor,
  which the statement never asked for. With My pieces on and a cursor that stored the position some
  other way, every `DELETE` failed. The SQL layer now walks the index pages on its own.
- **Statements.** Each one got the list of what comes ready (types in a code block, functions with
  one line each), the rules only the tests knew (the new cursor, the `false` that does not dirty a
  page, the exact cut of the split, when the sibling lends and when it merges) and, in the three
  tree pieces, a numbered plan instead of the running paragraph. The first hint of each piece stopped
  giving away the answer.
- **New reading.** *Bytes, bits and hexadecimal*, before varint: byte and hexadecimal, `&`, `|`,
  `<<` and `>>>` with the 32-bit trap, big-endian, two's complement, `Uint8Array` and `DataView`.
- **Facts fixed.** The reference read the ninth byte of a varint as 7 more bits, and in SQLite it has
  8: the course stops at 8 bytes and rejects the ninth; SQLite does a binary search on the pointers,
  the course's pieces look one by one; MIDI uses the same varint scheme and Protocol Buffers the
  opposite order (UTF-8 left the comparison); a cursor changes leaf some 25 thousand times in a
  million rows, not "a few thousand"; only in the default mode is `VACUUM` the only way to shrink
  the file; the format documentation does say that only the root of an empty table may be left
  without cells.

What stayed as it was, on purpose: the removal tests check that each internal key separates the
children, not its exact value; and a piece may call a reference helper that the statement does not
list (`split` on insertion, for example), because the pieces run in the same context. Hiding the
helpers per checkpoint is a change in `PieceCore`, outside this course.

The types beyond basic STRICT, in part 5 (checkpoint 17): [database-from-scratch-types.md](database-from-scratch-types.md).
ALTER TABLE, in part 5 (checkpoint 18), has its own design in [database-from-scratch-alter.md](database-from-scratch-alter.md).
Several processes on the same file, with the `-shm` and the byte locks: [database-from-scratch-processes.md](database-from-scratch-processes.md).
