## What processes can share

In part 4 the connections lived in one program, and the list of readers and the writer were fields of one `Wal` object. Two processes cannot share an object. Each has its own memory, and the operating system keeps it that way. What they can share is a file, and two things that come with files:

- **Memory mapped from a file.** `mmap` puts the bytes of a file in a process's memory. When two processes map the same file, a byte one of them writes is the byte the other reads, at once, without a `write` or a `read`. That is shared memory with a name on disk.
- **Locks on bytes of a file.** `fcntl` with `F_SETLK` locks a range of bytes, shared or exclusive, and answers at once whether it could. The lock belongs to the process, and the system drops it when the process ends, even when it crashes.

SQLite builds everything a WAL database needs between processes out of these two. The file is the `-shm`, next to the `-wal`. It is never synced and never needed after a crash: the first process to open the database again builds it anew from the `-wal`. So it can use the machine's byte order, little-endian on a Mac, and cost nothing to write.

## The -shm byte by byte

The `-shm` grows in blocks of 32,768 bytes. Each one covers 4,096 frames of the log, except block 0, which covers 4,062 because it also holds the header. Block 0 begins with what every process reads first:

```figure shm-first-bytes
The first 136 bytes of the -shm: the header twice, with the change counter, frames, pages, checksums and salts; then backfill, the five read marks and nine lock bytes. The gray ones hold the format version, two flags and the page size; the course's pieces do not use the dashed ones.
```

After that, every block is an index of its frames: the page number of each frame, in order, and a hash table of 8,192 two-byte slots that goes from a page to its positions in the list. A reader looking for page 7 hashes it, `(7 × 383) & 8191`, walks the slots from there to the first empty one, and keeps the newest frame whose list entry says 7. Two array lookups, where part 4's `walFind` walked a map built in memory.

```figure shm-hash-probe
Finding page 7 in the -shm: the sum gives the slot, the next ones hold the repeats, and the first empty one ends the search.
```

In a log where frames 1 to 4 hold pages 7, 2, 7 and 7,814, the hash of page 7 gives slot 2,681. Frame 3, with the same page, finds that slot taken and moves to 2,682. Page 7,814 hashes to exactly 2,682 and ends up in 2,683. Whoever looks for page 7 goes through all three, and only the list says that the third belongs to another page.

## A header nobody locks

Every transaction begins by reading the header, to learn how far the log goes. If that took a lock, every reader would wait for every other. So nobody locks it. The writer writes copy 2 first, then copy 1. A reader reads copy 1, then copy 2, and accepts them only if they are equal and the checksum of the first 40 bytes is right. A reader that caught the writer in the middle sees two different copies, and reads again.

```figure header-two-copies
The reader checks two copies the writer fills in the opposite order: if it caught the writer halfway, they differ.
```

This assumes that the other processes see the writes in the order they were made. An ARM processor, like the ones in Macs, does not promise that: two writes to different addresses may appear swapped to another core. What imposes the order is a **memory barrier**, an instruction that makes everything written before it appear before whatever comes after. SQLite uses one between the two copies, when writing and when reading.

The lab's engine puts its own around your pieces: before `shmWriteHeader` and after `shmReadHeader`. The copies are already protected by the checksum. The danger is in the rest of the index: without the barrier, a reader could see the new header before the entries it announces, not find the page in the log, and read from the database file a version that has already changed.

The salts in the header are copied byte for byte from the `-wal` header, so they stay big-endian in a little-endian file. That is the only place where the two byte orders meet, and a test in this part puts the 96 bytes of a real `sqlite3` `-shm` through your `shmReadHeader`.

## Read marks

A snapshot in part 4 was one number, the frame where the log ended when it began. Between processes the number must be somewhere the checkpoint can see, and the checkpoint must know whether anyone still uses it. That is a **read mark**: one of five numbers in the `-shm`, each with its own lock byte. A reader holds the lock of its mark shared until it ends.

There are only five, so readers share them. A reader that needs frame 9 takes a mark that already says 9 if there is one; otherwise it moves a mark nobody holds up to 9, which needs that mark's lock exclusive for an instant; and when every mark is held at other values, it settles for the largest one that is not past 9.

The mark does not say how far the reader reads. The header does: with 9 committed frames, it looks for pages in frames 1 to 9, whatever its mark is, and sees every commit that had already finished. The mark is a message to the checkpoint, which may not copy past it. A reader with its snapshot at 9 and its mark at 7 reads all nine frames, and what it costs is the checkpoint stopping at 7 instead of 9: two frames wait in the log until it leaves. To check it, six `sqlite3` processes opened one read each, one after every commit. The first four held the marks at 3, 4, 5 and 6. The fifth and the sixth arrived with the log at 7 and at 8, got mark 6, and counted five and six rows, every one that had been committed.

Mark 0 is special: it means the reader needs nothing from the log, because the checkpoint copied all of it.

## What the checkpoint waits for

The checkpoint looks at marks 1 to 4. For each one, it tries the mark's lock exclusive. If that works, nobody reads with the mark, and it can set it aside. If it fails, someone does, and the checkpoint copies no further than that mark. This is part 4's `checkpointLimit`, made of locks.

```figure read-marks
Five marks for every reader: share one that fits, raise one nobody holds, and the checkpoint stops at the lowest one held.
```

To write into the database file it also takes mark 0's lock exclusive, because a reader with mark 0 reads only the database file. Then it copies, syncs, and writes the new backfill at byte 96.

The log starts over in the writer, not in the checkpoint. When everything was copied and the writer can lock marks 1 to 4 exclusive (nobody reads the log), its next commit writes frame 1 again, with new salts, and the old frames no longer count: their salts are not the ones in the header.

## Nine lock bytes

| byte | name | held |
|---|---|---|
| 120 | WRITE | exclusive by the one writer |
| 121 | CKPT | exclusive by the one checkpoint |
| 122 | RECOVER | exclusive while the index is rebuilt from the `-wal` |
| 123-127 | READ 0-4 | shared by the readers of each mark, exclusive for an instant to move one |
| 128 | DMS | shared by every process that has the database open |

The last one is the **dead man's switch**. A process that opens the database tries it exclusive. If that works, nobody else has the database open, so the `-shm` may be left over from a crash: it truncates it, and the next reader rebuilds the index from the `-wal`. Then it holds the byte shared for as long as it is open.

In these nine bytes the lock matters, and the content does not. The format even keeps a number in bytes 128 to 131, the frame up to which the last checkpoint tried to copy, and the lock on byte 128 lives alongside it.

The database file has locks of its own. Every connection holds a shared lock on a range of it, at byte 1,073,741,826 and after, far past any data. The last process to close the database tries an exclusive lock there; if it gets one, it checkpoints and deletes the `-wal` and the `-shm`. The lab holds its shared lock for as long as the screen is open, so `sqlite3` never takes the files from under it.

## Busy, between processes

Every lock here is tried, never waited for. A second writer fails to lock byte 120 and gets `database is locked`. A writer whose snapshot is old gets the WRITE lock, sees that the header changed since it began reading, lets go, and gets the same error. A busy timeout in SQLite is a loop around the first of these attempts, with a short sleep in between; the old snapshot is refused at once, with or without it. The lab sets no timeout on either side, so every attempt answers at once and the screen shows each refusal as it happens.

## And without WAL?

In SQLite's default mode there is no `-shm`. The connections agree only through locks on the database file, and each one goes through up to five states:

| state | what the connection does | who else may be in the file |
|---|---|---|
| UNLOCKED | nothing | anyone |
| SHARED | reads | other readers and whoever is preparing a write |
| RESERVED | prepares a write, in memory | readers, new ones included |
| PENDING | waits for the readers to leave | only the readers already there |
| EXCLUSIVE | writes into the database file | nobody |

An `UPDATE` takes RESERVED, and the readers go on. `COMMIT` has to write over the pages they are reading, so it asks for EXCLUSIVE. While there is a reader, it answers `database is locked` and stays in PENDING, which lets no new reader in. Without that state, one reader would come in for each one that leaves, and the writer would wait forever.

```figure lock-ladder
Three connections in journal mode: B prepares the write while A reads, its `COMMIT` waits for A to leave, and C, which arrives later, stays out.
```

That is the difference between the two modes. The journal confirms by writing in place, where someone is reading, and readers and writer exclude each other. WAL confirms at the end of the log, where nobody reads yet, and both go on at the same time.

## The other process is sqlite3

The Two Processes screen opens one database file twice. One process is the app, running this course's engine with the `-shm` mapped from the real file and POSIX locks on its bytes. The other is `/usr/bin/sqlite3`, the one in macOS. They agree on nothing in advance except SQLite's format: the engine reads frames `sqlite3` wrote, `sqlite3` reads frames the engine wrote, a checkpoint by one stops at the other's read mark, and `PRAGMA integrity_check` says `ok` at the end of every scenario.

After an `ALTER TABLE` by this database, the first `SELECT *` in `sqlite3` still comes out with the old columns, and the second one has the new column. Two `sqlite3` processes do the same: it prepares the statement with the schema it has in memory, and only when it runs it does it see that the schema cookie changed and read the schema again.

Your pieces from this checkpoint can take part. With My pieces on, the engine finds pages, writes the header and takes read marks with your code, against a real SQLite on the other side.

## What is still left out

The lab never waits: no busy timeout, no blocking locks. SQLite on macOS can also wait in the kernel for a lock, which this course does not use. Recovery of the index runs, but only the lab's own engine starts it. Checkpoints are only the passive kind; `FULL`, `RESTART` and `TRUNCATE` wait for readers, and the course has no waiting. A log past 4,062 frames works in the pieces and the tests, but the lab's scenarios stay in block 0.
