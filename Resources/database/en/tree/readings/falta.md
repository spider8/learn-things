## Two promises kept, two left

The first reading listed four promises. The eight pieces keep two of them: the data lives in a file that any program reading the format understands, and finding a row does not mean reading all of them. The other two, a change that happens whole or not at all and two programs sharing the database safely, need machinery this course does not build. This reading says what that machinery is and what else separates the pocket database from SQLite.

## Transactions and the power going out

At the end of each command, the pager's `flush()` writes the dirty pages one by one, straight into the file. If the power goes out in the middle, some pages are new and some are old. A parent may point to a child that was never written, or a page may hold half of a split. The file is then malformed, and nothing on it says which pages to trust.

SQLite has two ways to make a commit atomic. In the default **rollback journal**, before changing a page of the database it copies the original page into a separate `-journal` file and makes sure that copy reached the disk. Only then does it write the database. The commit is the moment the journal is deleted. If the machine stops halfway, the next program to open the file finds the journal, copies the old pages back, and the database is as it was before the transaction began.

In **WAL** mode it goes the other way round. Changed pages are appended to a `-wal` file, and the transaction counts as committed when its last frame, marked as a commit, is written to the WAL. Readers look in the WAL first for the newest version of each page. From time to time a **checkpoint** copies the pages back into the database file. A transaction cut off in the middle has no commit frame, so it is ignored.

Both depend on the disk keeping its promises about order: SQLite calls `fsync` to wait until the bytes are really on the disk before the step that relies on them.

## More than one program

A database is usually shared. In rollback mode SQLite coordinates with file locks: many readers can hold a shared lock, one writer takes a reserved lock while it prepares, and an exclusive lock while it writes the file, when nobody can read. In WAL mode readers do not block the writer and the writer does not block readers, because each reader sees the database as of the last commit it found in the WAL. There is still only one writer at a time.

The pocket database is one program with one pager in memory. There is nobody else to wait for.

## Rows larger than a page

Here a row must fit in a page, and the pieces refuse one that does not. SQLite keeps the start of a large row in the cell and the rest in **overflow pages**, a chain in which each page begins with the number of the next. That is how a text of a megabyte fits in a database of 4 KB pages. The limits of this course, a cell of up to 4,061 bytes in a table and 1,002 in an index, sit just below the point where SQLite would start using overflow pages.

## Keeping the file tidy

After many deletes, the pocket database is full of half-empty leaves and its free pages stay in the file. SQLite rebalances pages that get too empty, moving cells between neighbours. `VACUUM` rebuilds the whole file, packing every table and index and dropping the free pages, and `auto_vacuum` can give pages back to the file system as they are freed.

## The query side

The lab's console accepts a small SQL: one table at a time, equality and ranges on the key or on an indexed column. A real SQL engine parses any query into a tree, and a **planner** chooses how to run it: which index, in which order to join tables, whether to sort or to walk an index already in order. SQLite compiles the result into a program for its own virtual machine, which then calls the same kind of cursors you wrote. The planner bases its choices on estimates, and `ANALYZE` stores statistics about each index to make those estimates better.

## Types

The pocket database knows three types and stores every table as `STRICT`, so SQLite refuses the same wrong values it does. Ordinary SQLite tables are more forgiving: a column has a **type affinity**, a preference, and SQLite converts a value when it can and stores it as it came when it cannot. The text `'42'` in an `INTEGER` column becomes the number 42; the text `'abc'` stays text. Blobs, dates kept as text or numbers, and collations other than the byte order are also left out here.

## Where to read more

The SQL course covers several of these from the PostgreSQL side: transactions and isolation in chapter 18, MVCC in 19, locks in 20, the planner in 15, and storage with its WAL and its version of overflow, TOAST, in 22. The ideas are the same; the choices are different, and seeing both is the point.
