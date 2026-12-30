# Repeat
concept: the dot: remember the last change with what was typed, and replay it with a new count
role: the multiplier

`.` repeats the last change. Change one word with `cwazul<Esc>`, move to another word, press `.`, and it becomes `azul` (blue) too. This works because a change in Vim is a complete sentence: the command and, when it entered Insert mode, every key typed until `<Esc>`. To repeat it, the editor feeds the same keys back to itself, one by one, and stops at the first one that fails.

Two pieces. `isChange(command)` says which commands `.` remembers: every operator except `y` (yanking changes nothing), and the actions that change the text or start typing: `i a I A o O` and `p P`. Motions, `u`, `<C-r>`, `.` itself and `:` are not changes. The editor keeps the last change as `{ command, typed }`, with `typed` holding the keys of Insert mode, `<Esc>` included.

`dotKeys(change, count)` turns it back into keys. The command comes back in the notation it was typed: the count as digits, then the action, or the operator followed by its motion and the character after `f t F T`. A line motion `_` was typed as the operator twice, so `dd` comes back as `d d`. The typed keys go at the end, in a new array: the stored change stays as it was, so the dot can be pressed again. A count typed before the dot **replaces** the count of the change, it does not multiply it: after `2dw`, `3.` deletes three words, not six, and `1.` deletes one. The stored count comes back in full, even when it is 1: `d1G` deletes up to the first line, and `dG` down to the last.

What comes ready for this piece:

```ts
type Command = {
  count: number | null;
  op: string | null;
  motion: string | null;
  arg: string | null;
  action: string | null;
};
```

- It is the `Command` of piece 11: `count` is `null` with no count, `motion` is `_` for `dd`, `cc` and `yy`, and `action` is the command with no motion.

## Hints
- In `isChange`, check `command.op` first: if there is one, the answer is whether it is not `'y'`. Otherwise look at `command.action`.
- The count to use is `count ?? change.command.count`; `String(n).split('')` gives its digits.
- A motion like `iw` or `gE` is two keys: split it into characters.
- Do not change `change.typed`: return a new array, with `concat`.

## Reading: The most useful key
The dot is what makes Vim's commands worth composing carefully. A change written as a sentence, `ciw` instead of `bcw` or `xxxxi`, repeats correctly wherever the cursor is in the next word. Drew Neil's book on Vim calls this the dot formula: one key to move, one key to repeat.

Vim keeps the keys of the last change in a buffer called the redo buffer, filled as the command is typed and replayed by `.` as if typed again. That is the same thing this piece does, and why the dot knows nothing about what the command meant: it only knows the keys.

And when the command fails? After `ci"azul<Esc>`, a `.` on a line without quotes finds nothing to change. If the editor went on with the keys left over, the `a` of `azul` would enter Insert mode and `zul` would land in the text. Vim throws away the rest of the buffer at the first command that fails, and the ready-made layer of this editor does the same with the keys your piece returns. The text stays as it was, and the next `.` still repeats `ci"azul`.

The count rule comes from Vi. A new count replaces the old one so that `.` with a count means "do this again, this many times", which is the question people ask.

## Rules
- Operators other than `y`, `i a I A o O` and `p P` are changes; motions, `u`, `<C-r>`, `.` and `:` are not.
- A dot that fails drops the keys that were left and does not forget the change.
- The keys of a change are its count, its command, and then what was typed in Insert mode.
- `_` comes back as the operator typed twice.
- A count before `.` replaces the change's count.
