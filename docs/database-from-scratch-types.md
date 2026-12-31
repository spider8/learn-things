# Database from scratch: the types beyond basic STRICT

Design of December 20, 2026, with the work already approved. Until part 4, the pocket database
treated every table as `STRICT`, with three types (`INTEGER`, `REAL`, `TEXT`), and did none of the
conversions SQLite does. This document says what of the
[datatype3](https://www.sqlite.org/datatype3.html) page came in, where, and what was left out and
why. Everything here was checked with the `/usr/bin/sqlite3` 3.54.0 of macOS.

## What came in

| datatype3 subject | Where |
|---|---|
| affinity from the declared type, by the five rules and in their order | piece `typeAffinity` (checkpoint 17) |
| affinity on input: TEXT writes numbers as text; INTEGER, REAL and NUMERIC read numbers from well-formed text; BLOB does not convert | piece `applyAffinity` (17), called by `INSERT` and `UPDATE` |
| affinity in comparisons: numeric column against anything, TEXT column against a value, two text columns | piece `compareAffinity` (17), used by the binder before the planner |
| `STRICT` versus non-`STRICT`; the six STRICT types (`INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB`, `ANY`) and SQLite's messages | parser (ready), piece `storeValue` (17) and `Catalog` (9) |
| `ANY`: NUMERIC outside STRICT, BLOB inside | `typeAffinity` |
| `INTEGER PRIMARY KEY` with INTEGER affinity and `datatype mismatch` | `storeValue` |
| declared type with any name (`VARCHAR(20)`, `DECIMAL(10, 2)`, `DOUBLE PRECISION`) or none | parser (ready) and `Catalog` (9) |
| reals written as text the SQLite way (`1.0e+20`, `10000000000000000.0`) | `numberText`, ready in `sql.ts` |
| the console shows `21.0` in a REAL column, like `sqlite3` | `reals` in the `SELECT` result, `PocketView` |

## Decisions

1. **A new checkpoint, 17, in a new part 5.** Title "Afinidade" / "Affinity", id `affinity`, folder
   `closer` (the part's `rawValue`), four pieces: `typeAffinity`, `applyAffinity`, `compareAffinity`
   and `storeValue`. The part is called "Mais perto do SQLite" / "Closer to SQLite"; checkpoints 18
   (ALTER TABLE) and 19 (processes) come after it. The reference lives in a new file,
   `Resources/database/js/closer.ts`, after `wal.ts`.
2. **The existing piece that was extended is `Catalog` (checkpoint 9).** `createTable` gains a third
   parameter `strict`, `TableInfo` gains a `strict` field, and `Column.type` becomes the declared
   type as written (`''` when there is none). The SQL stored in `sqlite_schema` ends in ` STRICT`
   only on a STRICT table, and a column without a type is just the name. A new test covers the table
   without STRICT, and two new wrong answers cover `STRICT` always and `strict` lost in `tables()`.
   Consequence: a catalog written before this change no longer passes the tests, and the lab falls
   back to the reference for it, as it already does with any piece that does not pass.
3. **`CREATE TABLE` without `STRICT` now creates an ordinary table**, with affinity, like `sqlite3`.
   Before, every table was effectively STRICT. Scenario 5 of `conform.mjs`, which expected
   rejections on a table without STRICT, now uses a STRICT table.
4. **The comparison conversions happen in the binder, on the values written in the query.**
   `foldAffinity` in `sql.ts` walks the expression and converts the literal on the other side of a
   column, before the planner. So `age = '30'` becomes `age = 30` and uses the index, as in SQLite
   (checked with `EXPLAIN QUERY PLAN`). Column against column and column against an arithmetic
   expression, which SQLite converts row by row, stay as they are. The reading says so.
5. **No BLOB values.** The database's `Value` remains `null | number | string`. BLOB would change the
   record, `compareValues` and the console, and teaches nothing new about affinity. A BLOB column in
   a STRICT table rejects everything the pocket database stores.
6. **No `typeof()` or `CAST`.** Both touch `evaluate` (checkpoint 10) and need the storage class of
   each value, which JavaScript does not separate (see 7).
7. **A round real is an integer.** In JavaScript, 3 and 3.0 are the same number. In a TEXT column the
   pocket database stores `'3'` where SQLite stores `'3.0'`, and STRICT says `INT value` where
   SQLite says `REAL value`. The console shows the REAL affinity columns with the point, through
   `reals`, so the screen matches `sqlite3`. The tests and scenario 9 use reals with a fractional
   part.
8. **Collations out.** Only `BINARY`. `NOCASE` and `RTRIM` are explained in the reading.
9. **Integers above 2^53 still become reals**, as before.
10. **`numberText` may differ from SQLite in the 17th digit** of a real such as 1/3. The cases of the
    tests and the console (up to 15 digits, and those that need 17 to round back to the same number)
    match.
11. **A new reading, `tipos`** ("Types the SQLite way" / "Tipos do jeito do SQLite"), chapter of
    checkpoint 17. The "Types" section of the `falta` reading now points to it.
12. **The `DEFAULT` of `ADD COLUMN` (checkpoint 18) goes through affinity.** On merging with ALTER
    TABLE, `addColumn` started checking the `DEFAULT` with `storeValue`, as the table's only column:
    on a STRICT table with rows it converts and rejects what does not fit (`TEXT DEFAULT 3` goes in
    as `'3'`, `REAL DEFAULT 'x'` gives `type mismatch on DEFAULT`); without STRICT nothing is
    rejected. `tableRow` converts the `DEFAULT` by affinity when reading an old row, so
    `INTEGER DEFAULT ' 8 '` reads as 8. A new test in 18, one wrong answer replaced and another new
    one, and seven `ALTER TABLE` commands in scenario 9 cover this.
13. **No new screen.** What changes on screen is the part 5 card and the new layer in the Overview's
    piece map, the `.0` in the console, and a `-scenario types` script in the Pocket Database.

## Open

- **Converting column against column in comparisons.** It would give SQLite's exact answer in
  `WHERE a.texto = b.numero`. Recommendation: leave it out; it needs affinity on every node of the
  expression during execution, and touches the student's `evaluate`.
- **`typeof()`.** It is the tool the student would use to see affinity in action. Recommendation:
  only together with a `Value` that separates integer from real (for example, integers as `bigint`),
  in a checkpoint of its own; without that it would lie in `typeof(3.0)`.
- **Real BLOB.** Recommendation: only if a future checkpoint needs it (ALTER TABLE and the processes
  do not).

## How it was checked

- `node tools/database/check.mjs closer/affinity` and `query/catalog`, in both languages: the
  solution passes everything and the starter code fails on checks.
- `node tools/database/wrong.mjs`: nine new wrong answers in 17 and two in 9, all caught.
- `node tools/database/conform.mjs`, scenario 9: the same script in the pocket database and in a
  `sqlite3` file, with a non-STRICT table of eleven typed columns and a STRICT one, 21 values,
  converted keys, `UPDATE`, indexes, 16 queries compared row by row, three plans, and the way back on
  a table that `sqlite3` itself created with `varchar( 8 )` and `double`. After the merge with ALTER
  TABLE, also `ADD COLUMN` with a converted `DEFAULT` on both tables and two rejections on the STRICT
  one.
- `swift test --filter DatabaseCoreTests`, with `affinityConvertsAndStrictRefuses` running the
  reference and the solutions as student pieces.
