# Three ways to keep text
summary: Why a string is not enough, how an array of lines, a gap buffer and a piece table work, what each one costs and when to pick each one.

## The problem with one string

The obvious buffer is one string with the whole text. Reading it is perfect: `slice` is one call. Changing it is the problem. Strings in JavaScript cannot be changed in place, so inserting one letter in the middle builds a new string and copies every character of the old one into it: in a file of 1 MB, a million characters per key.

Measured, that copy looks harmless. In the JavaScript engine that runs this app it takes about 0.06 ms for 1 MB and 6 ms for 100 MB, and a frame of the screen lasts 16.7 ms: nobody feels one key. What people feel is the same sum over and over. Adding a comma in 10,000 places of a 1 MB file copies 10,000 × 1,000,000 = 10 billion characters, more than half a second with the editor frozen. And undo needs the old versions, which with a single string are copies of the whole text.

So the question to ask a structure is not "how long does it take?" but **does the work grow with the text or with the edit?** Typing one letter is an edit of the same size in a file of 1 KB and in one of 1 GB. The structures of this part are three ways to make the cost follow the edit.

## An array of lines

Cut the text at the newlines and keep one string per line. Typing a letter now copies one line, some 40 letters, not the file. Kilo does this, and so do most small editors, because the screen is also made of lines and drawing it is a loop over the array.

```figure line-array
The lines `um`, `dois`, `tres` and `quatro` (one to four) are elements of an array: an edit in one leaves the others alone, until the number of lines changes.
```

The costs move to the edges. A line of a megabyte, like a minified JavaScript file, is as slow as the single string. Joining or splitting lines moves every later line in the array. And the array knows which line is number 300, but not at which position of the text it starts: to find position 500,000, you walk from the first line adding up the lengths.

The cost that mattered most in practice was memory. VS Code used an array of lines until 2018, when someone reported that a 35 MB file would not open. The file had 13.7 million short lines, each line was an object of 40 to 60 bytes, and the array alone went past 600 MB. That is why the team changed structures, not the speed of the keys.

## A gap buffer

Keep the whole text in one array, with an empty stretch, the **gap**, where the last edit happened. The text is what comes before the gap and what comes after it, and two numbers say where it is: `gapStart`, the first empty cell, and `gapEnd`, the first full cell after it.

```figure gap-buffer
Click the text to take the gap there, and see how many characters the trip copies. The letters you type spell `e meio`, *and a half*.
```

Typing writes into the gap and moves `gapStart` one cell forward. Deleting moves `gapStart` one cell back: the letter's cell becomes part of the gap. In both cases no other character moves, however large the file is.

The price is the trip. To edit somewhere else the gap has to go there, and every letter on the way is copied to the other side of it: from position 3 to 12, nine copies; from the start to the end of a 1 MB file, a million. The bet is that people edit where they edited last, and for a person typing it almost always pays.

## Double it, do not add to it

The gap fills up. When it does, a larger array is needed, and the whole text moves into it: one key that costs the size of the text. How much the array grows decides whether that key is rare or frequent.

Do the sum for 1,000 letters typed into an array that starts with 16 cells. If it **doubles** each time it fills, it grows 6 times and copies 16 + 32 + 64 + 128 + 256 + 512 = 1,008 characters, about one per letter typed. If it gains **16 more cells** each time, it grows 62 times and copies 16 + 32 + 48 + … + 992 = 31,248. With a million letters, it is 1,048,560 against 31,249,500,000.

```figure growth-cost
The same text typed into two arrays that grow differently, and how many characters each one copied in all.
```

The reason is that each copy is the size of everything typed so far. When the array doubles, all the copies together are less than twice the last one, so the total follows the text. When it gains a fixed amount, the total grows with the square of the text.

This is **amortized cost**: an operation that is expensive once in a while, paid for by the many cheap ones before it. On average each letter typed costs one or two copies; but the average is not a promise about each key, and the one that fills the gap pays for the whole copy alone. The other price is memory: right after doubling, almost half of the array is empty.

Emacs uses a gap buffer and does not double it: when the gap fills up, it asks for what is missing plus some 2,000 bytes. It spends less memory and accepts copying a fast-growing text more often, because a person takes a good while to type 2,000 letters.

## A piece table

Never change the text at all. Keep the file as it was read, in `original`; append everything typed to a second string, `added`; and describe the current text as a list of pieces of the two. A **piece** holds no text: it says which string it comes from, where it starts and how many characters it has.

```figure piece-table
The text and the pieces that make it. Pick a place, type or delete, and watch the pieces split. `e` is *and*, `mais` is *more*, and the letters you type spell `ainda`, *still*.
```

Three rules are enough to insert. In the middle of a piece, the piece becomes two and the new one goes between them. On the border between two pieces, the new one just enters the list. And right after the last text typed, the piece already there gets longer: that is why a word typed in one go is a single piece, not one per letter. A delete cuts the ends of pieces or takes them off the list, and erases no character at all.

The two strings never get shorter, which explains both the advantages and the limit. The original can stay on disk, with no copy. Keeping the old list of pieces is keeping the old text, as long as nobody changes a piece after creating it. And what was typed and then deleted keeps taking up memory in `added` until the file is closed. Bravo at Xerox PARC did this in the 1970s, Word after it, and VS Code since 2018, with the pieces in a balanced tree.

One fair doubt is left: if a string is copied at every change, does `added += text` not copy all of `added` at every key? The JavaScript engine puts that copy off. The sum creates a node that points to the two parts, and joins them only when someone reads the result. V8 calls that node a *cons string*; JavaScriptCore, which runs this course, a *rope string*. Here, a million `+=` of one letter take some 9 ms in all, and the read that comes later copies what was typed, not the file. The next chapter uses the same idea on purpose.

## The line index

The gap buffer and the piece table know positions, not lines. The line index adds the lines back: an array, `starts`, with the position where each one begins. It keeps two rules: `starts[0]` is 0, and every number is larger than the one before.

Because they are in order, the numbers do not have to be read one by one to find the line of a position. **Binary search** looks at the middle one: if it is not past the position, the line is that one or one below; if it is, the line is one above. Each comparison throws away half of what was left, so 16 lines take 4 comparisons and 100,000 lines take 17. Walking from the start would take 50,000 on average.

```figure row-search
The `rowOf` search in an index of 16 lines: each comparison throws away half of what is left.
```

The middle rounds up on purpose. When two lines are left, `lo = 8` and `hi = 9`, the middle rounded down is 8, and `lo = 8` leaves everything as it was: the search never ends. Switch the rounding in the figure to see it.

An edit fixes the index without reading the text again. Each newline inserted adds a start, each newline deleted takes its own away, and the starts that come after are only shifted up or down.

```figure line-index
Where each line starts, before and after each edit: what is born, what goes, and what is only shifted.
```

That shift is the weak spot. A letter in the first line of a file of 100,000 lines adds 1 to 99,999 numbers. The sums are simple, and here all of them take about 0.4 ms; with 10 million lines it is some 5 ms per key, a third of a frame, just to keep the index right.

## What each one costs

Count the cells of memory each structure reads to find the place, and the ones it writes to change the text. In the example the lines have 40 characters and the piece table already has 1,000 pieces, what some 500 edits in different places leave behind:

```figure costs
How many cells each structure reads and writes, on a logarithmic scale. Change the action and the file size.
```

None of them always wins. The array of lines writes little, but walks half of the lines to find the position, and an Enter pushes the other half. The gap buffer cannot be beaten where it is and pays for the trip when it leaves. The piece table walks its list of pieces, and the list grows by one or two at every edit in a new place: over 10,000 scattered edits it reads 100 million pieces, against 1 million characters copied by the gap buffer. And the index finds fast, but shifts one number per line below at every key.

The editor of this course does not collect all of that gain. Before each Normal mode command, even a `j`, it calls `doc.text()` and builds the whole text, to have somewhere to go back to if the command is undone. It is a choice for simplicity: undo fits in a few lines, and the cost grows with the text again.

The first three pieces of this part build all of these structures but the single string, and the fourth adds the index. The editor of the course runs on the piece table with the line index on top, and you can switch it to the others in the Pocket Editor while you type.

## Which structure to pick

The choice comes from how the text will be used:

- **Array of lines**: a small editor, with ordinary files. It is the simplest to write and to draw on a screen.
- **Gap buffer**: a single cursor, and a text that fits in memory with room to spare. Typing costs almost nothing, and the structure is one array.
- **Piece table**: large files that are not worth copying, and cheap undo.
- **A tree**: thousands of pieces or millions of lines, scattered edits, and other parts of the program reading the text while the person types.

For a note of 100 KB and one person typing, any of them will do, and the simplest is the right one. The tree comes in when walking a list from the start begins to hurt, and it is the subject of the next chapter.

## Try it

In the Pocket Editor, pick Piece table and type a word in the middle of the sample text. The panel shows one piece becoming three. Keep typing: the middle piece grows, and no new piece appears. Then `dw` a word that starts in one piece and ends in another, and watch both get cut.
