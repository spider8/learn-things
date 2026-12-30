# Words
concept: w b e ge and W B E gE: three classes of characters, walks that cross lines, and cw
role: the motions everyone uses

To Vim, a line is made of runs of characters of the same **class**. Blanks (space and tab) are class 0. Word characters (letters, digits, `_`, and accented letters like `ç`) are class 2. Everything else, the punctuation, is class 1. A **word** is a run of class 1 or of class 2, so `foo.bar` is three words: `foo`, `.` and `bar`. A **WORD**, for `W B E gE`, only knows blanks and the rest, so `foo.bar` is one WORD. The end of a line counts as a blank.

Write `charClass(ch, big)` first. Then the four walks, which are ports of four functions in Vim's `src/textobject.c`, each moving a `Walker` `count` times and returning `false` when it had nowhere to go. Vim's have two more parameters, which no command of the course uses and were left out:

- `forwardWord` (Vim's `fwd_word`, for `w`): skip the rest of the current run, then skip blanks, stopping at an empty line, which counts as a word. With `eol`, used when an operator waits, the last word stops at the end of its line instead of crossing to the next. It returns `false` only when the first step of a word of the count cannot leave where it was: the cursor on the last character of the text, or after it. If the text ends on the way, while it skips the run or the blanks, it returns `true`: in `um` (one), without `eol`, it goes from column 0 to 2 and returns `true`; from column 1, it goes to 2 and returns `false`.
- `backWord` (`bck_word`, for `b`): step back once, skip blanks back (stopping at an empty line), then back over the run, and one step forward again onto its first character.
- `endWord` (`end_word`, for `e`): step forward once. If that is still the same run, go to its end; otherwise skip blanks and go to the end of the next run. Then one step back, onto the last character. With `stop`, which `cw` uses, a cursor already on the last character of a word stays there. With `empty`, which the text objects of piece 14 use, the walk stops on an empty line instead of crossing it.
- `backEndWord` (`bckend_word`, for `ge`): back over the current run, then back over blanks; it lands on the last character of the word before.

A `Walker` is a position that moves one character at a time and can stand on the end of a line, the spot after its last character, where `w.char()` is `''`. The number `w.inc()` returns tells what the step found:

```figure walker-codes
What `w.inc()` returns at each step. The dashed cell is the end of the line.
```

`w.dec()` returns 0 when it moved back inside the line, 1 when it went up to the end of the line above, and -1 at the start of the text.

Last, `wordMotion` builds the motions: `w W` are exclusive, `e E ge gE` inclusive, `b B` exclusive. Two of Vim's exceptions live here. `cw` on a word changes to its end, like `ce` (with `stop`, so on the last character it changes just that one). And a motion that ends on the end of a line moves back one character and becomes inclusive, which is how `dw` on the last word of a line deletes it without taking the newline.

As in piece 6, the `want` of each motion is the column where it lands. Its `ok` is what the walk returned. When it is `false`, the editor beeps and drops the command, but the cursor stays where the walk got to. `w` on the last word of the text takes the cursor to its last character with `ok: true`; from there, another `w` returns `false`. The exception is `w` and `e` (and `W` and `E`) with an operator waiting: they always answer `ok: true`, so `dw` on that last character deletes it. `db` at the start of the text still fails.

What comes ready for this piece:

- `new Walker(doc, pos)` makes the `Walker`. `w.row`, `w.col` and `w.pos` say where it is, and `w.doc` is the document it walks on.
- `doc.lineCount()`: how many lines the text has. `doc.isEmptyLine(row)`: the line has no characters at all.
- `before(a, b)`: position `a` comes before `b`. `isBlank(ch)`: `ch` is a space or a tab.
- `Pos`, `Motion` and `MotionContext` are those of piece 6.

## Hints
- `charClass`: `''`, `' '`, `'\t'` are 0; with `big` everything else is 1; otherwise test the character code for `0-9`, `A-Z`, `a-z`, `_` and anything from `0xC0` up (the accented letters), which are 2.
- With `const cls = () => charClass(w.char(), big)` at the top of each walk, `const start = cls()` keeps the class it started on. "Skip the run" is `while (cls() === start) w.inc()`; "skip blanks" is `while (cls() === 0)`.
- An empty line is `w.col === 0 && w.doc.isEmptyLine(w.row)`. `forwardWord` and `backWord` stop on it; `endWord` only with `empty`.
- In `forwardWord`, look at the first `inc()` of each turn of the count: if it returns -1, or returns 1 or 2 with the walker on the last line of the text, there is no next word, and the answer is `false`. In the `inc()` calls after it, a -1 only ends the walk, with `true`. With `eol`, any jump to the next line while on the last count ends the walk with `true`.
- In `wordMotion`, `cw` becomes `ce` only when the cursor is on a non-blank. Then, if the walker moved forward and stands where `w.char()` is `''`, take one column back and make the motion inclusive.

## Reading: What Vim calls a word
`:help word` defines it in one sentence: a sequence of letters, digits and underscores, or a sequence of other non-blank characters. What counts as a letter below code 256 comes from the `iskeyword` option, which is why `w` stops at different places in different file types. This course fixes it to letters, digits, `_` and everything from `0xC0` up. That is right for accented letters and an approximation for the rest: Vim puts curly quotes, dashes and `…` with the punctuation, and gives emoji and Chinese characters classes of their own.

The walks are close ports of Vim's code, return values and all, because the corner cases are where an editor that looks like Vim stops behaving like it: a word at the end of the file, an empty line between two paragraphs, a count that runs out of words. The last two tests run word motions recorded from the real Vim, alone and with operators, on the course's sample texts.

`cw` is an exception that comes from Vi. Changing a word was meant to change the word, not the word and the space after it, so `cw` behaves like `ce`, and `:help cw` documents it.

## Rules
- Blanks are class 0, punctuation 1, word characters 2; for WORDs, only blanks and the rest.
- The end of a line counts as a blank, and an empty line counts as a word.
- `w` and `b` are exclusive; `e` and `ge` are inclusive.
- `cw` on a non-blank is `ce`.
- `ok` says whether the walk had where to go; `w` and `e` with an operator always succeed.
- A motion that lands on the end of a line steps back and becomes inclusive.
