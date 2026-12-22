## What a write means

When a program calls `write`, the bytes do not go to the disk. They go to the operating system's cache, a copy in memory that the system writes out later, when it chooses, in the order it chooses. Below it, the disk has a cache of its own that does the same. For the program, the write has returned and looks done. For the disk, nothing has happened yet.

The only way to know that bytes are really on the disk is to ask and wait: `fsync` in Unix. On a Mac, `fsync` only hands the bytes to the drive, which may still hold them in its own cache; `F_FULLFSYNC` waits for the drive too, and SQLite uses it when `PRAGMA fullfsync` is on. In this course, a sync returns when everything written to that file before it has reached storage that survives a power cut. It says nothing about order between two syncs: if a program writes page 7 and then page 3 and the power goes out before the sync, the disk may hold the new page 3 and the old page 7.

Each piece of part 4 counts its syncs, and the Power Failure screen of the lab is built on this rule. It records every write and every sync of a run, cuts the power after any of them, and offers three outcomes:

```figure power-cut-outcomes
Pages 2, 7 and 3 written, with a sync after page 2, and what the disk has of them when the power goes out: all new, 7 and 3 old, or page 3 half new and half old.
```

## A page cut in half

A disk writes in sectors, 512 or 4096 bytes, and a sector is usually written whole or not at all. A database page may span several sectors, and the power may go out between them. The result is a **torn page**: the first half new, the second half old, and nothing inside the page to say so.

Parts 1 and 2 write pages in place, and a torn page there is a page of a B-tree with cells that point past what was written. Nothing can repair it, because the old version is gone. This is the case the checksums of the log are for: a frame torn in half fails its checksum, and recovery stops before it.

## The rollback journal

SQLite's default mode protects a transaction by keeping the **old** version of each page. Before changing a page of the database, it copies the page as it was into a `-journal` file. Then:

1. sync the journal: the old versions are safe;
2. write the new pages into the database file;
3. sync the database;
4. delete the journal: this is the commit.

A crash before step 4 leaves a journal behind, and the next program to open the file copies the old pages back. A crash after it leaves a database that is new and whole. The price is at least two syncs per transaction, and every page written twice.

## The log instead

WAL mode keeps the **new** version instead. A commit appends a frame per changed page to the `-wal` file and syncs once; the database file is not touched. Readers look for each page in the log first. Later, a checkpoint copies the newest versions back into the database file, syncs it, and lets the log start over.

```figure commit-order
Rollback puts the old copy in the journal, writes and syncs the database, and commits by deleting the journal; WAL commits at the sync of the log, and the database only changes later.
```

The commit is one sync, at the end of the log. That is SQLite with `PRAGMA synchronous = FULL`; with `NORMAL`, which the `sqlite3` that comes with macOS uses in WAL mode, a commit does not sync at all, and a power cut can take the last commits with it, still each one whole or gone. The pocket database always syncs. Either way, a crash can only leave a log that ends in the middle of a transaction. Recovery reads frames up to the last commit whose checksums all match and ignores the rest. Nothing is ever written in place before it is safe somewhere else.

## What the Power Failure screen shows

The same three scripts run in both modes: three transfers between accounts on different pages, fifty inserts into a table with an index, and a transfer and an insert followed by a checkpoint and one more transfer. After each cut, the database is opened again with the pieces in use and judged in three ways: the B-trees must be well formed, the index must have exactly as many entries as the table has rows, and the rows must be either the state after the last confirmed transaction or the state after the one in flight, never a mixture.

With the log off, some cut points fail. A transfer that wrote the debit's page but not the credit's leaves money missing; a split that wrote the new child but not the parent loses rows; a table and its index disagree. With WAL, every cut point of every script passes, in all three outcomes, and that is the last challenge of the course: to pass it with your own log, recovery and checkpoint.

The disk in the lab is a model, not a real one. Real disks have lied about syncs, and real file systems reorder metadata. SQLite's documentation lists the assumptions it makes about storage, and the model follows them: a sync tells the truth, and only the last write before the cut can be torn.
