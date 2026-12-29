## The price of not being in memory

A page that has just been read from the disk is in memory, and keeping it there is hundreds of times cheaper than asking for it again. The place that holds the recently used pages is the **cache**, and the **pager** looks after it. The rest of the database asks the pager for page `n` and never knows whether it came from memory or from the disk.

The cache is small. By default SQLite uses about 2 MB, 500 pages of 4 KB; the `sqlite3` that comes with macOS uses 2,000 pages. The million-row file of the previous reading has 24,388, so nearly all of it stays out. But part 2 shows that every lookup starts with the same pages, the ones that hold only keys, and there are 62 of those. A lookup that goes through 3 pages finds the first two in memory and reads one from the disk.

## What stays in memory

When the cache fills up, one page has to leave for another to come in. The most common choice is **LRU**, *least recently used*: the page that has gone unused the longest leaves. It is locality again, this time over time: a page asked for a moment ago is more likely to be asked for again.

Every change is made to the copy in memory. A page that was changed and not yet written is **dirty**, and it is the only one with the right data, because the disk still has the old version. Hence the exception to LRU. A clean page can be forgotten, since you can just read it again; a dirty one has to be written before it leaves.

```figure page-cache
A three-page cache, request by request: the least recently used page leaves, unless it is dirty.
```

The cache saves writes too. A hundred changes to the same page between one `flush()` and the next turn into a single write. In the pocket database a dirty page never leaves before `flush()`, and if all of them are dirty the cache grows past its agreed size rather than lose a change.

## When the cache does not help

A **scan** reads the whole table, from start to end. If the table does not fit in the cache, each new page pushes out the oldest one, which is exactly the first one the next scan will ask for.

```figure cache-vs-scan
The same repeated scan with 3 slots and with 4: one slot short, and no request finds its page in memory.
```

Being one slot short does not cost one extra read: it costs all of them. And the damage does not stop at the scan, because it also pushes out the pages other queries were using. Some databases guard against this. PostgreSQL, for one, gives a large scan a small ring of slots to reuse and leaves the rest of the cache alone.

## Who decides when to write

Two questions tell how a database uses its cache for writing, and each answer has a price in a power cut. The first is whether a dirty page may go to the disk **before** its change is confirmed. If it may, which textbooks call *steal*, a change larger than memory is possible. But a crash halfway leaves in the file pieces of something that was never confirmed, and the database has to know how to **undo** them.

The second is whether confirming a change forces all of its pages to be written right then. If it does not, *no-force*, confirming is fast. But a crash soon after loses pages that were only in memory, and the database has to know how to **redo** them.

The pocket database, up to part 3, takes the side that looks safe on both: the dirty page waits for `flush()`, and `flush()` writes them all. Except that writing three pages is three writes, and the power can go out after the first. The file is left with one account debited and the other not credited, and nothing in it says what is missing. That is the problem of part 4, and its answer is a log.

## Pages nobody uses

A page left empty is the pager's business too. The file does not shrink, because taking a page out of the middle would change the number of every page after it, and whole trees point to those. The page goes to the **free list**, and the next request for a new page is served from there before the file grows.

The list takes no room at all, because it lives inside the free pages themselves. Some of them are **trunks**: a trunk holds the number of the next trunk and the numbers of up to 1,016 other free pages, the **leaves** of the list. What was in the leaves no longer matters. The file header holds the number of the first trunk and how many free pages there are in all.

That is why deleting half of a table does not make the file smaller. The space is kept for the next inserts. In SQLite's default mode, only `VACUUM`, which rewrites the whole file, gives it back to the disk.
