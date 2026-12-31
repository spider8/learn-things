<h1 align="center">Build Your Editor</h1>

<p align="center"><em>a Vim-like editor, from the text buffer up</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A modal text editor like Vim, built piece by piece in TypeScript: three ways to keep the text in memory,<br>
the keys, the cursor and the screen, then the grammar behind <code>d2w</code> and <code>ci"</code>, undo and the dot.<br>
Every piece is tested against what the real Vim does, and the finished editor is a web page you can export.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
  <img src="https://img.shields.io/badge/WebKit-WKWebView-0A84FF?logo=safari&logoColor=white" alt="WebKit">
  <img src="https://img.shields.io/badge/checked%20against-Vim%209.1-019733?logo=vim&logoColor=white" alt="Checked against Vim 9.1">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![The Pocket Editor running on the student's own pieces, with the mode, the unnamed register, the piece table, undo and the last keys in the side panel](../../screenshots/editor.png)

## What's inside

- **16 checkpoints in four parts**, with 148 tests and 71 hints. Each checkpoint is a piece of the editor, 29 functions and classes in all, that you write in TypeScript inside the app. The pieces you haven't written yet are the reference ones, so the editor works from the first minute and you can start with any piece.
- **11 chapters**, two or three at the start of each part, that explain the why and the how before the code; ten of them end with something to try in the Pocket Editor.
- **48 figures**, 45 in the chapters and 3 in the checkpoints: type into a gap buffer, watch a list of pieces become a tree, give a command its count, its verb and its object, undo and lose a branch.
- **Pocket Editor:** the whole editor running on a web page inside the app, on the reference pieces or yours, with the text kept in an array of lines, a gap buffer or a piece table. The side panel shows what changes inside at each key.
- **Checked against Vim:** the reference editor matches Vim 9.1 on 70,426 cases: every command of the course at every cursor position of 17 short texts, and 41 picked by hand. The tests carry 2,247 of those results, so you don't need Vim installed.
- **Final challenge:** ten prediction questions in the Pocket Editor, from `2wcwblue<Esc>` to a dot with a count.
- **Export Page…** saves the editor, with the pieces it is running, as one HTML file that opens in any browser.
- **English and Brazilian Portuguese:** chapters, statements, hints, the comments in the starter code and the test messages.

Left out on purpose, and covered by the last chapter: Visual mode, search, macros, registers other than the unnamed one, more than one window, and Unicode beyond one character per UTF-16 unit.

## The four parts

![Overview: the sixteen pieces in four layers, marked as yours, started or reference, with the selected piece in the side panel](../../screenshots/courses/editor/overview.png)

The **Overview** opens with a card that leads to the first chapter you haven't read or to the next piece. Under it, it draws the editor as four layers of pieces and marks each one as yours (it passes every test), started, or still the reference. Clicking a piece shows its chapter, its tests and a button to open it.

**Part 1 · The Text.** Chapters: *A file is a sequence*, *Three ways to keep text*, and *When the list gets long* (a tree of pieces, and the rope). All three structures keep the same contract, so the editor runs on any of them.

| # | Piece | What you write |
| --- | --- | --- |
| 1 | `openText`, `saveText`, `LineBuffer` | open and save without losing a byte (empty file, no final newline), and the text as an array of lines |
| 2 | `GapBuffer` | one array with a gap where you type: moving the gap, and at least doubling when it fills |
| 3 | `PieceTable` | the original text untouched, an added text that only grows, and pieces that point into both |
| 4 | `LineIndex` | where each line starts, updated at each edit instead of counted again, and found by binary search |

**Part 2 · Keys and Screen.** Chapters: *The editor loop* (key, state, screen, and how Kilo does it in a terminal), *From the state to the screen*, and *Why modes*.

| # | Piece | What you write |
| --- | --- | --- |
| 5 | `keyName`, `parseKeys` | a `KeyboardEvent` becomes a key name (`x`, `<Esc>`, `<C-r>`), and test notation (`d2w<Esc>`) becomes a list of keys |
| 6 | `cursorMotion` | `h j k l 0 ^ $ gg G`, the wanted column that survives short lines, and where the cursor may stand in each mode |
| 7 | `startInsert`, `insertKey`, `leaveInsert` | `i a I A o O`, typing, `<CR>` splits a line, `<BS>` joins two, `<Esc>` steps back |
| 8 | `screenColumn`, `layoutScreen` | the window over the text: scroll so the cursor fits, cut the visible lines, `~` after the end, tabs to the next multiple of 4 |

**Part 3 · The Grammar.** Chapters: *Verb and object* (N operators and M motions make N × M commands), *Walking the text*, and *Where a command ends*.

| # | Piece | What you write |
| --- | --- | --- |
| 9 | `charClass`, `forwardWord`, `backWord`, `endWord`, `backEndWord`, `wordMotion` | `w b e ge W B E gE`: three classes of characters, walks across lines, and the `cw` that works like `ce` |
| 10 | `findMotion` | `f t F T`, the `;` and `,` that repeat them, and `%` for the matching bracket |
| 11 | `parseCommand` | count, operator, count, motion or text object; counts that multiply (`2d3w` is `d6w`); `0` as a motion; `dd`; `<Esc>` cancels |
| 12 | `operatorRange` | from a motion to a range: exclusive, inclusive, linewise, and the two adjustments Vim documents |
| 13 | `applyOperator`, `put` | `d c y`, `p P`, the unnamed register, characterwise or linewise |
| 14 | `textObject` | `iw aw iW aW`, `i" a"`, `i( a( i{ i[ i<`, `ip ap`: each kind a port of a function in Vim's `textobject.c` |

**Part 4 · Undo and Repeat.** Chapters: *A change is the unit* (why one `u` takes back a whole `cwazul<Esc>`) and *What is missing for a Vim*.

| # | Piece | What you write |
| --- | --- | --- |
| 15 | `History` | `u` and `<C-r>` over two stacks of changes, and why a new change drops what could be redone |
| 16 | `isChange`, `dotKeys` | the dot: the last change with what was typed in it, replayed with a new count (`3.`) |

The command line (`:w`, `:q`, `:wq`, `:x`, `:q!`) and where the cursor lands after `u` come with the reference layer and are not pieces.

## Checkpoints

Each checkpoint has the statement (in 10 of them with a list of what comes ready for the piece), hints that unlock one at a time, a TypeScript editor with your file and suggestions after a dot, and the tests. **Test** (⌘↩) runs them. Every test is a list of steps, and when a step fails the panel shows the expected and actual values and the line of your file.

![The Gap buffer checkpoint with every test passing and the gap drawn cell by cell](../../screenshots/courses/editor/gap.png)

Many steps come with a picture, yours next to the reference's: the gap buffer cell by cell, the piece table with its two texts and its pieces, or the editor screen with the cursor and the mode. **Try in lab** opens the Pocket Editor with your pieces in it.

![The Operators checkpoint with the starter code: the first test fails, and your screen still reads "um dois" where the reference already deleted the word](../../screenshots/courses/editor/operators.png)

In 15 of the 16 checkpoints, a test runs your piece in the whole editor against Vim's recorded results: text, cursor and register. It stops at the first case that differs and shows it as a step, with the keys, the starting text and the cursor, so you can type the same keys in the Pocket Editor and watch where it goes wrong.

## Pocket Editor

The editor you are building, on a page of WebKit inside the app. Click it and type: Normal mode with a block cursor, Insert mode with a bar, the status line at the bottom. The page does not use `<textarea>` or `contenteditable`; it gets each `keydown` and only paints the lines that the `layoutScreen` piece returns.

- **Reference / My pieces** swaps in every piece of yours that has passed all its tests, in the last version that passed: editing a piece never breaks the editor halfway, and the new code goes in once it passes again. If one of your files fails to load, a note above the editor names it and the page runs on the reference; if a piece throws on a key, the note shows the error, and a loop that runs for more than 3 seconds is stopped, with the name of the piece.
- **Buffer** switches between Lines, Gap buffer and Piece table in the middle of an edit, and keeps the undo.
- The keyboard button lists the commands the editor understands. A Vim command it does not have, like the search with `/`, is read to its end, changes nothing in the text, and the status line says it is missing.
- The side panel shows the mode, the pending command, the cursor and the wanted column, the unnamed register, the last operator range, the buffer from the inside (the gap with its free cells, or each piece with its source), how many changes can be undone and redone, what the dot repeats, and the last 40 keys. Clicking a key shows the screen right after it.
- **Open Text File…** opens a copy of a UTF-8 file of up to 512 KB; `:w` saves the copy in the course, never the original.

### Final challenge

![The final challenge at step 6 of 10, asking what line 4 reads after jjci"note<Esc>, with three answers to choose from](../../screenshots/courses/editor/challenge.png)

**Final Challenge**, in the "…" menu, opens a short text and asks ten questions in a row: change a word with `2wcwblue<Esc>`, count the pieces that leaves in the piece table, undo it, redo it, duplicate the line with `yyp`, change a string with `ci"`, repeat that with `.` on another line, delete the last word with `daw`, put it back with `p`, and undo that and repeat it with `3.`. You answer before the keys reach the editor, then watch the editor do it.

### Export Page

**Export Page…**, in the same menu, saves `editor.html`: one file with the page, its CSS and the script, with the reference pieces (yours in their place when My pieces is on), the text you have open and the buffer you picked. It needs no network and no app: open it in Safari or any other browser and it edits the same way. Outside the app there is no panel, and `:w` has nowhere to save.

## How it's checked

`swift test` in learn-things checks, in English and in Portuguese, that:

- each checkpoint's solution passes every test, and its starter code loads and fails on an expected value, not on an exception or a timeout;
- 201 plausible wrong answers, at least 3 per checkpoint, each fail some test;
- the reference editor matches the 2,247 recorded Vim cases with each of the three buffers;
- an infinite loop in a piece times out only the tests that call it, and a student file that throws or never finishes while loading leaves the page on the reference;
- every picture a test takes has a shape the screen can draw;
- the final challenge's answers are what the reference editor does;
- what the figures draw is what the reference pieces do;
- both languages have the same checkpoints, tests and chapter sections, with no Portuguese in the English text and no English in the Portuguese prose.

The scripts in `tools/editor` run the same engine in Node, outside the app:

```bash
node tools/editor/conform.mjs
```

runs every case in `/usr/bin/vim` and in the reference, and lists any difference (about 10 seconds). `--write` saves the sample the tests use.

```bash
node tools/editor/check.mjs words -v
```

runs a checkpoint's tests against its solution and its starter code. `wrong.mjs` applies the wrong answers, `challenge.mjs` checks the final challenge in Vim, and `page.mjs` builds the Pocket Editor page with the reference pieces into an HTML file.

## How it's built

- [`Resources/editor/js`](../../../Resources/editor/js): `kernel.ts` (positions, the document, the command line and the loop that takes each key to the pieces), `pieces.ts` (the 16 reference pieces), `vimcases.ts` (the recorded Vim results) and `testkit.ts`.
- [`Resources/editor/web`](../../../Resources/editor/web): the page, its CSS and `page.ts`, which reads the keyboard and paints.
- [`tools/editor/content`](../../../tools/editor/content): where the checkpoints and chapters are written, both languages side by side; `split.mjs` generates `Resources/editor/en` and `pt`.
- [`Sources/EditorCore`](../../../Sources/EditorCore) builds the page with the student's pieces and loads the final challenge; [`Sources/EditorUI`](../../../Sources/EditorUI) has the Overview, the Pocket Editor and its panel. The checkpoint screens and the runner come from [`PieceCore`](../../../Sources/PieceCore) and [`PieceUI`](../../../Sources/PieceUI), shared with TCP, Database, Browser and 3D Projection.
