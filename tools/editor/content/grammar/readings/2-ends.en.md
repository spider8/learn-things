# Where a command ends
summary: Exclusive, inclusive and linewise; the exceptions Vim documents, like cw and dw at the end of a line; and what the register remembers.

## Three kinds of range

A motion says where the cursor goes. An operator needs more: which characters to take. The answer depends on the **kind** of the motion, and every motion in Vim has one of three:

```
text: um dois tres, cursor on the d of dois

dw   exclusive   up to the t, not including it      "dois "
de   inclusive   up to the s, including it          "dois"
dj   linewise    this line and the next, whole      "um dois tres\n..."
```

Exclusive motions are the ones that go to the start of something (`w`, `b`, `0`, `h`), and leaving the end out is what makes `dw` take the word and its space without touching the next word. Inclusive motions go to the last character of something (`e`, `$`, `f`), and taking the end is what makes `df,` take the comma. Linewise motions move between lines (`j`, `k`, `G`), and taking whole lines is what makes `dj` behave the same from any column.

The kind belongs to the motion. That is the whole trick of part 3: operators never need to know which motion they got.

## The exceptions

The plain rules give a few answers that people do not want, and Vim adjusts them. `:help cw`, `:help exclusive` and `:help d` describe them, and the pieces of the course implement each one:

```
cw       on a word changes to its end, like ce: the space stays
dw       on the last word of a line stops at the end of the line
db       in column 0 deletes the word above and leaves the newline
d3w      from the indent to the end of another line takes whole lines
dh       in column 0 does nothing, without an error
dl       on the last character still takes it
```

Each line has its own rule. The first two belong to the word motions, in piece 9: with an operator waiting, `w` stops at the end of the line instead of going on to the one below, so `dw` never eats a newline. `db` is the rule of `:help exclusive`: an exclusive range that ends in column 0 of a later line stops at the end of the line above, and becomes linewise if it started in the indent. `d3w` is Vi's old rule: a `d` across lines, from the indent to the end of a line, takes whole lines. Those two live in piece 12. The last two belong to the cursor motions, in piece 6.

## Empty ranges

Some commands cover nothing: `dh` in column 0, `x` on an empty line, `di(` in `()`. Vim treats them differently by operator, and the tests check each case against it. `d` leaves the text and the register alone. `c` enters Insert mode without deleting anything, so `ci(` in `f()` types between the brackets. `y` puts an empty text in the register.

## What the register remembers

The register keeps the text and one more fact: whether it was taken as lines. That fact decides how `p` puts it back.

```
yy then p    the line goes below the cursor's line, whole
yw then p    the word goes after the cursor, inside the line
```

So `ddp` swaps two lines and `xp` swaps two characters, with the same `p`.

## Where the cursor lands

Every operator also decides where the cursor goes, and the answers are Vim's, checked by the tests:

```
d, c over characters    the start of the range
dd                      the first non-blank of the line that moved up
y                       the start of the range (yy keeps the column)
p of characters         the last character put
                        (the first, when they span lines)
p of lines              the first non-blank of the first line put
```

## Try it

In the Pocket Editor, put the cursor on the last word of a line and press `dw`: the newline stays. Press `u`. Then go to the start of a line, count the words up to the end of the next line, and delete them with a count, like `d3w`: the whole lines go.
