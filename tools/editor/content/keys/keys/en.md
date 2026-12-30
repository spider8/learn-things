# Keys
concept: a keyboard event becomes a key name, and a test's notation becomes a list of keys
role: the way in

Everything an editor does starts with a key. The browser describes each key press with a `KeyboardEvent`, and its `key` field already says what the key typed: `'x'`, `'X'` with Shift, `'ç'`, or a name like `'Escape'` and `'ArrowLeft'` for keys that type nothing. The editor wants one short name per key, in the notation of Vim: `x`, `<Esc>`, `<CR>`, `<C-r>`.

Write `keyName`. A key that types one character is its own name. `Escape`, `Enter`, `Backspace`, `Tab`, `Delete` and the four arrows become `<Esc>`, `<CR>`, `<BS>`, `<Tab>`, `<Del>`, `<Left>`, `<Right>`, `<Up>` and `<Down>`. With Control held, a character becomes `<C-` plus the lowercase letter and `>`, and Ctrl-`[` is `<Esc>`, as in every terminal. Option (`altKey`) needs nothing from you: on a Mac it makes the key type another character, and `key` already says which one. Everything else gives `null` and the editor ignores it: any key held with Command, arrows included, which belong to the app's menus; the `Dead` key that a Brazilian keyboard sends for an accent, which waits for the letter after it; a key with a name held with Control, like Ctrl-`←`; and modifier and function keys alone.

The tests write keys the other way around, as text: `d2w`, `cwazul<Esc>` (`azul` is blue). Write `parseKeys`, which turns that notation into the list of key names. A name between `<` and `>` is one key, without regard to case (`<esc>` is `<Esc>`). The names are the ones `keyName` returns, plus `<lt>`, which is the key `<` itself. A `<` that does not start a known name is just the key `<`, the way `f<` searches for one.

## Hints
- A table from the browser's names to Vim's covers the named keys: `{ Escape: '<Esc>', Enter: '<CR>', ... }`, and `e.key in table` checks it.
- Test the order: Command first (it always wins), then `Dead`, then Control, then the table, and finally `e.key.length === 1`.
- In `parseKeys`, at a `<` look for the next `>`, take the name in between with `toLowerCase()`, and check it against a table of names; `/^c-(.)$/` recognizes the Control ones.
- When the name is not known, push the `<` alone and move on one character: the rest of the text is read as ordinary keys.

## Reading: Names for keys
Vim has written keys this way since its first versions, and its help, its mappings and its tests all use the same notation: `:help key-notation` lists every name. Writing keys as text is what makes a test like `d2w` readable, and what lets this course keep the cases Vim ran as plain strings.

On the page, keys arrive through `keydown`. A `<textarea>` would handle typing by itself and hide exactly what this course wants you to write, so the page keeps the focus on an element that does nothing on its own, and every key goes through your `keyName`.

Accents are the hard case. On a Brazilian keyboard, `´` and then `a` send a `Dead` key first and then `á`. Returning `null` for `Dead` is all it takes for `ação` (action) to arrive as four keys.

## Rules
- A key that types one character is its own name.
- Named keys use Vim's notation: `<Esc>`, `<CR>`, `<BS>`, `<Tab>`, `<Del>`, the arrows.
- Control gives `<C-x>` with a lowercase letter; Ctrl-`[` is `<Esc>`.
- Command, `Dead`, modifiers and function keys give `null`.
- In the notation, names ignore case, `<lt>` is `<`, and an unknown `<` is a key.
