# Text objects
concept: iw aw, i" a", i( a( and the other brackets, ip ap: a range found around the cursor
role: the nouns

A motion starts at the cursor. A **text object** is found around it: `diw` deletes the word the cursor is on, wherever in the word it is, and `ci"` changes the text inside the quotes the cursor is between. Every object comes in two sizes. `i`, inner, is the thing itself. `a` takes its surroundings too: `aw` takes the blanks after the word, `a"` the quotes and the blanks after them, `a(` the brackets.

Write `textObject(doc, pos, key, count)`, where `key` is the two keys of the object (`iw`, `a"`, `i(`) and the answer is `{ start, to, kind, ok }`, in the same terms as a motion: the range goes from `start` to `to`, and `kind` says whether `to` is included. The operators of the last piece take it from there. Like the walks of piece 9, each kind of object is a port of a function in Vim's `textobject.c`:

- **Words** (`current_word`): `iw` is the run of the same class under the cursor, blanks included, so `iw` on blanks takes the blanks. `aw` adds the blanks after the word or, when there are none (at the end of a line), the blanks before it. A count takes that many words, counting each run of blanks as one.
- **Quotes** (`current_quote`): quotes pair up from the start of the line, so in `"a" "b"` the cursor between the two strings is not inside a third one. A backslash escapes the next character. If the cursor is not inside a pair, the first pair after it on the line is used. `i"` leaves the quotes out; `a"` takes them and the blanks after (or before).
- **Brackets** (`current_block`): find the unmatched opening bracket before the cursor and its pair after it, crossing lines; a count goes out that many levels. When the cursor is not inside any pair, the next pair after it is used. `i(` leaves the brackets out, and when the closing bracket is alone on its line, that line stays out too, which makes `di{` on a block delete exactly the lines inside it.
- **Paragraphs** (`current_par`): a paragraph is a run of lines with text, or a run of blank lines; `ip` is the run under the cursor, and `ap` adds the blank lines after it. Paragraph objects are linewise.

Return `null` when there is no object to find; for words, return `ok: false` with `to` where the search stopped, and the editor will leave the cursor there, as Vim does.

## Hints
- Dispatch on `key[1]`: `w`/`W` to words, the three quotes, the four opening brackets, and `p`. The command reader already turned `)` and `b` into `(`, `}` and `B` into `{`, and so on.
- For words, back up to the start of the run under the cursor (`charClass` of the previous character changes), then reuse `endWord` and `forwardWord` from piece 9 with `stop` and `eol` set, as `current_word` does.
- For quotes, work on the line as a string. Write `next(col)`, the next unescaped quote from `col`, and if the cursor is on a quote, count pairs from column 0 to know whether it opens or closes one.
- For brackets, a helper that walks from a position with `inc()` or `dec()`, keeping a depth, until it finds a bracket with no partner, solves both ends.
- The range of `i(` starts one character after the opening bracket and ends one before the closing one. If that is less than nothing, as in `()`, return an empty exclusive range.

## Reading: Nouns for the verbs
Text objects are one of Vim's additions; Vi had none. They complete the grammar of part 3: operators are verbs, motions say "from here to there", and objects say "this thing". `ci"` is the command people miss most when they leave Vim, because it works from anywhere inside the string.

The rules look arbitrary until you try to edit code with them. `aw` takes the blanks after a word so that deleting it leaves the sentence spaced right. `a"` takes the blanks for the same reason. `i{` drops a closing brace that is alone on its line so that `di{` empties a block without joining its braces.

Each object here is checked against every case Vim ran on the course's sample texts, including the odd ones: a cursor on a quote, a count larger than the nesting, a paragraph at the end of the file.

## Rules
- `i` is the object; `a` adds its surroundings: blanks, quotes, brackets or blank lines.
- `iw` on blanks takes the blanks; `aw` takes the blanks after the word, or before it when there are none after.
- Quotes pair up from the start of the line, and a backslash escapes.
- Brackets nest, cross lines, and a count goes out more levels; outside any pair, the next one counts.
- A closing bracket alone on its line stays out of `i(`, `i[`, `i{` and `i<`.
