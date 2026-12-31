# Text editor course gotchas

What cost time in the "Text editor" course (an editor like Vim, from scratch) and the rule that
keeps it from happening again. Also read the root `gotchas.md`, which applies to every course.

## Content

- **Content is written in `tools/editor/content`, not in `Resources`.** Each checkpoint has
  `meta.json`, `en.md`, `pt.md`, `starter.ts`, and `tests.ts` with both languages side by side
  (`T('en', 'pt')` and `// en:` / `// pt:` lines); `tools/editor/split.mjs` generates the files of
  `Resources/editor/<language>`. Editing the generated files is lost on the next run;
  `split.mjs --check` says whether the two agree. It has happened: the fix for the real error in the
  gap and pieces tests was made only in `Resources`, and the next run of `split.mjs` undid it. Run
  `--check` before editing: if it flags something, carry the difference to the source first.
- **A block comment with `en:` and `pt:` inside goes whole into both languages.** `split.mjs` only
  separates `// en:` and `// pt:` lines; the "English content has no Portuguese" test caught three
  `/* en: ... pt: ... */`.
- **Run `node tools/editor/check.mjs`, `wrong.mjs`, and `challenge.mjs` before `swift test`.** They
  take less than a second and five seconds; `check` verifies solution, starter code, and the shape of
  each failure, and `wrong` the 201 wrong answers, in both languages.
- **A time-based performance test doesn't catch a linear search.** In V8, the linear `rowOf` over 20
  thousand lines fit in 100 ms. The test counts the reads of `starts` with a `Proxy`: at most 40 per
  call.
- **A named key and a single character are told apart only by length, not by `<`.** Whoever rejects
  everything that starts with `<` loses the typed `<`. The Insert mode test types `<`, `>`, and `{`
  on their own.
- **`count` applies to every command the statement cites, including `G`, `f`, and the text object.**
  `d3iw` and `3fx` lost the number without any test noticing.
- **A Vim case doesn't replace a direct test.** The piece tests carry a sample of 2,247 cases, 8 per
  command, and 12 wrong answers passed through it: a gap that grows without doubling, a piece of
  `added` extended away from the end, a tab cut before expanding, `N%` rounded down, `dotKeys`
  changing the saved change. Every rule of the statement has a direct test and an entry in
  `WrongAnswers.json`; to find the missing ones, write the wrong answer and see if it passes.
- **A Vim case that rejects a wrong answer goes into the `PINNED` of `conform.mjs`**, which always
  writes it. The sample is drawn by a hash, and it doesn't touch one-letter text, empty text, single
  quotes, or backticks.
- **A gap buffer with a full hole has `gapStart === gapEnd`**, and the two cells of `moveGap` are the
  same. The official solution copied the letter and then cleared the source cell: typing 16 letters
  and then one in the middle erased half the text, in the Pocket editor too. No test moved a full
  hole; the editor only got there by chance.
- **A rule that applies to a single operator is tested with the other two.** The Vi rule is only for
  `d`, and the test negated it on `y`: whoever applied it to `c` passed. In the same way, a "returns
  `null`" is tested with and without a count: `3j` on the last line moved, and only the lone `j` was
  checked.
- **Sample text without the empty case hides an editor error.** `ci(` on `f()` typed at the cursor
  position, and not between the parentheses: none of the 16 texts in `conform.mjs` had an empty pair.
  The 17th (`f() "" {}`) has one. When adding a command, include a text in which it covers nothing.
- **The `VimEngineTests` of the app's Vim mode also reads `vimcases.ts`.** After a
  `conform.mjs --write`, run it together with `EditorCoreTests`.
- **A closed list is checked whole.** A command reader without `:`, `,`, `%`, `[`, or `'` passed
  everything: the Vim sample doesn't touch every key. The statement lists the words of the grammar,
  and a test reads them one by one.
- **Half an emoji in a picture brought down the whole test only in the app.** A gap buffer cell with
  half of a surrogate pair passed in Node and came back as `nil` in Swift, because `JSONDecoder`
  rejects a lone `\ud83d`. The harness's `withReference` now doubles the backslash, and the screen
  shows the code. A new bridge between JavaScript and Swift needs the same care.
- **A parameter no test distinguishes comes out of the piece.** `backWord` had `stop` and
  `backEndWord` had `eol`, copied from Vim and always `false` in the course: whoever ignored them
  passed, and the statement had no way to explain them. The `key` of `operatorRange` came out for the
  same reason. The `empty` of `endWord` stayed, because piece 14 uses it, and got a test.
- **What the student didn't write in a piece can't be demanded in it.** The piece 6 test ran `dd`,
  which asked for a `_` motion the statement didn't even cite. `_` went into `kernel.ts`
  (`lineMotion`), and the piece 6 operator test uses only its nine motions.
- **The statement lists what comes ready.** The app doesn't show `kernel.ts` anywhere, so the types
  and methods the piece uses go before the hints ("What comes ready for this piece"): the types in a
  code block with lines of up to 40 columns, which is what fits in the right pane, and the methods in
  a list, which wraps. Code with a comment on the right scrolled sideways in the pane and hid exactly
  the explanation.
- **A range rule is attributed by the test of taking it out.** The text said that `dw` on the last
  word was the column 0 rule of piece 12; taking the rule out, no `dw` fails, because what holds it
  is the `eol` of `forwardWord` (piece 9). The column 0 rule is `:help exclusive` (`db` at the start
  of the line), and the one that turns linewise is that of `:help d`.
- **Every claim about Vim is checked in this Mac's Vim**, with `vim -u NONE -i NONE -N -es`. A test
  that expected `2fu` at column 8 was wrong: in Vim it fails. `d}` doesn't exist in the course, and
  came out of three texts. On `"a" "b"`, `di"` on the middle space deletes the space: outside a quote
  Vim doesn't count pairs. And Kilo doesn't use `\x1b[2J`: it paints line by line with `\x1b[0K`.

- **`conform.mjs` runs Vim with `silent`, and not with `silent!`.** `silent!` also silences the
  discarding of the keys left over when a command fails: a `.` that failed typed the rest as commands
  in the test's Vim, and only there. At the keyboard Vim discards the rest. No case had a dot that
  fails, and so the engine error passed.
- **A dot, like a macro, stops at the first key that beeps.** The engine carried on with the remaining
  keys: `ci"azul<Esc>` on a line without quotes became `azul<Esc>`, and a `cfo.dd` called itself
  without end.
- **An equivalent answer passes.** `i"` up to the last letter, inclusive, takes the same as up to the
  quote, exclusive. The test compares the range (`sameCharacters`), and
  `theInclusiveQuotesAreRightToo` keeps the correct answer that used to be rejected.
- **A measurement test shows the measured number.** "Expected true, got false" doesn't say whether it
  missed by a little: the step returns "at most 40" when it fits, and the number when it doesn't.

## Figures

- The rules for every figure are in the root [gotchas.md](../../gotchas.md), under "Course figures".
- **What a figure shows of a command is an `EditExample`, checked on the engine.** The text, the
  cursor, the range, and the register are not written by hand in the view:
  `figureExamplesMatchTheEngine` runs each one.
- **`FIGURES=<folder> swift test --filter photographFigures` photographs all of them** in 15 s,
  narrow, wide, in light mode and at 150%, without opening the app. Clicks are still checked in the VM.
- **What changes on each click can't change the height of what is above the button.** In the
  `cwazul<Esc>` figure the note went from one line to two, the button moved down, and the next click
  fell outside it. The pictures don't show this; only clicking several times at the same point does.
  `FigureNote(_:reserving:)` receives the other possible texts and keeps the height of the tallest.
- **The figure is chosen by the shape of the picture, not by the checkpoint's `view`.** A `checkVim`
  failure shows the screen (`{ lines, cursor, mode }`) even in a gap buffer checkpoint. `view` only
  says what the tests draw when they pass, and the "pictures have a shape" test requires it to be
  true: those that only have the screen on a failure (keys, cursor, textobjects, repeat) go without a
  `view`.

## Grammar and history figures

- **In a Vim script, consecutive changes become a single one in undo.** To check the `undo-tree`
  figure with `vim -u NONE -N -es -S file.vim`, put `let &ul=&ul` after the `setline` and after each
  change (`:help undo-break`). Without that the `setline` and the first `cwazul` sit in the same
  block, and `g-` goes back to an empty text instead of `verde`.
- **Vim's `%` respects double quotes and doesn't respect comments.** `f(")", x)` from column 1 goes
  to 8, and `f(a /* ) */, b)` goes to 7. The course editor counts them all; the `bracket-depth` figure
  says both.
- **A static constant of a `View` is born bound to `@MainActor`.** A test that reads it outside of it
  doesn't compile: `nonisolated static let`, or the data lives in `EditorCore`, which is where the
  tests check it against the engine.
- **`Grid` measures the text column before the drawing column and cuts it at 388 pt.** A fixed-width
  drawing and a note that wraps go in a `VStack` of `HStack`, with the drawing's width stated.
- **A challenge step can ask about the buffer (`"asks": "pieces"`).** `challenge.mjs` skips it,
  because Vim has no piece table; what checks it is `LabTests`, against the reference.

## Pocket editor

- **The `WKWebView` uses a non-persistent store and only navigates to the HTML the app builds**
  (`navigationType == .other`). The text goes to progress through `__page.content()`, not through
  `localStorage`.
- **A command to the page before `didFinish` is lost silently.** `evaluateJavaScript` on a page still
  loading gives no error at all. `PocketLab` keeps what it sends in a queue until `pageLoaded()`;
  that is how `-scenario challenge` works at launch.
- **Reading a file isn't the lab's job.** `TextFile.read` lives in `EditorCore`, outside
  `@MainActor`, and the tests call it without the interface.
- **A student file that doesn't load doesn't bring down the page:** `EditorEngine` first runs each
  file in a `JSContext` with a deadline, and one that throws or doesn't finish is left out, with a
  warning.
- **The screen lives in a scroll view with the height of the space (`GeometryReader` and
  `minHeight`).** Loose in the column, its minimum height was measured at an almost null width: with
  the challenge open, the texts with `fixedSize` asked for 1222 pt, more than the window. This applies
  to every fixed screen with text that wraps.
- **The page can't send half a surrogate pair to the pane.** A slice by UTF-16 units splits an emoji,
  `JSONSerialization` rejects the whole message, and the pane stops updating.
- **State the student expects to find again doesn't live in the view.** SwiftUI destroys the
  `NSViewRepresentable` when switching screens; the Pocket editor's `WKWebView` belongs to
  `PocketLab`, and the view only hosts it.
- **The editor state doesn't live in the built page either.** Swapping the pieces, the language, or
  entering the challenge creates another `Editor`, and recreating it only with the text erased undo.
  Whoever rebuilds the page takes `__page.save()` and gives it back with `__page.restore()`; swapping
  the buffer swaps only the `doc`.
- **A rejected key can't leave the following ones loose.** `/` beeped and the rest of the search
  became commands (`o` opens a line, `d` deletes). The page swallows the whole command (`MISSING`, in
  `page.ts`).
- **The page focus is `#reader`, and not `#editor`.** It is a read-only field with a copy of the text,
  for VoiceOver. Keys bubble up from it to `#editor`; the focus CSS uses `:focus-within`.
- **A test or text is changed in `tools/editor/content`, never in `Resources/editor`.** `split.mjs`
  overwrites. Run `split.mjs --check` before editing: it flags whoever touched the generated files.
- **The status line messages live in `Editor.say`**, in English as in Vim, and `page.ts` swaps them in
  the app in Portuguese. A new core message goes there, and not loose in the middle of the command.
- **A figure is only photographed after being cited in a reading** (`split.mjs` first), and the
  pictures run the test binary: a `swift build` without `--build-tests` leaves the old one, and the
  new figure "doesn't exist".
- **A hole in a line is cut with `eoFill`, not with `.destinationOut`.** In the picture the
  `compositingGroup` didn't isolate the blend and the card background came out white. `mode-machine`
  cuts the paths with a `Shape` before placing the label.
- **An `h` at column 0 and an `l` on the last one fail without touching the desired column.** The
  `MiniEditor` of the figures copied the cursor into `want` even when not moving, and only the
  comparison with random keys caught it.
