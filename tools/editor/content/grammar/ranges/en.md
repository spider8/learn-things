# Ranges
concept: from a motion to the text an operator works on: exclusive, inclusive, linewise, and Vim's two adjustments
role: where a command ends

An operator works on the text between the cursor and where the motion goes, but "between" needs a precise answer, and the kind of the motion gives it. An **exclusive** motion leaves its end out: `dw` deletes up to the start of the next word, not including it. An **inclusive** motion takes its last character: `de` deletes the end of the word too. A **linewise** motion takes whole lines, wherever the cursor is in them: `dj` deletes this line and the next.

Write `operatorRange(doc, from, m, op, key)`. Order the two ends first, since `db` goes backward. Return `{ kind: 'lines', first, last, start }` for whole lines, or `{ kind: 'chars', start, end }` with `end` left out, as in `slice`. An inclusive motion's `end` is one column past its last character. `start` is the earlier end, and it is where the cursor goes after `y`.

Vim adjusts two cases, and `:help exclusive` documents both. First, an exclusive motion that ends in **column 0 of a later line**, like `dw` on the last word of a line when the next word is on the line below, stops instead at the end of the line above: the newline is not deleted. If the range also starts at or before the first non-blank, it becomes linewise. Second, Vi's rule: a `d` that spans several lines, starts at or before the first non-blank and ends at the end of a line (or with only blanks after it) deletes whole lines.

An exclusive range with nothing in it, the cursor and the end in the same place, is no range at all: return `null`, and `d` and `c` do nothing. That happens with `dh` in column 0.

## Hints
- `before(a, b)` and `samePos(a, b)` compare positions; swap the ends when the motion went backward.
- "Starts at or before the first non-blank" is `start.col <= doc.firstNonBlank(start.row)`; compute it before changing anything.
- For the column 0 rule, the end becomes `{ row: end.row - 1, col: doc.lineLength(end.row - 1) }`.
- For an inclusive end, `end.col + 1`, but never past `doc.lineLength(end.row)`: an inclusive motion on an empty line takes nothing.
- For Vi's rule, test the rest of the end line with `/^[ \t]*$/.test(doc.line(end.row).slice(end.col))`, and only when `op` is `'d'`.

## Reading: Exclusive, inclusive, linewise
Every motion in Vim has one of the three kinds, and `:help motion.txt` lists which: `w` exclusive, `e` inclusive, `j` linewise. The kind is a property of the motion, not of the operator, which is what lets any operator take any motion.

The two adjustments exist because the plain rule gives answers people do not want. Without the first, `dw` on the last word of a line would delete the newline and pull the next line up. Without Vi's rule, `d3w` at the start of `um dois`, with `tres` on the next line, would leave an empty line where the two lines were. Both are old enough that every Vi clone copies them, and `o_v`, which forces a kind, exists for when they get in the way.

The tests of this piece run every operator case that Vim ran, so each of these adjustments is checked against the real thing.

## Rules
- Exclusive leaves the end out; inclusive takes it; linewise takes whole lines.
- Ends are ordered: `start` is the earlier one.
- An exclusive range ending in column 0 of a later line ends at the end of the line above, and becomes linewise if it starts in the indent.
- A `d` over several lines from the indent to the end of a line takes whole lines.
- An empty exclusive range is `null`.
