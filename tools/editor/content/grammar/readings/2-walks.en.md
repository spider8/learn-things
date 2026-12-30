# Walking the text
summary: The classes of characters, the place after the end of a line, the four word walks, and how % and text objects find both ends of a range.

## A word is a run of one class

`w` takes the cursor to the next word, so the first question is what a word is. Splitting at spaces alone will not do for code: in `foo.bar = "olá"` (`olá` is hello), the name `bar` would be stuck to the dot, and no key would stop on it. Vim gives each character a **class**: 0 for blanks (space and tab), 2 for letters, digits and `_`, 1 for everything else, which is punctuation. A word is a run of neighbors of the same class, as long as it is not class 0. `foo.bar` has three: `foo`, `.` and `bar`.

`W` knows only two classes, blank and not blank, and to it `foo.bar` is a single **WORD**. Nothing else changes. The walk of `W` is the walk of `w` with another answer to "are these two characters of the same class?", which is why piece 9 writes each walk once, with a `big` parameter.

## The end of a line is a place too

Walking by words means crossing lines, and knowing when one is over. The line `um` (one) has characters in columns 0 and 1. Column 2 is a place with no character, the end of the line, and the `Walker`, which moves one step at a time, stops there too. The number `inc()` returns tells what happened in the step:

```figure walker-steps
The `Walker` moving one character at a time, over the lines `um` (one) and `oi` (hi) with an empty one between, with the number `inc()` returns. The dashed cell is the end of the line.
```

The end of a line counts as a blank. With `um` on one line and `oi` on the next, there is no space between them, and that blank is what keeps `w` from reading `umoi`. An empty line is a case of its own: all it has is the place at the end, and Vim counts it as a word (`:help word`), so `w` and `b` stop on it. Without that rule they would go right past the line that separates two paragraphs.

## Four walks over the same classes

With the classes and the `Walker`, each word motion is an order of skips:

- `w` skips what is left of its run, then the blanks. It stops at the start of the next run.
- `b` steps back once, goes back over the blanks, back over the run, and then one step forward: the only way to know a run is over is to have left it.
- `e` steps forward once, skips the blanks, goes to the end of the run, and back one, for the same reason.
- `ge` goes back over its run, then over the blanks. It stops at the end of the run before.

```figure word-stops
The classes of the characters and the stops of each motion, marked below. `olá` is *hello*, and `fim` is *end*. Press `w` to the end, go back to the start and press `W`.
```

The first step of `e` looks unnecessary, and it is what makes `e` move at all. On the last `o` of `foo` the cursor is already at the end of a word; a search that began there would find that same place, and `e` would never leave it. `b` has the same problem at the start of a word, and the same way out.

A motion fails when it has nowhere to go, and the edge is thin. On the `f` of `fim`, the last word of the text, `w` goes to the `m` and succeeds. On the `m`, another `w` fails, because its first `inc()` already returns 2 on the last line. As for the cost, a walk reads each character it passes once: what counts is the distance, not the size of the file.

## Counting to find the pair

`%` on a `(` goes to the `)` that closes it. In `f(a, (b), c)`, the first `)` after column 1 is in column 7, but it closes the inner `(`. Looking for the next `)` is wrong as soon as one pair sits inside another. What works is counting how many are open: a `(` adds one, a `)` takes one away, and the pair is where the count is back to zero.

```figure bracket-depth
`%` counts opening and closing brackets until the count is back to zero. Click another bracket to start from it.
```

At each step, the count is how many brackets have opened since the start and still have no pair. The one it started from is the first to enter the count and the last to leave, so zero can only show up at its pair. Going backward from a `)`, the count is the same with the roles swapped.

The second line of the figure shows the limit. In `f(")", x)` there is a `)` inside a quoted text, and to piece 10 it is a bracket like any other. Vim ignores the ones inside double quotes and gets this case right. Neither understands the language of the file: a bracket inside a comment still fools both, and fixing that takes a parser, like the ones in the Parsers course.

## Finding around, not from here to there

A motion only has to find one end, because the other is the cursor. A **text object** has to find two, and the cursor may be neither. `iw` looks back for the start of the word and forward for its end, with the same classes as `w`. `i"` looks for a quote on each side. `i(` walks back to a `(` that nobody closed, with the count of the last section, and from there to its pair.

```figure text-object-lab
What each object finds around the cursor. `soma` is *sum*, and `um dois` is *one two*. Click another letter and see what changes, and what does not.
```

Each object comes in two sizes: `i` takes the thing, and `a` also takes what surrounds it, be it brackets, quotes or spaces. The space in `aw` is there to keep the sentence right. In `um dois tres` (one two three), `diw` on `dois` leaves two spaces in a row, and `daw` leaves `um tres`. It prefers the space after the word. When there is none, as at the end of a line or before a comma, it takes the one before, and `daw` on the `dois` of `um dois` leaves `um`, with no stray space at the end.

Because an object does not depend on which letter the cursor is on, the same command works anywhere in the word. Part 4 builds on that: a `ciw` repeated with the dot works where a repeated `cw` ruins the word.

## Try it

In the Pocket Editor, go to the first line with `gg` and press `w` until you leave it, counting the stops. Go back with `gg` and do the same with `W`. Then go back once more and, from column 0, press `ci"`: the cursor was nowhere near the quotes, and the text between them is gone.
