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

That makes the split different. When an index page fills, the entry in the middle does not stay in either half: it moves up into the parent. In a table tree the parent only gets a copy of a key, and the row stays in the leaf. Here the entry itself climbs. The cursor pays for it, since walking in order means visiting interior entries between the leaves.

The effect shows in the space used. An index key can be long, and one of 300 bytes copied into an interior page would take 300 more bytes; promoting the entry means each key is stored once. In a table the keys are rowids of a few bytes, and copying one into the parent costs next to nothing.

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

When an index has every column a query asks for, SQLite skips the second descent and says `USING COVERING INDEX`. The planner of part 3 makes the same choice, and the lab shows the pages each command touched, so you can see the difference.

## What an index costs

Reads get faster and writes get slower. Every `INSERT` puts the row in the table and one entry in every index of that table. Every `DELETE` takes it out of all of them. An `UPDATE` that changes an indexed column removes the old entry and inserts a new one. A table with five indexes does six tree inserts for every row, and every one of them can split pages.

Indexes also take space, sometimes as much as the table. That is why databases do not index every column: each index is a bet that the searches it speeds up are worth the writes it slows down.

## An order for every value

To keep one tree sorted, every pair of values must have an order, even values of different types. SQLite's rule is fixed: NULL first, then numbers, then text, then blobs. Numbers compare by value, so the integer 2 and the real 2.0 are equal. Text compares by its UTF-8 bytes, which is the same as comparing code points: `'B'` comes before `'a'`, and `'Z'` before `'é'`. Other orders, ignoring case for example, are collations that a column can ask for; the default one, `BINARY`, is the byte order.

The SQL course comes at the same structures from PostgreSQL in chapters 14, 15 and 23: what an index is, how the planner decides to use one, and how the B-tree is laid out on disk.
