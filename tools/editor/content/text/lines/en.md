# Lines
concept: text kept as an array of lines, the simplest structure an editor can use
role: the first buffer

An editor reads a file into memory, changes it there, and writes it back. Before any key does anything, two things must hold: opening a file and saving it unchanged gives back the same text, with or without the newline at the end, and every edit lands where the cursor says.

Start with the file, which arrives here already decoded into a string: the bytes belong to whoever reads and writes the disk. `openText` splits it into the text and a flag that says whether it ended with a newline, and `saveText` puts the two back together. An empty file, a file with no final newline and a file that is a single `\n` must all survive the round trip.

Then the buffer. `LineBuffer` keeps the text as an array of strings, one per line, without the newlines: `'um\ndois'` (one, two) becomes `['um', 'dois']`, and the empty text is `['']`, one empty line. Positions are offsets into the text, the way `slice` on a string counts them: every newline counts as one character. Write `length`, `slice(from, to)`, `insert(at, text)` and `delete(from, to)`. An insert with a newline in it splits the line, and a delete that crosses a newline joins two lines.

Every structure in this part keeps this same contract, so the editor can run on any of them. The last test runs the whole editor on your `LineBuffer`, with the operator and Insert mode cases that Vim ran.

## Hints
- In `openText`, `content.endsWith('\n')` decides it, and `content.slice(0, -1)` drops the last character.
- Find the line and column of a position first: walk the lines subtracting `line.length + 1` (the line and its newline) while the position is past the end of the line. Every method needs it.
- For `insert`, build the new text of the line (`before + text + after`) and split it on `'\n'`. `splice(row, 1, ...parts)` puts one line or many in place of the old one.
- For `delete`, the line of `from` and the line of `to` become one: the start of the first plus the end of the last. `splice` removes the lines in between.

## Reading: Why lines first
Most simple editors keep an array of lines, and so does Kilo, the 1,000-line editor in C that this course borrows its loop from: an array of rows, each with its characters. Drawing the screen is easy, because the screen is also lines. Moving down is `row + 1`.

The cost shows in long lines and in edits that cross lines. Typing a letter rebuilds the string of its line, which is fine for a line of 80 characters and slow for a single line of a megabyte. Joining two lines moves every line after them in the array.

The next two pieces keep the text in one sequence, and lines become a question the fourth piece answers: where does line 1000 start?

## Rules
- `openText` and `saveText` are inverses: no character is lost or added.
- The empty text is one empty line.
- A newline counts as one position, between two lines.
- `insert` splits lines at its newlines; `delete` joins the lines at its ends.
