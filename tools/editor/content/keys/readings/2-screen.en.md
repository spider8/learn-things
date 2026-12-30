# From the state to the screen
summary: The window that scrolls only as far as it must, the column of the text that is not the column of the screen, and why an editor writes only the rows that changed.

## A window over the text

The text has a thousand lines and the screen shows forty. What you see is a **window** over the text, and four numbers describe it: `top`, the first visible line; `left`, the first visible column; and `height` and `width`, how many rows and columns fit. The last two come from the size of the program's window. The first two are state of the editor, like the cursor.

After every key, the editor has to guarantee one thing: the cursor is inside the window. The simplest rule that does it is to scroll **only as much as needed**. If the cursor's line is above the window, it becomes the first one: `top = cursor`. If it is below, it becomes the last one: `top = cursor - height + 1`. If it is already inside, nothing changes.

```figure viewport
A window of 4 lines over a text of 12. It only moves when the cursor leaves it.
```

The `+ 1` is where almost everyone slips. With 4 rows and `top` at 1, the window shows lines 1, 2, 3 and 4: the last one is `top + height - 1`. For that to be the cursor's line, `top` has to be `cursor - height + 1`.

The rule also has a memory. With the cursor on line 4, the window may start at 1, 2, 3 or 4, depending on how the cursor got there. Going down to 5 and back to 4 leaves `top` at 2, because 4 was already in sight. So `top` has to be kept, and cannot be computed from the cursor alone. Sideways, with `left` and `width`, the arithmetic is the same.

## Column of the text, column of the screen

The cursor holds a column of the text: how many characters come before it on the line. The screen counts something else, cells of equal width, and the two counts part ways when a tab shows up.

A **tab** is a single character, and it has no fixed width: it reaches the next **stop**, the next column that is a multiple of 4 in this course, of 8 in Vim and in Kilo. In `a⇥b⇥c`, the `a` is on screen column 0, the first tab takes columns 1, 2 and 3, the `b` lands on 4, the second tab takes 5, 6 and 7, and the `c` lands on 8. In the text, they are on columns 0, 1, 2, 3 and 4.

```figure tab-stops
The same line in the text and on the screen. Put letters before the tab and watch its width change.
```

The arithmetic for each tab is `4 - x % 4`, where `x` is the screen column it starts on. With one letter before it, it takes 3 columns; with three, 1; with four, the word reaches the stop and the tab jumps 4 again. Changing one letter at the start of the line may or may not move what comes after the tab, and that is what keeps the columns of a table lined up.

Finding the screen column means walking the line from its start, adding up widths. The window scrolls by screen columns, not text columns: with two tabs at the start of the line, the cursor can be on column 3 of the text and 9 of the screen. The same goes for other wide characters: in a terminal, a Chinese ideogram takes two columns.

## Painting costs as much as the screen

A window of 40 rows by 100 columns shows at most 4,000 characters, in a file of 1 KB and in one of 1 GB. If the editor cuts out the visible lines before painting, the work depends on the size of the screen, which does not grow with the file. That is why piece 8 returns only the `height` rows of the window, not the whole text for someone to cut later.

It is the same question as in the chapter about the structures, with another answer: typing should cost the size of the edit, and painting, the size of the screen. An editor that redoes the drawing of the whole file at every key gets slow on a large file, even with the best tree underneath.

## Only what changed

Four thousand characters per key is little for a program that draws in the memory of its own computer. For a terminal at the other end of a network it is a lot, and almost all of them are on the screen already. An `x` changes one row; an `l` changes none.

Vim keeps a copy of what is on the screen, an array called `ScreenLines`, and works in two layers. First it marks which lines of the text the key changed, and builds only those. Then it compares each line it built with the copy, and sends the terminal only the characters that differ. The comment at the top of `screen.c` says it in one sentence: output is minimized by remembering what is already on the screen.

```figure repaint-diff
The screen that is there and the one that should be, over the lines `um` to `dez`, one to ten. Only the lit rows need to be written.
```

Scrolling is the bad case. A `j` on the last row of the window moves every line to another row, so all five differ, and the text that is missing belongs to just one. Terminals have a command for this: the program marks a band of rows and asks for it to be pushed one up, without sending its contents again. With it, scrolling one line goes back to costing one row, and so does deleting one with `dd`.

Keeping a copy brings an obligation: it has to match the real screen. If another program writes to the same terminal, the copy still says that all is well, and the damage stays on the screen. That is what `<C-l>` is for in Vim: it throws the copy away and paints everything again.

Kilo picks the opposite and repaints every row at every key. To keep the screen from flickering, it gathers everything into a single write and hides the cursor while it happens. The page of this course does much the same: it rebuilds the rows of the window and lets WebKit decide which pixels changed. Both work because the screen is small and close by. The idea of comparing what you want with what is already there came back in the interfaces of today, and it is what React does with the elements of a page.

## Try it

In the Pocket Editor, go down with `j` until the text scrolls, and then up with `k`: the cursor crosses the whole window before it moves. Try `G` and `gg` and see where the cursor's line stops. Then enter Insert mode, type a tab at the start of a line, and compare the column the panel shows with where the cursor is on the screen.
