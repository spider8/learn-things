## Why blocks

A drive does not read one byte. An SSD reads a few kilobytes at a time, and the operating system keeps files in memory in blocks of the same order of size. Asking for one byte costs about as much as asking for the whole block around it. A database that knows this lays its file out in fixed-size **pages** and always reads and writes whole pages: one read brings dozens of rows, and a change rewrites the page that holds it, not the file.

In the pocket database every page has 4,096 bytes, and page `n` starts at byte `(n - 1) × 4096`. Pages are numbered from 1. There is no page 0, which is why a page number of 0 can mean "none" in the places that point to other pages.

## Page 1

The first 100 bytes of the file are not a page of data but the file header. It begins with the text `SQLite format 3` and a zero byte, and the rest are numbers at fixed offsets, all big-endian, the byte worth the most first:

```
offset  size  what
     0    16  "SQLite format 3\0"
    16     2  page size: 4096
    24     4  change counter: grows on every write
    28     4  how many pages the file has
    32     4  first page of the free list (part 1, pager)
    36     4  how many pages are free
    40     4  schema cookie: grows when a table or index is created
    56     4  text encoding: 1, UTF-8
```

After the header, page 1 is an ordinary page: the root of `sqlite_schema`, the table that lists every other table and index, with the page where each one starts.

## Inside a page

A page of the tree has four areas, and two of them grow toward each other:

```
┌────────┬──────────────────┬─────────────────┬──────────────────────┐
│ header │ cell pointers →  │   free space    │  ← cells             │
└────────┴──────────────────┴─────────────────┴──────────────────────┘
0        8                                                        4096
```

The **header** has 8 bytes on a leaf and 12 on an interior page. Its first byte is the kind of page: 13 for a table leaf, 5 for a table interior page, 10 and 2 for the leaf and interior pages of an index. Then come the number of cells and the offset where the cells start, and, on interior pages, the page number of the rightmost child.

The **cells** are the rows, written from the end of the page backward, each where there was room. The **cell pointers** are 2-byte offsets to them, one per cell, kept in key order. Inserting a row in the middle of a page moves a few 2-byte pointers and never the rows themselves. And since the pointers are in order, SQLite finds a row in the page with a binary search over them; the pieces of this course look at them one by one, which is simpler and gives the same answer.

Whatever lies between the last pointer and the first cell is **free space**. When a row does not fit there, the page is full and must split, which is part 2.

## A row in bytes

A row in a table leaf is a cell with three parts: the size of the record, the rowid, and the record. The record begins with its own header: a varint with the size of the header, then one varint per column, the column's **serial type**:

```
serial type   value
          0   NULL
        1–6   an integer in 1, 2, 3, 4, 6 or 8 bytes
          7   a floating-point number, 8 bytes
       8, 9   the integers 0 and 1, in no bytes at all
   13, 15 …   text of (n − 13) / 2 bytes of UTF-8
```

The values come after the header, one after the other, with nothing between them. Nothing in the record says which column is which: the order does. That is why a mistake in a single varint makes every later column read wrong.

## The pocket database's simplifications

SQLite leaves holes when it deletes a row and spills large rows into overflow pages. The pocket database compacts the page after every delete, so there are no holes, and refuses a row that does not fit in one page. Both are allowed by the format: SQLite reads such files without complaint.
