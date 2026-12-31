# Parsers course gotchas

What cost time in the Parsers course (some of it while it was still a separate app) and the rule
that keeps it from happening again. Also read the root `gotchas.md`, which applies to every course.

## SVG on macOS

- **CoreSVG (NSImage) ignores `marker-end`.** Text and dashes come out right, the arrowheads
  disappear. Rule: `tools/parsers/extract-guide.mjs` draws the head as an explicit `path`.
- **CSS classes don't reach the SVG.** Rule: the extractor resolves the `d-*` classes into
  attributes with the dark theme colors. Only static figures, without an `id`, go through this; the
  ones with an `id` are interactive diagrams and become views.

## macOS visuals

- **SwiftPM writes the package's minimum version as the SDK version in the executable.** With
  `.macOS(.v15)`, the binary said "sdk 15.0" even when compiled with the new Xcode, and AppKit ran
  the app in compatibility mode: no Liquid Glass, sidebar glued to the edge, blue selection.
  Rule: `Package.swift` targets macOS 26, and whoever doubts it checks with
  `otool -l "build/Learn Things.app/Contents/MacOS/LearnThings" | grep -A4 LC_BUILD_VERSION`.
- **A toolbar item declared inside the `.inspector` stays in the right corner even with the pane
  closed.** Declaring the same button in the main toolbar as well duplicates the button.
- **`.inspector` applied inside the detail column sits under the toolbar**, which becomes an opaque
  band across the window. Applied to the `NavigationSplitView`, the pane takes the full height
  and gets its share of the toolbar, as in the reference app.
- **`.toolbarBackgroundVisibility(.hidden)` turns off the scroll edge effect.** It removes the line
  under the toolbar, but the text of any scrolling screen passes sharp beneath the path and the
  buttons. Rule: don't use it; the pane stays full height without it.
- **A vertical `NSRulerView` gets a hard edge (`NSHardPocketView`) that macOS 26 stretches to the
  top of the window.** With the transparent toolbar, this becomes a thread rising from the editor.
  Clipping the ruler doesn't help, because the system is what draws it. Rule: the line number margin
  is an ordinary view beside the scroll view (`LineNumberGutter`), and to find who draws a strange
  stroke, `[[NSApp windows].firstObject.contentView.superview _subtreeDescription]` through lldb.
- **A fixed background color on code snippets doesn't work on glass.** A fixed dark background over
  the translucent pane becomes a dark block. Rule: backgrounds within text are white with opacity,
  which work on both backgrounds.
- **`frame(minWidth:)` on the window smaller than the sum of the columns shrinks nothing.** With 1100
  declared and 260 + 560 + 340 of columns, at minimum the whole window came out centered and cut on
  both sides. Declare only the height; the minimum width comes from the columns (1160).
- **A figure field doesn't cut the text in the `Binding`'s `set`.** If the stored value doesn't
  change, SwiftUI may not redraw the field, and the excess stays visible. Use `DemoInput(keep:)`,
  which cuts in an `onChange`.
- **`accessibilityLabel` on a `GridRow` is applied to each child**, and VoiceOver repeats the row.
  Put it on the first cell.
- **A diagram with side-by-side panels stacks before scrolling.** `DemoFit` puts the card width in
  `\.demoRoom`, with the text scale already discounted, and each diagram chooses by it (`DuoPanels`,
  `Columns`). The two arrangements are a single `Layout`: with an `if` between `HStack` and
  `VStack`, the swap recreated the view and the step the student was on was lost on resizing.
- `cls-map`, `combinator-run`, and `packrat-memo-table` still scroll sideways, with the shadow that
  warns, when the box or cell would be smaller than its text: they are drawings that stacked would
  lose their meaning. The last two go through `FillWidth`'s `least` (`TraceKit.swift`).
- The workbench's dark blue card is dark in both appearances on purpose: it is the course's drawing
  board, with its own ink and wires (`Blue` in `BenchView.swift`), and was checked readable in
  light mode.

## Saved state

- **Synthesized `Codable` requires every key, even those with a default value.** A new field in
  `SavedState` would make old progress fail to decode, and the course would start from zero (today
  `ProgressFile` at least sets the file aside). Rule: `SavedState` has an `init(from:)` with
  `decodeIfPresent` on everything, and every new field goes there.
- **`-test` opened the course with the real progress** and saved into it the route and whatever the
  test did, although the README promised the opposite. `ProgressStore` (with `SavedState`) lives in
  `ParsersCore`, so that `ParsersCoreTests` can reach it without depending on `ParsersUI`; with
  `-test`, both languages write to a temporary folder of the run. `ProgressTests` checks that the
  student's files stay byte-for-byte identical. The test receives a folder of its own in place of
  `LearnThings/parsers`: never point a test at the real progress.

## Swift 6

- **A `didSet` that calls a method doesn't run in `init`, but reading another stored property before
  all of them are ready doesn't compile.** In `BenchModel`, the initial value comes from static
  constants, not from `self.source`.
- **`@retroactive Identifiable` on `String` just for `.sheet(item:)` leaks into the whole
  module.** Rule: a small type with `id`, private to the screen.

## Grading

- **The rounding tolerance of `__eq` approved infinity.** `|Infinity - x| <= 1e-9 *
  Infinity` holds for any `x`, and "Binary" passed returning `Infinity`. After exact equality and
  `NaN`, both numbers need to be finite. The fix goes into the playground HTML (`src-shared`) and
  `shared.js` is regenerated; `ComparatorTests` covers the cases.
- **A new test also gets a wrong answer.** The 686 cases passed with the solution, but none failed
  an infinite result or a lost `__proto__` key. For each gap, a `wrong(...)` in
  `WrongAnswerTests.swift` in both languages, which needs to fail before the fix.
- **A list with a separator has two errors, and every list needs both.** Accepting the trailing comma
  (`(a, b,) => a`, `print 1,;`, `ORDER BY a,`) and treating the comma as optional (`f(1x)`,
  `print 1 2;`, `SELECT a b FROM t`) passed in exercises that only tested one of them. A new list
  gets a rejection case and a `wrong(...)` for each.
- **In a search for the largest, the largest can't be last.** In "Recursion", keeping the last group
  gave the same number as keeping the deepest in every test; `(())()` separates the two.
- **EBNF doesn't say that `-` is greedy.** By the regex class grammar, `[a-]` could be the ranges `a`
  and `-`, and the test rejected it. When the parser decides an ambiguity, the statement and a comment
  in the grammar say how; a hint doesn't count.
- **`obj[k] = v` doesn't create the key `"__proto__"`: it swaps the prototype.** The JSON answer key
  uses `Object.defineProperty`, like `JSON.parse`. In the HTML, a test with this key comes from
  `J('...')` (which goes through `JSON.parse`); in a literal `{ "__proto__": 1 }` it would vanish
  too.
- **Text that refers to another exercise ages.** The mini-language grammar said `name` was "as in the
  calculator", but its lexer accepts `_` at the start. Each grammar writes its own rule, and a test
  on each side (`_x` rejected in the calculator, `let _x=1;` accepted in the mini-language) shows the
  difference.

## Extracted content

- **The texts came from two web pages and talked about a browser, an editor that underlines types,
  and buttons the course doesn't have.** Rule: `guide.json` and `exercises.json` are not edited by
  hand; the sentence is replaced in the extractor's `WEB_WORDING` list (`tools/parsers/extract-*.mjs`),
  which fails if the original passage disappears from the source.
- A number cited in the guide is checked on the cited page. "15% to 20% of V8 time in parsing, in
  2017" wasn't in the preparser post (which is from 2019) and was removed; the fix goes in
  `tools/parsers/sources/guia-de-parsers.html` and the JSON is regenerated
  (`node tools/parsers/extract-guide.mjs`).
- **The extractor threw away the `<br>`** and glued the neighboring words together: the arrow of the
  grammar pair came out "elimina arecursãoà esquerda". `textOf` now replaces `<br>` with a space.
- **A code comment has a width.** The code box doesn't scroll sideways; an end-of-line comment longer
  than about 48 characters is cut off. After touching one, open the chapter.
- Full reading of the guide, the library, and the statements on December 10, 2026: numbers from the
  generalized parsing benchmark, the 2021 survey, GCC 4.1, and Go 1.6 checked against the cited
  sources.
- **Step-by-step check of the diagrams (December 10, 2026).** Traces of recursive descent, LL(1),
  SLR, derivations, Earley, packrat, and the Pratt loop taken from the engine and checked by hand;
  there was no wrong step. What showed up was around the steps:
  - the `factor()` code shown next to the diagram didn't have the error branch the trace reports.
    Shown code and trace need to tell the same story;
  - "N paths" in Earley also appeared on repeated predictions, where it doesn't mean trees. Only the
    complete item shows the count;
  - the "Interactive" items in the pane had a tap icon and did nothing. Now they scroll to the
    diagram. An icon that suggests an action with no action is a defect.

## Guide JSON

- **A whole number comes as `2.0` from JavaScript.** Replacing `".0"` with `""` breaks `10.05`.
  Rule: check whether the `Double` is an integer before formatting.
- **An empty caption in `guide.json` is `""`, not `null`.** `DemoView` treats both as absence, so the
  card doesn't get an empty band.

## Guide engine

- **Two bridges declared the same global `__slr` in the same `JSContext`.** The guide engine is a
  single one for all chapters, and the bridge installed last failed entirely: after the From stream
  to tree demo or the derivations, the LR demo came out empty, and in the reverse order the others
  broke. Rule: the SLR automaton lives in a single bridge (`slrBridge`), built once per engine, and a
  test installs the bridges in both orders.
- **`JSContext` only runs on the main thread, so computing the demo in an `onChange` freezes just the
  same.** What takes the work out of `body` is the engine cache (`BoundedCache`, keyed by type,
  language, and expression): a redraw only looks it up. Each evaluation runs under the `Watchdog`
  with 1 s, and the input of the step-by-step demos has a limit (`InputLimit`).

## Keyboard shortcuts

- **A shortcut without a modifier (arrows) in a `.keyboardShortcut` steals the keys from text
  fields.** Rule: course shortcuts always with ⌘.

## Testing in the open course

- To open on a screen: `./build.sh run -route parsers/<route>` (routes in
  `Sources/ParsersUI/Navigation.swift`: `welcome` (the Overview), `chapter:<id>`,
  `exercise:<id>`, `grammar`, `bench`, `library`); with `-anchor <id>` the chapter or the library
  scrolls to a section or a diagram (`-route parsers/chapter:lr -anchor demo-lr`), and `-appearance
  light|dark|light-hc|dark-hc` changes the appearance for that run only.
- `-window WxH` opens the window at a size; `-window 100x100` gives the real minimum.
- `-test solution`, `-test starter`, or `-test <file>` with `-route parsers/exercise:<id>` opens the
  exercise with that code and the tests running, without touching progress.
- **`screencapture -l` of the window sometimes brings a gray rectangle below it.** The app has no
  extra window (check with `CGWindowListCopyWindowInfo`); it is the capture. Retake the picture.
- With the app in the background, a SwiftUI `TextField` doesn't always accept text through
  accessibility, and the text may land in the sidebar, which navigates by typed letter. The editor's
  `NSTextView` accepts it. To check a lab, prefer the buttons.
- After editing `calc.gram` in a test, go back with "Restore original…": it is saved in the
  progress.
- **The Dock keeps an app's icon by the bundle path.** An app that once ran without an icon stays
  generic in the Dock even after getting one, because `rm -rf` and rebuilding in the same place
  doesn't notify the system. Rule: `build.sh` runs `lsregister -f` on `Learn Things.app` after
  signing; for a Dock that already kept the generic one, `killall Dock` and reopen the app.
- **The pane is available on every screen, the Overview too.** With `isPresented` equal to
  `showInspector && !overview`, SwiftUI returned `false` through `set` on entering the Overview, and
  that saved the preference. A screen without its own pane gets one; don't turn the pane off by route.
- **Try it is redone along with the tests.** The trace on screen was from the previous code: after
  loading the solution or starting over, it kept showing the old calls, and clicking a box pointed to
  lines of the new code. `runTests` now redoes the trace with the same input (`traceInput`), without
  touching what is being typed in the field.
- **A narrow trace box shows the rule's initial.** A rule that consumes one character is 17 pt wide;
  the system put "…" in place of the whole name. `CallBox` cuts the name to what fits (the initial,
  or the prefix with an ellipsis from four letters on).
- **Also check with the system's "Increase contrast" on**, not only with `-appearance light-hc`: the
  selection blue darkens and the soft scroll edge disappears. Two defects only showed up that way:
  the colored icon of the selected row vanished into the blue (now `RowIcon` turns white with
  `backgroundProminence == .increased`), and the list passed under the `calc.gram` header, with the
  text of one row over the other's (the header is now a `safeAreaBar` with a hard edge, like the
  footer). In the VM the setting only turns on through System Settings; `defaults write
  com.apple.universalaccess` is refused.
- **In dark mode with "Increase contrast"**, the system leaves the selected row's text and icon in a
  faded light blue. Every sidebar row label takes `whiteWhenSelected()`, and so does the icon: it
  doesn't inherit the `Label` style, nor obey `.tint`. Outside the selection the modifier touches
  nothing, so the system color stays in effect. It only shows with the VM's system in dark mode;
  `-appearance dark` alone shows the same defect.
- **A README screenshot is PNG, not JPEG.** JPEG has no transparency: the window's rounded corners
  came out with a white background around them, which shows on GitHub in the dark theme. The
  screenshots are 1440 px wide PNGs (`sips -Z 1440` over the Retina picture): the English course one
  is `docs/screenshots/parsers.png`, the Portuguese one `docs/screenshots/pt-BR/parsers.png`.
- **Nobody finds an action that only exists in the app menu.** "Reset Progress…" was only in the app
  menu; now it is also on the … button and in the context menu of the progress footer of the sidebar,
  near what it affects.
- **`DisclosureGroup` only opens by the little arrow.** The title doesn't respond to clicks. In the
  exercise sections of the sidebar and in the "Show parseExpr() call trace" of the Pratt lab, the
  label takes the full width (`frame(maxWidth: .infinity)` + `contentShape`) and toggles the same
  state with `onTapGesture`. The little arrow keeps working.

## Two languages

- **Portuguese is extracted, English is maintained by hand.** The extractors
  (`node tools/parsers/extract-guide.mjs`, `node tools/parsers/extract-playground.mjs`) generate
  `Resources/parsers/pt/*` and the JavaScript in `Resources/parsers/js`; `Resources/parsers/en/*` is
  translation. If you changed content in Portuguese, carry the change to English: the tests in
  `BilingualTests.swift` fail if the two lose the same shape (chapters, blocks, exercises, ids,
  number of tests and hints).
- **After touching an exercise test, run `extract-playground.mjs`: the `git diff` has to stay the
  same.** The Portuguese JSON had 211 handwritten tests the HTML didn't have, and the next extraction
  would delete them without warning. The same went for `sucrase.js`, fixed only in
  `Resources/shared`. A new test goes into the HTML and into the English JSON, in the same order.
- **`library-page.json` and `demos.json` are maintained by hand in both languages**, Portuguese
  included: no extractor writes them. The first is the text of the Library page around the tables of
  `library.json` (section titles, paragraphs, the summary table, the editor notes); the second, the
  fixed text of the demos that doesn't come from the engine (grammar classes, "my situation" of the
  comparison, and the three recovery strategies). `library.json` stays generated: don't put new text
  in it, because `extract-playground.mjs` rewrites it whole. The grammar class ids are those of the
  map regions in `GrammarClassesDemo.swift`; if you change one, change the other. Missing one of the
  two files or a section title is a read error: the course opens the missing content screen.
- **The bilingual JavaScript is a patch over the extracted one.** The extractors write
  `Resources/parsers/js` through `tools/parsers/write-js.mjs`, which applies
  `tools/parsers/bilingual/<file>.patch` afterwards. If you edited `runtime.js` (or another) by hand,
  run `node tools/parsers/write-js.mjs --diff runtime.js` to redo the patch; without that the next
  extraction erases the English messages.
- **Nothing has a default language in the code.** With `language: AppLanguage = .en` in the
  constructors, `RailroadView` called `EBNF.parse` without a language and the grammar error messages
  came out in English with the course in Portuguese, without any warning. Every constructor and every
  function that generates text receives the language; the compiler points out who forgot.
- **The leftover check needs to look at code and test data.** The test that only read running text
  let "nome", "soma", and "ola, mundo" through in the inputs of the English tests.
  `englishCodeAndTestDataHaveNoPortuguese` looks at the whole JSON, minus ids and anchors, which are
  the same in both languages because routes and progress use them.
- **An uppercase label in English is longer.** "HOW IT’S BUILT" got cut at the minimum window; the
  labels of the chapter fact sheet now wrap into two lines. Check the minimum window in English, not
  only in Portuguese.
- **The initial language is the first in the macOS list** (`AppLanguage.resolve`). On this Mac it
  starts with `en-BR`, so Learn Things opens in English and the Portuguese progress
  (`progresso.json`, in `~/Library/Application Support/LearnThings/parsers/`) only shows up after
  choosing Português in the Language menu. English progress goes to `progress-en.json`; neither
  erases the other.

## Pratt in depth (December 13, 2026)

- **A wide table cut off the first and last rows.** Inside the horizontal `ScrollView`, the table was
  measured by its ideal size and drawn at 760 pt; the `Grid` was taller than the space and lost the
  header and footer. Rule: the `Grid` of `GuideTableView` takes `.fixedSize()`.
- **`.frame(maxWidth:)` limits nothing under a `nil` proposal.** With `fixedSize`, the three-line
  cell started invading the one below. The maximum cell width is the `CappedWidth` of
  `ChapterView.swift`, a `Layout` that proposes `min(proposal, 220)` and leaves the height free.
- **A static figure caption has a width.** With Menlo 11 starting at x≈476, about 30 characters fit
  before the edge of the drawing. Measure in the VM after touching one.
- **The English anchor is the Portuguese one.** The parity test compares the anchors; when replacing
  the English chapter, copy the title anchors from `Resources/parsers/pt/guide.json`.
- **The Pratt chapter's code runs in the tests.** The seven forms and the full implementation come out
  of `guide.json` and go through `JavaScriptCore` in `GuideTests`; if you changed a snippet, run the
  tests before opening the app.
- **`PrattTrace` is the chapter's full implementation, in Swift.** The "Follow the loop" demo doesn't
  run JavaScript; the `prattLoopDemoParsesLikeTheChapter` test compares the two versions on 32
  inputs, errors included. If you touched a binding power or a message in the chapter, touch
  `PrattTrace` too.
- **A new exercise doesn't use template literals.** The exercise code lives inside an `` R`…` `` in
  the HTML (`tools/parsers/sources/playground-descida-recursiva.html`); a backtick in there closes the
  string. To build the output, use the `node(...parts)` helper.
- **A new module shifts the `mod` of those that come after.** Inserting "Pratt in depth" at index 3
  required renumbering `mod` in the HTML and in `Resources/parsers/en/exercises.json`, which is
  maintained by hand.
- **The starter has to fail for the right reason.** An exercise's starter code should fail by
  `rejected`, `accepted`, `pos`, or `value`, never by exception or infinite loop. In the Pratt loop,
  use `if (!bp || bp[0] < minBp) break`.
- **The VM may be in use by another session.** Open the app with `open -g`, capture with
  `screencapture -l <window>`, make a copy of `progresso.json` and `progress-en.json` (in
  `LearnThings/parsers`) before putting in the demo progress and give it back afterwards (check the
  md5). Don't shut down the VM or switch the screen; close only Learn Things.
- **Guide code that fails on purpose needs to say where.** The Earley and shunting-yard sketches have
  limits cited in the text, and `GuideTests` runs both to prove they fail that way. If you fix a
  sketch, change the sentence along with it.
- **Answers that only change precedence often give the same number.** `-7 * 2` has the same value in
  both readings. When testing an exercise that returns a value, choose inputs where the wrong reading
  gives a different result, such as `-1 + 2` or `1 == 2 < 3`.
- **In the syntax diagram, `x { "," x }` is a single loop.** `Railroad` draws the `x` once, with the
  separator on the way back. Drawn twice, an optional list inside an alternative exceeded the pane
  width even when broken into lines.
- **An input with two errors is no good for checking position.** `foo(` has an unknown name and an
  unclosed call; the test expected the second, and whoever checks the name before the arguments, as
  the statement allows, was rejected. A case with `pos` has only one error, or the statement says
  which comes first.
- **The grammar shown and the code that follows it are a pair.** `calc.gram` put unary minus below
  power, `-2^2 = 4`, and the three workbench techniques gave −4. The `Workbench`'s `Descent` calls the
  functions of `calc.gram`, with its names in the language (`theDescentFollowsCalcGram`), and the
  three techniques have to build the same tree with the minus anywhere
  (`everyTechniqueAgreesOnTheUnaryMinus`).
- **The recursion warning and the descent loop come from the same place**,
  `GrammarAnalysis.descentLoop`. With one criterion in each, the warning talked about `term` and the
  descent ran to the end.
- **The statement at the top of the exercise (pane closed) sits in a vertical `ViewThatFits`.** With
  `fixedSize` outside a scroll view, its minimum height went past 4000 pt, and at 800×700 with text at
  1.5 the column rose under the toolbar.
- **The engine's positions count in UTF-16, and Swift's in `Character`.** The `^` landed out of place
  with an emoji or `\r\n`. The conversion lives in one place only (`InputPlace`).
- **An error without a position gets no mark.** Pointing at the end of the input invents a place.
- **What is missing is pointed out where it was missing, not where the reader noticed.** Without the
  `;`, reading only balks at the `=` of the rule below, and the message blamed the wrong line. `EBNF`
  keeps the end of the last symbol (`symbolEnd`), and an unpaired quote points at its own opening and
  doesn't go past the line.
- **An analysis that only shows green signals claims more than it checked.** "Nothing to fix" came out
  for an empty grammar, a repeated rule, and `{ [ "a" ] }`. Every new warning of `GrammarAnalysis`
  goes into `problemCount`, which is where the summary comes from. Ambiguity is only reported when it
  is certain (the rule starts and ends with itself); the absence of the warning promises nothing, and
  the screen doesn't say it does.
- **A scroll view that opens at the center hides the root of a lopsided tree.** In a long sum it sits
  at one end. The workbench opens at `TreeLayout.scrollAnchor`, which centers the root.
- **The summary counts the warnings the screen shows.** `problemCount` added up rule names, and
  "2 warnings" appeared above a single card. Count one per kind of problem.
- **The suggested fix comes from the student's grammar.** `GrammarAnalysis.withRepetition` rewrites
  their rule with `GrammarExpr.ebnf`; the fixed example only appears when the simple swap doesn't
  solve it (indirect recursion, ambiguous rule, a tail that can be empty).
- **Every rule used in an exercise grammar is defined in it.** `panico` used `name` and `number`
  without saying what they were, and the lexer accepted `_`. `courseGrammarsRaiseNoFalseWarning`
  checks.
- **A loose `accessibilityLabel` on top of a tree doesn't summarize it.** The screen reader keeps
  reading node by node. `TreeView` is a single element: it receives `name` and reads the tree through
  `GuideTree.outline`.
- **A title with a code name doesn't go in `LabelText`.** It always uppercases, and `parseExpr`
  becomes `PARSEEXPR`.
- **An animated jump needs a dry jump at the end.** After the animation, the first scroll that didn't
  come from the trackpad went back to the section, even seconds later: SwiftUI redoes the animation up
  to the target that `ReadingTracker` had already released. It now repeats the jump without animation
  before releasing, if the student didn't scroll in the meantime. `parsersLibrary` checks. Repeating
  the movement in the test until it stays hides the defect.
- **An edge label lives on the edge, and its position depends on the drawing.** In the twelve-state
  automaton, the same `labelAt` that serves the cards falls on top of another arrow when the states
  become discs, because the edge gets longer. `ExpressionAutomaton` has one table per arrangement
  (`wideLabels`, `discLabels`, `tallLabels`); if you moved a state, photograph all three.
- **Zero conflicts doesn't prove precedence.** `%left '+' '*'` on a single line silences the four
  conflicts and computes `1 + 2 * 3` as 9. A table test with precedence also checks the tree, and not
  only `conflicts.isEmpty`.
- **The augmented start symbol is called `S'`.** With the name taken from the start symbol, it became
  `E'`, which the LL(1) chapter already uses for the rest of the sum.

## Step-by-step figures (December 2026)

- **A figure's trace is another program, and it ages far from the text.** Each one in `ParsersCore`
  (`EarleyTrace`, `GLRTrace`, `CombinatorTrace`…) has a second opinion in `FigureTraceTests`: the
  JavaScript engine, the chapter's code, or an exercise's answer key. A new trace comes with its own.
- **A local function inside `Canvas { }` is `nonisolated`** and can't reach what belongs to the
  screen. Compute beforehand, or use `Path` in a view.
- **`.position()` proposes to the piece the size of the whole `ZStack`.** A button with
  `maxWidth: .infinity` covers the figure. Give the piece `frame(width:height:)` before positioning
  it.
- **The `defaultValue` of a `PreferenceKey` with a value that isn't `Sendable` needs to be a computed
  `static var`.**
- **`Text("\(numero)")` formats by the system language, not the course's.** A counter uses
  `formatted(.number.locale(app.language.locale))`, and so does the step message.
- **A caption that tells you to click is a promise.** "Click a branch" was on the graph-structured
  stack before the branch responded to clicks. Read each caption with the figure open and do what it
  says.
- **A statement example runs against the solution.** `f(x, y)` stayed for months in `posfixo`, which
  rejects spaces. Input and output live in `exemplos`, in the exercise, and
  `solutionReturnsWhatTheExamplesSay` checks each row.
- **`<ol>` came out with a bullet, not a number**, until `LearnCore`'s `RichText` gained
  `orderedList`. A new block in `RichBlock` also goes into the Parsers `minimumWidth` and into the SQL
  table measurement.
- **A table header cell loses `<code>`**, because it goes through `RichText.plain`. Put the code
  snippet in the column beside it.
- **You can click a figure in a test.** `window.sendEvent` with `leftMouseDown` and `leftMouseUp` only
  reaches SwiftUI after `window.orderBack(nil)`; without that not even the buttons respond, and the
  test proves nothing. Click an ordinary button first, as a control, and don't pin `figureStep` on a
  figure where the click changes the step. A figure with a link needs an `OpenURLAction` in the
  environment: without it, `parsers://` goes to the system, which opens an alert on the Mac's screen.

## Exercises with ready-made code (December 2026)

- **An exercise's `prelude` runs in the same scope as `scanner.js` and the grader.** A function named
  `formatPattern`, `describeChar`, or `sticky` takes the place of the one already there, and the error
  shows up far away. It also doesn't go through Sucrase: it is pure JavaScript, and the types go in
  `dts`.
- **What the student calls and isn't in the editor shows in the pane**, under "Already written". A new
  name in `prelude` asks for short lines: the table fits without scrolling with up to 37 characters.
- **The output in `exemplos` is text, as the playground writes the value**, and not the list or object
  in JSON. With another type, the whole file stops being read.
- **The expected value of an exercise that repeats a figure comes from the figure's engine.**
  `TableExerciseTests` redoes each test of the "Tables and automata" module that way, and compares the
  ready table with its own. If you changed the figure's numbering or notation, it fails.
- **Starter code without memoization also needs to finish.** In `packrat`, twelve parentheses blow the
  limit of 500 thousand calls and the failure becomes a timeout, which teaches nothing. The deepest
  test has eight.
- **Every expression exercise tests two operators of the same level, in both orders.** Without
  `8/4*2`, `8/4/2`, and `2+8-3`, a parser that groups to the right or gives each operator its own
  level passed. `LevelWrongAnswers.swift` keeps the wrong answers; before adding one, check that its
  value really changes: `*` binding tighter than `/` only shows in `2*6/3`.
- **A rule that applies to several operators has a test for each neighbor.** The comparisons that
  don't chain were tested only with `<` and `<`, and `1 < 2 <= 3` passed; `%` only appeared alone, and
  `7 + 5 % 3` gave 0. Before calling a new exercise done, generate defects in the solution (swap a
  number in the table, take an operator out of the set, `while` for `if`, delete a line) and see which
  pass. `NeighbourWrongAnswers.swift` keeps one of each family.
- **A rejected input without `pos` in the tests means the statement doesn't say where the error is.**
  That is the case for JSON and for the inverted regex range: adding the position there would fail a
  correct solution.
- **The test that asks for deep nesting runs on the main thread.** Test threads have 512 KB of stack,
  and `CombinatorTrace` with a text full of parentheses ends the process with signal 10. Mark the test
  with `@MainActor`.
- **What is typed may have the name of a terminal.** The tables call the end of input `$` and a number
  `num`, and `1 $ 2` and `num` were accepted. `term`, in the guide's lexer, quotes both before looking
  up the table. The `theTablesGiveTheVerdictOfTheGrammar` test compares the tables with a handwritten
  parser, with random text.
- **In JavaScript, `src[i]` is half a letter.** An emoji became two tokens with half of the character
  each, and the figure showed a JSON error. The invalid token takes the whole character, through
  `Intl.Segmenter`.
- **The grammar also says what doesn't fit, and each absence calls for a test.** Of the 195 wrong
  answers tried in December, 116 passed, and most accepted what the grammar doesn't have: space, sign,
  decimal point, leading zero rejected, `==`, single quotes, `=` inside the expression, empty `;`.
  Read the grammar line by line and ask what another language would accept there.
  `RequirementWrongAnswers.swift` keeps one answer for each.
- **Every whitespace test also uses the line break and the tab, before the operator.** With a plain
  space, whoever only skips `' '` passes; with the break after the operator, the operand's `skipWs`
  hides the error.
- **"Until nothing changes" needs an input with more passes than rules.** With the usual grammars, one
  pass per rule was enough. `S: A; A: B; B: S c |` asks for five, with four alternatives.
- **A tokenizer figure and its exercise are two programs for one language.** `TokenizerFigureTests`
  gives both the same random text, and compares tokens and error positions. Change a rule in one and
  the other has to follow: `tok-operadores`, `tok-strings`, `tok-erros` and `tok-interpolacao`.
- **A figure position is a UTF-16 unit, not a box.** The tape draws one box per character, and `TextCells`
  turns a box into the position the exercises count, so an emoji takes two.
- **The course title changed, its ids didn't.** `CourseID.parsers`, the routes, the `Parsers` support
  folder and the repository keep the old name, because progress, notes and links are stored under them.
