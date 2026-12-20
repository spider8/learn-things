## Four promises, sixteen pieces

The first reading listed four promises a database makes: the data lives in a file any program can read, finding a row does not mean reading all of them, a change happens whole or not at all, and several users can share the data safely. Parts 1 and 2 kept the first two. Part 3 added a language to ask questions in, and part 4 kept the last two: the log makes every commit whole, and snapshots let readers and a writer share the file.

The file you build opens in `sqlite3`, with its log, and the plans match the ones SQLite prints for the same queries. That is a real database, in a few thousand lines. This reading says what still separates it from SQLite, and where each missing piece would go.

## More than one process

The connections of the lab live in one program and share the `Wal` object. SQLite's connections are usually different processes that share nothing but the files. They coordinate through the `-shm` file, mapped into the memory of every process, which holds the index of frames and the marks of the readers, and through locks on single bytes of it. A process that dies holding a lock releases it, because the operating system drops its locks. Part 5 writes this index, and the Two Processes screen shares a file with `sqlite3`.

The same machinery gives SQLite a **busy timeout**: instead of failing at once with `database is locked`, a connection can wait a few milliseconds and try again. Most programs set one.

## The rollback journal

The pocket database has two modes, no log and WAL. SQLite's default is a third, the rollback journal, which the reading on the disk described: old pages copied aside, the database written in place, the journal deleted to commit. It works on file systems that cannot share memory between processes, such as network drives, and keeps the database in one file between transactions. WAL is faster for most programs, which is why the lab uses it.

## Rows larger than a page

Here a row must fit in a page, and the pieces refuse one that does not. SQLite keeps the start of a large row in the cell and the rest in **overflow pages**, a chain in which each page begins with the number of the next. That is how a text of a megabyte fits in a database of 4 KB pages. The limits of this course, a cell of up to 4,061 bytes in a table and 1,002 in an index, sit just below the point where SQLite would start using overflow pages.

## Keeping the file tidy

After many deletes, the pocket database is full of half-empty leaves and its free pages stay in the file. SQLite rebalances pages that get too empty, moving cells between neighbours. `VACUUM` rebuilds the whole file, packing every table and index and dropping the free pages, and `auto_vacuum` can give pages back to the file system as they are freed.

## The rest of SQL

The SQL of part 3 is a small subset. Real SQL adds outer joins, subqueries, `HAVING`, `DISTINCT`, window functions, constraints such as `UNIQUE` and foreign keys, and hundreds of functions. The planner of a real engine estimates costs with statistics from `ANALYZE`, reorders joins, walks indexes backwards for `DESC`, and uses indexes on several columns. SQLite then compiles the plan into a program for its own virtual machine, which calls the same kind of cursors you wrote; `EXPLAIN` without `QUERY PLAN` shows that program, one instruction per line.

## Types

The pocket database knows three types and stores every table as `STRICT`, so SQLite refuses the same wrong values it does. Ordinary SQLite tables are more forgiving: a column has a **type affinity**, a preference, and SQLite converts a value when it can and stores it as it came when it cannot. The text `'42'` in an `INTEGER` column becomes the number 42; the text `'abc'` stays text. Blobs, dates kept as text or numbers, and collations other than the byte order are also left out here.

## Where to read more

The SQL course shows the same ideas from the PostgreSQL side: the planner in chapter 15, transactions and isolation in 18, MVCC in 19, locks in 20, and storage, with its own WAL and its version of overflow pages, TOAST, in 22. SQLite's own documentation is short and exact: the pages on the file format, on WAL and on atomic commit describe, byte by byte, the files you just built.
