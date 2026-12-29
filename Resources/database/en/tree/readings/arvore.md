## From a list of pages to a tree

The pages of part 1 can hold a table already: write rows into page after page until the table ends. Finding one row is then a matter of reading pages until it shows up. A table of a million rows of 100 bytes takes about 25,000 pages, so a lookup reads 12,500 of them on average, and a missing row reads all 25,000.

Keeping the pages sorted by rowid does not save it. You could binary search a sorted file, but only if every page sat at a known place in order, and one insert in the middle would push every later row along. What the database needs is a way to know **which page** holds a rowid without reading the others, and to insert without moving everything.

The answer is a tree of pages. A few pages, the **interior pages**, hold no rows: only keys and the numbers of other pages. To find a rowid, read the root, pick the child whose range covers it, and repeat until a **leaf**, where the rows are.

```figure table-tree
A table tree: the root, page 2, holds the keys 4000 and 8000; below it, three interior pages with the keys 1300 and 2700, 5300 and 6600, and 9300; at the bottom, eight leaves. A lookup reads one page per level.
```

## Wide and shallow

The whole trick is in how wide each interior page is. In a table tree, an interior cell is a 4-byte page number and a varint rowid, usually 3 or 4 bytes, plus the 2-byte pointer to the cell: about 10 bytes. A 4 KB page holds around 400 of them, and each one leads to a child. The number of children per page is called the **fan-out**, and it decides how many levels the tree has. A leaf holds whatever rows fit, say 40 rows of 100 bytes.

```figure tree-reach
The tree of a table as large as you choose, with 400 children per interior page: from a thousand to ten billion rows of 100 bytes, a lookup goes from 2 pages to 5, and the ones at the top fit in memory.
```

Three levels reach millions of rows, and four reach billions. Finding any row reads one page per level, and the root and the level below it are read so often that they stay in the pager's cache. In practice a lookup in a table of millions of rows costs one or two disk reads.

This is why a database tree is not a binary tree. A binary tree with a million keys is 20 levels deep, and each level could be a different page on the disk. A tree whose nodes are pages makes each step as wide as a page can be.

## What keeps the tree from leaning

Being wide is not enough. A tree where each row went in wherever it could might have one branch three levels deep and another thirty, and the arithmetic above would be worthless. Three rules prevent that, and they hold before and after every change:

- **Every leaf is at the same depth.** No row costs more to find than any other.
- **The keys of an interior page fence in its children.** The child between keys 3 and 6 holds only rowids above 3 and no higher than 6. That is what lets a search rule out the other children without reading any of them.
- **Every page except the root is at least half full.** This is the textbook rule. The pocket database breaks it when it deletes, and the last section shows the price.

The third one gives a guarantee, and it is why the tree is called **balanced**. Take the worst case, with half of everything: 200 children per interior page and 20 rows per leaf. A billion rows are 50 million leaves. The level above them has 50 million ÷ 200 = 250,000 pages, the next has 1,250, the next has 7, and the root sits on top: five levels. The height is the logarithm of the number of leaves in base fan-out, so a table 200 times larger has, at worst, one more level.

## Rows only in the leaves

There are two families of trees with wide pages. In a **B-tree**, the data lives at any level: an interior page holds, next to each key, the row it belongs to. In a **B+tree**, the rows live only in the leaves, and what sits above them are signposts, with keys and child page numbers and nothing else. SQLite's table trees are B+trees. Each interior cell has a left child and a key that is greater than or equal to every rowid in that child; the page header has a **right child** for everything above the last key.

Keeping rows out of interior pages is what makes them so wide. If the 100-byte rows lived in them, about 38 would fit per page instead of 400 keys, and a million rows would take four levels instead of three. The B-tree has its own advantage: a search can end before it reaches a leaf, and no key is stored twice. With rows that does not pay; with the entries of an index it does, and the next reading shows why.

The format says where each kind of page fits: kind 13 is a table leaf, kind 5 is a table interior page. A reader that finds anything else where a table page should be reports the file as malformed.

## Splitting, and why the root never moves

A leaf fills up, and the next row that belongs in it does not fit. So the leaf splits: the first half of its cells stays where it is, the second half goes to a new page, and the parent gets the key that separates the two. The figure does this with toy pages, which hold 4 rows per leaf and 3 keys per interior page:

```figure tree-grows
Rows going one by one into a tree whose leaves hold 4: the full leaf splits, the key goes up, and the new level appears above the root. The number on top of each page is its number in the file.
```

Follow row 5. The leaf had `1 2 3 4`; with 5 there are five rows, and the half falls on the third. `1 2 3` stay on one side and `4 5` on the other, and the parent gets a **copy** of key 3. Row 3 itself stays in the leaf, because that is where rows live: the 3 in the parent only says that up to there you go left.

An interior page is different. When row 14 arrives, the parent already has `3 6 9` and receives 12. That is four keys where three fit, and the one at the cut, 9, **moves up** and disappears from the level below. It can leave because in an interior page a key is not data: no row goes with it, and between the two halves there is nothing left for it to separate. If the parent filled up too, it would split the same way, and the split can climb all the way to the root.

The root is special because something outside the tree points to it. The table `sqlite_schema`, which lives on page 1, has a `rootpage` column with the page number of every table and index. If the root moved on every split, the schema would have to change too. So the root stays where it is: when it splits, both halves go to new pages, and the root becomes an interior page pointing to them. That is the only moment the tree gets a level deeper, and it adds the level at the top, for every leaf at once. This is how every leaf stays at the same depth.

The order the rows arrive in matters too. With rowids that only grow, every new row lands in the last leaf, and each leaf that splits is left behind half full. Measured with 100,000 rows of about 95 bytes: in order, the pocket database's leaves end up 52% full; with the same rows shuffled, 70%. SQLite has a shortcut for this case. When the new row is the largest in the table, it leaves the full leaf as it is and opens another one just for that row, and in a table of a million rows in order the leaves end up 98.5% full. That is why a key that only grows is cheap. A random key, such as a UUID, scatters the writes over every leaf, and in a table larger than memory nearly every insert begins with a disk read.

## What deleting does here

Deleting a row takes its cell out of a leaf and nothing more, until a leaf is left with no cells. That leaf leaves the tree: its parent forgets it, and its page goes to the free list, where the next split will find it. Sometimes this leaves an interior page with a single child and no keys. It then borrows a child from a sibling, or merges with a sibling that has none to spare, so every leaf stays at the same depth. SQLite checks that depth: its `PRAGMA integrity_check` reports a tree where one leaf sits a level higher than the others.

```figure tree-shrinks
The same tree losing rows: borrow, merge, drop a level, and in the end three nearly empty leaves nobody tidies. The pages that leave fall into the free list.
```

Real SQLite does more. When a page drops below about a third full, it rebalances it with its neighbours, moving cells between up to three sibling pages so the tree stays dense. The pocket database only moves pages when one is left empty: a leaf with one row out of forty stays as it is. The file is still valid, and SQLite reads and changes it without complaint, but the third rule no longer holds, and that has a price.

The price can be measured. From a table of 20,000 rows in 956 pages, delete 19 of every 20. In the pocket database the 1,000 rows that remain are still spread over the same 956 pages, one or two per leaf, and every scan from then on reads them all. `sqlite3`, after the same deletes on the same file, is left with 31 pages and gives 925 back to the free list. The guarantee on the height is gone too: it now depends on the largest size the table ever had, not on the size it has today.

The SQL course shows the same structure from the outside, in PostgreSQL, in chapters 14 and 23. PostgreSQL's B-tree indexes link each leaf to its siblings, which the table trees here do not do. The one who pays is the cursor of the next checkpoint, which has to climb to find the next leaf when one runs out. It pays little: with 39 rows per leaf that is one climb every 39 rows, nearly always a single level, up to a parent that is still in memory.
