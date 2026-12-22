## A tree of operators

The executor runs a plan as a tree of operators, and every operator answers the same three calls: `open()`, `next()` and `close()`. The root is asked for rows one at a time; to answer, it asks its children, and so on down to the leaves, which read pages.

```figure operator-tree
A plan as a tree: `Project` asks `HashJoin`, which scans `customer` outside and reads `orders`, the inside, once into a hash table. Each `next()` asks for one row, and only what that row needs is read.
```

Nothing in this shape knows how many rows there are. A `Limit(10)` at the top of a plan over a million rows asks for ten and stops, and the scan below never learns there were more. That is why `SELECT * FROM big LIMIT 10` is fast in every database: the cost is paid per row pulled, not per row stored.

Some operators cannot answer before they have seen everything. A `Sort` has to read all of its input before handing out the first row, because the last row in may be the first row out. A `GroupBy` does the same, since a group is only complete when the input ends. These are the **blocking** operators, and a plan with one of them reads its whole input no matter what the `LIMIT` says. This is also why the planner tries so hard to find an index already in the order of the `ORDER BY`: walking the index in order turns a blocking sort into nothing.

## NULL is unknown

SQL has three truth values: true, false and unknown, and NULL means unknown. A comparison with NULL is unknown, even `NULL = NULL`, because two unknown values may or may not be the same. Arithmetic with NULL is NULL. `AND` is false as soon as either side is false, whatever the other side is; `OR` is true as soon as either side is true. Only when the known side does not decide does the unknown spread.

```figure null-truth-table
AND and OR with true, false and NULL: false AND NULL is false, true OR NULL is true, and in the other cases with NULL the answer is NULL.
```

`WHERE` keeps a row only when its condition is true, so unknown behaves like false there, and that is where the surprises come from. `WHERE city <> 'Recife'` does not return the rows with no city, and `WHERE NOT (city = 'Recife')` does not either. To ask about NULL there is `IS NULL`, which is never unknown. The same rule decides joins: a NULL key matches nothing, not even another NULL.

## Three ways to join

A join pairs each row outside with the matching rows inside. The definition is a **nested loop**: for each row outside, read the whole inside and keep the pairs that match. With 1,000 orders and 10,000 customers that is ten million pairs. It always works, and it is what a database falls back on when the condition is not an equality.

When the condition is an equality and the inside table has an index on that column, or the column is its rowid, each row outside becomes a seek: three or four pages instead of the whole table. This is the **index join**, and it is the reason to put an index on every column used to join. The plan writes it as `SEARCH orders USING INDEX orders_customer (customer=?)`, the same line as a lookup by value, because that is exactly what it is, once per outside row.

With an equality and no index, a **hash join** reads the inside once and keeps it in memory, grouped by the value of the column. Each outside row is then answered by a lookup in memory. The price is memory for the whole inside, so databases build the table from the smaller side. SQLite has no hash join; with no index it builds a temporary index over the inside for the length of the query, and its plan says `AUTOMATIC INDEX`. The pocket database writes its own line, `SEARCH orders USING HASH TABLE (customer=?)`, the one plan line in this course that SQLite would never print.

## Grouping

`GROUP BY city` keeps one entry per distinct city and feeds each row to the aggregates of its group. `count(*)` counts rows; every other aggregate skips NULL, so `count(total)` counts the rows where `total` is known, and `avg(total)` divides by that count, not by the number of rows. A group whose values are all NULL has a `sum` of NULL, not zero. With no `GROUP BY` at all, the whole table is one group, and the answer has one row even when the table is empty: `SELECT count(*) FROM empty` is 0, not nothing.

SQLite groups by sorting: it sorts the rows by the key, then walks them and closes a group each time the key changes. When the rows already come in key order, from an index, it skips the sort. The `GroupBy` here keeps a hash table of groups and sorts the groups at the end, which gives the same rows in the same order.

## Counting pages

The lab shows, under every query, how many pages it read. That number is the cost the planner was guessing at, and the challenges ask for queries that stay under a budget: a lookup by rowid in four pages, a lookup by name in eight, a join that reads each table once. Each one runs a fixed query over your pieces, on tables of up to 100,000 rows, and passes when your planner picks an access that stays under the budget and your operators give the same rows as the reference. That is the point of this part: the same SQL can read four pages or four thousand, and the difference is decided before the first row is read.

The SQL course follows the same operators in PostgreSQL, in chapter 15, with `EXPLAIN ANALYZE` showing how long each one took. PostgreSQL has all three joins and chooses among them with statistics; the names on its plans, Nested Loop, Hash Join and Merge Join, are the operators of this part with one more.
