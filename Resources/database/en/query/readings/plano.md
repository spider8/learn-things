## From text to a tree

Until now the console understood a handful of statement shapes, each one tied to a piece: an insert called `insertRow`, a lookup by key called the cursor. A query language is different. `SELECT name FROM customer WHERE age > 30 ORDER BY name` says what the answer is, not how to get it, and the same answer can be reached in several ways that read very different numbers of pages.

So a query goes through three steps before any row is read. The **parser** turns the text into a tree, the **binder** looks up each name in the catalog and replaces it with a position, and the **planner** decides how to read each table. Only then does the **executor** run the plan, pulling rows through operators.

```
text      SELECT name FROM customer WHERE age > 30
parse     select(
            items: [column name],
            from: customer,
            where: binary(>, column age, literal 30))
bind      column name → position 1
          column age → position 3
plan      SEARCH customer
            USING INDEX customer_age (age>?)
execute   IndexRange(customer_age, low 30)
          → table lookup → Project(name)
```

The parser and the binder come ready in this course. They are long but not deep: the parser is a precedence climb over tokens, and the binder is a loop over the tables in the FROM. The two pieces of this part that change what the database can do are the catalog, which tells the binder what exists, and the planner, which decides how much the query costs.

## A database that describes itself

A file has to say which tables it holds, which columns they have and where their trees start, and it has to say that in the same format as everything else, or a reader would need a second format just for that. SQLite's answer is a table: `sqlite_schema`, whose tree always starts on page 1. Each row is a table or an index, with five columns.

```
type     'table'
name     'customer'
tbl_name 'customer'
rootpage 2
sql      'CREATE TABLE customer(
            id INTEGER PRIMARY KEY, …) STRICT'

type     'index'
name     'customer_age'
tbl_name 'customer'
rootpage 3
sql      'CREATE INDEX customer_age ON customer(age)'
```

There is no separate list of columns. The only place they are written is the `sql` column, the statement that created the table, and SQLite parses it again every time it opens the file. That keeps the schema in one place and makes it readable by anything that can read a table, at the cost of a parse on every open. It also explains the rows with `sql` NULL: indexes SQLite creates by itself for a `UNIQUE` or a primary key that is not the rowid have no statement to keep.

## The schema cookie

Every program that opens the file reads the schema once and keeps it in memory. If another program then creates a table, that copy is stale. The **schema cookie**, four bytes at offset 40 of the header, is the counter that tells them apart: every change to the schema raises it by one, and a program compares the cookie it read with the one in the file before trusting its copy. When they differ, it reads `sqlite_schema` again.

The catalog of this part raises the cookie on every `createTable` and `createIndex`. A program that forgets to do it leaves a valid file, and that is the danger: another connection keeps planning with the old schema and can look for an index that is no longer where it thinks.

## Rules instead of statistics

The planner has to pick an access for each table without reading it. Its rules are simple guesses about how many pages each access reads, from the best to the worst:

- A range of rowids is a seek in the table itself: three or four pages, then the rows in the range, in order.
- An equality on an indexed column is a seek in the index and then one lookup per entry: the entries are few, but each lookup is three or four pages.
- A range on an index may be a handful of entries or half the table.
- The whole table is every leaf, but read in order, with nothing else.

That order is the course's simplification. SQLite estimates a cost for each access even without statistics. When the query uses one column, or one index, the two agree: the lines the tests expect were compared with what `EXPLAIN QUERY PLAN` prints in SQLite 3.54, and so was the tie, which goes to the index created last.

They part when two things compete. For `WHERE age = 20 AND id < 50`, the course reads the range of rowids, and SQLite uses the index on `age` for both terms, `(age=? AND rowid<?)`, since the entries with one age are in rowid order. With an `ORDER BY` on another column, SQLite may give up a range to avoid the sort. The rest is simpler here too: SQLite can walk an index backwards for `ORDER BY … DESC`, can skip the sort of a `GROUP BY` when the rows already come in order, and may change the order of the tables in a join. The pocket database always sorts, always groups with a sort, and keeps the FROM order.

## What the plan does not see

A rule picks an index on `active` for `WHERE active = 1`, even when 99% of the rows are active and reading the table would be faster. Real planners avoid this with statistics: `ANALYZE` counts how many rows each value of an index has, stores the counts in `sqlite_stat1`, and from then on the planner compares estimated costs. The lab's challenges are set up so the rules are right, and the counters show how many pages each choice really read, which is the number the statistics try to predict.

The SQL course reads plans from PostgreSQL in chapter 15. PostgreSQL always plans with statistics, and its plans show the estimated and the actual number of rows side by side, so a wrong guess is visible on the screen.
