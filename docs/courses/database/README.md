<h1 align="center">Build Your Database</h1>

<p align="center"><em>from a varint to a B-tree, in a file SQLite opens</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
You write the bottom half of a relational database, piece by piece, in TypeScript:<br>
the bytes of a row, the 4 KB page, the pager, the table's B+tree and an index.<br>
The file your pieces write is a real SQLite database, and <code>/usr/bin/sqlite3</code> checks it.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
  <img src="https://img.shields.io/badge/SQLite-file%20format-003B57?logo=sqlite&logoColor=white" alt="SQLite file format">
</p>

Part of [Learn Things](../../../README.md), nine hands-on courses in one macOS app.

![Pocket Database: the commands and their results on the left, the map of the file's pages and the layout of one page on the right](../../screenshots/database.png)

## What's inside

- **8 checkpoints** with 122 tests, in two parts. Part 1, the file: varint, record, page and pager. Part 2, the tree: cursor, insert, delete and index. You write each piece in TypeScript inside the app.
- **6 readings**, three per part, from what a database promises to what a real one adds beyond this course.
- **Pocket Database:** a small SQL console over a file in SQLite's format. After each command it shows which pages were read, written, split and freed, step by step, and draws the file's pages and the table's tree.
- **My pieces:** a switch runs the Pocket Database on the pieces you wrote instead of the reference ones.
- **Check with SQLite:** opens the same file in the `sqlite3` that ships with macOS, runs `PRAGMA integrity_check` and compares the row count of every table.
- **32 hints**, four per checkpoint, shown one at a time, and the reference piece one click away, after a confirmation.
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

A checkpoint has a short reading with the piece's rules, a spec that lists what comes ready and what the tests expect, a TypeScript editor and the tests. **Test** (⌘↩) runs them. Each test is a list of steps; a failed step shows the expected value and the actual one, and an exception points to the line of your file.

![Page checkpoint with the reference solution loaded: the editor, the tests passing, the steps of the first test, and the page drawn by area](../../screenshots/courses/database/page.png)

In the Page checkpoint, every step draws the page as a bar of its four areas, header, pointers, free space and cells, in bytes; when your page differs from the reference, both are drawn. In part 2, the steps draw the tree level by level, with the page number and the keys of each node.

![Delete checkpoint: the steps of a test and the tree it built, a root over its leaves](../../screenshots/courses/database/delete.png)

**Try in lab** opens the Pocket Database with your pieces switched on.

## Pocket Database

A console on the left and the file on the right. The commands are a small SQL that ready-made code runs on top of the pieces:

- `CREATE TABLE`, `STRICT`, with `INTEGER`, `REAL` and `TEXT` columns, and `CREATE INDEX` on one column
- `INSERT`, `SELECT` and `DELETE`, with `WHERE` on `=`, `<`, `<=`, `>` and `>=` joined by `AND`, and `LIMIT` on `SELECT`
- `EXPLAIN QUERY PLAN`, in the same words SQLite uses: `SEARCH customer USING INTEGER PRIMARY KEY (rowid=?)`, `USING INDEX` or `SCAN`
- `.fill <table> <n>`, which inserts 1 to 100,000 sample rows at once, to watch the tree grow

Under each command the log says how many pages it touched, how many it read from disk, how many it wrote and how many it split. The step bar walks through the same command one event at a time: the page was already in the cache, it was read from disk, it was dropped to make room, it was allocated, split or freed. The pager keeps 16 pages in memory, so a large table shows real reads.

![Pocket Database with My pieces on: the commands run on the eight solutions, and the inspector shows the file header and sqlite_schema](../../screenshots/courses/database/pocket-mine.png)

On the right, **Pages** is the map of the file: each page with its number, its kind and the table or index it belongs to, lit when the last command touched it. Picking one shows its 4,096 bytes as header, pointers, free space and cells. **Tree** draws the tree of the table or index you choose, with its levels and leaves. The inspector shows the file header (page count, free pages, change counter, schema cookie, each with its offset), the `sqlite_schema` with the root page of each table and index, and, for a picked page, its bytes in hex and its cells in key order.

![The Tree view of the customer table after the sample commands: the root on page 2 over four leaves, each with the rowids it holds](../../screenshots/courses/database/tree.png)

**Reference** and **My pieces** switch who runs the commands. With **My pieces**, every piece of yours that passes all its tests replaces the reference one, and a note says which of yours are in use. A piece that does not load leaves the reference in place and says which one failed; a command that runs for 20 seconds, usually an infinite loop in a piece, is stopped. A command that fails changes nothing in the file.

**Check with SQLite** writes a copy of the file, opens it with `/usr/bin/sqlite3`, runs `PRAGMA integrity_check` and counts the rows of each table in both databases. **Export…** saves the `.db`, to open in Terminal or any other program.

![Check with SQLite after the sample commands: SQLite 3.54.0 read every page, integrity_check says ok, and both databases count 401 customers](../../screenshots/courses/database/sqlite.png)

## Readings

| Part | Reading | What it covers |
| --- | --- | --- |
| 1 | What a database promises | four promises, the file as the contract, and the eight pieces that keep the first two |
| 1 | Bytes, bits and hexadecimal | hexadecimal, masks and shifts, big-endian, negative numbers, `Uint8Array` and `DataView` |
| 1 | Pages, not rows | why a database reads in blocks, the file header, the four areas of a page, a row in bytes |
| 2 | Why a B+tree | wide interior pages, rows only in the leaves, splits that grow the tree from the top, what deleting does |
| 2 | An index is another tree | a key made of the value and the rowid, two descents per row, what an index costs on every write |
| 2 | What a real database adds | journals and WAL, locks, overflow pages, `VACUUM`, the planner and type affinity |

Where a subject touches the SQL course, the reading points to its chapter on PostgreSQL instead of repeating it.

## Overview

The course opens on a map of the eight pieces in two layers, the tree on top of the file, and under both the 4,096-byte pages that `sqlite3` can read. Each piece is marked as yours (it passes every test), in progress, or still the reference. Picking one shows, in the inspector, what you write in it, its chapter, how many tests pass, and a button to open it.

![Database overview: the map of the eight pieces in two layers, and the selected piece in the inspector](../../screenshots/courses/database/overview.png)

## What it leaves out

Rows larger than a page (up to 4,061 bytes in a table and 1,002 in an index key), integers past 2^53 − 1, merging half-empty pages, `VACUUM`, a transaction log, and the query side: SQL parser, joins and planner. The last reading covers what most of these would add, and where the SQL course shows them in PostgreSQL. The format allows each of these choices, so SQLite reads the files the course writes.

## How it's checked

The Database tests in `swift test` check that:

- in both languages, every reference solution passes all of its checkpoint's tests, and the starter code fails on an expected value, not on an exception;
- 83 plausible wrong answers, 6 to 16 per checkpoint, each fail at least one test in both languages;
- an infinite loop times out only the test it runs in;
- every step that draws a page or a tree has the shape the screen expects;
- the file the reference writes passes `integrity_check` in `/usr/bin/sqlite3` with the same row counts, and the eight solutions loaded as your pieces write the same file as the reference, byte for byte;
- the Pocket Database opens a file `sqlite3` wrote and keeps it valid after writing to it, and a failed or stopped command leaves the file as it was;
- both languages have the same checkpoints, hints, rules, tests and chapters, the same starter and solution code apart from comments, no Portuguese in the English text and no English in the Portuguese prose.

Three Node scripts run the same pieces outside the app:

```bash
node tools/database/check.mjs varint
node tools/database/check.mjs tree/insert --lang pt -v
```

```bash
node tools/database/wrong.mjs
```

```bash
node tools/database/conform.mjs
```

`check.mjs` runs a checkpoint's tests against the solution and the starter code; part 2 ids start with `tree/`. `wrong.mjs` applies every wrong answer and confirms a test catches it. `conform.mjs` runs five scenarios against `/usr/bin/sqlite3`, with thousands of shuffled inserts and deletes, wide rows, a file SQLite wrote and the commands the database refuses, and checks `integrity_check` and the result of the same queries in both.

## How it's built

- [`Resources/database/js`](../../../Resources/database/js): `kernel.ts` (the disk, UTF-8, the file header), `pieces.ts` (the reference pieces, one section per checkpoint), `commands.ts` (the small SQL) and `lab.ts` (what the Pocket Database reads from the file).
- [`Resources/database/en`](../../../Resources/database/en) and [`pt`](../../../Resources/database/pt): each checkpoint's `checkpoint.json`, `starter.ts` and `tests.ts`, and the readings.
- [`Sources/DatabaseCore`](../../../Sources/DatabaseCore): the JavaScriptCore engine behind the Pocket Database and the `sqlite3` check.
- [`Sources/DatabaseUI`](../../../Sources/DatabaseUI): the overview, the Pocket Database and its inspector, the page and tree drawings.
- [`Sources/PieceCore`](../../../Sources/PieceCore) and [`Sources/PieceUI`](../../../Sources/PieceUI): the checkpoint, test and reading screens this course shares with TCP, Editor and Browser.
