# Why modes
summary: From ed to vi on a 300-baud line, what Normal mode buys, the case against modes, and the rules of where the cursor stands.

## Editing by command

Before screens, editors were commands. `ed`, written by Ken Thompson for the first Unix around 1970, shows nothing unless asked: `3p` prints line 3, `s/old/new/` changes it, and `a` starts appending lines until a line with a single dot. The keyboard either gives commands or types text, never both at once. That is already two modes.

In 1976 George Coulouris, a lecturer in London, turned `ed` into `em`, an editor for video terminals. At Berkeley, the graduate students Bill Joy and Chuck Haley started from `em` to make `en`, which became `ex`. Joy later gave `ex` a visual mode that showed a screenful of the file and let you move through it. That visual mode is `vi`, and to this day `:` in Vim gives you an `ex` command line.

## 300 baud

Joy wrote much of `vi` over a modem that carried about 30 characters per second, on a Lear Siegler ADM-3A terminal. Redrawing the screen took seconds, so a good command was one that said a lot in few keys and made the editor send little back. `dw` is two keys for a whole word, and the terminal only has to repaint one line.

The ADM-3A also explains the keys. It had no separate arrow keys: the arrows were printed on `H`, `J`, `K` and `L`. And the Escape key was where Tab is on keyboards today, under the left pinky, which made leaving Insert mode a short reach.

## What Normal mode buys

In a modeless editor every letter types itself, so commands need modifier keys: Ctrl, Alt, Command. In Normal mode, letters are free to be commands, and there are a lot of letters. That is what makes the grammar of part 3 possible: `d` is an operator and `w` a motion, and `d2w`, `c$`, `yiw` are sentences made of them.

It also makes the commands composable and repeatable. A change is a unit, so `.` can repeat it and `u` can take it back whole, which part 4 builds.

## The case against

Larry Tesler, who worked on the Gypsy editor at Xerox PARC and later on the Lisa and the Macintosh, spent much of his career against modes; his license plate read NO MODES. His point is real: a mode is invisible state, and typing into the wrong one does damage. Every Vim user has typed a sentence in Normal mode and watched it run as commands.

Vim's answer is to show the mode and to make the way back cheap. `<Esc>` in Normal mode does nothing harmful, so pressing it when in doubt is a habit, and `u` takes back whatever happened. The Pocket Editor shows the mode in its status line and changes the shape of the cursor, which Vim can also do in terminals that allow it, once configured.

## Where the cursor stands

The two modes disagree on what the cursor is:

```
Normal   on a character        u m [d] o i s      column 2 is the d
Insert   between characters    u m | d o i s      column 2 is before the d
```

From that follow the rules of the pieces of this part. In Normal mode the cursor can be on the last character but not after it, so on `dois` the largest column is 3, and on an empty line the only column is 0. In Insert mode column 4 is valid, the end of the line. Entering Insert mode with `a` moves the bar to the right of the block; leaving it with `<Esc>` moves the block to the left of the bar.

## Try it

In the Pocket Editor, put the cursor at the end of a line and press `a`: the bar goes after the last character. Type a word and press `<Esc>`: the block lands on the last letter. Press `j` and `k` through a short line, and watch the column come back.
