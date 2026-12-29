# Cursor
concept: h j k l 0 ^ $ gg G, the wanted column, and where the cursor may stand
role: the first motions

In Normal mode the cursor stands **on** a character, never after the last one: on `abc` it can be on column 0, 1 or 2, and on an empty line only on column 0. Every motion keeps that, and every motion answers the same way: where the cursor goes, and what kind of range it covers if an operator is waiting. The kinds matter from part 3 on; here, `h l 0 ^` are `exclusive`, `$` is `inclusive`, and `j k gg G` are `linewise`.

Write `cursorMotion(doc, pos, m)`. `m.key` is the motion, `m.count` the count typed before it (`null` when there is none), `m.want` the wanted column and `m.op` the operator waiting, if any. Return `{ to, kind, want, ok: true }`, or `null` when the motion cannot move: `h` in column 0, `l` on the last character, `j` on the last line, `k` on the first, and `$` with a count above 1 on the last line. A count moves that many times, as far as it can: `5l` near the end of a line stops on the last character.

The **wanted column** is what makes `j` through a short line come back to the same column: going down from column 4 through `ab` lands on column 1, but the next `j` returns to column 4. `j` and `k` keep `m.want` and land on it or on the last character of the line; every other motion makes its own column the new one, except `$`, which asks for the end of the line whatever its length: its `want` is `Infinity`. `0` goes to column 0, `^` to the first character that is not a space or a tab (on a line of only blanks, the last character), and `$` to the last character, with a count going down lines first (`2$`). `gg` and `G` go to the first and last line, or to the line of the count, at its first non-blank.

An operator changes two answers. `dl` on the last character must still take it, so with an operator `l` stops there as `inclusive` instead of failing; and `dh` in column 0 does nothing without being an error, so `h` returns a motion that does not move. `dd`, `cc` and `yy` do not go through this piece: their line motion, which Vim calls `_`, comes ready with the editor.

What comes ready for this piece:

```ts
type Pos = { row: number; col: number };
type Kind =
  | 'exclusive'
  | 'inclusive'
  | 'linewise';
type Motion = {
  to: Pos; kind: Kind;
  want: number; ok: boolean;
};
type MotionContext = {
  key: string;
  count: number | null;
  want: number;
  op: string | null;
  arg: string | null;
  last: { key: string; ch: string }
    | null;
};
```

- `row` and `col` count from 0. `arg` and `last` are for the searches of piece 10: here they arrive as `null`.
- `doc.lineCount()`: how many lines the text has.
- `doc.line(row)`: the text of the line, without the newline.
- `doc.lineLength(row)`: the length of the line.
- `doc.firstNonBlank(row)`: the column of the first character that is not a space or a tab; on a line of only blanks, its length.

## Hints
- `doc.lineLength(row)`, `doc.lineCount()` and `doc.firstNonBlank(row)` answer every question here. The last character of a line is `lineLength - 1`, and an empty line has none: clamp to 0.
- For `j` and `k`, the column is `Math.min(want, lineLength - 1)`, at least 0, and the returned `want` is `m.want` unchanged.
- `firstNonBlank` of a line made only of spaces is its length: clamp it to the last character, as Vim does.
- With a count, `G` goes to line `count - 1`, but never past the last line.

## Reading: A cursor that remembers
Vim keeps the wanted column in a field called `w_curswant`, and every motion either keeps it or sets it. Without it, moving down through a blank line would leave the cursor stuck in column 0 for the rest of the file. Vim measures it on the screen, and this piece counts characters: on a line with a tab, its `j` lands somewhere else.

The infinite column of `$` is Vim's own idea: after `$`, `j` goes to the end of every line it lands on, short or long. Try it in the Pocket Editor on the sample text.

The kinds in the answer are what will let one `d` work with every motion in part 3. `dj` deletes two whole lines because `j` is linewise, and `d$` takes the last character because `$` is inclusive.

## Rules
- In Normal mode the cursor stands on a character, and on column 0 of an empty line.
- A motion that cannot move returns `null`; a count moves as far as it can.
- `j` and `k` keep the wanted column; the other motions set it, and `$` sets it to `Infinity`.
- `h l 0 ^` are exclusive, `$` is inclusive, `j k gg G` are linewise.
- With an operator, `l` on the last character is inclusive, and `h` in column 0 does not fail.
