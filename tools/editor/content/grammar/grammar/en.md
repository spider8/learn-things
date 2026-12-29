# Command reader
concept: the grammar of a Normal mode command: count, operator, count, motion or text object
role: the parser

A Normal mode command is a sentence with a fixed grammar:

```figure command-grammar
A dashed word may be missing. A second count only comes after an operator.
```

`dw` is an operator and a motion. `2d3w` has two counts, and they **multiply**: it deletes six words. `dd` repeats the operator, which means the whole line, the motion Vim calls `_`. `diw` is an operator and a text object, `i` or `a` followed by what the object is. `p`, `u`, `i` and the other actions take no motion at all. Some keys are shortcuts for a whole sentence: `x` is `dl`, `X` is `dh`, `D` is `d$`, `C` is `c$`, `s` is `cl`, `S` is `cc`, and `Y` is `yy`.

These are all the words the reader has to know:

```figure command-words
Every key the reader knows, by role. A shortcut stands for the command beside it.
```

The editor collects keys until they make a command. After each key it calls `parseCommand(keys)` with all the keys so far, and you answer one of four things: `pending` (it needs more keys, like after `d` or `d2` or `f`), `done` with the command read, `cancel` if an `<Esc>` came, or `invalid` if the keys can never make a command, like `Q`. After an operator only a count, the same operator again, a motion or an object can come: `dp`, `dx` and `dc` are `invalid`, although `p`, `x` and `c` alone are commands. On `invalid` the editor beeps and starts over.

Write `parseCommand`. A command comes back as `{ count, op, motion, arg, action }`: `count` is `null` when no count was typed, `arg` is the character after `f t F T`, and the motion of a text object is its two keys, `iw` or `a"`. Bracket objects have several names (`i(`, `i)` and `ib` are the same object), and the reader always gives back the opening bracket: `i(`, `i[`, `i{`, `i<`.

One catch: `0` is a digit and a motion. A `0` that starts a count would be meaningless, so a `0` that does not continue a count is the motion `0`, while the `0` in `10j` is part of the count.

What comes ready for this piece:

```ts
type Command = {
  count: number | null;
  op: string | null;
  motion: string | null;
  arg: string | null;
  action: string | null;
};
type Parsed =
  | { status: 'pending' }
  | { status: 'cancel' }
  | { status: 'invalid' }
  | { status: 'done';
      command: Command };
```

- `count` is `null` when there was no count. `op` is `d`, `c` or `y`. `motion` is the motion or the object: `w`, `gg`, `_`, `iw`, `a(`. `arg` is the character after `f t F T`. `action` is a command that takes no motion: `i`, `p`, `u`, `.`.

## Hints
- Read with an index `i` over `keys`. A small `readCount()` reads digits into a number and returns `null` if there were none, refusing a leading `0`.
- After the first count: the shortcuts and the actions finish the command at once. An operator reads a second count and then its motion.
- Whenever you need one more key and `i === keys.length`, the answer is `pending`.
- The total count is `null` if neither count was typed, and otherwise `(first ?? 1) * (second ?? 1)`.
- Two-key motions start with `g` (`gg`, `ge`, `gE`) or with `f t F T` followed by any character. Check `<Esc>` before anything else.

## Reading: A grammar, not a list
Most editors have a list of commands: one key combination, one action. Vim has a grammar, and the difference is multiplication. With 3 operators, two dozen motions and 20 text objects, a list would need more than a hundred entries; the grammar needs fewer than fifty words and one rule, and every new motion works with every operator at once.

Vim reads commands in `normal.c`, one key at a time, keeping the count and the pending operator in a structure called `cmdarg_T`. The reader here takes the whole list of keys each time instead, which is simpler to test: the same keys always give the same answer.

The Pocket Editor shows the pending keys in its status line and in the panel, so you can watch a sentence being read: type `2`, `d`, `3`, and the editor is still waiting; `w` finishes it.

## Rules
- A command is `[count] [operator [count]] motion`, or `[count] action`.
- Two counts multiply; no count is `null`.
- An operator typed twice means its line: the motion `_`.
- After an operator, another operator, an action or a shortcut is `invalid`: `dc`, `dp`, `dx`.
- `i` and `a` after an operator read an object; bracket objects are named by the opening bracket.
- `0` is a motion unless it continues a count; `<Esc>` cancels.
