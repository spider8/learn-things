# Database from scratch: two processes on the same file

Part 4 left the connections in a single program, sharing a `Wal` object. This document takes the
database to where real SQLite lives: separate processes that share only the files. It is checkpoint
19, the first piece of part 5 (*Closer to SQLite*), and the Two Processes screen of the lab. The
general spec of the course is [database-from-scratch.md](database-from-scratch.md).

Sources: [walformat.html](https://www.sqlite.org/walformat.html) (the `-shm` format),
[wal.html](https://www.sqlite.org/wal.html), [fileformat2.html §4](https://www.sqlite.org/fileformat2.html#the_write_ahead_log)
and SQLite's `wal.c` for the order of operations. Everything was checked against the macOS
`/usr/bin/sqlite3` 3.54, reading the `-shm` and the locks it leaves.

## What comes in

**The `-shm` in SQLite's format.** Little-endian (the machine's order), in 32,768-byte blocks:

- bytes 0–47 and 48–95: the `WalIndexHdr` twice (version 3007000, change counter, written,
  big-endian, page size, frames, pages, the checksum of the last frame, the salts copied from the
  `-wal` as bytes, and the checksum of bytes 0–39). The writer writes copy 2 and then copy 1; the
  reader only accepts identical copies with the right checksum.
- bytes 96–135: `WalCkptInfo` (backfill, the five marks, the lock bytes, backfill attempted).
- the list of pages of each frame (block 0 from byte 136, with 4,062 frames; the others with 4,096)
  and the hash table of 8,192 slots of 2 bytes at byte 16,384, hash `(page × 383) & 8191`, linear
  probing, value = position in the block starting at 1.

**The locks.** POSIX locks (`fcntl`, `F_SETLK`, never `F_SETLKW`) on the bytes of the `-shm`: WRITE
120, CKPT 121, RECOVER 122, READ 0–4 at 123–127, DMS 128. On the database file, the SHARED lock over
the range starting at 0x40000002 (through the PENDING byte dance), which stops the last one to close
from deleting the `-wal` and the `-shm` from under the other.

**The protocol**, in the order of `wal.c`:

- `walTryBeginRead`: mark 0 when the backfill has caught up with the log; otherwise the highest mark
  ≤ frames, raise a free mark with its exclusive lock, the shared lock, and check mark and header
  again.
- `walBeginWriteTransaction`: exclusive WRITE and the header equal to the snapshot's, otherwise busy
  (the `SQLITE_BUSY_SNAPSHOT`).
- `walRestartLog`: the writer that read with mark 0, with backfill > 0 and marks 1–4 free, restarts
  the log with new salts (`salt1 + 1`, new `salt2`) and zeroes the marks.
- passive `walCheckpoint`: the limit is the lowest mark held by someone (exclusive lock fails), mark
  0 exclusive to write to the database, the sync, the backfill.
- `walIndexRecover`: with exclusive WRITE, CKPT and RECOVER, rebuilds the index from the `-wal`.
- The DMS dance: the first to open zeroes the `-shm`.

## Decisions

1. **The student's piece is the shared index, not the whole protocol.** The five pieces (`shmAppend`,
   `shmFind`, `shmWriteHeader`, `shmReadHeader`, `shmBeginRead`) are what really changes compared to
   part 4: the `-shm` format and the read mark. The writer, the checkpoint, the log restart and
   recovery come ready in `processes.ts` and are explained in the reading. Five pieces is the size of
   the other checkpoints.
2. **The other process is always `/usr/bin/sqlite3`.** POSIX locks belong to the process: two
   connections in the same process never block each other, and closing any descriptor releases all of
   them. Opening the same file with `import SQLite3` inside the app would break both. `sqlite3` runs
   as a subprocess with `stdin` and `stdout` on pipes, and each command ends with `.print` of a
   marker, which gives the order without measuring time.
3. **The `-shm` is real shared memory.** `SharedFiles` maps each block with `mmap` and hands it to
   JavaScript as a `Uint8Array` without copying. The byte `sqlite3` writes is the byte the piece
   reads.
4. **Nothing waits.** Both sides run without busy timeout (`.timeout 0` in `sqlite3`, `F_SETLK` in
   the app). Every rejection is an immediate error, and the tests never depend on the clock.
5. **The lab's database is born from our engine.** Apple's `sqlite3` creates files with 12 reserved
   bytes per page; the course's engine does not handle that. The script builds the database in memory
   with our engine, writes the file and only then opens the two processes.
6. **Going back a step is starting over.** A run is a new temporary folder; going back repeats the
   previous steps from zero. The same steps always give the same outputs, locks, marks and frames:
   the engine's salts come from a fixed seed, and the random salts `sqlite3` puts in the `-wal` do
   not change anything the screen or the tests compare.
7. **`Database` got hooks, not a copy.** `begin`, `writeLock`, `commit`, `rollback` and `pragma` went
   from `private` to `protected` in `commands.ts`, and `ProcessDatabase` overrides them. SQL
   execution stays in a single place.
8. **The part 5 folder is `closer`** (`Resources/database/<language>/closer`), with
   `DatabasePart.closer`. The part's solution comes from `DatabaseSources.solutions(_:)`, which cuts
   from the first checkpoint marker: another part 5 piece living in another file only adds its file
   there.

## Open questions, with the recommendation followed

- **Does the student also write the checkpoint between processes?** Recommendation: not in this
  checkpoint. The limit calculation is the same as part 4's `checkpointLimit`, just made of locks;
  the reading describes it and the screen shows the checkpoint stopping at the mark. If part 5 grows,
  it is the candidate for the next checkpoint.
- **Show busy timeout?** Recommendation: no. Waiting measures time, and the screen and the tests
  would be subject to the clock. The reading says busy timeout is a loop around the same attempts.
- **A third process (two `sqlite3`s)?** Recommendation: no. What the student writes runs on one of the
  sides; two `sqlite3`s between themselves do not show their piece.
- **`-shm` with more than one block in the lab?** Recommendation: only in the piece tests
  (`Frame 4063 starts block 1`, `shmFind looks in the newer block first`). A script with 4,063 frames
  cannot be read on a screen.
- **`FULL`, `RESTART`, `TRUNCATE` checkpoints?** Recommendation: only the passive one. The others wait
  for readers.

## The Two Processes screen

Route `processes` (`-route database/processes`), in the Lab section of the sidebar. Three scripts
(`-scenario readers|writers|restart`, `-step <n>` to open with n steps already run):

- **A reader that does not wait**: this database reads with an open transaction while `sqlite3`
  writes; `sqlite3`'s checkpoint stops at its mark (`0|2|1`) and goes to the end after the `COMMIT`.
- **One writer at a time**: the WRITE lock rejects `sqlite3` while this database writes, and this
  database while `sqlite3` is in a `BEGIN IMMEDIATE`.
- **The log starts over**: a writer with a stale snapshot is rejected; after a full checkpoint, this
  database restarts the `-wal` with new salts and `sqlite3` reads its frames.

Each script ends with `PRAGMA integrity_check` in `sqlite3`. On the left, the steps with what each one
printed and a note; below, a free command in either of the processes. On the right, the nine locks
with who holds each one, the two copies of the header, the backfill and the marks, and the frames of
the `-wal`. The My pieces picker swaps the student's pieces into the engine, as on the other screens.

## How it is checked

- `node tools/database/check.mjs closer/shm` (and `--lang pt`): the solution passes all 16 tests and
  the starter code fails all of them on expectation.
- `node tools/database/wrong.mjs`: 20 wrong answers for checkpoint 19, all caught in both languages.
- `Tests/DatabaseCoreTests/ProcessTests.swift`, against the real `sqlite3`: each script prints what
  it says in both languages, with the `-shm` header valid after each step; the read mark holds the
  checkpoint; the WRITE lock is seen by the other side; the log restarts with new salts; the scripts
  run the same with the solutions as student pieces; and the starter code does not corrupt the file.

## What is left out

Waiting on locks (busy timeout, `F_SETLKW`, Apple's `SQLITE_ENABLE_SETLK_TIMEOUT`), checkpoints that
wait, exclusive locking mode (`locking_mode=EXCLUSIVE`, without `-shm`), the `-shm` on a big-endian
machine and recovery started by `sqlite3` (only the lab's engine starts it).
