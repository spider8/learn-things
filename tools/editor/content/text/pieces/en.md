# Piece table
concept: the text as a list of pieces of two strings: one never changes, the other only grows
role: the buffer the editor uses

A **piece table** never changes the text it opened. It keeps two strings: `original`, the file as it was read, and `added`, everything typed since, which only grows at its end. The text you see is a list of **pieces**, each one pointing at a stretch of one of the two strings: `{ source, start, length }`.

Opening `'um dois tres'` (one two three) gives a single piece, the whole original. Typing `' e'` (and) after `um` appends `' e'` to `added` and splits that piece in three: `um` from the original, ` e` from `added`, and the rest of the original. Deleting never removes characters from either string: it only cuts the pieces that touch the range, keeping what is outside it, on one side or on both. A piece with nothing outside the range leaves the list: no piece has length 0.

Write `length`, `insert`, `delete` and `slice`. Two details matter. An empty file has no pieces at all, and an empty insert changes nothing. And typing several letters in a row must **grow the last piece** instead of making one piece per key: when the insert lands at the end of an `added` piece that ends exactly where `added` ends, that piece just gets longer.

The tests picture the two strings, with the pieces under them.

## Hints
- `length` is the sum of the piece lengths. `slice` walks the pieces, keeping a running position, and takes from each one the part that falls inside `from` and `to`.
- In `insert`, walk the pieces subtracting their lengths while `at` is past the end of the current piece. You stop with the piece index and an offset inside it: `0`, the whole length, or something in between.
- An offset in the middle of a piece replaces it with three: the left part, the new piece, the right part. The right part starts at `piece.start + offset`.
- In `delete`, build a new list. A piece entirely outside the range is kept as it is; a piece that crosses `from` keeps its left part, and a piece that crosses `to` keeps its right part. One piece can do both.

## Reading: Nothing is ever overwritten
The piece table comes from Bravo, the editor written at Xerox PARC in the 1970s, and early Microsoft Word kept documents the same way. In 1998 Charles Crowley measured the options in *Data Structures for Text Sequences* and came out in favor of it.

In 2018 VS Code replaced its array of lines with a piece table kept in a balanced tree, to open files of hundreds of megabytes without copying them: the original can stay where it was read. Since nothing is overwritten, undo can be as cheap as keeping the old list of pieces.

That only holds if a piece never changes after it is created. The simplest way to grow the last piece is to add to its `length`, and then whoever kept the list from before sees the piece grow too: after inserting `' e'` and typing `' mais'` (more), the old list would read `um e mais dois tres`. An editor that undoes with the list puts a new, longer piece in place of the old one. Undo in this course keeps the text, so both ways pass the tests.

The editor in this course runs on your piece table once you finish this piece, with the line index of the next one on top.

## Rules
- `original` never changes; `added` only grows at its end.
- A piece is `{ source, start, length }` over one of the two strings.
- An insert in the middle of a piece splits it in three.
- Typing in a row grows the last piece instead of adding one per key.
