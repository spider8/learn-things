## A question the table cannot answer

The table tree finds a row by its rowid in three or four page reads. Ask it for the customers named `'ana'` and it has nothing to offer: names are inside the records, in no particular order, so the only way is to read every leaf. On a table of a million rows that is the 25,000-page scan the tree was built to avoid.

An **index** is a second tree, sorted by the column you want to search. It holds no rows, only enough to find them.

## The key is the value and the rowid

Each entry of an index on `name` is a record with two values: the name and the rowid of the row that has it.

```figure index-entries
The same five rows twice: in the index by name, in the table by rowid. The rowid in each entry leads to its row, and the two `'ana'` entries sit next to each other only in the index.
```

The rowid at the end does two jobs. It makes every entry unique, even when ten rows share a name, so the tree never has to decide where a duplicate goes. And it is the way back to the row: the index answers "which rowids have `'ana'`", and the table answers the rest.

To find every `'ana'`, the cursor seeks `['ana']`. A shorter key compares as equal to any key it is the start of, so the seek lands on the first `['ana', …]`, and `next()` walks the others until the name changes.

## A B-tree, not a B+tree

An index tree differs from a table tree in one way that changes a lot: its **interior pages hold entries too**. An interior cell is a left child and a whole key, and that key is a real entry that appears nowhere else in the tree. Everything in the left child sorts before it, everything between it and the next cell's key is in the next child.

```figure index-tree
The root holds `['caio', 18]`, which is in neither leaf. Walking in order goes through the left leaf, up to that entry, and down to the right leaf.
```

That makes the split different. When an index page fills, the entry in the middle does not stay in either half: it moves up into the parent. In a table tree the parent only gets a copy of a key, and the row stays in the leaf. Here the entry itself climbs.

```figure split-copy-or-promote
The fifth entry splits both sides: in the table the key is copied to the parent, in the index the entry itself moves up.
```

Storing the entry once saves space when keys are long: one of 300 bytes copied into the parent would take 300 more. In a table the keys are rowids of a few bytes, and copying one costs next to nothing. The cursor pays for the saving, since walking in order means visiting interior entries between the leaves.

The size of the key also decides the height. When the key is a rowid, an interior page has 400 children; when it is a text of 300 letters, it has 13. Measured on indexes of 200,000 entries: with keys of 10 letters, 3 levels and about 930 pages; of 100 letters, 4 levels and 5,417 pages; of 300, 5 levels and 15,478. That is why the format limits how much of a key stays in the page, 1,002 bytes in one of 4 KB: at least four then fit in each, and the tree never turns into a list. SQLite keeps the rest of a longer key in other pages; the pocket database refuses it.

## Two descents per row

A query by an indexed column goes down two trees. First the index, from its root to the first matching entry. Then, for each entry, the table, from its root to the row with that rowid.

```sql
CREATE TABLE customer (
  id INTEGER PRIMARY KEY, name TEXT, city TEXT
);
CREATE INDEX customer_name ON customer (name);
EXPLAIN QUERY PLAN
SELECT * FROM customer WHERE name = 'ana';
```

```console
QUERY PLAN
`--SEARCH customer USING INDEX customer_name (name=?)
```

`SEARCH` means the query does not read the whole table; `USING INDEX` names the tree it goes through first. Without the index the same query says `SCAN customer`. The lab's console prints the same line, because it makes the same choice.

```figure index-descents
The same question by three routes: index then table, index alone, and table alone, with every page visited.
```

The second descent is what makes an index expensive. Each row found costs the height of the table and, in practice, one page, because the pages above are already in memory. The entries for one name sit side by side in the index, but their rows are scattered over the table, nearly always one per leaf.

You can work out when that stops paying off. A leaf holds 41 rows of 95 bytes. Scanning the table reads one page for every 41 rows; going through the index reads one page for every row that matches. If more than 1 row in 41 matches, about 2.4%, the scan reads less. Measured on a table of a million rows, the switch comes at 2.5%. An index wins when the query wants **few rows**, and the limit is lower than it seems.

## When the index is enough

The rowid is in every entry, next to the value. A query that asks only for those two does not need the table: `SELECT id FROM customer WHERE name = 'ana'` reads the index and stops, because `id` is the rowid. The index is said to **cover** the query, and the plan now says `USING COVERING INDEX`. `SELECT city` with the same `WHERE` is not covered: the city is only in the row.

The difference is the whole second descent. Take 10,000 rows, 1% of a table of a million. Through the ordinary index the query reads 9,564 pages from the disk, nearly one per row. Through the index that covers it, it reads 27, because the 10,000 entries are neighbours. Scanning the table would read about 24,400.

This is why people sometimes put a column nobody searches by into an index, just to cover a query that runs all the time. It has a price: each entry gets larger, fewer fit in a page, and changing that column now changes the index too. The planner of part 3 recognizes an index that covers, and the lab shows the pages each command touched, so you can see the difference.

## An index on two columns

An entry can have more than one value before the rowid. In an index on `(city, name)`, the entries are in order of city and, within each city, in order of name, like a phone book with one city after another. What decides whether it serves a query is whether the entries it asks for sit together.

```figure composite-order
An index on city and name: a query that lands on one continuous band uses it whole; one that asks only for the name jumps around.
```

So the order of the columns matters. This index serves `city = 'Natal'` and `city = 'Natal' AND name > 'b'`, and does not serve `name = 'ana'`, which would need another index, one that starts with `name`. After a range comparison such as `city > 'N'`, the columns that follow only filter what has already been read. The piece that compares keys takes as many columns as it is given, but the pocket database only creates indexes on one.

## What an index costs

Reads get faster and writes get slower. Every `INSERT` puts the row in the table and one entry in every index of that table. Every `DELETE` takes it out of all of them. An `UPDATE` that changes an indexed column removes the old entry and inserts a new one.

A table with five indexes does six tree inserts for every row. That is six descents and at least six changed leaves, and part 4 shows that every changed page goes whole into a log before it reaches the file: 6 × 4,120 bytes, about 25 KB, to store a row of 100 bytes. The index leaves are also the most expensive ones to change, because rows that arrive together tend to have values that are far apart.

Indexes also take space, sometimes as much as the table. That is why databases do not index every column: each index is a bet that the searches it speeds up are worth the writes it slows down.

## An order for every value

To keep one tree sorted, every pair of values must have an order, even values of different types. SQLite's rule is fixed: NULL first, then numbers, then text, then blobs. Numbers compare by value, so the integer 2 and the real 2.0 are equal. Text compares by its UTF-8 bytes, which is the same as comparing code points: `'B'` comes before `'a'`, and `'Z'` before `'é'`. Other orders, ignoring case for example, are collations that a column can ask for; the default one, `BINARY`, is the byte order.

The SQL course comes at the same structures from PostgreSQL in chapters 14, 15 and 23: what an index is, how the planner decides to use one, and how the B-tree is laid out on disk.
