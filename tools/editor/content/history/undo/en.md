# Undo
concept: u and <C-r> over two stacks of changes, and why a new change drops what could be redone
role: the safety net

A command can make many edits: `cwazul<Esc>` deletes a word and inserts `azul` (blue) one letter at a time, and `3dd` deletes three lines. To the person typing, each command is **one change**, and `u` must take back all of it at once. So the editor does not record edits; it records changes. When a command finishes, the editor compares the text with what it was before the command and, if it changed, pushes one `Edit` to the history: the whole text before, the whole text after, and where the cursor was when the command began. `d` is the exception: one that deleted nothing, like `dh` in column 0, is pushed too, with `before` equal to `after`, because in Vim it also uses up a `u`. So `push` keeps what it is given, without comparing.

Write the `History` class. It keeps two stacks. `done` holds the changes that `u` can undo, the latest at the end, and `undone` holds the changes that `<C-r>` can redo. `undo()` moves the latest change from `done` to `undone` and returns it, so the editor can put the text back to `before`; `redo()` moves it back and returns it, so the editor can put the text to `after`. With nothing to move, both return `null`, and the editor beeps.

`push` has one rule that matters: a new change **empties `undone`**. After you undo two changes and type something new, the two undone changes belong to a history that no longer happened, and redoing them would apply them to a text they were not made for. Nothing else ever leaves the history: it has no limit, and `u` gets all the way back to the text as it was opened.

Where the cursor lands after `u` is a rule of its own in Vim, worked out from the lines that changed, and it stays with the reference layer: you only keep the stacks.

## Hints
- The two stacks are arrays: `push` adds at the end, `pop` takes from the end, and the most recent change is always the last one.
- `Array.prototype.pop` returns `undefined` on an empty array: turn that into `null`.
- `undo` pops from `done`; if it got something, push it to `undone` before returning it. `redo` is the mirror image, and the `push` of the class, besides pushing to `done`, replaces `undone` with an empty array.

## Reading: Snapshots, not inverses
There are two ways to undo. One keeps, for each change, the operation that reverses it: delete these 4 characters at this position. The other keeps the text before and after. Vim does something in between: each undo step stores the lines that changed, as they were, which is cheap for small changes in large files.

This course keeps the whole text, which is the simplest thing that is clearly correct and fast enough for the files of the Pocket Editor. A piece table can make the same idea cheap even for large files: the old list of pieces is the old text, since the strings it points into never lose a letter. The condition is to copy the pieces when keeping the list, because piece 3 stretches the last one while you type. The chapter of this part does the sums for the four ways.

Vim's undo is not a stack but a tree, which the same chapter draws: when you undo and then make a new change, the old branch is kept. Here, the new change drops it, like most editors.

## Rules
- One command is one change, however many edits it made.
- `undo` moves the latest change from `done` to `undone`; `redo` moves it back.
- Both return the change they moved, or `null` when there is none.
- A new change empties `undone`, and nothing else leaves the history.
