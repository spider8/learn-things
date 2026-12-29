## What a write means

When a program calls `write`, the bytes do not go to the disk. They go to the operating system's cache, a copy in memory that the system writes out later, when it chooses, in the order it chooses. Below it, the disk has a cache of its own that does the same. For the program, the write has returned and looks done. For the disk, nothing has happened yet.

The only way to know that bytes are really on the disk is to ask and wait: `fsync` in Unix. On a Mac, `fsync` only hands the bytes to the drive, which may still hold them in its own cache. `F_FULLFSYNC` waits for the drive too, and SQLite uses it when `PRAGMA fullfsync` is on. The `sqlite3` in macOS comes with it off for commits and on for checkpoints (`checkpoint_fullfsync`).

```figure write-path
Three pages going down from the program to the disk: each call takes them to one level, and the cut erases what has not reached the last.
```

The three calls have very different costs. On a Mac with an SSD, writing a page of 4 KB took 1 µs with `write`, 31 µs with an `fsync` after it and 3.8 ms with an `F_FULLFSYNC`, almost four thousand times between looking written and being written. That wait is what limits the commits of a database. At 3.8 ms per sync, about 263 syncs fit in a second, and that is close to what WAL reaches in the table of the previous reading, with one sync per commit.

In this course, a sync returns when everything written to that file before it has reached storage that survives a power cut. It says nothing about order between two syncs: if a program writes page 7 and then page 3 and the power goes out before the sync, the disk may hold the new page 3 and the old page 7.

Each piece of part 4 counts its syncs, and the Power Failure screen of the lab is built on this rule. It records every write and every sync of a run, cuts the power after any of them, and offers three outcomes:

```figure power-cut-outcomes
Pages 2, 7 and 3 written, with a sync after page 2, and what the disk has of them when the power goes out: all new, 7 and 3 old, or page 3 half new and half old.
```

## A page cut in half

A disk writes in sectors, 512 or 4096 bytes. Many disks write a sector whole or not at all, but SQLite does not count on it. It assumes that a sector may be left half written, with the written part continuous from one of the ends, and trusts a whole sector only when the system says it guarantees one. A database page may span several sectors, and the power may also go out between one and the next. The result is a **torn page**: the first half new, the second half old, and nothing inside the page to say so.

Parts 1 and 2 write pages in place, and a torn page there is a page of a B-tree with cells that point past what was written. Nothing can repair it, because the old version is gone. This is the case the checksums of the log are for: a frame torn in half fails its checksum, and recovery stops before it.

## Never over the only copy

If a write can stop halfway, writing over the only good copy of a page is a bet that the power will not go out. SQLite's two modes follow the same rule: before touching the only good copy, make sure there is another in a safe place, with a sync.

They choose different copies. The rollback journal sets aside the **old** version, and after a crash recovery **undoes** the change. WAL sets aside the **new** version, and recovery **redoes** it. The commit point of each one follows from that. In the journal, it is the moment the old copy stops existing; in the log, it is the moment the new one is whole on the disk.

## The rollback journal

Before changing a page of the database, SQLite's default mode copies the page as it was into a `-journal` file. Then:

1. sync the journal: the old versions are safe;
2. write in the header of the journal how many pages it has, and sync again;
3. write the new pages into the database file;
4. sync the database;
5. delete the journal: this is the commit.

Step 2 exists because the header can only say "there are two pages here" once they are safe. If it reached the disk before them, recovery would copy garbage into the database. That makes three syncs per transaction, with each page written twice. In the table of the previous reading, that is why the journal does a third of the commits of WAL.

A crash before step 5 leaves a journal behind, and the next program to open the file copies the old pages back. That holds even between steps 4 and 5, with the new database already whole on the disk: while the journal exists, the transaction has not happened.

A crash right after step 5 has a catch. Deleting a file is a change to the directory, and `synchronous = FULL`, the default, does not wait for it to reach the disk. The journal may come back and undo the last transaction. The database is still sound, but a commit that had been answered is lost. The level `EXTRA` syncs the directory too and closes that gap.

## The log instead

WAL mode keeps the **new** version instead. A commit appends a frame per changed page to the `-wal` file and syncs once; the database file is not touched. Readers look for each page in the log first.

Later, a checkpoint copies the newest versions back into the database file, and there the rule of the good copy calls for an order: sync the log, copy the pages, sync the database, and only then may the log start over. Copying before the sync of the log could leave in the database half of a transaction the log does not have whole. Starting the log over before the sync of the database would erase the only good copy of the pages still on their way.

```figure crash-points
The same transfer in both modes, with a crash at every step: before the commit everything goes back, after it everything stays.
```

The commit is one sync, at the end of the log. That is SQLite with `PRAGMA synchronous = FULL`; with `NORMAL`, which the `sqlite3` that comes with macOS uses in WAL mode, a commit does not sync at all, and a power cut can take the last commits with it, still each one whole or gone. The pocket database always syncs. Either way, a crash can only leave a log that ends in the middle of a transaction. Recovery reads frames up to the last commit whose checksums all match and ignores the rest. Nothing is ever written in place before it is safe somewhere else.

## What the Power Failure screen shows

The same three scripts run in both modes: three transfers between accounts on different pages, fifty inserts into a table with an index, and a transfer and an insert followed by a checkpoint and one more transfer. After each cut, the database is opened again with the pieces in use and judged in three ways: the B-trees must be well formed, the index must have exactly as many entries as the table has rows, and the rows must be either the state after the last confirmed transaction or the state after the one in flight, never a mixture.

With the log off, some cut points fail. A transfer that wrote the debit's page but not the credit's leaves money missing; a split that wrote the new child but not the parent loses rows; a table and its index disagree. With WAL, every cut point of every script passes, in all three outcomes, and that is the last challenge of the course: to pass it with your own log, recovery and checkpoint.

The disk in the lab is a model, not a real one. Real disks have lied about syncs, and real file systems reorder metadata. Of what SQLite assumes about storage, the model follows the main part: a sync tells the truth, and what went through one is not lost. In the rest it is simpler than a disk. Of what had not been synced at the cut, everything arrives, nothing does, or everything arrives with the last write half done. A real disk can end up with any combination.
