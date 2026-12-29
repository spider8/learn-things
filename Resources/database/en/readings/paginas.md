## Why blocks

Reading a byte from memory takes about 100 nanoseconds. Reading a byte from an SSD takes tens of microseconds, hundreds of times longer. On a spinning disk it takes about 10 milliseconds, the time to move the head to the track and wait for the platter to bring the data around. Nearly all of that time goes into getting there, not into the transfer: bringing one byte or the 4,096 around it costs almost the same.

A database takes advantage of this by laying its file out in fixed-size **pages** and always reading and writing whole ones. It is a bet on **locality**: whoever reads row 7 tends to want row 8 right after, and 40 rows of 100 bytes come in a single read. When the bet fails and only one row mattered, the other 39 came almost for free.

The yardstick of the whole course comes from here. Thousands of comparisons in memory fit in the time of one disk read, so the cost of a database operation is measured in **pages read and written**, not in rows or comparisons.

## Why 4,096 bytes

It is the block of the disk itself: on a Mac, `diskutil info /` says `Device Block Size: 4096 Bytes`, and asking for less saves nothing. It is also the size SQLite has used by default since version 3.12.0, from 2016; before that it was 1,024. The format accepts the powers of 2 from 512 to 65,536, and the cost moves in both directions:

```figure page-size-tradeoff
A million rows at five page sizes, measured in sqlite3: smaller pages take more trips, larger ones write more per change.
```

A small page has room for few keys, the tree of part 2 gets taller, and each lookup makes more trips to the disk. A large page makes every change expensive, because changing 1 byte of a row writes the whole page. Writing far more than what changed is called **write amplification**. From 4 KB to 64 KB a lookup saves one trip, and each change goes on to write 16 times more.

In the pocket database every page has 4,096 bytes, and page `n` starts at byte `(n - 1) × 4096`. Pages are numbered from 1. There is no page 0, which is why a page number of 0 can mean "none" in the places that point to other pages.

## Page 1

The first 100 bytes of the file are not a page of data but the file header. It begins with the text `SQLite format 3` and a zero byte, and the rest are numbers at fixed offsets, all big-endian, the byte worth the most first:

```figure file-header
The 100 bytes of the header of a real 9-page file, in hexadecimal. Click a field to see its bytes: the page size is `10 00`, 16 × 256 = 4096.
```

After the header, page 1 is an ordinary page: the root of `sqlite_schema`, the table that lists every other table and index, with the page where each one starts.

## Inside a page

A page has to hold rows of different sizes, find them in key order, and take a new row in the middle. The two obvious ways out are expensive. With the rows glued to one another in order, inserting at the start of a full leaf pushes almost 4,000 bytes along. With slots of a fixed size nothing moves, but a name of 3 letters takes as much room as one of 200.

The format uses the **slotted page**, as nearly every database does. Each row goes wherever there is room, and a list of 2-byte offsets keeps the order. Inserting at the start of a leaf with 39 rows moves 78 bytes of pointers and no row.

```figure slotted-page-life
The same leaf through inserts and deletes: SQLite keeps the hole and reuses it, the pocket database closes it up.
```

The **header** has 8 bytes on a leaf and 12 on an interior page. Its first byte is the kind of page: 13 for a table leaf, 5 for a table interior page, 10 and 2 for the leaf and interior pages of an index. Then come the number of cells and the offset where the cells start, and, on interior pages, the page number of the rightmost child. Two other fields keep track of the holes that deleted cells leave: the offset of the first free block (bytes 1 and 2) and how many free bytes are in pieces too small for a block (byte 7). The pieces of this course leave both at 0.

The **cells** are the rows, written from the end of the page backward. The **cell pointers** are their offsets, one per cell, in key order. Whatever lies between the last pointer and the first cell is **free space**, and the two areas grow toward each other. When a row does not fit there, the page is full and must split, which is part 2.

Three things hold in every page, before and after each change: the pointers are in key order, their list never runs past the start of the cells, and no cell overlaps another. The first lets SQLite find a row in the page with a binary search over the pointers; the pieces of this course look at them one by one, which is simpler and gives the same answer.

The rest of the database knows a row by its key, never by where its bytes are. That is why a page can move its cells around without telling anyone.

## An integer of the size it needs

A row is full of small integers: its size, its rowid, the type of each column. At 8 bytes each, five of them per row would add up to 40 MB in a table of a million rows, nearly all zeros. The format writes them as a **varint**, an integer of variable length: each byte carries 7 bits of the value, and the high bit says whether another byte follows. Up to 127 takes 1 byte, up to 16,383 takes 2, and the 40 MB become about 5.

300 takes two bytes, `82 2c`. In binary it is `10 0101100`: the low 7 bits go in the second byte, and the top 2 in the first, with the high bit on. The price is that you cannot tell where the next field starts without reading this one. With fixed fields, the fifth is always in the same place; with varints, you have to go through the four before it.

## A row in bytes

Every ordinary table in SQLite has a signed 64-bit integer key, the **rowid**. No two are equal in the same table, and the rows are kept in its order. If the `INSERT` does not give one, SQLite uses the largest in the table plus 1. An `INTEGER PRIMARY KEY` column is just another name for the rowid, which is why the record keeps NULL in its place. The course uses rowids from 0 to 2^53 - 1, which take 1 to 8 bytes as varints, and does not have `WITHOUT ROWID` tables, which use another key.

A row in a table leaf is a cell with three parts: the size of the record, the rowid, and the **record**, which is the values. SQLite calls the content of a cell its *payload*, and in a table or an index the payload is the record. The record begins with its own header: a varint with the size of the header, then one varint per column, the column's **serial type**:

```figure serial-types
Each serial type and an example of it in one row, `(NULL, 300, 2.5, 1, 'Caio')`. Click a type to see its byte in the header and the bytes of its value.
```

The serial type puts type and size into a single number. An integer picks the smallest size it fits in, and 0 and 1 take no room at all among the values. From 12 on, even is a blob and odd is text: a text of `n` bytes has type `2n + 13`. Up to 57 bytes that number goes up to 127 and takes 1 byte of the header; at 58 it already takes 2.

```figure record-builder
A record you build: each value picks its type, and finding a column means adding up the sizes before it.
```

The values come after the header, one after the other, with nothing between them. Nothing in the record says which column is which: the order does. That is why a mistake in a single varint makes every later column read wrong. And finding column 20 means reading the 19 types before it and adding up their sizes, so it pays to put small columns that are read often at the start of the table and long texts at the end.

## The pocket database's simplifications

SQLite leaves a hole when it deletes a row and reuses it if a new row fits there. The pocket database closes the cells up after every delete. It is simpler and leaves no holes, but taking one row out can move nearly the whole page. SQLite only does that when the new row fits in no single hole and would fit in all of them together.

The other simplification is that the pocket database refuses a row that does not fit in one page, while SQLite keeps what is left of it in **overflow pages**. Both are allowed by the format: SQLite reads such files without complaint.
