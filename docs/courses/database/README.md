<h1 align="center">Build Your Database</h1>

<p align="center"><em>from a varint to a query planner and a write-ahead log, in a file SQLite opens</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
You write a relational database, piece by piece, in TypeScript:<br>
the bytes of a row, the 4 KB page, the pager, the B+tree and its index, the operators and planner<br>
that run SQL on them, and the log that survives a power cut.<br>
The files your pieces write are a real SQLite database, and <code>/usr/bin/sqlite3</code> checks them.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
  <img src="https://img.shields.io/badge/SQLite-file%20format-003B57?logo=sqlite&logoColor=white" alt="SQLite file format">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![Pocket Database: the commands and their results on the left, the map of the file's pages on the right](../../screenshots/database.png)

## What's inside

- **19 checkpoints** with 302 tests, in five parts. Part 1, the file: varint, record, page and pager. Part 2, the tree: cursor, insert, delete and index. Part 3, the query: catalog, operators, join and planner. Part 4, the crash: WAL, recovery, checkpoint and snapshot. Part 5, closer to SQLite: type affinity, ALTER TABLE and the shared index. You write each piece in TypeScript inside the app.
- **15 readings**, two to four per part, from what a database promises to what a real one adds beyond this course.
- **67 figures**, 50 in the readings and 17 in the checkpoints: insert rows until a page splits, take a rowid down the tree, watch two connections lose an addition, cut the power between two syncs.
- **Pocket Database:** a SQL console over a file in SQLite's format. After each command it shows the plan, which pages were read, written, split and freed, step by step, and draws the file's pages, the table's tree and the frames of the `-wal`.
- **Power Failure:** a script runs while the disk notes every write and sync; you cut the power after any of them and reopen the files, with the log off and on.
- **Two Processes:** this database and `/usr/bin/sqlite3` open one file at the same time; three scripts run step by step and show the locks, the `-shm` header, the read marks and the log after each step.
- **Challenges:** seven of them, with the whole database on 100,000 rows against a budget of pages read, and every power cut of three scripts.
- **My pieces:** a switch runs the labs on the pieces you wrote instead of the reference ones, each in the last version that passed its tests.
- **Check with SQLite:** opens the same file, and its `-wal`, in the `sqlite3` that ships with macOS, runs `PRAGMA integrity_check`, compares the row count of every table and the rows of the last query.
- **76 hints**, four per checkpoint, shown one at a time, and the reference piece one click away, after a confirmation.
- **English and Brazilian Portuguese:** readings, specs, starter code comments, hints and test messages exist in both.

## The pieces

Each piece uses only the ones before it, and the ones you have not written yet are the reference: you can start with any of them. Part 1 makes the file exist.

| # | Piece | What you write |
| --- | --- | --- |
| 1 | `varintLength`, `putVarint`, `getVarint` | integers from 0 to 2^53 − 1 in 1 to 8 bytes, 7 bits per byte, and back |
| 2 | `encodeRecord`, `decodeRecord` | a row in bytes: a header of serial types, then `NULL`, integers in the smallest of six widths, float64 and UTF-8 text |
| 3 | `Page` | the 4,096-byte page: cell pointers grow from the front, cells from the back; insert, remove, compact |
| 4 | `Pager` | a page cache that drops the least recently used clean page and holds dirty ones until `flush()`, and the free list that allocates and frees pages |

Part 2 builds the B+tree on those pages.

| # | Piece | What you write |
| --- | --- | --- |
| 5 | `Cursor` | from the root down to a leaf, `seek` a rowid, and `next` in order by climbing the path, because leaves are not linked |
| 6 | `insertRow` | put a row in its leaf, split a full page by bytes all the way up, and keep the root on the same page |
| 7 | `deleteRow` | take a row out; an empty leaf leaves the tree and its page goes to the free list, and every leaf stays at the same depth |
| 8 | `compareKeys`, `indexInsert`, `IndexCursor` | the order between `NULL`, numbers and text, and an index B-tree of (value, rowid) keys that keeps entries in its interior pages too |

Part 3 runs SQL on the trees. The parser and the binder come ready; you write what reads the schema, what moves rows and what picks the way.

| # | Piece | What you write |
| --- | --- | --- |
| 9 | `Catalog` | the schema read from `sqlite_schema` on page 1, tables and indexes by name, and new ones written there with the schema cookie bumped |
| 10 | `evaluate`, `Filter`, `Project`, `Sort`, `Limit` | expressions with SQL's three-valued logic, and operators that pull one row at a time; `Sort` must see every row first |
| 11 | `NestedLoopJoin`, `HashJoin`, `GroupBy` | a join that searches the inner table for each outer row, one that reads each side once through a hash table, and grouping with `count`, `sum`, `min`, `max` and `avg` |
| 12 | `planAccess`, `planJoin` | SQLite's rules without statistics: the rowid, then an index on equality, then a range, then a scan; and which side of a join goes inside |

Part 4 puts a write-ahead log between the pager and the disk, in SQLite's own `-wal` format.

| # | Piece | What you write |
| --- | --- | --- |
| 13 | `walChecksum`, `walAppend` | the 32-byte header, frames of 24 bytes plus a page, the running checksum, and a commit that is one sync at the end of the log |
| 14 | `walOpen`, `walFind` | recovery: read frames while salts and checksums hold, stop at the last whole commit, and find the newest copy of a page |
| 15 | `walCheckpoint` | copy the committed pages back into the database file, sync it, and restart the log with new salts |
| 16 | `beginRead`, `endRead`, `beginWrite`, `endWrite`, `checkpointLimit` | a snapshot as one frame number, one writer at a time, `database is locked`, and a checkpoint that stops at the oldest reader |

Part 5 brings the database closer to what SQLite does: converting values by a column's declared type, changing a schema in place, and letting separate processes share the log, the way SQLite's connections do. It also extends the `Catalog` of checkpoint 9, which now keeps each declared type as written and whether the table is `STRICT`.

| # | Piece | What you write |
| --- | --- | --- |
| 17 | `typeAffinity`, `applyAffinity`, `compareAffinity`, `storeValue` | a column's affinity from its declared type by SQLite's five rules, the conversions on the way in and before a comparison, the integer rowid, and what a `STRICT` table refuses |
| 18 | `renameTable`, `renameColumn`, `addColumn`, `dropColumn` | `ALTER TABLE` as an edit of the `CREATE TABLE` text in `sqlite_schema`, by tokens; old rows that end early and read the `DEFAULT`, converted by the column's affinity; and `DROP COLUMN`, the only form that rewrites rows |
| 19 | `shmAppend`, `shmFind`, `shmWriteHeader`, `shmReadHeader`, `shmBeginRead` | the `-shm` in SQLite's format: a hash table from page to frame in each 32 KB block, a header written twice so readers need no lock, and read marks held with locks on bytes of the file |

A checkpoint has a short reading with the piece's rules, a spec that lists what comes ready and what the tests expect, a TypeScript editor with suggestions after a dot, and the tests. **Test** (⌘↩) runs them. Each test is a list of steps; a failed step shows the expected value and the actual one, and an exception points to the line of your file.

![Page checkpoint with the reference solution loaded: the editor, the tests passing, the steps of the first test, and the page drawn by area](../../screenshots/courses/database/page.png)

In the Page checkpoint, every step draws the page as a bar of its four areas, header, pointers, free space and cells, in bytes; when your page differs from the reference, both are drawn. In part 2, the steps draw the tree level by level, with the page number and the keys of each node.

![Delete checkpoint: the steps of a test and the tree it built, a root over its leaves](../../screenshots/courses/database/delete.png)

**Try in lab** opens the Pocket Database with your pieces switched on; in part 4 it opens Power Failure, and in part 5 Two Processes.

## Pocket Database

A console on the left and the file on the right. The commands are a SQL that runs on the pieces:

- `CREATE TABLE` with any declared type, as SQLite takes it (`VARCHAR(20)`, `DECIMAL(10, 2)` or none), converting values by the column's affinity, or `STRICT`, with `INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB` and `ANY`; and `CREATE INDEX` on one column
- `ALTER TABLE` with `RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` (with a constant `DEFAULT`) and `DROP COLUMN`
- `INSERT`, `UPDATE` and `DELETE`; `SELECT` with `WHERE`, `JOIN … ON`, `GROUP BY` with `count`, `sum`, `min`, `max` and `avg`, `ORDER BY` and `LIMIT`
- `EXPLAIN QUERY PLAN`, in the same words SQLite uses: `SEARCH customer USING INTEGER PRIMARY KEY (rowid=?)`, `USING INDEX`, `SCAN`, `USE TEMP B-TREE FOR ORDER BY`; every `SELECT` shows its plan
- `BEGIN`, `COMMIT` and `ROLLBACK`, `PRAGMA journal_mode = WAL` and `PRAGMA wal_checkpoint`
- `.fill <table> <n>`, which inserts 1 to 100,000 sample rows at once, to watch the tree grow

Under each command the log says how many pages it touched, how many it read from disk, how many it wrote and how many it split. The step bar walks through the same command one event at a time: the page was already in the cache, it was read from disk, it was dropped to make room, it was allocated, split or freed. The pager keeps 16 pages in memory, so a large table shows real reads.

![Pocket Database with My pieces on: the commands run on the nineteen solutions, and the inspector shows the file header and sqlite_schema](../../screenshots/courses/database/pocket-mine.png)

On the right, **Pages** is the map of the file: each page with its number, its kind and the table or index it belongs to, lit when the last command touched it. Picking one shows its 4,096 bytes as header, pointers, free space and cells. **Tree** draws the tree of the table or index you choose, with its levels and leaves. The inspector shows the file header (page count, free pages, change counter, schema cookie, each with its offset), the `sqlite_schema` with the root page of each table and index, and, for a picked page, its bytes in hex and its cells in key order.

![The Tree view of the customer table after the sample commands: the root on page 2 over four leaves, each with the rowids it holds](../../screenshots/courses/database/tree.png)

**Reference** and **My pieces** switch who runs the commands. With **My pieces**, every piece of yours that has passed all its tests replaces the reference one, in the last version that passed: editing a piece never breaks the lab halfway, and the new code goes in once it passes again. A note says which of yours are in use. A piece that does not load leaves the reference in place and says which one failed; a command that runs past its time limit, 20 seconds or more for one that touches many rows, is stopped. **Stop** (⌘.) ends one before that. A command that fails or is stopped changes nothing in the file.

In WAL mode, a third view, **Log**, lists the `-wal` frame by frame: the page each one holds, the commit frames with the database size, the checksums, and whether the frame is the newest copy, already copied back, or outside the last commit. The header line shows the salts and the checkpoint count; the marks show how far the last commit goes, how far the checkpoint has copied, and where each reader's snapshot ends. On the page map, a page whose newest version is in the log says so. A picker next to the command line chooses connection **A** or **B**: a `BEGIN` and a `DELETE` on A, then a `SELECT` on B, shows B still reading its snapshot, and a write on B while A writes answers `database is locked`.

![The Log view after the WAL sample: six frames with their pages and checksums, the commit frame, and connection B counting the rows of its snapshot](../../screenshots/courses/database/wal.png)

**Check with SQLite** writes a copy of the file, and of the `-wal` when it has frames, opens them with `/usr/bin/sqlite3`, runs `PRAGMA integrity_check`, counts the rows of each table in both databases, and runs the last `SELECT` again to compare its rows, in order when it has `ORDER BY`. The database is kept between sessions; the list of commands starts again. **New Empty Database…** asks before it deletes the tables. **Export…** saves the `.db`, and the `-wal` next to it, to open in Terminal or any other program.

![Check with SQLite after the sample commands: SQLite 3.54.0 read every page, integrity_check says ok, and both databases count 401 customers](../../screenshots/courses/database/sqlite.png)

## Power Failure

Three scripts, each run while the disk notes every operation: three transfers between accounts on different pages, fifty inserts into a table with an index, and a transfer, an insert, a checkpoint and one more transfer. The script is listed statement by statement, with its disk operations as chips under each one (`db p5` writes page 5 of the file, `wal 3·p5` appends frame 3 with page 5, `sync wal`), and a mark where each commit returned to the caller. Clicking a chip, or the slider, cuts the power right after it.

The disk is a model: a write waits in a cache until the next sync of its file, and when the power goes the cache **reaches the disk**, **is lost**, or arrives with the **last write torn** in half. The files are rebuilt as they would be left, reopened with the pieces in use, and judged: every tree whole and in order, the index with one entry per row, and the rows either the state after the last confirmed transaction or after the one on its way, never a mixture. When the database does not survive, the verdict lists the accounts or rows that do not match, with the expected value and the one found, and the sum of the balances. **Check with SQLite** opens the same two files in `sqlite3`.

With **No log**, the pages go straight into the file, and some cuts break it. With **WAL**, every cut survives. **Cut at every point** tries all of them with the three fates of the cache, counts how many survive, and jumps to the first one that did not.

![Power Failure, fifty inserts with no log: the operations of each insert, the verdict for the chosen cut, and every cut tried, with the first one that broke the index](../../screenshots/courses/database/crash.png)

## Two Processes

One database file, opened at the same time by two processes: this database, running on the pieces, and `/usr/bin/sqlite3`, the one in macOS. They agree on nothing but SQLite's format. Both map the same `-shm` into memory and take POSIX locks on its bytes, and neither waits for a lock: a refusal is `database is locked` at once.

Three scripts run a step at a time: **a reader that does not wait** keeps its snapshot while `sqlite3` writes, and stops `sqlite3`'s checkpoint at its read mark; **one writer at a time** turns each process away while the other holds the write lock; **the log starts over** refuses a writer with an old snapshot, then restarts the `-wal` with new salts that `sqlite3` reads. Every script ends with `PRAGMA integrity_check` in `sqlite3`. Clicking a step runs the script up to it; going back starts both processes over on a new file and repeats the steps before, so the same steps always give the same files. After the script, a command line runs your own SQL in either process.

On the right, after each step: the nine lock bytes with who holds each one, shared or exclusive; the two copies of the `-shm` header; the backfill and the five read marks; and the frames of the `-wal`, copied or not. With **My pieces**, this database finds pages, writes the header and takes its read mark with your code.

![Two Processes, a reader that does not wait: this database holds read mark 1 while sqlite3 commits, and sqlite3's checkpoint stops at that mark](../../screenshots/courses/database/processes.png)

## Challenges

Seven challenges run the whole database with the pieces in use. Each query is opened on a file with 100,000 customers and 20,000 sales, built once with the reference, with an empty cache, so every page read counts, and its rows are compared with the reference's.

| Challenge | Query | Budget |
| --- | --- | --- |
| One row by its key | `SELECT * FROM customer WHERE id = 77777` | 4 pages |
| One row by its name | `SELECT id, city FROM customer WHERE name = 'client 31337'` | 8 pages |
| Only what the index has | `SELECT id FROM customer WHERE name = 'client 31337'` | 4 pages |
| The first ten | `SELECT * FROM customer ORDER BY id LIMIT 10` | 4 pages |
| Visits and stores | `SELECT v.id, s.id FROM visit v JOIN store s ON s.city = v.city` | both tables once, plus one page |
| A fifth of the table | `SELECT count(*), sum(points) FROM sale WHERE place < 200` | the table once, plus one page |
| Survive every cut | the three Power Failure scripts with WAL, at every cut point | no cut may break |

The budgets are pages, not time: the same pieces read the same pages on any Mac. The inspector shows the plan your planner picked and, for three of the queries, what the same question costs another way.

**A fifth of the table** goes beyond the course: the fixed rules of checkpoint 12 take the index and go over the budget on purpose, with the reference pieces too. To pass, your planner has to compare costs with the statistics the challenge gives it.

![Challenges with the reference solutions: pages read against each budget, the range over a fifth of the table going over its own on purpose, and the plan of the join in the inspector](../../screenshots/courses/database/challenges.png)

## Readings

| Part | Reading | What it covers |
| --- | --- | --- |
| 1 | What a database promises | four promises, the file as the contract, and the eight pieces that keep the first two |
| 1 | Bytes, bits and hexadecimal | hexadecimal, masks and shifts, big-endian, negative numbers, `Uint8Array` and `DataView` |
| 1 | Pages, not rows | why a database reads in blocks, the file header, the four areas of a page, a row in bytes |
| 1 | Pages in memory | what the pager keeps and what it lets go, the dirty page, the scan that empties the cache, when to write, the list of free pages |
| 2 | Why a B+tree | wide interior pages, rows only in the leaves, splits that grow the tree from the top, what deleting does |
| 2 | An index is another tree | a key made of the value and the rowid, two descents per row and when one is enough, what an index costs on every write |
| 3 | From text to plan | parser, binder, planner and executor, the schema as a table on page 1, and the rules SQLite follows with no statistics |
| 3 | One row at a time | operators that pull rows, the ones that must see everything first, `NULL` as unknown, three ways to join, counting pages |
| 4 | What a transaction is | what each letter of ACID promises and who delivers it, the addition that vanishes when two connections read at once, why waiting for the disk is what costs |
| 4 | What the disk promises | write caches and `fsync`, torn pages, the rollback journal against the log, what Power Failure does at every cut |
| 4 | Many readers, one writer | a snapshot as one number, why the checkpoint waits for the oldest reader, `database is locked`, and what the `-shm` adds |
| 4 | What a real database adds | processes that share the `-shm`, overflow pages, `VACUUM` and the rest of SQL |
| 5 | Types the SQLite way | storage classes and affinity, conversions on the way in and before a comparison, what `STRICT` adds, and what the pocket database leaves out |
| 5 | Changing a schema in place | a column name that lives only in the `CREATE TABLE` text, editing it by tokens, the record that ends early, why `DROP COLUMN` rewrites, and PostgreSQL's catalog |
| 5 | Two processes, one file | what processes can share, the `-shm` byte by byte, the header written twice, read marks, the nine lock bytes, a checkpoint and a restart that wait for readers |

Where a subject touches the SQL course, the reading points to its chapter on PostgreSQL instead of repeating it.

## Overview

The course opens with a card that leads to the first reading you haven't opened or to the next piece, over a map of the nineteen pieces in five layers: on top, the part closer to SQLite (types, `ALTER TABLE` and the shared index), over the query, the query on top of the tree, the tree on top of the file, the log under them, and under all the 4,096-byte pages and the `-wal` that `sqlite3` can read. Each piece is marked as yours (it passes every test), in progress, or still the reference. Picking one shows, in the inspector, what you write in it, its chapter, how many tests pass, and a button to open it.

![Database overview: the map of the nineteen pieces in five layers, with affinity, ALTER TABLE and the shared index on top, and Varint, the selected piece, in the inspector](../../screenshots/courses/database/overview.png)

## What it leaves out

Rows larger than a page (up to 4,061 bytes in a table and 1,002 in an index key), integers past 2^53 − 1, merging half-empty pages, `VACUUM`, waiting for a lock (a busy timeout) between processes, statistics for the planner, subqueries, `OUTER JOIN`, `HAVING`, blob values, the difference between 3 and 3.0, `typeof()`, `CAST` and collations. The SQL parser and binder come ready instead of being pieces. The last reading covers what most of these would add, and where the SQL course shows them in PostgreSQL. The format allows each of these choices, so SQLite reads the files the course writes.

## How it's checked

The Database tests in `swift test` check that:

- in both languages, every reference solution passes all of its checkpoint's tests, and the starter code fails on an expected value, not on an exception;
- 332 plausible wrong answers, 6 to 34 per checkpoint, each fail at least one test in both languages;
- an infinite loop times out only the test it runs in;
- every step that draws a page or a tree has the shape the screen expects;
- the file the reference writes passes `integrity_check` in `/usr/bin/sqlite3` with the same row counts, and the eight solutions loaded as your pieces write the same file as the reference, byte for byte;
- the Pocket Database opens a file `sqlite3` wrote and keeps it valid after writing to it, and a failed or stopped command leaves the file as it was;
- `sqlite3` reads the `-wal` the reference writes, with the same counts and the same rows for a query, and is still happy after a checkpoint;
- eight queries, with ranges, an index, grouping, ordering and joins, return the same rows in the pieces and in `sqlite3`;
- a table without `STRICT` converts values by affinity as `sqlite3` does, a `STRICT` one refuses what does not fit, in the student's language, and the solutions loaded as your pieces do the same;
- connection B reads its snapshot while A has a transaction open, and a second writer gets `database is locked`;
- this database and `/usr/bin/sqlite3` share one file in WAL mode: each Two Processes script prints what it says in both languages with a valid `-shm` header after every step, a read mark holds `sqlite3`'s checkpoint back, the write lock is seen from the other process, the log starts over with salts `sqlite3` reads, and the scripts run the same with the solutions as your pieces;
- with the log, every cut of the three Power Failure scripts survives, and a cut in the middle of a commit leaves files `sqlite3` reads as ok; with no log, some cut of the inserts breaks;
- the four forms of `ALTER TABLE` leave a file `sqlite3` reads as ok, with the same rows, old rows read the `DEFAULT`, and a refused `ALTER` leaves the file as it was;
- six of the Challenges pass with the reference pieces, and the one beyond the course doesn't, until the planner compares costs;
- what the figures draw comes out of the pieces, or is compared with `sqlite3`;
- both languages have the same checkpoints, hints, rules, tests and chapters, the same starter and solution code apart from comments, no Portuguese in the English text and no English in the Portuguese prose.

Three Node scripts run the same pieces outside the app:

```bash
node tools/database/check.mjs varint
node tools/database/check.mjs tree/insert --lang pt -v
node tools/database/check.mjs crash/recovery
```

```bash
node tools/database/wrong.mjs
```

```bash
node tools/database/conform.mjs
```

`check.mjs` runs a checkpoint's tests against the solution and the starter code; ids after part 1 start with `tree/`, `query/`, `crash/` or `closer/`. `wrong.mjs` applies every wrong answer and confirms a test catches it. `conform.mjs` runs nine scenarios against `/usr/bin/sqlite3`, with thousands of shuffled inserts and deletes, wide rows, a file SQLite wrote, the commands the database refuses, queries with joins and grouping, a file in WAL mode, `ALTER TABLE` in both directions, with the schema text and the refusals compared letter by letter, and values stored and compared under every affinity, in tables with and without `STRICT`, and checks `integrity_check` and the result of the same queries in both.

## How it's built

- [`Resources/database/js`](../../../Resources/database/js): `kernel.ts` (the disk with its write cache and syncs, UTF-8, the file header), `pieces.ts` (the reference pieces of parts 1 and 2, one section per checkpoint), `sql.ts` (the parser and binder), `query.ts` (the pieces of part 3), `wal.ts` (the pieces of part 4), `closer.ts`, `alter.ts` and `shm.ts` (the pieces of part 5), `commands.ts` (the connections and transactions), `processes.ts` (this database as one process among others) and `lab.ts` (what the Pocket Database, Power Failure and the Challenges read).
- [`Resources/database/en`](../../../Resources/database/en) and [`pt`](../../../Resources/database/pt): each checkpoint's `checkpoint.json`, `starter.ts` and `tests.ts`, and the readings.
- [`Sources/DatabaseCore`](../../../Sources/DatabaseCore): the JavaScriptCore engine behind the labs, the `sqlite3` check, and the mapped `-shm`, byte locks and `sqlite3` process of Two Processes.
- [`Sources/DatabaseUI`](../../../Sources/DatabaseUI): the overview, the Pocket Database and its inspector, the log view, Power Failure, Two Processes, the Challenges, the page and tree drawings.
- [`Sources/PieceCore`](../../../Sources/PieceCore) and [`Sources/PieceUI`](../../../Sources/PieceUI): the checkpoint, test and reading screens this course shares with TCP, Editor, Browser and 3D Projection.
