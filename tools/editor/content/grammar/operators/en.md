# Operators
concept: d c y and p P: change a range, fill the register, and put it back
role: the verbs

With the range of the last piece, the operators are short. `d` deletes the range, `c` deletes it too and the editor enters Insert mode, and `y` changes nothing. All three put what the range held in the **unnamed register**, with a flag that says whether it was characters or whole lines: `{ text, linewise }`. `p` and `P` put the register back.

Write `applyOperator(doc, op, range)`, which returns the cursor and the register. For characters, the text is `slice(start, end)` and the cursor goes to `start`. For lines, the text is the lines with a newline after each, `'um\n'` for the line `um` (one), and deleting them takes their newlines too: the line after moves up, or, for the last lines of the file, the newline before them goes. The cursor goes to the first non-blank of the line that ends up in their place. `cc` deletes the text of the lines but leaves one empty line to type on. `y` of lines leaves the cursor where the range started.

Two edge cases come from Vim. In an empty buffer `d` and `c` do nothing and return `register: null`, which leaves the register as it was. And an inclusive range on an empty line holds no characters: `d` does nothing (`null`), while `c` and `y` take the empty text.

Then `put(doc, cursor, register, above, count)`. The text is the register repeated `count` times. Lines go below the cursor's line with `p` and above it with `P`, and the cursor goes to the first non-blank of the first put line. Characters go after the cursor with `p` and before it with `P`; on an empty line, at column 0 either way. The cursor ends on the last character put, unless the text spans lines, in which case it stays at the start of what was put. An empty register puts nothing.

What comes ready for this piece:

```ts
type Register = {
  text: string; linewise: boolean;
};
```

- `doc.length`: how many characters the text has. `doc.lineCount()`: how many lines.
- `doc.offset(pos)`, `doc.lineStart(row)` and `doc.lineEnd(row)`, as in piece 7.
- `doc.buffer.slice(from, to)`: the text between two positions, `to` excluded.
- `doc.insert(at, text)` and `doc.delete(from, to)`, as in piece 7.
- `firstNonBlankFixed(doc, row)`: the column of the first non-blank, or of the last character on a line of only blanks.
- `Pos` is that of piece 6, and `Range` that of piece 12.

## Hints
- `doc.lineStart(row)` and `doc.lineEnd(row)` give the offsets of a line without its newline; `doc.buffer.slice(from, to)` reads the text between offsets.
- To delete lines `first` to `last` with their newlines: if there is a line after them, delete up to `doc.lineStart(last + 1)`; else if there is one before, delete from `doc.lineEnd(first - 1)`; else only their text, which leaves one empty line.
- The cursor after `dd` and after putting lines comes from `firstNonBlankFixed`, asked about the row the line has once the text changed.
- Putting lines after the last line: insert at `doc.length` a newline followed by the text without its last newline.

## Reading: One register
Vim has dozens of registers: `"a` to `"z` for you to name, `"0` with the last yank, `"1` to `"9` with the last deletes of a line or more (`"-` keeps the smaller ones), `"+` for the system clipboard. They all work the same way, and the unnamed register `""` is the one every `d`, `c`, `y` and `p` uses unless told otherwise. This course keeps only that one.

The `linewise` flag is what makes `ddp` swap two lines and `yyP` duplicate one: a register of lines is put as lines, between two lines, whatever the column of the cursor. A register of characters is put inside the line.

`x`, `X`, `D`, `C`, `s`, `S` and `Y` are all `d`, `c` or `y` with a fixed motion, which the command reader of piece 11 takes care of, so they come for free.

## Rules
- `d` deletes, `c` deletes and enters Insert mode, `y` only copies; all three fill the register.
- Lines go to the register with a newline after each, and are deleted with their newlines.
- `cc` leaves one empty line; `dd` moves the cursor to the first non-blank of the line that takes its place.
- `p` puts after (lines below), `P` before (lines above); count repeats the text.
- An empty buffer is never changed by `d` or `c`, and an empty register puts nothing.
