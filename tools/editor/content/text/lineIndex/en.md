# Line index
concept: where each line starts, kept up to date at each edit instead of counted again
role: lines over any buffer

A gap buffer and a piece table keep the text as one sequence, but the editor thinks in lines: the cursor is a line and a column, and `j` goes to the next line. Counting newlines from the top at every key would make the cursor slower the further down the file it is. The **line index** keeps the start of every line in a sorted array, `starts`, and fixes it at each edit.

For `'um\ndois\n\ntres'` (one, two, an empty line, three), `starts` is `[0, 3, 8, 9]`: line 0 starts at 0, and each newline starts a line right after it. Write `count`, `start(row)` and `rowOf(offset)`, which gives the line a position falls in. `rowOf` must be a **binary search**: the array is sorted, and one test counts how many times it reads the array over a hundred thousand lines.

Then the edits. An `insert` at `at` shifts the start of every line after the line of `at` by the inserted length, and each newline in the inserted text adds a start. A `delete` from `from` to `to` removes the lines whose start falls inside the deleted range, because they lost the newline before them, and shifts the starts after it back.

The editor keeps one line index next to whichever buffer it runs on, so after this piece the cursor moves through your index.

## Hints
- In the constructor, push `i + 1` for every `'\n'` at position `i`.
- For `rowOf`, keep `lo` and `hi` over the rows. The answer is the last row whose start is at or before the offset: if `starts[mid] <= offset`, the answer is `mid` or after.
- In `insert`, compute the row of `at` before changing anything. Shift the rows after it, then `splice` the new starts right after that row: they are already in order.
- In `delete`, the lines that disappear are the ones with a start greater than `from` and at most `to`.

## Reading: Two questions, one array
Every motion asks one of two questions: where does this line start, and which line is this position on. With `starts`, the first is an array read and the second a binary search, about 17 steps for a hundred thousand lines.

Updating the array at each edit still costs a pass over the lines after the edit. VS Code avoids even that by keeping line counts inside the nodes of its piece tree. Vim keeps its lines in blocks, arranged in a tree too, so it can jump to a line without counting.

For this course a sorted array is enough: it is simple to check, and the tests can compare it after each edit.

## Rules
- `starts[0]` is always 0, and `starts` is always sorted.
- `rowOf` is a binary search for the last start at or before the position.
- An insert shifts the later starts and adds one per newline.
- A delete removes the starts inside the deleted range and shifts the later ones back.
