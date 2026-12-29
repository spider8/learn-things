# Screen
concept: the window over the text: scroll so the cursor fits, cut the visible lines, ~ after the end
role: what the page paints

The text can have a thousand lines and lines of any length; the screen shows a window of `height` rows and `width` columns over it. `view` says where that window is: `top` is the first line it shows and `left` the first screen column. After every key, the editor asks one question: given the window and the cursor, what goes on the screen?

Write `layoutScreen(doc, view, cursor)`. First scroll, **only as much as the cursor needs**: if the cursor is above the window, the window starts at its line; if it is below, the window ends at its line; the same sideways with `left` and `width`. A window that already holds the cursor stays where it is. Then build `rows`: for each line of the window, the part of the line between `left` and `left + width`, and `'~'` for lines after the end of the text, as Vim draws them. Return the window after scrolling, the rows, and where the cursor is on them, counted from the top left corner of the window.

Tabs make the screen and the line disagree. A tab takes the screen up to the next multiple of 4, so in `a\tb` the `b` is on screen column 4, not 2. Write `screenColumn(line, col)` first, which gives the screen column of a column of the line, and use it for the cursor; in `rows`, each tab becomes as many spaces as it takes. The column right after the last character, which Insert mode allows, is the next screen column.

The page paints exactly what this returns, and does no scrolling of its own. The only thing it measures is one letter, to know how many rows and columns fit, and the result arrives here ready, in `view`. That is why the screen can be tested without a browser.

What comes ready for this piece:

- `doc.lineCount()`: how many lines the text has.
- `doc.line(row)`: the text of the line, without the newline.

## Hints
- In `screenColumn`, keep `x`, the screen column so far. A tab moves it to `x + 4 - (x % 4)`, anything else to `x + 1`.
- Scroll with the cursor's screen column, not its column in the line: `left` and `width` are in screen columns.
- To expand the tabs of a line, build the string character by character, with the same rule: the number of spaces depends on the length so far.
- The cursor on the screen is `{ row: cursor.row - top, col: x - left }`, with the `top` and `left` after scrolling.

## Reading: Paint what you computed
Kilo's main loop is two calls: refresh the screen and process a key, and it is inside the second that it waits. Every editor has that loop, and the screen part is always the same idea: compute what the window shows from the state, then paint it all.

In a terminal, painting means writing escape sequences: `\x1b[H` takes the cursor to the top, and each row is written over the last one. Here it means replacing the text of a `<pre>` on the page. The computation in between is the same, and it is this piece.

Vim has a setting for how early it scrolls, `scrolloff`, which keeps some lines of context around the cursor; with it at zero, one step out of the window scrolls it only as far as needed, as this piece does. Zero is the built-in default, and what the Vim of macOS uses; elsewhere, the `defaults.vim` that Vim loads when you have no `vimrc` sets it to 5. The differences are in the jumps: after a long jump such as `500G`, Vim puts the cursor line in the middle of the window, and sideways it moves half a screen at a time. Tabs differ too: Vim's are 8 columns wide by default, and in Normal mode it shows the cursor on the last column of a tab, not the first. Wrapping long lines is the other big decision, and this course leaves it out: a long line scrolls sideways.

## Rules
- Scroll only as much as it takes for the cursor to fit; otherwise the window stays.
- `rows` has `height` lines: the visible part of each line, then `~` after the end of the text.
- A tab reaches the next screen column that is a multiple of 4.
- The cursor is returned in window coordinates, after scrolling.
