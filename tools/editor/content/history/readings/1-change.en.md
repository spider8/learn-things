# A change is the unit
summary: Why one u takes back a whole cwazul<Esc> (azul is blue), how the editor turns commands into changes, what the stack loses and Vim's tree keeps, and when the dot repeats what you meant.

## What one u takes back

With the cursor on the `v` of `cor = verde` (color = green), type `cwazul<Esc>`, to make it blue. The editor went through six states: the word deleted, then `a`, `az`, `azu`, `azul`, and the cursor stepping back. Press `u` once, and `verde` is back. Not `azu`, not an empty word: the whole command is gone, because to the person who typed it, it was one thing.

That is the idea of this part. The unit of undo, and of repeat, is the **change**: one command, from its first key to the end of what it typed.

What says the typing is over is `<Esc>`, and that is a benefit of modes that goes unnoticed. In an editor without modes nobody says so, and it has to guess where a change ends. CodeMirror, used on many web pages, joins what was typed in neighboring places with less than half a second between keys (the `newGroupDelay` option, 500 ms). Emacs joins up to 20 letters typed in a row. They are good guesses, but whoever stops in the middle of a word to think will undo that word in two goes.

## Where changes come from

The editor has no special code for undo inside each command. It watches from outside:

```figure change-recorder
`cwazul<Esc>`, key by key. The text changes at almost every one, and the stack only at the end.
```

A command in Insert mode is not over until `<Esc>`, so `cwazul<Esc>` makes one change and not five. A command that changed nothing, like `w` or `y`, pushes nothing, and `u` never stops on it. `d` and `c` are the exception, in Vim and here: a `dh` in column 0 deletes nothing, a `cw` that types the same word leaves everything as it was, and both push a change with the same text before and after. The next `u` uses it up with nothing moving on the screen, and only the one after that undoes what came before.

Changes go on a stack, `done`, and `u` takes the one on top. It is not thrown away: it moves to a second stack, `undone`, and `<C-r>` brings it back from there. The two together are the whole history, with the current text at the point where they meet.

```figure undo-stacks
The two undo stacks at each key, on the text `um dois tres` (one two three). The last `D` is a new change: watch the stack on the right.
```

## Stack or tree

The figure ends with a loss. You undo two changes to look at the old text, type a letter by accident, and what was in `undone` is gone for good. The rule is no whim: `undone` holds texts that came after a text that is no longer the current one, and redoing from there would throw the new letter away. A stack has one past and one future, and a new change replaces the future.

Vim keeps a tree. Each text the file went through is a node, and each change ties a node to what came out of it. `u` goes up, `<C-r>` goes down, and a change made after a `u` opens another branch at the same node. Nothing is erased:

```figure undo-tree
The same keys on a stack and on a tree. After the second change, only the tree still reaches `azul`; `rosa` is pink. The numbers are the order in which the texts were born.
```

A tree needs two orders to walk in. `u` and `<C-r>` follow the branch, which is why `u` goes from `rosa` straight to `verde`. `g-` and `g+` follow time, whatever the branch, and they are the ones that reach `azul`. `:undolist` shows the tip of each branch, and `:earlier 5m` goes back to the text of five minutes ago.

Emacs gets to the same place without a tree. There, undoing is a change like any other and goes at the end of the list. To redo, you do anything else and then undo the undo. Nothing is lost, and the price is a list that can confuse whoever walks it. This editor keeps the two stacks, like most programs, because they fit in one piece and are enough for the common case, undoing and redoing right after.

## What to keep of each change

In this editor each change is a snapshot: the whole text before and the whole text after. Undoing is replacing the current text with one of the two, which is hard to get wrong. The cost shows up with size. Take 1,000 changes, which is how many Vim keeps by default on Mac and Linux (`undolevels`), each one on a line of 80 letters in a text of 1 million:

- **The whole text, twice**: 2 × 1 million × 1,000 is 2 billion letters.
- **The lines that changed**, as they were before: 80 × 1,000 is 80 thousand letters. This is what Vim's `undo.c` does, and when it undoes, it swaps the lines it kept with the current ones, which then wait there for redo.
- **The reverse operation**, as in "at position 6, take out 4 letters and put `verde`": two numbers and a word per change, around 20 thousand letters. This is CodeMirror's choice.
- **The list of pieces** of the piece table: the two strings never lose a letter, so the old list describes the old text. That only holds if no piece of a list you kept is altered in place, and your piece table does alter them: when you go on typing, it stretches the last piece. Keeping the list would mean copying the pieces first.

All four have to keep the same promise: undoing gives back the text of before letter by letter, and redoing gives back the one after. The first wins here because the promise is obvious in it and the texts of the Pocket Editor are small. With 2 thousand letters, the same 1,000 changes take 4 million.

One question is left that none of the four answers: where to put the cursor. Vim answers it from the lines that changed, with rules that took the course a few rounds against the real Vim to match. The reference layer keeps them, so the history piece stays small.

## Undo and the dot are the same idea

Undo needs to know where a change starts and ends. So does the dot. When a change finishes, the editor keeps two things about it:

```figure undo-dot
What is kept of the change `cwazul<Esc>`, for each of the two commands.
```

The history piece keeps the first, in two stacks. The repeat piece keeps the second, and turns it back into keys when `.` is pressed. Neither knows what the command did: one knows the text, the other the keys, and that is enough.

## The dot repeats keys, not the result

Keeping the keys decides when the dot is any use. In `verde verde verde`, with the cursor on the `r` of the first word, `cwazul<Esc>` gives `veazul`, because `cw` goes from the cursor to the end. On the next word, the dot presses the same keys from wherever the cursor is, and what is left in front is something else:

```figure dot-repeats
The same dot after `cw` and after `ciw`. Click where the cursor lands in each word and press `.`.
```

With `ciw` the three come out the same. The object is the whole word from any of its letters, so the same keys mean the same thing everywhere. Hence the advice for a change you are going to repeat: write it with an object, not with a distance. `cw` works too when the cursor always arrives at the first letter, which is where `w` leaves it.

## Not everything is a change

`y` copies without changing the text, so it is not a change: `.` after `yy` repeats the change before it, as in Vim. `u` and `<C-r>` change the text but are not changes either: they move through the history, and the dot cannot repeat them. Moving the cursor is never a change.

## Try it

In the Pocket Editor, change a word with `ciw`, type a new one, and `<Esc>`. Move to the middle of another word and press `.`. Then `u` twice, and watch the panel: the undo count goes down and the redo count goes up. Delete a letter with `x`, and the redo count drops to zero.
