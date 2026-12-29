## A tree of operators

The executor runs a plan as a tree of operators, and every operator answers the same three calls: `open()`, `next()` and `close()`. The root is asked for rows one at a time; to answer, it asks its children, and so on down to the leaves, which read pages.

```figure operator-tree
A plan as a tree: `Project` asks `HashJoin`, which scans `customer` outside and reads `orders`, the inside, once into a hash table. Each `next()` asks for one row, and only what that row needs is read.
```

Nothing in this shape knows how many rows there are. A `Limit(10)` at the top of a plan over a million rows asks for ten and stops, and the scan below never learns there were more. That is why `SELECT * FROM big LIMIT 10` is fast in every database: the cost is paid per row pulled, not per row stored.

The shape is called the **iterator model**, or *Volcano*, and it has a price: one function call per row and per operator. When the pages come from the disk, that time disappears next to the reads. When the table is already in memory, it dominates. Analytical databases, which go through millions of rows in every query, make each call return a batch instead of a row, of up to 2,048 values in DuckDB.

SQLite does it another way. It compiles the plan into a program for a small virtual machine, and an `EXPLAIN` without the `QUERY PLAN` shows the instructions. This is the core of a search by equality, with an index on `a`:

```console
sqlite> EXPLAIN SELECT b FROM t WHERE a = 5;
SeekGE        goes down the index to the first entry with 5
IdxGT         leaves the loop when the entry goes past 5
DeferredSeek  keeps the rowid to look the row up in the table
Column        reads the column b of the row
ResultRow     hands out the row
Next          moves to the next entry and goes back to IdxGT
```

`SeekGE` and `Next` are the `seek` and the `next` of your cursor, under another name.

Some operators cannot answer before they have seen everything. A `Sort` has to read all of its input before handing out the first row, because the last row in may be the first row out. A `GroupBy` does the same, since a group is only complete when the input ends. These are the **blocking** operators, and a plan with one of them reads its whole input no matter what the `LIMIT` says. What a `LIMIT 10` on top of a `Sort` can save is memory, because it is enough to keep the ten best rows seen so far.

An index already in the order of the `ORDER BY` takes the `Sort` out of the plan, and charges one lookup in the table per row for it. With a `LIMIT`, or when the index covers the query, the trade is excellent. For the whole table it is usually expensive. On a table of a million rows, `SELECT t FROM s ORDER BY g` reads 958,055 pages through the index on `g` and 24,445 scanning and sorting; with `LIMIT 10`, the index reads 17. When no index serves the `WHERE`, this course's planner uses one already in the order of the `ORDER BY`, so it takes the index in both cases, and so did `sqlite3`.

## NULL is unknown

SQL has three truth values: true, false and unknown, and NULL means unknown. A comparison with NULL is unknown, even `NULL = NULL`, because two unknown values may or may not be the same. Arithmetic with NULL is NULL. `AND` is false as soon as either side is false, whatever the other side is; `OR` is true as soon as either side is true. Only when the known side does not decide does the unknown spread.

```figure null-truth-table
AND and OR with true, false and NULL: false AND NULL is false, true OR NULL is true, and in the other cases with NULL the answer is NULL. Below, four rows and a condition: `WHERE` keeps only the ones that answer true.
```

`WHERE` keeps a row only when its condition is true, so unknown behaves like false there, and that is where the surprises come from. `WHERE city <> 'Recife'` does not return the rows with no city, and `WHERE NOT (city = 'Recife')` does not either. To ask about NULL there is `IS NULL`, which is never unknown. The same rule decides joins: a NULL key matches nothing, not even another NULL.

## Three ways to join

A join pairs each row outside with the matching rows inside. The definition is a **nested loop**: for each row outside, read the whole inside and keep the pairs that match. The cost is the pages of the outside, plus the pages of the inside once for each row outside. With 1,000 customers in 39 pages and 5,000 orders in 179, that is 39 + 1,000 × 179, almost 180 thousand pages. It always works, and it is what a database falls back on when the condition is not an equality.

When the condition is an equality and the inside table has an index on that column, or the column is its rowid, each row outside becomes a seek. This is the **index join**. The plan writes it as `SEARCH orders USING INDEX orders_customer (customer=?)`, the same line as a lookup by value, because that is exactly what it is, once per outside row. The cost is the pages of the outside, plus the descent of the index for each row outside, plus one page for each row that matches.

With an equality and no index, a **hash join** reads the inside once and keeps it in memory, grouped by the value of the column. Each outside row is then answered by a lookup in memory. The cost is reading each table once, 39 + 179 = 218 pages, and keeping the whole inside, so databases build the table from the smaller side. When not even that one fits in memory, both sides are split into pieces by the same hash and joined piece by piece, and each page is written and read one more time.

```figure three-joins
The same join three ways, page by page: the loop rereads, the index jumps, and the hash reads each table once.
```

What decides the best one is how many rows come from outside. To find the orders of a single customer, the pocket database reads 8 pages through the index. For all 1,000 customers it reads 4,730, against 219 for the hash, which are the 218 of the sum and the page of the schema. Through the index, each order is looked up on its own, on a page that had already been read and left the cache of 16 pages. With a cache of 200, where almost everything fits, the index drops to 236. PostgreSQL estimates how many rows come from outside and changes the join to match. The pocket database uses the index whenever there is one, and in this join the rule costs twenty times more.

SQLite has no hash join. With no index it builds a temporary index over the inside for the length of the query, and its plan says `AUTOMATIC INDEX`. The pocket database writes its own line, `SEARCH orders USING HASH TABLE (customer=?)`, the one plan line in this course that SQLite would never print.

There is a fourth join, the **merge join**. With both sides already in order by the column, two cursors move together: the one behind advances, and when the values are equal the pair comes out. Each table is read once, with no table in memory, and the price is having the order, from an index or from a sort. PostgreSQL uses this join; SQLite and the pocket database do not.

## Grouping

`GROUP BY city` keeps one entry per distinct city and feeds each row to the aggregates of its group. `count(*)` counts rows; every other aggregate skips NULL, so `count(total)` counts the rows where `total` is known, and `avg(total)` divides by that count, not by the number of rows. A group whose values are all NULL has a `sum` of NULL, not zero. With no `GROUP BY` at all, the whole table is one group, and the answer has one row even when the table is empty: `SELECT count(*) FROM empty` is 0, not nothing.

SQLite groups by sorting: it sorts the rows by the key, then walks them and closes a group each time the key changes. When the rows already come in key order, from an index, it skips the sort. The `GroupBy` here keeps a hash table of groups and sorts the groups at the end, which gives the same rows in the same order.

## Counting pages

The lab shows, under every query, how many pages it read. That number is the cost the planner was guessing at, and the challenges ask for queries that stay under a budget: a lookup by rowid in four pages, a lookup by name in eight, the same lookup in four when the index covers it, a join that reads each table once. Each one runs a fixed query over your pieces, on tables of up to 100,000 rows, and passes when your planner picks an access that stays under the budget and your operators give the same rows as the reference. That is the point of this part: the same SQL can read four pages or four thousand, and the difference is decided before the first row is read.

The SQL course follows the same operators in PostgreSQL, in chapter 15, with `EXPLAIN ANALYZE` showing how long each one took. The names on its plans, Nested Loop, Hash Join and Merge Join, are the operators of this part and the merge.
