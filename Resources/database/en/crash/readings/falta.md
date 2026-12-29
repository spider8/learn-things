## Four promises, sixteen pieces

The first reading listed four promises a database makes: the data lives in a file any program can read, finding a row does not mean reading all of them, a change happens whole or not at all, and several users can share the data safely. Parts 1 and 2 kept the first two. Part 3 added a language to ask questions in, and part 4 kept the last two: the log makes every commit whole, and snapshots let readers and a writer share the file.

The file you build opens in `sqlite3`, with its log, and the plans match the ones SQLite prints for the same queries. That is a real database, in a few thousand lines. This reading says what still separates it from SQLite, and where each missing piece would go.

## More than one process

The connections of the lab live in one program and share the `Wal` object. SQLite's connections are usually different processes that share nothing but the files. They coordinate through the `-shm` file, mapped into the memory of every process, which holds the index of frames and the marks of the readers, and through locks on single bytes of it. A process that dies holding a lock releases it, because the operating system drops its locks. Part 5 writes this index, and the Two Processes screen shares a file with `sqlite3`.

The same machinery gives SQLite a **busy timeout**: instead of failing at once with `database is locked`, a connection can wait a few milliseconds and try again. Most programs set one. It solves the wait for another writer, not the old snapshot, which the previous reading handled with `BEGIN IMMEDIATE`.

## The rollback journal

The pocket database has two modes, no log and WAL. SQLite's default is a third, the rollback journal, which the reading on the disk described: old pages copied aside, the database written in place, the journal deleted to commit. It works on file systems that cannot share memory between processes, such as network drives, and keeps the database in one file between transactions. WAL is faster for most programs, which is why the lab uses it.

## Rows larger than a page

Here a row must fit in a page, and the pieces refuse one that does not. SQLite keeps the start of a large row in the cell and the rest in **overflow pages**, a chain in which each page begins with the number of the next, in 4 bytes, and the last one has 0. That leaves 4,092 bytes of data in each. That is how a text of a megabyte fits in a database of 4 KB pages.

In a table, a record of up to 4,061 bytes stays whole in the cell, and that is the limit this course adopts (in an index, 1,002). Above it, SQLite chooses how much to leave in the cell so that the pages of the chain come out full: 489 + (P − 489) mod 4,092, for a record of P bytes, and only 489 when that sum goes past 4,061. A record of 10,000 bytes leaves 1,816 in the cell and 8,184 in two full pages.

```figure overflow-chain
A row growing until it leaves the leaf: the start stays in the cell, and the rest goes to a chain of pages.
```

The price shows when reading. Looking up that row of 10,000 bytes reads three pages where one would do, and a column declared after the large text is reached only by going through the whole chain. A small column declared before it comes out of the cell without touching any overflow page.

## Keeping the file tidy

A delete frees space inside the pages, not in the file. The pocket database takes a leaf out of the tree only when it becomes empty. With 20,000 rows and 19 of every 20 removed, almost every leaf is left with one row and none goes away: 1,000 rows are still in 952 leaves, and every scan reads them all. SQLite moves cells between neighbours when a page gets too empty, and the same delete leaves the table with 31 pages.

```figure vacuum-before-after
A file of 20,000 rows, after removing 19 of every 20 and after `VACUUM`: each square is a page.
```

The other 925 go to the free list, and the file stays at 3.9 MB. That helps if you are going to insert again, because free pages are used first. To get the space back you run `VACUUM`, which writes every table and index to a temporary file, in full leaves, and copies the result over the original. The price is writing everything again, with no other connection writing and up to twice the size of the file free on disk. `auto_vacuum` gives the free pages back at each commit, without packing the leaves any better.

## The rest of SQL

The SQL of part 3 is a small subset. Real SQL adds outer joins, subqueries, `HAVING`, `DISTINCT`, window functions, constraints such as `UNIQUE` and foreign keys, and hundreds of functions. The planner of a real engine estimates costs with statistics from `ANALYZE`, walks indexes backwards for `DESC`, and uses indexes on several columns.

It also chooses the order of the joins, and that is the hard part: ten tables can be joined in 3.6 million orders, one for each permutation. Comparing them all would take longer than many queries. SQLite builds the order one table at a time and keeps only the best partial paths, 12 or 18 in a query of three tables or more, so it may miss the best order.

## Types

Part 5 gives the pocket database SQLite's types: affinity from the declared type, the conversions on the way in and before a comparison, and `STRICT` as an option of each table. What it still leaves out is in the reading of that part: blob values, the difference between 3 and 3.0, `typeof()` and `CAST`, and collations other than the byte order.

## Where to read more

The SQL course shows the same ideas from the PostgreSQL side: the planner in chapter 15, transactions and isolation in 18, MVCC in 19, locks in 20, and storage, with its own WAL and its version of overflow pages, TOAST, in 22. SQLite's own documentation is short and exact: the pages on the file format, on WAL and on atomic commit describe, byte by byte, the files you just built.
