# Insert mode
concept: i a I A o O, typing, <CR> and <BS>, and the step back of <Esc>
role: typing text

In Insert mode the cursor stands **between** characters, so it can be after the last one: on `um` (one), column 2 is the end of the line. Six keys enter the mode, and each one chooses where typing starts. `i` starts at the cursor, `a` one column after it, `I` at the first non-blank (after the blanks, when the line has nothing else), `A` at the end of the line. `o` opens a new line below and `O` one above, and typing starts on it.

Write `startInsert(doc, cursor, key)`, which returns where typing starts (and, for `o` and `O`, opens the line with `doc.insert`). Then `insertKey(doc, cursor, key)`, which handles one key typed in the mode and returns the new cursor. A character goes in before the cursor, and the cursor moves past it; `<Tab>` types a tab character. `<CR>` splits the line at the cursor, and the cursor goes to the start of the new line. `<BS>` deletes the character before the cursor; in column 0 that character is the newline, so the line joins the one above and the cursor lands where they met. At the very start of the text it does nothing. Any other named key, like `<Del>` or `<Left>`, does nothing too. That last one is a choice of this course, to keep the piece small: in Vim, `<Del>` deletes the character after the cursor and the arrows move it.

Last, `leaveInsert(doc, cursor)`: `<Esc>` takes the cursor one column back, so that it stands on the last character typed, as Vim does. In column 0 it stays.

The `doc` has the same positions as the buffers of part 1: `doc.offset(pos)` gives the position of a line and column, and `doc.pos(offset)` goes back.

What comes ready for this piece:

- `doc.lineLength(row)` and `doc.firstNonBlank(row)`, as in piece 6.
- `doc.lineStart(row)`: the position in the text where the line starts. `doc.lineEnd(row)`: the position after its last character, where the newline is.
- `doc.insert(at, text)`: inserts `text` at position `at`.
- `doc.delete(from, to)`: deletes from position `from` up to, not including, `to`.

## Hints
- `a` on an empty line starts at column 0, not 1: there is no character to go past.
- `o` inserts `'\n'` at `doc.lineEnd(row)`, and `O` inserts it at `doc.lineStart(row)`. The row you return is the new line's.
- For `<BS>`, compute the position before the cursor with `doc.offset(cursor) - 1`, delete one character there, and return `doc.pos` of it: that works for column 0 too.
- Every named key is written with more than one character, and a typed one with exactly one: that tells them apart after `<CR>`, `<BS>` and `<Tab>`.
- `leaveInsert` is one line: `Math.max(0, cursor.col - 1)`.

## Reading: Why <Esc> steps back
In Insert mode the cursor is a bar between two characters; in Normal mode it is a block on one. Leaving Insert mode has to put the block somewhere, and Vi chose the character to the left of the bar, the last one typed. That is why `a`, which starts one column to the right, is the usual way to add text after a word, and why `<Esc>` and then `a` gets you back to the same place.

Each of the six entry keys works like a motion and an `i`: `a` is `li` (except on the last character, where `l` does not move), `A` is `$a`, `I` is `^i`, `o` is `A<CR>`. A key for each saves the motion, and makes entering the mode a single command, which the dot of part 4 repeats whole.

How far `<BS>` may go is an option in Vim, `backspace`. This piece does what `backspace=indent,eol,start` does, Vim's default. The old Vi rule, still there when the option is empty, only lets you delete what you typed since entering the mode.

In the Pocket Editor, the status line shows the mode, and the cursor changes shape when it changes: try `A` on a line, type, and press `<Esc>`.

## Rules
- In Insert mode the cursor stands between characters, and can be at the end of the line.
- `i a I A` move the cursor; `o O` also open a line.
- A character goes in before the cursor; `<CR>` splits the line; `<BS>` in column 0 joins two lines.
- `<Esc>` moves the cursor one column back, never before column 0.
