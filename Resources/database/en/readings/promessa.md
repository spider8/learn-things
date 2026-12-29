## Four promises

A program can keep its data in a JSON file and rewrite the whole file on every change. That works while the file is small, a single program uses it, and nothing goes wrong halfway through a write. Beyond that, it fails in three ways.

Changing one row costs the whole file. With a million rows of 100 bytes, changing one balance writes 100 MB again. A database writes only the page the row is on, 4,096 bytes, 24 thousand times less.

A crash halfway takes everything. To rewrite a file, Node's `writeFile` first cuts it down to zero bytes and then writes the new content. If the power goes out between the two, what is left is half a JSON, which no parser accepts, and the old version is already gone.

Two programs erase each other's work. Both read the balance 100, one adds 10, the other adds 20, and each writes the whole file with its own sum. It ends up at 120, and it should be 130. The change of whoever wrote first is gone, and neither of them got an error.

```figure json-file-breaks
Three ways a file rewritten whole fails: the cut halfway, the change that vanishes, and the cost of changing one row.
```

A **database** is what you reach for when those cases matter, and it earns the name by keeping four promises:

- **What was saved stays saved.** The data lives in a file, not in the memory of a running program, and the file means the same thing to every program that opens it.
- **Finding one row does not mean reading all of them.** In a table of rows of about 100 bytes, finding one customer among ten million reads four pages of the file; among a thousand, two.
- **A change happens entirely or not at all.** A transfer that debits one account and credits another never stops in the middle, even if the machine does.
- **Two programs can use it at once** without one seeing the other's change half done.

Textbooks gather these promises under one acronym, ACID. The third is **atomicity**, and the fourth is **isolation**. The first, when it holds even through a power cut, is **durability**. The C is for **consistency**, the rules the data has to obey, and it is the program that keeps those, leaning on the other three. Part 4 defines each one.

This course builds all four promises, from the bytes up. Parts 1 and 2 keep the first two, part 3 teaches the file to answer SQL, and parts 4 and 5 keep the other two.

## The file is the contract

The pocket database writes the same file format as SQLite, byte for byte. That is a strong constraint, and this is the reason for it: by the project's own estimate, SQLite is probably used more than all other database engines combined; the file format is documented, and it is the one of every release since 3.0.0, from 2004; and `/usr/bin/sqlite3` comes with macOS. When the lab's **Check with SQLite** button runs `PRAGMA integrity_check` on the file your pieces wrote, there is no partial credit and no test written to agree with you. Either SQLite reads every page and every row, or it tells you what is malformed.

The format also answers questions you would otherwise have to decide in the dark: how big a page is, where a row's size goes, how a text is told apart from a number. Each checkpoint takes one of those decisions as given and asks you to write the code that keeps it.

## The pieces

```figure course-parts
The five parts and the pieces of each one, in the order you write them, grouped by the promises they keep.
```

A **varint** writes a small integer in few bytes. A **record** turns a row into bytes and back. A **page** keeps records in a 4,096-byte block, and the **pager** decides which pages stay in memory and when they go to disk. With those four, the file exists. The tree comes next: a **cursor** walks a table in order, **insert** and **delete** keep the tree balanced as it grows and shrinks, and an **index** is a second tree that finds rows by something other than their rowid, the number SQLite gives each row.

Part 3 turns SQL into a plan over those trees. Part 4 writes every change to a log first, so a power cut leaves all of it or none of it, and lets readers and a writer work at the same time. Part 5 comes closer to the real SQLite: how it converts types, how it changes a table that already has rows, and how two processes share one file.

Everything else in the lab, the small SQL console included, is ready-made code that calls your pieces. Switch the lab from **reference** to **my pieces** and the same commands run through the code you wrote.

The pieces work with bits and bytes all the time. The next reading shows what you need to know about them before the first piece: hexadecimal, masks, the order of the bytes of a number, and bytes in JavaScript.
