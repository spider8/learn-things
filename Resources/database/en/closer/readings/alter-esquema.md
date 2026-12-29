## A name lives in one place

Rename a column in a spreadsheet and every cell under it keeps its value; only the header changes. A SQLite table works the same way, for the same reason: a record holds its values by position, and nothing in a row says which column a value belongs to. The names exist in exactly one place in the whole file, the `sql` column of `sqlite_schema`.

```figure schema-rename
The two rows of `sqlite_schema` for `customer`: the column names are written only in the `sql` of each one. `RENAME COLUMN` swaps `city` for `town` in both texts, and `RENAME TO` the table's name in both rows.
```

So `ALTER TABLE customer RENAME COLUMN city TO town` is, in this example, an edit of two texts, the table's and the index's, and `RENAME TO client` an edit of the table's row and of the rows of its indexes. The root pages stay, the trees stay, and a table of a million rows is renamed as fast as an empty one.

The edit is done on tokens, the same ones the parser reads. A search and replace of `city` would also change `cust_city`, a column called `city_code` and a DEFAULT `'city'`. SQLite reads the whole schema, works out which column each name refers to, and swaps every token that is that column: in the table, the indexes, the constraints, the views and the triggers. The pieces of this course have only tables and indexes, and there the name appears once in each text. Renaming a table also puts the new name in double quotes, `CREATE TABLE "client"(…)`, so that any name, even one with a space, parses back.

## A row that ends early

Adding a column cannot be free in the same way, it seems: every row needs one more value. SQLite's answer is that it does not. A record starts with a header that lists one serial type per value, and the header has its own length, so a reader always knows how many values a record holds. A row written before the `ADD COLUMN` simply has fewer.

```sql
CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT) STRICT
INSERT INTO customer VALUES (1, 'ana')
ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0
INSERT INTO customer VALUES (2, 'bia', 1)
```

```figure short-record
The two records, byte by byte: the one written before the `ADD COLUMN` ends at `name`, and the `vip` it reads is the DEFAULT in the schema; the one written after has its own.
```

When a record ends before a column, the value is the column's DEFAULT, and the DEFAULT is in the schema text, not in the row. The file header has a number for this, the schema format: 2 allows rows of the same table with different numbers of values, and 3 allows the missing ones to have a DEFAULT other than NULL. New files use format 4, which includes both, in SQLite since 2012 and in this course.

The rules of `ADD COLUMN` all follow from those old rows. The new column cannot be the `PRIMARY KEY` or `UNIQUE`, since the old rows would need a value or an index entry right now. It cannot be `NOT NULL` with a NULL default, since the old rows would read NULL. Its default must be a constant, since it is read later, possibly many times. The default goes through the column's affinity like an inserted value, so `TEXT DEFAULT 3` reads as `'3'`. In a `STRICT` table with rows, the converted default must fit the column's type, or an old row would read a value the table could never store; SQLite checks this only when there are rows, and this course does the same.

## The one that pays

`DROP COLUMN` is the exception. Values are found by position, so removing the third of four columns moves the fourth one place back in every record that has it. SQLite reads every row and writes it again without the value, inside the ALTER, which on a large table takes as long as copying it.

```figure drop-column
`DROP COLUMN city`: the definition leaves the text of the table, and in every row `age` moves from position 3 to position 2.
```

The refusals protect the rest of the schema. The `INTEGER PRIMARY KEY` is the rowid itself; the only column of a table would leave a table with none; and a column an index uses would leave an index whose statement no longer parses. SQLite checks that last one by parsing the schema again after the edit, which is why its message reads `error in index cust_city after drop column: no such column: city`.

## Telling the other connections

Every ALTER changes the schema, and every change to the schema adds one to the cookie at byte 40 of the header, exactly as a `CREATE` does. A connection that read the schema before compares its copy of the cookie with the file's, sees the difference and parses `sqlite_schema` again; without that, it would keep looking for a column by its old name. The change counter at byte 24 goes up with the commit, as for any write.

## In the Pocket Database

Create a table and fill it, `CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)` and `.fill customer 300`, then run `ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0` and an `INSERT` with a value for it. In **Pages**, the cells of the old rows still show three values and the new one four, while a `SELECT` shows four for all of them. `DROP COLUMN` says how many rows it rewrote, and **Check with SQLite** opens the result in `sqlite3`.

## The other way: PostgreSQL

PostgreSQL keeps one row per column in the catalog table `pg_attribute`, each with a number, and a stored row refers to its columns by that number. That changes the costs. Dropping a column only marks it as dropped in the catalog, and the old values stay in the rows until each one is written again. Since version 11, adding a column with a constant default stores the default in the catalog, as SQLite stores it in the text, and no row is rewritten. The SQL course shows which forms of ALTER TABLE rewrite a table in PostgreSQL, and which lock each one takes, in chapter 2.
