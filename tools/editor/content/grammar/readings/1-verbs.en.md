# Verb and object
summary: Why d + w is a sentence, how N operators and M motions make N × M commands, and how the pieces of this part fit together.

## Commands as sentences

Read `d2w` out loud: delete two words. `ci"`: change inside quotes. `yap`: yank a paragraph. Vim's Normal mode is a small language, and its commands are sentences with a fixed grammar:

```
[count] verb [count] noun
   2     d    3      w        delete six words
         c           i"       change inside the quotes
         y           ap       yank a paragraph
```

The verbs are the **operators**: `d` to delete, `c` to change, `y` to yank (copy). Vim has a dozen more, like `>` to indent and `gu` to lowercase; this course keeps the three that matter most. The nouns are **motions**, which say "from the cursor to there", and **text objects**, which say "this thing around the cursor".

## The multiplication

The grammar is the reason Vim has so many commands and so little to learn. Each operator works with each motion and each object:

```
          w     e     $     j     f,    iw    i"    ap
d        dw    de    d$    dj    df,   diw   di"   dap
c        cw    ce    c$    cj    cf,   ciw   ci"   cap
y        yw    ye    y$    yj    yf,   yiw   yi"   yap
```

Learn one new motion and you have three new commands; write one new operator and every motion you know works with it. The code works the same way. Once part 3 is done, adding `gu` would take one function and the two keys in the command reader, and it would immediately work with `w`, `$`, `i"` and everything else.

## How a command runs

The pieces of this part split one command into steps, and the editor runs them in order:

```
keys ──▶ parseCommand ──▶ { count, op, motion }
                               │
            cursorMotion / wordMotion / findMotion / textObject
                               │
                         { to, kind }
                               │
                        operatorRange ──▶ { start, end } or { first, last }
                               │
                        applyOperator ──▶ text changed, register filled
```

Without an operator, a motion just moves the cursor, and the range steps are skipped. That is why the motions of part 2 already work, and why they work with `d` as soon as the pieces of this part do.

## What the pieces own

- **words** (9) and **find** (10) are the motions that move by content: by words, to a character, to a bracket's pair. Together with the cursor motions of part 2 they are every motion of the course.
- **grammar** (11) reads the keys into a command, so `2d3w` arrives as one command with a count of six.
- **ranges** (12) turns a motion into the text an operator works on, with the rules of the next chapter.
- **operators** (13) changes the text and fills the register, and puts it back with `p`.
- **textobjects** (14) finds the nouns that are not motions: words, quotes, brackets, paragraphs.

## Why ports of Vim's code

The motions and objects of this part are close ports of the functions in Vim's `textobject.c` and `normal.c`, with the same structure and the same return values. That is a deliberate choice. A word motion written from its description would work on ordinary text and differ from Vim at the edges: the last word of the file, an empty line, a count larger than what is left. Porting the code, and checking the port against more than 60,000 cases that the real Vim ran, is how the editor of this course behaves like Vim at the edges too. The tests of the pieces carry a sample of them, close to two thousand.

When a test fails, the step before it shows the screen of the first case where your piece and Vim disagree: the text, the keys, and where each one left the cursor.

## Try it

In the Pocket Editor, type `d` and look at the panel: the editor waits for a noun. Type `iw` and the word goes to the register. Then try the same noun with other verbs: `ciw` and a new word, `yiw` and `P`.
