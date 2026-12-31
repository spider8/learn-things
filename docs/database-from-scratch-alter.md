# Database from scratch: ALTER TABLE

Proposal of December 20, 2026, together with column types (checkpoint 17) and the processes that
share the file (checkpoint 19), the three from part 5, *Closer to SQLite*. The request already came
approved: the decisions below were taken by each one's recommendation, and what is here was built.

The goal: the course's database changes the schema of a table that already has rows, the way SQLite
changes it in the file itself. `ALTER TABLE … RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` and `DROP
COLUMN` run in the Pocket Database, `sqlite3` reads the file after each one (`integrity_check` =
`ok`, the same rows), and the text left in `sqlite_schema` is the same SQLite would write, letter for
letter.

## What SQLite does

Checked in the documentation (`lang_altertable.html`) and by running the `/usr/bin/sqlite3` 3.54.0
on this Mac:

- **Columns only exist in the text.** The `sql` of `sqlite_schema` is the only place where a column
  has a name; a row is a list of values by position. That is why `RENAME TO`, `RENAME COLUMN` and
  `ADD COLUMN` edit the text and touch no row. SQLite edits by tokens, not by search and replace:
  renaming `city` changes neither `city_index` nor a `'city'` text.
- **`RENAME TO`** changes the name in the `CREATE TABLE` and quotes the new name
  (`CREATE TABLE "client"(…)`), changes `name` and `tbl_name` of the table's row, and in each of the
  table's indexes the `tbl_name` and the name after `ON` (also quoted). An automatic index, without
  SQL, changes name: `sqlite_autoindex_p_1` becomes `sqlite_autoindex_q_1`. The root page does not
  change. It rejects a name that another table or index already uses, compared case-insensitively,
  including its own: `there is already another table or index with this name: X`.
- **`RENAME COLUMN`** changes the name token in the column definition and in each `CREATE INDEX` of
  the table on it. The new name comes out unquoted when it is simple and the old one had no quotes;
  quoted when the old one had them (`"a b"` becomes `"ab"`) or when the new one needs them (`"my col"`,
  `"select"`). It rejects a column that does not exist and a name another column already has;
  changing only the case of its own name is accepted.
- **`ADD COLUMN`** copies the definition as written (inner spaces included, trailing ones not) to
  just before the `)` that closes the column list, with `, ` in front. No row is rewritten: a record
  keeps in its header how many values it holds, and an old row simply ends earlier; on reading, the
  missing field takes the column's `DEFAULT`, or `NULL`. Hence the restrictions: the column cannot be
  `PRIMARY KEY` or `UNIQUE` (the old rows would need a value and an index entry), `NOT NULL` requires
  a `DEFAULT` that is not `NULL`, and the `DEFAULT` has to be constant. The `DEFAULT` goes through
  the column's affinity like an inserted value (checkpoint 17's `storeValue`). On a `STRICT` table
  with rows, the converted value has to fit the column type (`type mismatch on DEFAULT`); without
  `STRICT` nothing is rejected; **with an empty table SQLite does not check**, and the rejection comes
  at the first `INSERT` that uses the default. The format calls this *schema format 2* (byte 44 of
  the header): rows of the same table with different numbers of columns. The course's files are
  already born in format 4.
- **`DROP COLUMN`** removes the definition from the text with the comma that tied it to its neighbor
  (the one before; for the first column, the one after) and **rewrites each row** without the value,
  because the following values move one position. It rejects the `PRIMARY KEY`
  (`cannot drop PRIMARY KEY column: "id"`), the only column (`cannot drop column "x": no other
  columns exist`) and a column used by an index (`error in index i after drop column: no such column:
  c`), in that order.
- **Each `ALTER` bumps the schema version (byte 40) by one**, like each `CREATE`. The change counter
  (byte 24) goes up on commit, as with any write.

## Decisions

1. **A new piece, checkpoint 18 `alter`, in part 5, rather than an extended catalog.** Recommendation
   followed. ALTER lives with the catalog in subject (SQLite separates it into `alter.c`), but
   extending checkpoint 9 has two costs: it doubles a piece that is already among the longest, and it
   reopens a checkpoint the student may have solved, with new tests failing on code that passed
   before. `alter` uses the ready catalog (`Catalog`, `tableRow`) and the tree pieces to rewrite
   rows. The student writes `renameTable`, `renameColumn`, `addColumn` and `dropColumn`. The
   reference lives in its own file, `Resources/database/js/alter.ts`, loaded after `wal.ts`.

2. **Checkpoint 9 changes in one line and gains a test.** `createIndex` read each row's value with
   `cursor.record()[position]`; in a row older than an `ADD COLUMN`, that is `undefined`, and the new
   index on the added column would store garbage. The reference now uses `tableRow`, which `sql.ts`
   already had and which now fills the missing field with the `DEFAULT`; the statement says so, and a
   test builds a short row by hand. A student who already solved the catalog will see a failing test
   again, and the Pocket Database uses the reference in place of their piece until they fix it: it is
   the safe path (the alternative was an index with wrong keys in the lab).

3. **The text is edited by tokens, and the student writes that.** `tokenize` in `sql.ts` returns each
   token with its position in the text; the student finds the column definitions (what is between the
   first `(` and the `)` that closes it, cut at the commas outside other parentheses) and replaces or
   removes stretches. Cutting the text at commas, or replacing with `replace`, is the wrong answer the
   tests catch (`DEFAULT 'a, b'`, a `city` table with a `city_index` index).

4. **`DEFAULT` comes in, only through `ADD COLUMN`.** Without it, `ADD COLUMN` would teach only half:
   that the old row reads `NULL`. With it, the value the old rows read is not in them, it is in the
   schema text, and `sqlite3` reads the same. The parser accepts `DEFAULT` followed by a number with
   or without sign, a text or `NULL` (what is needed to read back what `ADD COLUMN` writes). The
   Pocket Database's `CREATE TABLE` rejects `DEFAULT` with a message: the catalog (checkpoint 9)
   rewrites the `CREATE` from the columns, and a student catalog that did not know about `DEFAULT`
   would lose it silently. An `INSERT` that does not name a column uses its `DEFAULT`.

5. **The `DEFAULT` is checked the way SQLite checks it: only with rows in the table.** Recommendation
   followed, after seeing `sqlite3` accept `INTEGER DEFAULT 'x'` on an empty table. The check is the
   one from the rest of the course (`TEXT` wants text, `INTEGER` integer, `REAL` number), without the
   affinity conversions: SQLite accepts `INTEGER DEFAULT '7'` on a table with rows, the course
   rejects it. The reading says so.

6. **`DROP COLUMN` rewrites by removing and putting back each row.** Recommendation followed. SQLite
   overwrites each record in place; in the course, `deleteRow` and `insertRow` with the same rowid do
   the same with the pieces the student already has, after reading all the rows (a cursor does not
   survive the tree changing underneath it). A row shorter than the removed column stays as it is,
   and the piece returns how many it rewrote; the console shows the number.

7. **SQLite's messages, with two simplifications.** The rejections are `sqlite3`'s, checked in
   `conform.mjs` side by side. The two exceptions: a missing column is `no such column: c` (SQLite
   adds quotes), and the repeated name in `RENAME COLUMN` is `duplicate column name: c` (SQLite says
   `error in table t after rename: duplicate column name: c`). `localize` in `sql.ts` translates them
   all.

8. **Out:** `NOT NULL`, `UNIQUE`, `CHECK`, foreign keys, triggers and views (which SQLite also
   rewrites on a `RENAME`), `DEFAULT` with an expression, legacy mode (`legacy_alter_table`) and
   quoting reserved words beyond what the name asks for (`"select"`): the course quotes when the old
   name had quotes or when the new one is not letters, digits and `_`.

## In the app

- **Checkpoint 18 `alter`**, part 5, with statement, starter code, tests and hints in both languages,
  and the wrong answers in `WrongAnswers.json`. "Try in lab" opens the Pocket Database.
- **Reading `alter-esquema`** (*Changing a schema in place*): why a column name only exists in the
  text, the record that ends earlier, the `DEFAULT` that lives in the schema, format 2, what
  `DROP COLUMN` costs, and how PostgreSQL does the same (separate catalog, the `attmissingval` of
  `ADD COLUMN` with a default), pointing to the SQL course.
- **Pocket Database:** the four commands, the message of each (how many rows `DROP COLUMN` rewrote),
  an `ALTER TABLE … ADD COLUMN` suggestion in the list and `-scenario alter`, which runs the sample
  script, adds a column with `DEFAULT`, inserts a new row and renames a column. The Pages view shows
  the old rows with fewer values than the new one.
- **Tests:** the checkpoint's (with the solution and the starter code, in both languages), the wrong
  answers, scenario 8 of `conform.mjs` (the same script in the course and in `sqlite3`, with
  `sqlite_schema` compared letter for letter, the schema version, the rows, a file that SQLite
  altered read by the course and altered again, and ten rejections with the same message in both),
  and `AlterTests.swift` in `DatabaseCoreTests`, which checks the Pocket Database against `sqlite3`
  through the app.

## Found along the way

The macOS `/usr/bin/sqlite3` creates files with 12 reserved bytes at the end of each page (byte 20 of
the header). The course's pieces do not read that byte: in a file created by `sqlite3`, a page redone
from scratch (split, removal that rebuilds) puts cells in those 12 bytes, and `integrity_check`
complains (`Offset 4088 out of range 1945..4080`). It is not ALTER's doing, and the fix touches the
`page` piece; it is recorded in `docs/gotchas/database.md`. Scenario 8 starts the SQLite file from
the course's empty file, as scenario 4 already did.
