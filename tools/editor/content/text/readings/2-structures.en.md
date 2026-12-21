# Three ways to keep text
summary: Why a string is not enough, and what an array of lines, a gap buffer and a piece table each cost, with the line index on top.

## The problem with one string

The obvious buffer is one string with the whole text. Reading it is perfect: `slice` is one call. Changing it is the problem. Strings in JavaScript cannot be changed in place, so inserting one letter in the middle builds a new string and copies every character into it. In a file of a megabyte, that is a megabyte copied per key.

Every structure in this part is an answer to one question: how do you insert in the middle of a long text without copying the rest of it?

## An array of lines

Cut the text at the newlines and keep one string per line. Typing a letter now copies one line, not the file. Kilo does this, and so do most small editors, because the screen is also made of lines and drawing it is a loop over the array.

The costs move to the edges. A line of a megabyte, like a minified JavaScript file, is as slow as the single string. Joining or splitting lines moves every later line in the array. And an edit that crosses many lines, like `d10j`, has to take the array apart and glue it back.

## A gap buffer

Keep the whole text in one array, with an empty stretch, the gap, where the last edit happened:

```
u m _ _ _ _ d o i s
    ^       ^ gapEnd
    gapStart
```

Typing writes into the gap and moves `gapStart` one cell: nothing else moves. Moving the edit point somewhere else moves the gap, which copies the characters between the old place and the new one. When the gap is full the array doubles, so on average each character is copied only a few times however much you type.

Emacs works this way. The bet is that people edit where they edited last, and for a person typing it almost always pays.

## A piece table

Never change the text at all. Keep the file as it was read, append everything typed to a second string, and describe the current text as a list of pieces of the two:

```
original  "um dois tres"
added     " e"
pieces    original 0..2 | added 0..2 | original 2..12   →  "um e dois tres"
```

An insert appends to `added` and splits one piece in at most three. A delete only cuts pieces. The two strings never get shorter, which is what makes the structure cheap to undo and safe for huge files: the original can even stay on disk. Bravo at Xerox PARC did this in the 1970s, Word after it, and VS Code since 2018, with the pieces in a balanced tree.

## The line index

The gap buffer and the piece table know positions, not lines. The line index adds the lines back: a sorted array with the position where each line starts. Which line a position is on is a binary search in it, and an edit only shifts the starts after it and adds or removes the starts of the newlines it touched.

## What each one costs

Typing at the cursor, for a text of `n` characters with `L` lines:

```
                  type a letter    move the edit point   line k starts at
one string        n                0                      count newlines
array of lines    length of line   0                      array read
gap buffer        1 (on average)   distance moved         count newlines
piece table       find the piece   0                      count newlines
+ line index      + lines after    + 0                    array read
```

Finding the piece is the part the table hides. The piece table of this part keeps its pieces in an array, and finding the one for a position means walking it from the start: cheap while the pieces are few, dearer with every edit in a new place, which adds one or two. That is why VS Code keeps them in a balanced tree, where the search costs the logarithm of the number of pieces.

The first three pieces of this part build all of these but the single string, and the fourth adds the index. The editor of the course runs on the piece table with the line index on top, and you can switch it to the others in the Pocket Editor while you type.

## Try it

In the Pocket Editor, pick Piece table and type a word in the middle of the sample text. The panel shows one piece becoming three. Keep typing: the middle piece grows, and no new piece appears. Then `dw` a word that starts in one piece and ends in another, and watch both get cut.
