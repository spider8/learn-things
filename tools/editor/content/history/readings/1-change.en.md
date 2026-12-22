# A change is the unit
summary: Why one u takes back a whole cwazul<Esc>, how the editor turns commands into changes, and how undo and the dot share that idea.

## What one u takes back

With the cursor on the `v` of `cor = verde`, type `cwazul<Esc>`. The editor went through six states: the word deleted, then `a`, `az`, `azu`, `azul`, and the cursor stepping back. Press `u` once, and `verde` is back. Not `azu`, not an empty word: the whole command is gone, because to the person who typed it, it was one thing.

That is the idea of this part. The unit of undo, and of repeat, is the **change**: one command, from its first key to the end of what it typed.

## Where changes come from

The editor has no special code for undo inside each command. It watches from outside:

```
before a command      remember the text and the cursor
run the command       d, c, p, i...<Esc>, whatever it was
after the command     if the text is different, push one change
```

A command in Insert mode is not over until `<Esc>`, so `cwazul<Esc>` makes one change and not five. A command that changed nothing, like `w` or `y`, pushes nothing, and `u` never stops on it. Vim has exceptions: a `dh` in column 0 deletes nothing and still leaves a step, which `u` uses up without changing the text. The editor in this course does not copy that.

Each change is a snapshot: the whole text before and after. That makes `u` and `<C-r>` trivial to apply, replace the text with one or the other, and leaves one question for the editor: where to put the cursor. Vim answers it from the lines that changed, with rules that took the course a few rounds against the real Vim to match; the reference layer keeps them, so the history piece stays small.

## Undo and the dot are the same idea

Undo needs to know where a change starts and ends. So does the dot. When a change finishes, the editor keeps two things about it:

```
for undo    the text before and after          { before, after, cursor }
for .       the keys that made it              { command, typed }
```

The history piece keeps the first, in two stacks. The repeat piece keeps the second, and turns it back into keys when `.` is pressed. Neither knows what the command did: one knows the text, the other the keys, and that is enough.

## Not everything is a change

`y` copies without changing the text, so it is not a change: `.` after `yy` repeats the change before it, as in Vim. `u` and `<C-r>` change the text but are not changes either: they move through the history, and the dot cannot repeat them. Moving the cursor is never a change.

## Try it

In the Pocket Editor, change a word with `cw`, type a new one, and `<Esc>`. Move to another word with `w` and press `.`. Then `u` twice, and watch the panel: the undo count goes down and the redo count goes up. Type anything new, and the redo count drops to zero.
