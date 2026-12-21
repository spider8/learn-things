# What is missing for a Vim
summary: Visual mode, search, macros, more registers, windows, full Unicode and large files: what each would add to the editor you built, and where it lives in Vim.

## What you have

After sixteen pieces, the editor keeps text in a piece table with a line index, reads keys, moves like Vim, runs operators with motions and text objects, undoes and repeats. Most of what people do in Vim all day is in there. This chapter goes through what is not, and for each one, what it would take on top of the pieces you wrote.

## Visual mode

`v` starts selecting, motions extend the selection, and an operator acts on it. In the terms of part 3, a selection is a range the person builds by hand instead of a motion: `operatorRange` would take the two ends of the selection, `V` would make it linewise, and the operators would not change at all. The real work is in drawing the selection, which `layoutScreen` would return as another kind of run in each row. Vim keeps it in `normal.c` and `ops.c`, with blockwise selection (`<C-v>`) as the hard part.

## Search

`/pattern` searches the whole file and `n` repeats it. It is an exclusive motion, like `w`, but it needs a regular expression engine and a command line to type the pattern in. JavaScript's `RegExp` would do for a first version, searching `doc.text()` from the cursor's offset. Vim has its own regular expressions, with two engines, in `regexp.c`; its syntax differs from JavaScript's, so a faithful port is a project of its own.

## More registers and macros

Named registers are a map from a letter to `{ text, linewise }`, and `"a` before a command would choose one. Once registers exist, macros come almost free: `qa` records keys into register `a` and `@a` feeds them back to the editor, the same way the dot does with the last change. Vim keeps registers in `register.c`.

## Windows, buffers and files

One window over one text is the whole screen of this course. Several windows means several views (`top`, `left`, a cursor each) over shared texts, and the loop painting each one. Opening and saving real files from disk, with encodings and line endings other than `\n`, is Vim's `fileio.c`, and in an app it would also mean asking permission to read the file.

## Unicode, for real

The course counts one character per unit of a JavaScript string. That breaks in three places. An emoji is two units or more, so the cursor would stop in the middle of it. A letter with a combining accent is two units that draw as one character. And many CJK characters take two columns on the screen. A real editor moves by **grapheme clusters**, which `Intl.Segmenter` can find in JavaScript, and measures their width on the screen. Each piece that steps by one column (the cursor, the walks, `layoutScreen`) would step by one cluster instead. Vim goes part of the way, in `mbyte.c`: it moves by code point, taking the combining accents along, and knows which characters are two columns wide. An emoji joined from several, like a family, is still several stops for its cursor, and `x` on it deletes one person.

## Large files

The piece table already avoids copying the file, but the line index is a flat array updated in a loop, and `doc.text()` builds the whole string for every snapshot of undo. For files of hundreds of megabytes, the pieces would live in a balanced tree with line counts in its nodes, as VS Code does, and undo would keep old lists of pieces instead of whole texts.

## Where to go from here

Each item above is a project the course's pieces can carry, and the Vim cases make it testable: run the new commands in `vim -es` on sample texts, record the results, and compare. That is how every piece of this course was checked.

The best next step is to use the editor you built. Export it from the Pocket Editor as a single page, open it in Safari, and write something in it.
