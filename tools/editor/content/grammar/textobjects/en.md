# Text objects
concept: iw aw, i" a", i( a( and the other brackets, ip ap: a range found around the cursor
role: the nouns

A motion starts at the cursor. A **text object** is found around it: `diw` deletes the word the cursor is on, wherever in the word it is, and `ci"` changes the text inside the quotes the cursor is between. Every object comes in two sizes. `i`, inner, is the thing itself. `a` takes its surroundings too: `aw` takes the blanks after the word, `a"` the quotes and the blanks after them, `a(` the brackets.

Write `textObject(doc, pos, key, count)`, where `key` is the two keys of the object (`iw`, `a"`, `i(`) and the answer is `{ start, to, kind, ok }`, in the same terms as a motion: the range goes from `start` to `to`, and `kind` says whether `to` is included. The tests compare the range: `inclusive` up to the last letter and `exclusive` up to the quote after it count the same. The operators of the last piece take it from there. Like the walks of piece 9, each kind of object is a port of a function in Vim's `src/textobject.c`. It is the largest piece of the course, and you can write one kind at a time: the tests go in the order below, and `null` will do for the kinds still missing. Of the eight tests, words settle the first two, quotes the third, brackets the next three and paragraphs the seventh. The last one checks all four kinds against Vim.

- **Words** (`current_word`): `iw` is the run of the same class under the cursor, blanks included, so `iw` on blanks takes the blanks. `aw` adds the blanks after the word or, when there are none (at the end of a line, or with punctuation right after), the blanks before it, but never the indent of the line. On blanks, `aw` takes the blanks and the word after them. A count takes that many: for `iw`, each run of blanks counts as one, so `2iw` is a word and the space after it; for `aw`, each word comes with its blanks, so `2aw` is two words.
- **Quotes** (`current_quote`): with the cursor on a quote, the pairs counted from the start of the line say whether it opens or closes one. Off a quote, Vim does not count pairs: it takes the quote before the cursor and the next one, which is why in `"a" "b"` the cursor on the space in the middle takes the space. With no quote before the cursor, the first pair after it on the line is used. A backslash escapes the next character. `i"` leaves the quotes out; `a"` takes them and the blanks after or, when there are none, before. The one count that matters is in `2i"`, which takes the quotes too, but no blanks.
- **Brackets** (`current_block`): find the unmatched opening bracket before the cursor and its pair after it, crossing lines; a count goes out that many levels. When the cursor is not inside any pair, the next pair after it is used, and a count goes in instead of out: `2i(` takes the pair inside the next one, and fails if there is none. For the braces of `i{` and `a{`, a cursor in the indent of a line counts as being on its first non-blank. `i(` leaves the brackets out, and when the closing bracket is alone on its line, that line stays out too, which makes `di{` on a block delete exactly the lines inside it.
- **Paragraphs** (`current_par`): a paragraph is a run of lines with text, or a run of blank lines; `ip` is the run under the cursor. `ap` adds the blank lines after the paragraph or, when it is the last one in the text, the ones before it; on blank lines, `ap` takes those lines and the paragraph after them. A count works as with words: `2ip` is a paragraph and the blank lines after it, `2ap` two paragraphs with theirs, and asking for more than the text has is `null`. Paragraph objects are linewise.

Return `null` when there is no object to find; for words, return `ok: false` with `to` where the search stopped, and the editor will leave the cursor there, as Vim does.

What comes ready for this piece:

- The `Walker` of piece 9, with `char()`, `inc()` and `dec()`.
- `w.incl()` and `w.decl()`: like `inc()` and `dec()`, but without stopping at the end of a line that has text.
- `w.left()`: one column to the left without leaving the line; returns `false` in column 0.
- `w.inIndent(1)`: there are only blanks from the start of the line up to the cursor, itself included.
- `doc.line(row)` and `doc.lineCount()`, as in piece 6. `doc.isWhiteLine(row)`: the line is empty or has only blanks.
- `before(a, b)` and `isBlank(ch)`, and `charClass`, `endWord` and `forwardWord`, those of piece 9.

## Hints
- Dispatch on `key[1]`: `w`/`W` to words, the three quotes, the four opening brackets, and `p`. The command reader already turned `)` and `b` into `(`, `}` and `B` into `{`, and so on.
- For words, back up to the start of the run under the cursor (`charClass` of the previous character changes), then reuse `endWord(w, 1, big, true, true)` and `forwardWord(w, 1, big, true)` from piece 9, as `current_word` does.
- For quotes, work on the line as a string. Write `next(col)`, the next unescaped quote from `col`, and if the cursor is on a quote, count pairs from column 0 to know whether it opens or closes one.
- For brackets, a helper that walks from a position with `inc()` or `dec()`, keeping a depth, until it finds a bracket with no partner, solves both ends.
- The range of `i(` starts one character after the opening bracket and ends one before the closing one. If that is less than nothing, as in `()`, return an empty exclusive range that starts and ends on the closing bracket: that is where `ci(` starts typing.

## Reading: Nouns for the verbs
Text objects are one of Vim's additions; Vi had none. They complete the grammar of part 3: operators are verbs, motions say "from here to there", and objects say "this thing". `ci"` shows why: it works from anywhere inside the string, without taking the cursor to the quote.

The rules look arbitrary until you try to edit code with them. `aw` takes the blanks after a word so that deleting it leaves the sentence spaced right. `a"` takes the blanks for the same reason. `i{` drops a closing brace that is alone on its line so that `di{` empties a block without joining its braces.

As with `%`, this course counts every bracket it meets, while Vim, starting outside double quotes, skips the ones inside them.

The last test checks each object against cases recorded from the real Vim on the course's sample texts, including the odd ones: a cursor on a quote, a count larger than the nesting, a paragraph at the end of the file.

## Rules
- `i` is the object; `a` adds its surroundings: blanks, quotes, brackets or blank lines.
- `iw` on blanks takes the blanks; `aw` takes the blanks after the word, or before it when there are none after.
- On a quote, pairs count from the start of the line; off one, the quote before and the next one are used. A backslash escapes.
- Brackets nest, cross lines, and a count goes out more levels; outside any pair, the next one is used, and a count goes into it.
- A closing bracket alone on its line stays out of `i(`, `i[`, `i{` and `i<`.
