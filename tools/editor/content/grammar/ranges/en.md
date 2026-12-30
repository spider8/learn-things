# Ranges
concept: from a motion to the text an operator works on: exclusive, inclusive, linewise, and Vim's two adjustments
role: where a command ends

An operator works on the text between the cursor and where the motion goes, but "between" needs a precise answer, and the kind of the motion gives it. An **exclusive** motion leaves its end out: `dw` deletes up to the start of the next word, not including it. An **inclusive** motion takes its last character: `de` deletes the end of the word too. A **linewise** motion takes whole lines, wherever the cursor is in them: `dj` deletes this line and the next.

Write `operatorRange(doc, from, m, op)`, where `m` is the motion and `op` is `'d'`, `'c'` or `'y'`. Order the two ends first, since `db` goes backward. Return `{ kind: 'lines', first, last, start }` for whole lines, or `{ kind: 'chars', start, end }` with `end` left out, as in `slice`. An inclusive motion's `end` is one column past its last character. On an empty line there is no last character, so an inclusive motion that stays on it, like `d$`, gives an empty range, with `end` equal to `start`. `start` is the earlier end, and it is where the cursor goes after `y`.

Vim adjusts two cases. The first is in `:help exclusive`: an exclusive motion that ends in **column 0 of a later line** stops instead at the end of the line above, and the newline is not deleted. That is what happens with `db` in column 0: it deletes the word on the line above, and the two lines stay apart. If the range also starts at or before the first non-blank, it becomes linewise, which is how `dw` on an empty line takes the whole line. The second is Vi's rule, in `:help d`: a `d` that spans several lines, starts at or before the first non-blank and ends at the end of a line (or with only blanks after it) deletes whole lines.

Neither of them is what holds `dw` on the last word of a line. That motion never reaches the line below: with an operator waiting, the walk of piece 9 stops at the end of the line.

An exclusive range with nothing in it, the cursor and the end in the same place, is no range at all: return `null`, and nothing is deleted (`c` still enters Insert mode). That happens with `dh` in column 0.

What comes ready for this piece:

```ts
type Range =
  | { kind: 'chars';
      start: Pos; end: Pos }
  | { kind: 'lines';
      first: number; last: number;
      start: Pos };
```

- `before(a, b)` and `samePos(a, b)` compare two positions.
- `doc.firstNonBlank(row)`, `doc.lineLength(row)` and `doc.line(row)`, as in piece 6.
- `Pos` and `Motion` are those of piece 6.

## Hints
- `before(a, b)` and `samePos(a, b)` compare positions; swap the ends when the motion went backward.
- "Starts at or before the first non-blank" is `start.col <= doc.firstNonBlank(start.row)`; compute it before changing anything.
- For the column 0 rule, the end becomes `{ row: end.row - 1, col: doc.lineLength(end.row - 1) }`.
- For an inclusive end, `end.col + 1`, but never past `doc.lineLength(end.row)`: an inclusive motion on an empty line takes nothing.
- For Vi's rule, test the rest of the end line with `/^[ \t]*$/.test(doc.line(end.row).slice(end.col))`, and only when `op` is `'d'`.

## Reading: Exclusive, inclusive, linewise
Every motion in Vim has one of the three kinds, and `:help motion.txt` lists which: `w` exclusive, `e` inclusive, `j` linewise. The kind is a property of the motion, not of the operator, which is what lets any operator take any motion.

The two adjustments exist because the plain rule gives answers people do not want. Without the first, `db` at the start of a line would delete the newline and pull the line up. Without Vi's rule, `d3w` at the start of `um dois` (one two), with `tres` (three) on the next line and more text after it, would leave an empty line in place of the two. Both come from Vi, and `o_v`, which forces a kind, exists for when they get in the way.

The last test of this piece runs operator cases recorded from the real Vim, and each of these adjustments shows up in them.

## Rules
- Exclusive leaves the end out; inclusive takes it; linewise takes whole lines.
- Ends are ordered: `start` is the earlier one.
- An exclusive range ending in column 0 of a later line ends at the end of the line above, and becomes linewise if it starts in the indent.
- A `d` over several lines from the indent to the end of a line takes whole lines.
- An empty exclusive range is `null`.
