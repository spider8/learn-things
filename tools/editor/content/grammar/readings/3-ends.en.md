# Where a command ends
summary: Exclusive, inclusive and linewise; the exceptions Vim documents, like cw and dw at the end of a line; and what the register remembers.

## Three kinds of range

A motion says where the cursor goes. An operator needs more: which characters to take. The answer depends on the **kind** of the motion, and every motion in Vim has one of three. Linewise motions (`j`, `k`, `G`) move between lines and take whole lines, which is why `dj` behaves the same from any column. Exclusive and inclusive motions take characters, and only disagree about one of the ends:

```figure range-kinds
What `d` takes with each motion, from the `i` of `dois`, the two in *one two three*; the line below, `mais uma`, is *one more*. The hollow dot is the end, which stays out. Compare the ones that go backward.
```

`:help exclusive` says which end that is: the last character towards the end of the text. An exclusive motion leaves it out, and an inclusive one takes it. When the motion goes forward, that character is the one it stops on: `dw` does not touch the next word, and `df,` takes the comma. When it goes backward, it is the character under the cursor. So `db` on the `i` of `dois` leaves the `i`, `dF,` deletes back to the comma and leaves the character of the cursor, and `dge`, which is inclusive, takes the one under the cursor too.

Inside the editor both become the same thing: a start that is in and an end that is out. From column 5, `dw` is the range from 5 to 8. `de` stops in column 6 and, being inclusive, adds one: from 5 to 7. Nearly all code keeps ranges this way, because three questions come for free. The size is the end minus the start, two neighboring ranges touch without repeating a character, and an empty range is one whose end equals its start.

An inclusive motion has no way to say "nothing", and an empty line is where that shows. `$` promises to take the last character, and there is none. Adding one would go past the end of the line and take the newline. Piece 12 settles it with a limit: the end of the range never goes past the end of the line, and `d$` on an empty line deletes nothing.

The kind belongs to the motion. That is the whole trick of part 3: operators never need to know which motion they got.

## The exceptions

The plain rules give a few answers that people do not want, and Vim adjusts them. `:help cw`, `:help exclusive` and `:help d` describe them, and the pieces of the course implement each one:

```figure range-exceptions
Pick a command: the range the motion gives, and what Vim's rule does to it. The last line of `d3w`, `fim`, is *end*.
```

Each one has its own rule. `cw` and `dw` belong to the word motions, in piece 9: with an operator waiting, `w` stops at the end of the line instead of going on to the one below, so `dw` never eats a newline. `db` is the rule of `:help exclusive`: an exclusive range that ends in column 0 of a later line stops at the end of the line above, and becomes linewise if it started in the indent. `d3w` is Vi's old rule: a `d` across lines, from the indent to the end of a line, takes whole lines. Those two live in piece 12. `dh` and `dl` belong to the cursor motions, in piece 6.

## Empty ranges

Some commands cover nothing: `dh` in column 0, `x` on an empty line, `di(` in `()`. Vim treats them differently by operator, and the tests check each case against it. `d` leaves the text and the register alone. `c` enters Insert mode without deleting anything, so `ci(` in `f()` types between the brackets. `y` puts an empty text in the register.

## What the register remembers

The register keeps the text and one more fact: whether it was taken as lines. That fact decides how `p` puts it back.

```figure register-put
The same `p`, with a register of lines and one of characters. In green, what was put.
```

So `ddp` swaps two lines and `xp` swaps two characters, with the same `p`.

A text taken as lines already ends in a newline, so the extra fact looks redundant. It is not, because a range of characters can end in a newline too. In Vim, at the start of a line `dois` that has another below it, `v$y` selects to the end with the newline included, and keeps `dois` and a newline as characters. `yy` keeps the same text as a line. Put with `p` on the `u` of a line `um`, the first splits the word into `udois` and `m`, and the second puts `dois` below it, whole.

This editor has a single register, and all three operators fill it. That sets a trap: in `um dois tres`, yank `dois` with `yiw`, go to `tres` with `w`, delete it with `diw` and put with `P`. What comes back is `tres`, because `d` wrote over what `y` had kept. Vim does the same and offers a way out: the register `"0` only keeps what `y` yanked, and `"0P` puts `dois`.

## Where the cursor lands

Every operator also decides where the cursor goes, and the answers are Vim's, checked by the tests:

```figure cursor-landing
Pick a command and see where the cursor lands. In green, what was put.
```

## Try it

In the Pocket Editor, put the cursor on the last word of a line and press `dw`: the newline stays. Press `u`. Then go to the start of a line, count the words up to the end of the next line, and delete them with a count, like `d3w`: the whole lines go.
