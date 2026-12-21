## Four promises

A program can keep its data in a JSON file and rewrite the whole file on every change. That works until the file has a million rows, two programs write to it at once, or the power goes out halfway through a write. A database is what you reach for when those cases matter, and it earns the name by keeping four promises:

- **What was saved stays saved.** The data lives in a file, not in the memory of a running program, and the file means the same thing to every program that opens it.
- **Finding one row does not mean reading all of them.** In a table of rows of about 100 bytes, finding one customer among ten million reads four pages of the file; among a thousand, two.
- **A change happens entirely or not at all.** A transfer that debits one account and credits another never stops in the middle, even if the machine does.
- **Two programs can use it at once** without one seeing the other's change half done.

This course builds all four, from the bytes up. Parts 1 and 2 keep the first two, part 3 teaches the file to answer SQL, and parts 4 and 5 keep the other two.

## The file is the contract

The pocket database writes the same file format as SQLite, byte for byte. That is a strong constraint, and this is the reason for it: by the project's own estimate, SQLite is probably used more than all other database engines combined; the file format is documented, and it is the one of every release since 3.0.0, from 2004; and `/usr/bin/sqlite3` comes with macOS. When the lab's **Check with SQLite** button runs `PRAGMA integrity_check` on the file your pieces wrote, there is no partial credit and no test written to agree with you. Either SQLite reads every page and every row, or it tells you what is malformed.

The format also answers questions you would otherwise have to decide in the dark: how big a page is, where a row's size goes, how a text is told apart from a number. Each checkpoint takes one of those decisions as given and asks you to write the code that keeps it.

## The pieces

```
part 1  the file    varint → record → page → pager
part 2  the tree    cursor → insert → delete → index
part 3  the query   catalog → operators → join → planner
part 4  the crash   WAL → recovery → checkpoint → snapshot
part 5  closer      affinity → ALTER TABLE → shared index
```

A **varint** writes a small integer in few bytes. A **record** turns a row into bytes and back. A **page** keeps records in a 4,096-byte block, and the **pager** decides which pages stay in memory and when they go to disk. With those four, the file exists. The tree comes next: a **cursor** walks a table in order, **insert** and **delete** keep the tree balanced as it grows and shrinks, and an **index** is a second tree that finds rows by something other than their rowid.

Part 3 turns SQL into a plan over those trees. Part 4 writes every change to a log first, so a power cut leaves all of it or none of it, and lets readers and a writer work at the same time. Part 5 comes closer to the real SQLite: how it converts types, how it changes a table that already has rows, and how two processes share one file.

Everything else in the lab, the small SQL console included, is ready-made code that calls your pieces. Switch the lab from **reference** to **my pieces** and the same commands run through the code you wrote.

The pieces work with bits and bytes all the time. The next reading shows what you need to know about them before the first piece: hexadecimal, masks, the order of the bytes of a number, and bytes in JavaScript.
