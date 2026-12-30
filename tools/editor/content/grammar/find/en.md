# Find on the line
concept: f t F T, the ; and , that repeat them, and % for the matching bracket
role: jumping to a character

`fx` moves the cursor to the next `x` on the line, and `tx` to just before it: `t` stops one character short, which is what makes `dt)` delete up to a closing bracket and leave the bracket. `F` and `T` do the same backward. The search never leaves the line, and a count finds that many: `2f,` goes to the second comma. If there are not enough matches, the motion fails and the cursor does not move. Forward searches are inclusive, so `df,` takes the comma; backward ones are exclusive, so `dF,` leaves the character under the cursor.

`;` repeats the last of the four searches and `,` repeats it in the other direction. The editor keeps the last one for you and passes it in `m.last`, as `{ key, ch }`, so `,` after `fx` behaves as `Fx`. One detail: `;` after `tx`, with the cursor right before an `x`, would find the same `x` and not move, so a repeated `t` or `T` skips a match right next to the cursor. With a count of 2 or more, as in `2;`, nothing is skipped: the search moves anyway.

`%` finds the first bracket, one of `()[]{}`, from the cursor on, on the line, and jumps to its pair, counting nesting: in `f(a, (b))`, `%` on the first `(` goes to the last `)`. It is inclusive, so `d%` takes both brackets and what is between them. It crosses lines, which is how it jumps from the `{` that opens a block to the `}` that closes it. With a count, `%` means something else entirely: `50%` goes to the line halfway through the file.

Write `findMotion(doc, pos, m)`: `m.key` is `f`, `t`, `F`, `T`, `;`, `,` or `%`, and `m.arg` is the character to search for. As in piece 6, `want` is the column where the motion lands.

What comes ready for this piece:

- `doc.line(row)`, `doc.lineCount()`, `doc.lineLength(row)` and `doc.firstNonBlank(row)`, as in piece 6.
- `new Walker(doc, pos)`, the one of piece 9, for `%` to cross lines.
- `Pos`, `Motion` and `MotionContext` are those of piece 6.

## Hints
- Turn `;` and `,` into a normal search first: `;` uses `m.last.key`, `,` the opposite key (`f`↔`F`, `t`↔`T`), both with `m.last.ch`. Without `m.last`, there is nothing to repeat.
- Search one column at a time from `pos.col`, never testing the cursor's own column. For `t` and `T`, move one column back toward the cursor at the end.
- For the skip after `t`: when repeating `t` or `T` with a count of 1 or none, ignore the first match if it is the very next character.
- For `%`, a `Walker` crosses lines: walk with `inc()` from an opening bracket (or `dec()` from a closing one), adding 1 at each bracket like the start and subtracting 1 at each pair, until you reach the pair at depth 0.
- `N%` goes to line `ceil(N × lines / 100)`, counting from 1, at its first non-blank, and is linewise. Above 100 it fails.

## Reading: Short jumps
`f` and `t` are the most precise motions Vim has: two keys to any character on the line you can see. Paired with an operator they become the everyday edits, `ct(` to change a function's name, `dt,` to delete an argument, `yf;` to copy up to the end of a statement.

`%` is older than Vim; Vi had it for parentheses, brackets and braces. Vim's version can also jump between `#if` and `#endif` and, with a plugin that ships with Vim, between `if` and `end` in many languages. The course keeps the three bracket pairs, and counts every bracket it meets. Vim is more careful: it does not count one inside double quotes, so in `f(")", x)` its `%` reaches the last `)` and yours stops at the first, and it does not pair an escaped `\)` with a plain `(`.

None of these searches is the `/` search of Vim, which looks for a pattern anywhere in the file; that one is left out of the course, and the last chapter says what it would take.

## Rules
- `f t F T` search only the current line, and a count finds that many matches.
- `f` and `t` are inclusive; `F` and `T` are exclusive.
- `t` stops one before the match, `T` one after it.
- `;` repeats the last search, `,` repeats it reversed; a repeated `t` skips the adjacent match.
- `%` jumps to the pair of the first bracket from the cursor on, counting nesting, and is inclusive; `N%` goes to a percentage of the file, linewise.
