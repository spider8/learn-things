## All or nothing

Moving 30 dollars from Ana's account to Bia's takes two changes: take 30 from one row and put 30 in the other. Between the two there is a moment when the money is nowhere. If the program crashes there, the 30 vanish, and nothing in the two rows says that anything is missing.

A **transaction** is a group of statements that the database treats as a single change: either all of them count or none does. It starts at `BEGIN` and ends in one of two ways. `COMMIT` confirms the group, and from then on the database promises not to lose it. `ROLLBACK` gives it up and leaves everything as it was before the `BEGIN`. A crash halfway has the effect of a `ROLLBACK`. A statement outside a `BEGIN` is a transaction of one statement, which is why an `UPDATE` that changes a thousand rows is never left half done either.

```figure transaction-states
A transfer step by step, with a crash wherever you like: without a transaction money vanishes halfway, with one there is only before and after.
```

The state in the middle always exists, because the program changes one row at a time. What the database promises is that nobody sees it: not another connection while the transaction runs, and not whoever opens the file after a crash.

## Four letters

The promises of a transaction are known by an acronym, **ACID**:

- **Atomicity**: the statements of the group all count, or none does.
- **Consistency**: starting from a state that obeys the rules, it arrives at another that does.
- **Isolation**: transactions that run at the same time do not get in each other's way. There are several levels, and each one says what it still lets through.
- **Durability**: a confirmed transaction survives a crash.

Three of the letters are the database's job, and part 4 builds the pieces of each one. The log and recovery deliver atomicity and durability. Snapshots and the rule of one writer at a time deliver isolation.

Consistency is mostly up to your program. The database checks the rules you declared, such as a `NOT NULL`, but it does not know that the accounts have to keep the same sum. If the program takes 30 from Ana and gives 20 to Bia, the database confirms the whole mistake and never loses it.

## What goes wrong with two at once

Two connections add to the same balance, which is 100. A reads 100 and works out 110. B reads 100 and works out 120. A writes 110, B writes 120, and A's addition is gone: the right answer was 130. This is called a **lost update**, and no statement fails. The problem is B's sum, done over a read that had gone stale.

With each connection inside a `BEGIN`, the ending changes. In WAL mode, SQLite sees that B read before A's commit and refuses B's `UPDATE` with `database is locked`. Repeating the statement gives the same error, because B's read is still stale. B needs a `ROLLBACK` and a fresh start: then it reads 110 and writes 130.

```figure lost-update
Two additions to one balance: with no transaction one vanishes silently; with `BEGIN` the second is refused; with `BEGIN IMMEDIATE` it is refused before reading, and trying again is enough.
```

`BEGIN IMMEDIATE` takes the turn to write right at the start, before reading. The second connection hears that the database is busy at the `BEGIN` itself, waits for the first to finish and then reads the new value. It is the right form for a transaction that reads a value, does a sum in the program and writes the result. When the sum fits in the statement, as in `UPDATE account SET balance = balance + 10`, not even that is needed, because reading and writing are already a single transaction.

## What a transaction costs

`COMMIT` can only answer once the change has reached a place that survives a crash, and waiting for the disk is the expensive part. The table has the rows per second SQLite inserted on a Mac with an SSD, really waiting for the disk at every commit, in the two modes the next reading explains:

| mode | one row per transaction | a thousand rows per transaction |
|---|---|---|
| journal | 84 | 80,647 |
| WAL | 264 | 222,209 |

These come from a single run and are good as orders of magnitude. Inserting a row takes nearly the same work in both columns. What changes is the number of waits: a thousand rows in one transaction wait for one commit instead of a thousand. That is why a large load goes inside a `BEGIN`. A long transaction has its price too: while it is open nobody else writes, and a crash loses the whole group.

## The commit point

A transaction changes several pages, and the disk writes them one at a time. For the group to start counting all at once, the database needs a single fact on the disk that separates "did not happen" from "happened". Before it, a crash undoes everything; after it, a crash undoes nothing. That fact is the **commit point**. What comes before is preparation, which can be thrown away, and what comes after is tidying up, which can be done again.

Choosing that fact is most of the work in this part of the course. The next reading tells what a disk really guarantees, which is less than it seems, and shows the two commit points SQLite uses: deleting a file, or finishing a log.
