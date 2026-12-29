# What is missing for a Vim
summary: Visual mode, search, macros, windows, line wrapping and colors, saving without losing the file, Unicode and large files: what each would ask of the editor you are building, and where it lives in Vim.

## What you have

With the fourteen pieces so far, the editor keeps text in a piece table with a line index, reads keys, moves like Vim, and runs operators with motions and text objects. The last two, Undo and Repeat, come right after this chapter. With all sixteen, most of what people do in Vim all day is in there. This chapter goes through what the course leaves out, and for each one, what it would take on top of the pieces you write.

## Visual mode

`v` starts selecting, motions extend the selection, and an operator acts on it. In the terms of part 3, a selection is a range the person builds by hand instead of a motion: `operatorRange` would take the two ends of the selection, `V` would make it linewise, and the operators would not change at all. The real work is in drawing the selection, which `layoutScreen` would return as another kind of run in each row. Vim keeps it in `normal.c` and `ops.c`, with blockwise selection (`<C-v>`) as the hard part.

## Search

`/pattern` searches the whole file and `n` repeats it. It is an exclusive motion, like `w`, but it needs a regular expression engine and a command line to type the pattern in. JavaScript's `RegExp` would do for a first version, searching `doc.text()` from the cursor's offset. Vim has its own regular expressions, with two engines, in `regexp.c`; its syntax differs from JavaScript's, so a faithful port is a project of its own.

## More registers and macros

Named registers are a map from a letter to `{ text, linewise }`, and `"a` before a command would choose one. Once registers exist, macros come almost free: `qa` records keys into register `a` and `@a` feeds them back to the editor, the same way the dot does with the last change. Vim keeps registers in `register.c`.

## Windows and buffers

One window over one text is the whole screen of this course. Several windows means several views (`top`, `left`, a cursor each) over shared texts, and the loop painting each one. The new worry is that an edit in one window moves the lines under the cursor of another, and each view has to be corrected.

## Line wrapping and colors

Two things would change `layoutScreen` more than all the others. **Soft wrapping** folds a long line into several rows of the screen, and a line of the text stops being a row of the screen. `top` then needs one more number, the piece of the line where the window begins. In Vim, `j` still goes to the next line of the text, and the one that goes down a row of the screen is `gj`.

**Syntax highlighting** would return colored runs in each row, like the selection of Visual mode. The hard part is knowing the color of a line without reading the file from the top, because a comment opened a thousand lines above changes everything after it. Vim goes back a few lines and looks for a safe point (`:help :syn-sync`). Tree-sitter, which Neovim, Helix and Zed use, keeps a tree of the file and rebuilds only the part an edit touched.

## Saving without losing anything

The Pocket Editor opens a copy of a file from disk (**Open Text File…**, in the menu): up to 512 KB, in UTF-8 only, with each `\r\n` turned into `\n`. Its `:w` keeps the text inside the app. What is missing is the other half, saving to the original file, with the encoding and the line endings it had. In Vim that is `fileio.c` and `bufwrite.c`, and it is the point where an editor can lose someone's work.

The direct way opens the file for writing, which cuts it to zero, and writes the new text. Between one step and the other the old text no longer exists and the new one has not arrived. If the power goes there, or the disk fills up, what is left is an empty file or a piece of one:

```figure safe-save
Two ways to save, and what is left on disk if the power goes. Drag the outage along the timeline.
```

Even after `write` there is no certainty: it returns with the text still in the system's memory, and the system takes it to the disk when it sees fit.

The safe way takes three calls. `write` puts the text in a file beside the original, in the same folder. `fsync` returns only after sending the content to the disk. `rename` gives it the name of the original, and that switch is a single thing: whoever opens the file finds the old one whole or the new one whole. The order matters. Without `fsync`, the system may record the name before the content, and the name would point to a file that never arrived. On macOS, the manual itself warns that the drive may still hold the data back after `fsync`, and that the full guarantee is `F_FULLFSYNC`.

Kilo writes over the file, but it sets the size and sends everything in a single `write`, which shortens the bad moment without removing it. Vim keeps a copy of the original before writing (`writebackup`) and deletes it when all goes well. It also notes the changes not yet saved in a recovery file, the `.swp`, which `vim -r` reads after a crash. It is the same idea as the log in the database course: write in a second place before touching the first.

## Unicode and large files

The course counts one character per unit of a JavaScript string, and the first chapter shows where that breaks. A real editor moves by **grapheme clusters**, which `Intl.Segmenter` finds, and measures how many columns each one takes. Vim goes half of the way, in `mbyte.c`: it takes combining accents along, but the emoji of a family of three is five stops for its cursor, and `x` deletes one person and leaves the invisible joiner that tied them to the others.

For hundreds of megabytes, the list of pieces and the line index would become the tree of the chapter When the list gets long, which answers "where is this position?" and "where does this line start?" without walking through everything. Undo would keep lists of pieces instead of whole texts, under the condition of the last chapter: a piece that was kept can no longer be altered in place.

## Where to go from here

Each item above is a project the course's pieces can carry, and the Vim cases make it testable: run the new commands in `vim -es` on sample texts, record the results, and compare. That is how every piece of this course was checked.

Before that, there are the two pieces that complete the editor. After them, the best step is to use what you built: export it from the Pocket Editor as a single page, open it in Safari, and write something in it.
