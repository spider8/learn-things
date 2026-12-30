# Why modes
summary: From ed to vi on a 300-baud line, what Normal mode buys, the state machine behind the modes, and the rules of where the cursor stands.

## Editing by command

Before screens, editors were commands. `ed`, written by Ken Thompson for the first Unix around 1970, shows nothing unless asked: `3p` prints line 3, `s/old/new/` changes it, and `a` starts appending lines until a line with a single dot. The keyboard either gives commands or types text, never both at once. That is already two modes.

In 1976 George Coulouris, a lecturer in London, turned `ed` into `em`, an editor for video terminals. At Berkeley, the graduate students Bill Joy and Chuck Haley started from `em` to make `en`, which became `ex`. Joy later gave `ex` a visual mode that showed a screenful of the file and let you move through it. That visual mode is `vi`, and to this day `:` in Vim gives you an `ex` command line.

## 300 baud

Joy wrote much of `vi` at home, on a Lear Siegler ADM-3A terminal connected through a 300-baud modem, which here means 300 bits per second. Each character costs 10 bits, because it travels with a start bit and a stop bit, and that leaves 30 characters per second. A full screen of 24 lines by 80 columns holds 1,920 characters: **64 seconds** to paint. One line of 80 takes 2.7.

```figure repaint-budget
How long painting the `vi` screen took over the modem. Change the speed.
```

That arithmetic explains much of what `vi` is. A good command said a lot in few keys and made the editor send little back: `dw` is two keys for a whole word, and only the rest of that line has to be written again. Repainting only what changed, which in the previous chapter was a saving, was here the difference between using the editor and waiting for it.

The ADM-3A also explains the keys. It had no separate arrow keys: the arrows were printed on `H`, `J`, `K` and `L`. And the Escape key was where Tab is on keyboards today, under the left pinky, which made leaving Insert mode a short reach.

## What Normal mode buys

In a modeless editor every letter types itself, so commands need modifier keys: Ctrl, Alt, Command. In Normal mode, letters are free to be commands, and there are a lot of letters. That is what makes the grammar of part 3 possible: `d` is an operator and `w` a motion, and `d2w`, `c$`, `yiw` are sentences made of them.

It also makes the commands composable and repeatable. A change is a unit, so `.` can repeat it and `u` can take it back whole, which part 4 builds.

## A mode is a state

A **mode** is the part of the state that decides what a key means. In Normal mode, `d` starts a delete; in Insert mode, `d` is the letter d; and after a first `d`, the second one means the whole line. The key is the same, and what changed is the state it landed in.

The editor of this course has three modes: Normal, Insert, and the command line that `:` opens. Inside Normal there is a fourth state, which the name of the mode does not show: after an operator, the editor is waiting for the motion. Vim calls it Operator-pending, and by its own count there are seven basic modes and seven more derived from them.

```figure mode-machine
The states of the editor and the keys that lead from one to the next, on the line `cor = verde` (color = green). Press the same key in different states.
```

Look at the roads out of Waiting. The same `w` leads back to Normal after a `d`, and to Insert after a `c`: the operator that was kept decides. That is why the pending keys are part of the state, and not just a detail of whoever reads the keyboard.

And notice that `<Esc>` leads to Normal from every state. An editor with modes needs a key like that, one that works without your knowing where you are.

## The case against

Larry Tesler, who worked on the Gypsy editor at Xerox PARC and later on the Lisa and the Macintosh, spent much of his career against modes; his license plate read NO MODES. His point is real: what the keys mean depends on a state you have to keep in your head, and typing into the wrong mode does damage. Every Vim user has typed a sentence in Normal mode and watched it run as commands.

Vim's answer is to show the mode and to make the way back cheap. `<Esc>` in Normal mode does nothing harmful, so pressing it when in doubt is a habit, and `u` takes back whatever happened. The Pocket Editor shows the mode in its status line and changes the shape of the cursor, which Vim can also do in terminals that allow it, once configured.

## Where the cursor stands

Normal and Insert disagree on what the cursor is:

```figure cursor-modes
The same column in the two modes, over the word `dois` (two). Move it to the end and see where they part.
```

From that follow the rules of the pieces of this part. In Normal mode the cursor can be on the last character but not after it, so on `dois` the largest column is 3, and on an empty line the only column is 0. In Insert mode column 4 is valid, the end of the line. Entering Insert mode with `a` moves the bar to the right of the block; leaving it with `<Esc>` moves the block to the left of the bar.

Six keys enter Insert mode, and each picks a place to start:

```figure insert-entries
Where typing starts with each of the six keys, and where `<Esc>` leaves the cursor.
```

`<Esc>` always steps back one column, unless it is already on column 0. That is why `i<Esc>` walks to the left every time you repeat it, and `a<Esc>` stays in place.

## The column the cursor wants

The cursor is on column 4 of a line and goes down to an empty one. Only column 0 exists there, so that is where it stops. If the editor kept nothing but that position, the next `j` would stay on column 0, and crossing an empty line would lose your place.

So the editor keeps two columns: the cursor's, and the **wanted column**, which the code calls `want`. `j` and `k` go to the wanted column, or to the last one of the line if the line is short, and leave `want` alone. Every key that moves sideways does the opposite: it puts the cursor where it likes and copies that column into `want`. Vim measures that column on the screen, and this course counts characters of the text. The two only part ways when one of the lines has a tab or a wide character, such as an emoji: there `j` in Vim lands right below where the cursor was, and here it lands on the character with the same number.

```figure wanted-column
Where the cursor is, and the column it wants. Go down through the short line and the empty one.
```

`$` is a case of its own. It does not want column 5 but the end, wherever that is: `want` becomes infinite, and from there `j` and `k` go to the end of every line. The down arrow of nearly every editor uses this same idea, and that is why the cursor returns to its old column after a short line.

## Try it

In the Pocket Editor, put the cursor at the end of a line and press `a`: the bar goes after the last character. Type a word and press `<Esc>`: the block lands on the last letter. Press `j` and `k` through a short line, and watch the column come back. Then press `$` and go the same way.
