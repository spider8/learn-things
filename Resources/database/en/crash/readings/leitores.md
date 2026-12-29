## Two connections, one file

Until part 4, the lab had a single connection, and there was nobody to wait for. A database is rarely used that way: a web server answers several requests at once, and each one opens its own connection to the same file. The question is what each one sees while the others are changing it.

The rule SQLite follows in WAL mode is short: any number of readers, one writer, and nobody waits for anybody to read. A reader that begins sees the database as of the last commit at that moment, and keeps seeing exactly that until it ends, however many commits happen in the meantime. This is called **snapshot isolation**.

## A snapshot is a number

Because the log never overwrites, every version of every page committed since the last restart is still there, in order. A snapshot needs only to remember where the log ended when it began: its **mark**. To read a page, it looks for the newest frame of that page up to its mark; if there is none, the page comes from the database file. In a log with pages 2, 5, 2 and 7, a reader A with mark 2 finds page 2 in frame 1 and page 7 in the database file. A reader B with mark 4 finds page 2 in frame 3 and page 7 in frame 4.

The two readers share the same file and the same index of frames. What separates their views is a single number each, which is why a snapshot is so cheap to take. The Pocket Database shows it. Run `PRAGMA journal_mode = WAL`, and the choice between connections A and B appears beside the command field. With a `BEGIN` on connection A and an `INSERT` on connection B, A's `SELECT` keeps the old count until its `COMMIT`. The lab takes the snapshot at the `BEGIN`; SQLite waits for the first read after it, so an `INSERT` between A's `BEGIN` and A's first `SELECT` is seen there and not here.

## Why the checkpoint waits

A reader that does not find a page in its part of the log reads it from the database file. That is only correct if the database file does not hold a version of the page newer than the reader's mark. A checkpoint that copied frame 4 into the database file would change page 7 under reader A, who must see the version before it.

So a checkpoint copies only up to the oldest mark among the open readers, and starts the log over only when nobody is reading it.

```figure snapshot-timeline
Two readers with marks 2 and 4 and a checkpoint between them: each reads up to its own mark, and the copy stops at the oldest.
```

A reader that stays open for a long time holds the log back, a problem known as **checkpoint starvation**. Picture a report that opens a transaction in the morning and leaves it open for 24 hours, while the rest of the system does a thousand transactions of three pages an hour. That is 72,000 frames of 4,120 bytes, a log of 297 MB for a database that may be 1 MB, and every read searches an index of that size. The advice in SQLite's documentation is to keep read transactions short.

## Busy

Two writers at the same time would each build new pages from a view the other is changing, and the last commit would silently erase the first. So there is one writer at a time, and a second one gets `database is locked`, SQLite's `SQLITE_BUSY`.

There is a subtler case. Reader A began at mark 2, someone committed frames 3 and 4, and now A wants to write. Nobody else is writing, but A's view is old: if it wrote now, its new pages would be built from versions that are no longer the newest. SQLite refuses this too, with the same error (`SQLITE_BUSY_SNAPSHOT` in detail). The only way forward is to end the transaction and start again from a fresh snapshot. In the Pocket Database, a connection that gets busy inside `BEGIN` keeps its transaction open for reading; `ROLLBACK` ends it, and the next statement starts from the newest commit.

Waiting solves only part of this. With a **busy timeout** set, SQLite waits for the other writer to finish and tries again, as long as the transaction has not read anything yet. After the first read it refuses at once: by the time the other one finishes, this view will already be old, and time does not make a snapshot new. For a transaction that will read and then write, the way out is `BEGIN IMMEDIATE`. It takes the turn to write before reading, and the only error it can hear is the one that waiting solves.

## What a snapshot prevents, and what it does not

The problems of two transactions at once have names, and the mark solves nearly all of them. A **dirty read** sees what another transaction wrote and has not confirmed, and it does not happen here because a frame with no commit comes after every mark. A **non-repeatable read** is the same row with two values in one transaction, and a **phantom** is a row that appears when the same question is asked again. Neither happens, because the mark does not move. The lost update, from the reading on transactions, is refused by the rule of the old view, as long as the read and the write are in the same transaction.

One is left, **write skew**. Two doctors are on call, and the rule of the hospital is that at least one stays. Each one opens a transaction, counts two in their own snapshot and takes themselves off the list. The rows are different, so neither wrote over the other, and each transaction on its own respects the rule. The two together leave nobody on call.

```figure write-skew
Each transaction is right on its own and the two together break the rule; SQLite refuses the second.
```

A snapshot alone lets this through. The `REPEATABLE READ` level of PostgreSQL, which is snapshot isolation, confirms both transactions and nobody is left. SQLite refuses the second, because its rule of the old view does not ask which rows changed: any commit after the mark is enough to forbid writing. The result is always the same as some order in which the transactions ran one at a time. That is called **serializable**, the strongest level, and the price here is one writer at a time for the whole file. The `SERIALIZABLE` level of PostgreSQL gets there without that limit: it records what each transaction read and cancels one of the two at `COMMIT`.

## What the pieces do not do

All connections here live in one program, so the list of readers and the writer can be plain fields of the `Wal`. SQLite's connections are usually separate processes, and they share this state through a small file mapped into memory, the `-shm`, with locks on bytes of it instead of fields. The rules are the same, and part 5 builds the plumbing: the `-shm` in SQLite's format, shared with a real `sqlite3` in another process.

PostgreSQL works with snapshots too, but at its default level, `READ COMMITTED`, it takes a new one for every statement: two equal `SELECT`s in the same transaction may answer differently. One snapshot per transaction is `REPEATABLE READ`. It keeps old versions of rows in the table itself instead of old versions of pages in a log, and lets several writers work at once, checking for conflicts row by row. The SQL course shows it in chapters 18 and 19.
