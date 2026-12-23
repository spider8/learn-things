## Two connections, one file

Until part 4, the lab had a single connection, and there was nobody to wait for. A database is rarely used that way: a web server answers several requests at once, and each one opens its own connection to the same file. The question is what each one sees while the others are changing it.

The rule SQLite follows in WAL mode is short: any number of readers, one writer, and nobody waits for anybody to read. A reader that begins sees the database as of the last commit at that moment, and keeps seeing exactly that until it ends, however many commits happen in the meantime. This is called **snapshot isolation**.

## A snapshot is a number

Because the log never overwrites, every version of every page committed since the last restart is still there, in order. A snapshot needs only to remember where the log ended when it began: its **mark**. To read a page, it looks for the newest frame of that page up to its mark; if there is none, the page comes from the database file.

```figure snapshot-reads
Reader A, with mark 2, finds page 2 in frame 1 and page 7 in the database file. Reader B, with mark 4, finds page 2 in frame 3 and page 7 in frame 4.
```

The two readers share the same file and the same index of frames. What separates their views is a single number each, which is why a snapshot is so cheap to take. The Pocket Database shows it. Run `PRAGMA journal_mode = WAL`, and the choice between connections A and B appears beside the command field. With a `BEGIN` on connection A and an `INSERT` on connection B, A's `SELECT` keeps the old count until its `COMMIT`. The lab takes the snapshot at the `BEGIN`; SQLite waits for the first read after it, so an `INSERT` between A's `BEGIN` and A's first `SELECT` is seen there and not here.

## Why the checkpoint waits

A reader that does not find a page in its part of the log reads it from the database file. That is only correct if the database file does not hold a version of the page newer than the reader's mark. A checkpoint that copied frame 4 into the database file would change page 7 under reader A, who must see the version before it.

So a checkpoint copies only up to the oldest mark among the open readers, and starts the log over only when nobody is reading it. A reader that stays open for a long time holds the log back: it grows, and each read searches a longer index. SQLite has the same behaviour and the same advice: keep read transactions short.

## Busy

Two writers at the same time would each build new pages from a view the other is changing, and the last commit would silently erase the first. So there is one writer at a time, and a second one gets `database is locked`, SQLite's `SQLITE_BUSY`.

There is a subtler case. Reader A began at mark 2, someone committed frames 3 and 4, and now A wants to write. Nobody else is writing, but A's view is old: if it wrote now, its new pages would be built from versions that are no longer the newest. SQLite refuses this too, with the same error (`SQLITE_BUSY_SNAPSHOT` in detail). The only way forward is to end the transaction and start again from a fresh snapshot. In the Pocket Database, a connection that gets busy inside `BEGIN` keeps its transaction open for reading; `ROLLBACK` ends it, and the next statement starts from the newest commit.

## What the pieces do not do

All connections here live in one program, so the list of readers and the writer can be plain fields of the `Wal`. SQLite's connections are usually separate processes, and they share this state through a small file mapped into memory, the `-shm`, with locks on bytes of it instead of fields. The rules are the same, and part 5 builds the plumbing: the `-shm` in SQLite's format, shared with a real `sqlite3` in another process.

PostgreSQL gives every transaction a snapshot too, but keeps old versions of rows in the table itself instead of old versions of pages in a log, and lets several writers work at once, checking for conflicts row by row. The SQL course shows it in chapters 18 and 19.
