## From a list of pages to a tree

The pages of part 1 can hold a table already: write rows into page after page until the table ends. Finding one row is then a matter of reading pages until it shows up. A table of a million rows of 100 bytes takes about 25,000 pages, so a lookup reads 12,500 of them on average, and a missing row reads all 25,000.

Keeping the pages sorted by rowid does not save it. You could binary search a sorted file, but only if every page sat at a known place in order, and one insert in the middle would push every later row along. What the database needs is a way to know **which page** holds a rowid without reading the others, and to insert without moving everything.

The answer is a tree of pages. A few pages, the **interior pages**, hold no rows: only keys and the numbers of other pages. To find a rowid, read the root, pick the child whose range covers it, and repeat until a **leaf**, where the rows are.

```
                       root  [ 4000 | 8000 ]
                    /             |            \
        [ 1300 | 2700 ]    [ 5300 | 6600 ]    [ 9300 ]
         /    |    \         /    |    \        /   \
      leaf  leaf  leaf    leaf  leaf  leaf   leaf  leaf
```

## Wide and shallow

The whole trick is in how wide each interior page is. In a table tree, an interior cell is a 4-byte page number and a varint rowid, usually 3 or 4 bytes, plus the 2-byte pointer to the cell: about 10 bytes. A 4 KB page holds around 400 of them. A leaf holds whatever rows fit, say 40 rows of 100 bytes.

```
levels   reachable rows
     1   40               the root is a leaf
     2   400 × 40         = 16,000
     3   400 × 400 × 40   = 6,400,000
     4   400³ × 40        = 2,560,000,000
```

Three levels reach millions of rows, and four reach billions. Finding any row reads one page per level, and the root and the level below it are read so often that they stay in the pager's cache. In practice a lookup in a table of millions of rows costs one or two disk reads.

This is why a database tree is not a binary tree. A binary tree with a million keys is 20 levels deep, and each level could be a different page on the disk. A tree whose nodes are pages makes each step as wide as a page can be.

## Rows only in the leaves

SQLite's table trees are **B+trees**: the rows live only in the leaves, and interior pages hold only keys and child page numbers. Each interior cell has a left child and a key that is greater than or equal to every rowid in that child; the page header has a **right child** for everything above the last key.

Keeping rows out of interior pages is what makes them so wide. A row can be hundreds of bytes; a key is a few. It also means every lookup ends at the same depth, so the cost of a search does not depend on which row you asked for.

The format says where each kind of page fits: kind 13 is a table leaf, kind 5 is a table interior page. A reader that finds anything else where a table page should be reports the file as malformed.

## Splitting, and why the root never moves

A leaf fills up. The insert checkpoint splits it: half of its cells move to a new page, and the parent gets a new cell pointing to the half that stayed. If the parent is full too, it splits the same way, and the split can climb all the way to the root.

The root is special because something outside the tree points to it. The table `sqlite_schema`, which lives on page 1, has a `rootpage` column with the page number of every table and index. If the root moved on every split, the schema would have to change too. So the root stays where it is: when it splits, both halves go to new pages, and the root becomes an interior page pointing to them. That is the only moment the tree gets a level deeper, and it adds the level at the top, for every leaf at once. Every leaf is always at the same depth.

## What deleting does here

Deleting a row takes its cell out of a leaf and nothing more, until a leaf is left with no cells. That leaf leaves the tree: its parent forgets it and its page goes to the free list, where the next split will find it. An interior page left with a single child borrows one from a sibling, or hands its child over to a sibling that has room, so every leaf stays at the same depth. SQLite checks that depth: its `PRAGMA integrity_check` reports a tree where one leaf sits a level higher than the others.

Real SQLite does more. When a page drops below about a third full, it rebalances it with its neighbours, moving cells between up to three sibling pages so the tree stays dense. The pocket database only moves pages when one is left empty: a leaf with one row out of forty stays as it is. That wastes space after many deletes, but the file is still valid, and SQLite reads and changes it without complaint.

The SQL course shows the same structure from the outside, in PostgreSQL, in chapters 14 and 23. PostgreSQL's B-tree indexes link each leaf to its siblings, which the table trees here do not do; the cursor checkpoint pays for that by climbing.
