# Gap buffer
concept: one array with a hole where you type, so typing costs nothing
role: the buffer Emacs uses

Inserting into the middle of a string copies everything after it. Typing a paragraph in the middle of a long file would copy the rest of the file once per key. A **gap buffer** keeps an empty stretch, the gap, right where the edits happen: typing fills the gap one cell at a time, and the rest of the text does not move.

`chars` holds the text and the gap in one array, one unit of the string per cell: an emoji, whose `length` is 2, takes two cells. The gap goes from `gapStart` to `gapEnd`, end excluded, and its cells hold `''`. A new buffer has the gap after the text, `capacity` cells long. `moveGap(at)` moves the gap so it starts at `at`: the characters that are in its way are copied to its other side, one by one. `insert` moves the gap and fills it. `delete` moves the gap to `from` and widens it over the deleted characters, without copying anything.

When the gap is too small for an insert, the array must grow, and it must grow **in proportion**: at least double, and more when the inserted text alone is larger than that, so that typing a long text copies each character only a constant number of times on average. `length` and `slice` skip the gap: position `i` of the text is `chars[i]` before the gap and `chars[i + gap size]` after it.

The tests picture the array with the gap shaded, after each step.

## Hints
- `length` is `chars.length` minus the size of the gap, `gapEnd - gapStart`.
- To move the gap left by one: `gapStart--`, `gapEnd--`, and the character at the new `gapStart` goes to the new `gapEnd`. To the right, the other way around. Repeat until `gapStart` is `at`.
- When the gap is full, `gapStart` and `gapEnd` are the same cell. Empty the cell the character leaves before you write it to its new place, or you erase it.
- To grow, rebuild `chars` as the part before `gapEnd`, then the new empty cells, then the part from `gapEnd` on, and add the new cells to `gapEnd`.
- `text.split('')` cuts a string unit by unit; `for (const ch of text)` and `Array.from` cut by code point and would give an emoji a single cell.
- In `slice`, the gap size is the same for every position: compute it once.

## Reading: Where you type next
A gap buffer bets on locality: the next edit will be near the last one. That is almost always true when a person types. Emacs has kept its text in a gap buffer since the 1980s, and so do many other editors.

Moving the cursor costs nothing, because the gap only moves when an edit happens somewhere else, and then it costs the distance. A search and replace over the whole file moves the gap from one hit to the next, once.

What a gap buffer does not answer is where line 500 starts: that still takes a walk over the text, counting newlines. The fourth piece fixes that for any structure.

The array of strings in this piece is easy to read and expensive to keep. Each cell spends 8 bytes just to say which letter is in it, so 1 MB of text takes some 8 MB. Emacs does the same thing with an array of bytes: the gap, the two marks and the arithmetic are identical, and each unaccented letter takes one byte.

## Rules
- The gap is `chars[gapStart]` up to `chars[gapEnd - 1]`, and its cells hold `''`.
- Every edit happens at the gap: move it first.
- `delete` only widens the gap.
- A full gap makes the array at least twice as large.
