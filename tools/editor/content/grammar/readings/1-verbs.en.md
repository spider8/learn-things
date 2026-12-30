# Verb and object
summary: Why d + w is a sentence, how N operators and M motions make N × M commands, how keys become a command, and how the pieces of this part fit together.

## Commands as sentences

Read `d2w` out loud: delete two words. `ci"`: change inside quotes. `yap`: yank a paragraph. Vim's Normal mode is a small language, and its commands are sentences with a fixed grammar:

```figure command-sentence
Three commands read as sentences. The counts multiply: 2 × 3 is six words.
```

The verbs are the **operators**: `d` to delete, `c` to change, `y` to yank (copy). Vim has a dozen more, like `>` to indent and `gu` to lowercase; this course keeps the three that matter most. The nouns are **motions**, which say "from the cursor to there", and **text objects**, which say "this thing around the cursor".

## The multiplication

The grammar is the reason Vim has so many commands and so little to learn. Each operator works with each motion and each object:

```figure verb-noun
Pick any square to read the command it makes.
```

Learn one new motion and you have three new commands; write one new operator and every motion you know works with it. The code works the same way. Once part 3 is done, adding `gu` would take one function and the two keys in the command reader, and it would immediately work with `w`, `$`, `i"` and everything else.

## One key at a time

The editor does not receive `2d3w`. It receives `2`, and has to decide right away whether that is already a command. At each key, the reader of piece 11 reads all the waiting ones again, from the first, and gives one of four answers. `pending`: something is still missing. `done`: the command is whole. `cancel`: an `<Esc>` came. `invalid`: no command starts like this.

```figure command-reader
The command reader at each key: the slot it fills and the answer.
```

Reading everything again looks wasteful, and it is what keeps the reader simple. The answer depends only on the keys, so there is no halfway state to keep between one and the next, or to forget to clear. A command has half a dozen keys, and reading six again costs nothing anyone would notice.

`0` depends on what came before it. After a digit it continues the count, and `10j` goes down ten lines. With no digit before, it is the motion to column 0, and `d0` deletes back to the start of the line. The two readings never compete, because no count starts with zero.

The counts of `2d3w` multiply because each one counts something. `3w` is three words, and the `2` says to delete that twice: six words. If they added up, `2d3w` would delete five, and the sentence would not say what it seems to say.

## How a command runs

The pieces of this part split one command into steps, and the editor runs them in order:

```figure command-pipeline
A command going through the pieces, with what each one hands to the next. Positions are line:column, and the lines `um dois tres`, `mais uma` and `fim` are *one two three*, *one more* and *end*.
```

Without an operator, a motion just moves the cursor, and the range steps are skipped. That is why the motions of part 2 already work, and why they work with `d` as soon as the pieces of this part do.

## What the pieces own

- **words** (9) and **find** (10) are the motions that move by content: by words, to a character, to a bracket's pair. Together with the cursor motions of part 2 they are every motion of the course, and the next chapter shows how they walk.
- **grammar** (11) reads the keys into a command, so `2d3w` arrives as one command with a count of six.
- **ranges** (12) turns a motion into the text an operator works on, with the rules of the chapter Where a command ends.
- **operators** (13) changes the text and fills the register, and puts it back with `p`.
- **textobjects** (14) finds the nouns that are not motions: words, quotes, brackets, paragraphs. The next chapter covers it too.

## Why ports of Vim's code

The motions and objects of this part are close ports of the functions in Vim's `textobject.c` and `normal.c`, with the same structure and the same return values. That is a deliberate choice. A word motion written from its description would work on ordinary text and differ from Vim at the edges: the last word of the file, an empty line, a count larger than what is left. On the last word of the text, for example, `w` has no next word to reach, and it succeeds all the same: it takes the cursor to the last character. Only there does another `w` fail. No one-sentence description of `w` says that. Porting the code, and checking the port against more than 60,000 cases that the real Vim ran, is how the editor of this course behaves like Vim at the edges too. The tests of the pieces carry a sample of them, close to two thousand.

When a test fails, the step before it shows the screen of the first case where your piece and Vim disagree: the text, the keys, and where each one left the cursor.

## Try it

In the Pocket Editor, type `d` and look at the panel: the editor waits for a noun. Type `iw` and the word goes to the register. Then try the same noun with other verbs: `ciw` and a new word, `yiw` and `P`.
