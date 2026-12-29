## From text to a tree

Until now the console understood a handful of statement shapes, each one tied to a piece: an insert called `insertRow`, a lookup by key called the cursor. A query language is different. `SELECT name FROM customer WHERE age > 30 ORDER BY name` says what the answer is, not how to get it, and the same answer can be reached in several ways that read very different numbers of pages.

So a query goes through three steps before any row is read. The **parser** turns the text into a tree, the **binder** looks up each name in the catalog and replaces it with a position, and the **planner** decides how to read each table. Only then does the **executor** run the plan, pulling rows through operators.

```figure query-stages
A query from text to rows: the parser builds the tree, the binder turns `name` into position 1 and `age` into position 3, the planner picks the index on `age`, and the executor runs `IndexRange`, `Filter` and `Project`.
```

The parser and the binder come ready in this course. The parser is a precedence climb over tokens, the same one the Parsers course builds in its chapter on Pratt, and the binder is a loop over the tables in the FROM. The two pieces of this part that change what the database can do are the catalog, which tells the binder what exists, and the planner, which decides how much the query costs.

## A database that describes itself

A file has to say which tables it holds, which columns they have and where their trees start, and it has to say that in the same format as everything else, or a reader would need a second format just for that. SQLite's answer is a table: `sqlite_schema`, whose tree always starts on page 1. Each row is a table or an index, with five columns.

```figure schema-rows
Two rows of `sqlite_schema`: the table `customer`, whose tree starts on page 2, and the index `customer_age`, on the same table, whose tree starts on page 3. The `sql` column keeps the statement that created each one.
```

There is no separate list of columns. The only place they are written is the `sql` column, the statement that created the table, and SQLite parses it again every time it opens the file. That keeps the schema in one place and makes it readable by anything that can read a table, at the cost of a parse on every open. It also explains the rows with `sql` NULL: indexes SQLite creates by itself for a `UNIQUE` or a primary key that is not the rowid have no statement to keep.

## The schema cookie

Every program that opens the file reads the schema once and keeps it in memory. If another program then creates a table, that copy is stale. The **schema cookie**, four bytes at offset 40 of the header, is the counter that tells them apart: every change to the schema raises it by one, and a program compares the cookie it read with the one in the file before trusting its copy. When they differ, it reads `sqlite_schema` again.

The catalog of this part raises the cookie on every `createTable` and `createIndex`. A program that forgets to do it leaves a valid file, and that is the danger: another connection keeps planning with the old schema and can look for an index that is no longer where it thinks.

## What each access costs

A planner compares accesses by the number of pages each one should read. Scanning the table costs all of its pages, whatever the condition. Using an index costs the descent to the first entry, the leaves of the index that hold the range and, for each entry found, one page of the table. When the index covers the query, that last part goes away.

Take a table of a million rows, 41 to a page, and an index on the column `g`, whose values are scattered across the table. Each leaf of the index holds about 375 entries. The query `WHERE g < 10` wants 10,000 rows:

| access | sum | pages |
|---|---|---|
| scan the table | every page | 24,444 |
| index on `g` | 2 for the descent + 27 leaves + 10,000 rows | 10,029 |
| covering index | 2 for the descent + 27 leaves | 29 |

When `sqlite3` ran this query it read 24,444, 9,564 and 27. The search through the index comes out a little cheaper than the sum because some pages were still in the cache when they were asked for again.

The fraction of the rows that passes the condition is called **selectivity**. Multiplied by the number of rows in the table, it gives the **cardinality**, how many rows the access hands out. With `g < 10` the selectivity is 1% and the index wins; with `g < 50` it is 5%, and the index reads 48,007 pages, twice the whole table. The turning point comes out of the sum itself: the scan spends one page for every 41 rows of the table, and the index one page per row found. The index loses when the query wants more than one row in every 41, about 2.4% of the table.

```figure access-cost-crossover
Pages read as the query wants more rows: the index wins up to about 2.4% of the table, and past that a scan is cheaper. With fewer rows per page, the turning point moves to the right.
```

One page per row is the price when the rows found are scattered. If they sit together, one page serves several. In an equality, the entries with the same value are in rowid order, and the lookups go through the table in one direction. On an index over `active`, a column that is 1 in 99% of 200,000 rows, `WHERE active = 1` reads 5,210 pages through the index and 4,777 in a scan: the index loses, but not by much.

## Rules instead of statistics

That sum needs to know how many rows the condition lets through, and the planner decides before reading the first one. The planner of this course does not estimate. It follows a fixed order, from the access that usually reads least to the one that usually reads most:

- A range of rowids is a seek in the table itself: the descent, then only the leaves of the range, where every row counts.
- An equality on an indexed column usually finds few entries, and each one costs a page of the table.
- A range on an index may be a handful of entries or half the table.
- The whole table is every leaf, but read in order, with nothing else.

That order is the course's simplification. SQLite estimates a cost for each access even without statistics. When the query uses one column, or one index, the two agree: the lines the tests expect were compared with what `EXPLAIN QUERY PLAN` prints in SQLite 3.54, and so was the tie, which goes to the index created last.

They part when two things compete. For `WHERE age = 20 AND id < 50`, the course reads the range of rowids, and SQLite uses the index on `age` for both terms, `(age=? AND rowid<?)`, since the entries with one age are in rowid order. With an `ORDER BY` on another column, SQLite may give up a range to avoid the sort. The rest is simpler here too: SQLite can walk an index backwards for `ORDER BY … DESC`, can skip the sort of a `GROUP BY` when the rows already come in order, and may change the order of the tables in a join. The pocket database always sorts, always groups with a sort, and keeps the FROM order.

## What the plan does not see

A planner that compares costs trades the fixed order for an estimate, and the estimate is worth what it knows about the data. With no statistics, SQLite guesses: it assumes that an equality on an ordinary index finds 10 rows and that a range open on one side takes a quarter of the table.

The `ANALYZE` command reads the indexes and keeps two numbers about each one in the table `sqlite_stat1`: how many rows it has and how many, on average, share the same value. The average is enough to tell an index on `email`, with one row per value, from one on `active`, with 100,000. It does not see that one of the two values of `active` has 198,000 rows and the other 2,000. That takes a count per value: PostgreSQL keeps the most common values with the frequency of each, and SQLite does something similar only when it is compiled with `STAT4`, which the `sqlite3` in macOS is not.

```figure estimate-active
The average says 100,000 rows for both values; only a count per value sees that one has 198,000 and the other 2,000.
```

A range needs another statistic, the **histogram**: the bounds that split the column into groups with the same number of rows, which give the fraction that falls below a value. PostgreSQL keeps one, and `sqlite_stat1` does not. Without it, a range that takes 1% of the table and one that takes 50% look the same. On the table of a million rows, with `ANALYZE` already run, `sqlite3` answers `WHERE g < 500` through the index and reads 479,387 pages instead of 24,444, twenty times more.

Counting each column still leaves one mistake out: columns that move together. If 2% of the rows have `city = 'Recife'` and 4% have `state = 'PE'`, the planner multiplies the two fractions and expects 0.08% of the table. Every row from Recife is from Pernambuco, so the right answer is 2%, twenty-five times more rows.

The pocket database goes wrong where its rules do, and the lab's counters show how many pages each choice really read, the number the statistics try to predict. The challenge "A fifth of the table" is set up for the fixed order to lose, and leaves an estimate from a histogram within reach of your planner. Chapter 15 of the SQL course reads plans from PostgreSQL, which show the estimated and the actual number of rows side by side: there a wrong guess is visible on the screen.
