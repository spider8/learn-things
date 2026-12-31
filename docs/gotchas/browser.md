# Browser course gotchas

What cost time in the "Browser" course (a rendering engine from scratch) and the rule that keeps
it from happening again. Read the root `gotchas.md` too, which applies to every course. The spec is
`docs/browser.md`.

## The judge

- **Every claim about WebKit is checked in this Mac's WebKit.** `swift tools/browser/conform.swift
  500` compares 500 random pages (tree, styles, boxes, line breaks, text runs and 40 clicks per
  page); `--page x.html` shows all the differences of one page; `--trees x.json` compares only the
  tree of a list of snippets, which is how the inputs of the tokenizer and tree tests are checked.
  `swift tools/browser/paint.swift 200` compares the pixels of the paint list with WebKit's, and
  `swift tools/browser/fonts.swift --check` the font table with CoreText.
- **The judge lives in `testkit.ts` (`webkitDifferences`), not in the script.** `conform.swift` and
  the repository tests use the same function; the tests judge the pages recorded in
  `webkitcases.ts` without opening WebKit. If you changed the engine in a way that changes the
  output: run conform, and record again with `--write 6` only if all 500 pages match.
- **The list of properties in the snapshot is `WEBKIT_PROPS`, in `testkit.ts`.** `conform.swift`
  reads it from there when building the script that runs in WebKit; the recorded elements are
  arrays in that order. With objects, 16 pages came to 1.5 MB.
- **A test input that WebKit handles outside the subset is no good.** A `<td>` outside a table
  disappears from WebKit's tree; `&not` is in the real table of names and not in the course's.
  Change the input, not the engine.

## What WebKit does that is written nowhere

- **Layout in LayoutUnit: 1/64 of a pixel, truncated** (`layoutUnit` in `kernel.ts`). A word fits
  when `layoutUnit(used + width - trailing space) <= width`: truncation, not rounding. Words are
  measured with the space that follows them, and the line breaks after each hyphen followed by a
  letter or by another hyphen.
- **Font metrics are float32.** `ascent = f32(units * f32(size) / upem)`, and Times and Helvetica
  gain `floor((ascent + descent) * 0.15 + 0.5)` on the ascent. Half-leading is float32 too, lines
  stack at exact positions, and only the block height goes to LayoutUnit.
- **A numeric `line-height` multiplies the already truncated size**:
  `layoutUnit(layoutUnit(fs) * factor)`. In px, em or % the value stays exact, with no truncation.
- **Kerning is between glyphs, and a ligature is one glyph.** "f" + "fi" uses the "f"/"fi" pair, and
  not "f"/"f". The table records the kerning around the ligatures.
- **`b` and `strong` are `bolder`**: 400 becomes 700 and 700 becomes 900. The bold face applies
  from 600 up.
- **A click is the pixel's square**, and text comes before boxes, in the font area (from the
  baseline minus the ascent to plus the descent). An empty box is never clicked; nothing underneath
  returns the `html`. One difference is left in some 40 thousand clicks on an edge below 1/64, which
  the judge forgives when WebKit 0.03 px to the side answers the same as the engine.
- **When drawing, rectangle edges and the baseline snap to whole pixels**; the x of text does not.
- **A `<style>` before the doctype turns on quirks mode.** To remove link underlines in the pixel
  comparison, the rule goes at the end of the page.

## The tokenizer

- **An old name without `;` counts as a prefix**: `&copyx` is `©x`. In an attribute, not when a
  letter, digit or `=` follows.
- **`<!-->` and `<!--->` are empty comments**, `--!>` closes a comment like `-->`, and a comment
  with no end finishes with the page, without the dashes of the `-->` or `--!>` it was starting.
- **A tag the page cuts off before the `>` disappears**, and a `</` at the end stays as text.
- **HTML whitespace is space, tab, `\n` and `\f`.** `\s` and `trim()` also catch `\v` and others,
  and the doctype name came out wrong.
- **The end of the page closes an open `style` or `title`** before creating the `body`; without
  that the `body` ended up inside the `head`.

## The tree and the URLs

- **A second `<html>` or `<body>` creates no element:** the missing attributes go to the one that
  already exists.
- **After `</html>`, a comment belongs to the document**, next to the `<html>` (the "after after
  body" mode); after `</body>`, it belongs to the `<html>`.
- **`http:pagina.html` on an http base is relative.** Only `//` after the scheme starts a new host.

## The official suites

`node tools/browser/suites.mjs <html5lib-tests> <wpt>` filters the suites by the subset and checks
the reference; with `--write` it records `js/html5lib.ts` and `js/urlcases.ts`. The two repositories
live outside the project (shallow clone; from WPT, only `url/` and `html/syntax/parsing/`), and
downloading them again needs the owner's permission. After recording, the number of cases in the
tokenizer statement has to follow: a test enforces it.

- **The tree tests left html5lib-tests** and today live in WPT, in
  `html/syntax/parsing/resources/*.dat`, in the same format.
- **The specification gained processing instructions** (`<?x ...?>`) in 2026, and html5lib already
  expects them. WebKit still turns them into a bogus comment, and the course follows WebKit: every
  case with `<?` is left out.
- **`JSON.parse` puts numeric keys first**, and the attribute order of `<a a 0>` is lost. Those
  cases are left out.
- **The same case appears in several files and states**: the filter removes duplicates, and the
  number the statement quotes is that of the recorded file.
- **The order of the file is that of the first error the student sees**: readable ASCII first, from
  shortest to longest.

## The Pocket Browser

The lab is a WebKit page (`web/page.ts`) with the course engine on a canvas, on the left, and the
same HTML in an iframe, on the right, at the same width. The WebKit snapshot the judge uses
(`webkitTruth`, in `testkit.ts`) is the same in `conform.swift` and in the page.

- **`sandbox` on the iframe, even with `allow-same-origin`, silences the listeners the parent page
  puts on its document**: clicking a link on the WebKit side did not arrive. The site is the
  course's own and has no script, and the app still cancels any navigation other than the page
  load.
- **A word split at a hyphen has one rectangle per line.** The snapshot compares the following word
  with the last of them, otherwise it reports a break that did not happen. The 1px slack covers the
  rounding of the runs of a text node.
- **`text-decoration` is outside the subset**: the site sets `a { text-decoration: none }`, which
  the engine ignores and WebKit follows, so that both sides look the same.
- **A new page on the site goes through the judge**: `swift tools/browser/conform.swift --site`
  judges all of them, in both languages, and a test checks that every link leads to a page that
  exists.
- **The difference overlay comes from the judge, not from re-reading its text.**
  `webkitDifferences` returns `found` next to `errs`, with the element path and the rectangles of
  each side; the text of each difference did not change, because the checkpoint tests and
  `conform.swift` read it with regular expressions. A new difference in the judge goes through
  `note(text, place)`, otherwise it shows up in the list and not on the page.
- **With the overlay off, the chosen difference cannot hide the blue mark.** The first version hid
  the selection whenever a difference was chosen; with the outlines off, a click on the list showed
  nothing on the page. The blue mark only goes away when the orange outline of the chosen one is
  drawn in its place.
- **The overlay screenshot uses `-test mistake`**: the solutions, with the cascade missing the
  `text-align` line (`CourseModel.launchMistake`), on the torture page. The bug shifts only the
  centered and right-aligned text; a margin or line bug pushes the whole page, and everything from
  there down becomes a difference. A test checks that the line still exists in the solution of both
  languages.
- **The DOM tab escapes the line breaks in text**: the html5lib format puts a whitespace node on
  several lines, and the panel would show it split.

## From CSS to style

- **A piece that calls another piece receives `P`.** The student's code runs inside a function, and
  the bare name (`parseSelectors`) is always the reference one. `cascade(el, sheets, P)` and
  `computeStyle(el, sheets, parent, P)` call `P.parseSelectors`, `P.matches`, `P.parseStylesheet`
  and `P.cascade`, as `layoutBlock` already did. Without that, the last selector test passed with
  the starter code, and the lab showed the reference selectors.
- **The `style` attribute beats author sheets in `!important` too.** The reference gave both the
  same weight and broke the tie by specificity, where the attribute has `[0,0,0]`; the 300 random
  pages never had the case. The order is browser, author, attribute, and then the important ones of
  author, attribute and browser.
- **A snippet that goes to WebKit carries `<!DOCTYPE html>`.** Without it the page opens in
  compatibility mode, the `body` takes the whole window and every box differs.
  `conform.swift --pages` takes snippets and judges everything, not just the tree.
- **`display: flex` is valid in WebKit**, it is just outside the course: an example of an invalid
  value is one no browser accepts, such as `blok`.
- **The test selectors go through `querySelectorAll`**, and the example elements have an id so that
  two equal `p`s do not get mixed up in the list.

## Boxes and lines

- **A line also breaks after a hyphen that starts a word.** WebKit splits `x-ray -minus` into
  `x-ray -` and `minus` (UAX #14: after a hyphen followed by a letter), and the reference only
  broke after a hyphen preceded by a letter. The 300 random pages never had the case.
- **Only the advance of the space comes off the hanging space; the kerning with the letter before
  stays.** `TA ` in Times has -0.875 px of kerning between the `A` and the space. At the end of the
  line WebKit counts `TA` as 19.18 px, and not the 20.05 of `TA` measured alone: `TA TA TA` fits in
  two lines in a 43px box, and the old reference, which measured the word with and without the
  space, broke it into three. This file said that CoreText "sometimes applies" that kerning and
  that the breaks did not change; both things were wrong. `space` is `measureText(' ', font)`, in
  the `lines` piece and in `inline`.
- **A run of hyphens breaks after each one.** `a--b` becomes `a-`, `-` and `b`: the opportunity
  comes after a hyphen followed by a letter or by another hyphen. WebKit also breaks after a hyphen
  before a digit when there is a letter or digit before (`2026-12-20`, `1-2`) and around other
  punctuation; the course does not do that, the reading says so, and the page generator and the
  tests stay away from it (`-5` and `a-.b` whole are the cases that get in).
- **A form feed (`\f`) is not whitespace to CSS.** In HTML it separates attributes, but in text it
  is a character like any other: WebKit draws `a\fb` at 26.66 px and `a b` at 19.10. The `boxes`
  piece collapses only space, tab and `\n`.
- **An `auto` margin only splits the leftover when the border box is narrower than the
  container.** In a box of its width or larger, every `auto` margin is 0
  (`computeInlineDirectionMargins`, cases one to four). WebKit does not add the other margin into
  the math, as CSS 2.1 requires: 700px with `margin-right: 200px` in 784px gives
  `margin-left: -116px`. The reference gave the negative leftover to a lone `margin-left: auto`,
  and a 900px block started at x -108.
- **`LineBox.x` is where the text starts, after `text-align`**, and `width` is the width
  `breakLines` gave. Before, `x` was always the block's, and no test looked.
- **A test the wrong answer does not catch calls for a page that shows the difference**: lines with
  height off the multiples of 1/64 (mixed fonts with `line-height: 1.3`) and a large-font block
  with a small word (the strut). When the difference is in the last digit of a float, look for the
  page with a script: generate candidates, run the reference and the mutated reference, and keep
  the first one where the outputs differ.

## Pixels and clicks

- **The course's color parser only reads hexadecimal and names.** `rgb()` and `rgba()` become an
  invalid color, and the background disappears; WebKit reads them. A test page uses `#008000` or
  `pink`.
- **Corners of borders with different colors do not match pixel for pixel.** WebKit cuts the corner
  diagonally, and the reference lets the top and bottom sides cover the corner. The difference fits
  within the slack of `tools/browser/paint.swift` (less than 0.2% of the pixels, fewer than 40 very
  different ones); the reading tells the student this.
- **The paint list has no direct judge from WebKit in the tests.** The last test of the checkpoint
  compares with the reference, and the reference is checked pixel by pixel by `paint.swift`. Run it
  after touching layout or paint.
- **Hand-picked click points go through `elementFromPoint`.** `conform.swift` only clicks 40 fixed
  points per page; the points of the hit test tests were checked one by one in a WKWebView before
  going in.
- **`wrong.mjs` accepts only one filter**: `wrong.mjs paint hitTest` checks only `paint` and says
  all were caught. Run without a filter before trusting the summary.
- **A wrong answer can be equivalent to the right one.** "`a` without `href` returns `null` right
  away" only differs with an `a` inside an `a`, which HTML does not allow to exist. Every wrong
  answer needs a test that sets it apart, and `swift test` complains when there is none.
- **`ftp://` is a valid address in the URL standard.** The course only accepts `http` and `https`,
  and the test says so in its name ("What the course does not take as an address").
- **`back()` and `forward()` return the current address even without moving**, and `historyAfter`
  in `testkit.ts` shows `(returned X)` when what came back is not the current one. Without that,
  returning `null` at the start of the history passed.

## The content review (December 20)

- **The random pages of `conform.swift` do not replace a direct test.** The review mutated the
  reference rule by rule (a small find/replace in each), and 136 of those wrong answers passed the
  whole suite, with the 300 pages green. Each rule in the statement has a test line that shows it
  and an entry in `WrongAnswers.json` (there were 93, there are 229).
- **The `find` of a wrong answer carries no comment line.** The solution of each language loses the
  comments of the other, and a `find` with `// en:` does not match in Portuguese. If you touched
  the reference: run `wrong.mjs`, which reports the `find` that no longer appears exactly once.
- **A branch no input reaches leaves the reference.** `IMPLIED_END` in the tree, the
  `out.length ? out : ['']` of `resolvePath` and a detour in the cascade changed no output, and no
  test can require from the student what the reference does not do.
- **The starter code fails every test.** A test that only says "returns `null`" passes with the
  initial `return null`: add a valid case to it (port 65535 next to 99999).
- **A ready-made helper has the same name and the same text in the starter code and in the
  reference** (`utf8Bytes`), and a comment that explains the bit math: the student reads the
  starter code, not the kernel.
- **`shownTree` shows one text node per line.** Joining neighboring texts in the output hid the
  wrong answer that created two text nodes in a row.
- **A selector test that compares letter case carries `<!DOCTYPE html>`.** In quirks mode WebKit
  compares classes and ids case-insensitively, and the test recorded the wrong behavior.
- **The statement lists what comes ready.** The student does not open `kernel.ts` in the app: the
  types go in a code block with lines of up to 40 columns, and each ready-made function gets a
  line, under "What comes ready for this piece:" and before the hints.
- **A WebKit class name is checked in its code**, at
  `raw.githubusercontent.com/WebKit/WebKit/main/Source/WebCore/...`. `HTMLTreeBuilder` has one
  method per token type, not per mode; there is no "style sharing resolver" to cite; `PaintPhase`
  lives in `rendering/paint`; the cascade is in `style`, and not in `css`; `LayoutUnit` writes 64
  as `1 << 6`. What could not be checked left the text.
- **A reading example goes through WebKit too.** `<b><p>x</b>y` does not leave the `y` bold (the
  tree is `<b></b><p><b>x</b>y</p>`); the right example of a reopened formatting element is
  `<p><b>x<p>y`. Japanese needs no dictionary to break lines (UAX #14), Thai does.
- **Firefox's XHTML "yellow screen" has no source I can reach.** The reading tells what this Mac's
  WebKit does with a malformed XHTML: an error box and the page up to the error.
- **"Box" is the layout box.** For letters, the Portuguese text says "em maiúsculas ou
  minúsculas", and the lab is called Navegador de bolso in Portuguese, not Pocket Browser.
- **The scratch folder is shared between agents of the same session.** Two reviewers with one
  `m1.json` each step on each other: each one works in its own subfolder.

## The second review (December 21)

- **A line only exists with text or `<br>`.** `<p><b></b></p>` is an empty block, and margins go
  through it (`hasLines`). The 500 random pages never have an empty inline element.
- **`inherit` on a property that has a derived value is checked separately.** Border width and
  color fell back to the value of one who declared nothing (3px, the `color`), and `font-size: 0`
  is a `number` token, not a dimension.
- **A shorthand applies as a whole or not at all.** `margin: 5px blue` changes no side, and
  `border: inherit` inherits the three values of the four sides.
- **The `html` margin shifts its box.** The one that applies it is `render` in `kernel.ts`, because
  the `blocks` piece receives in `at.y` where the border box starts.
- **The URL standard encodes `^` in the path** (`%5E`), and so does WebKit; the WPT cases that fit
  the course have no `^` in the path.
- **The rules in the Style panel come out ordered by the cascade**, and not in sheet order: that is
  what the text under the list says.
- **The judge writes in English; the screen translates by the start of the sentence**
  (`PageState.Difference.title`). A new `note` in `testkit.ts` needs its start in `kinds`,
  otherwise it shows raw in Portuguese.
- **The two lab headers have the same height at every width.** One of them wrapping a line on its
  own pushes down the page on that side, and the comparison looks wrong.
- **A cascade candidate is only the declaration whose selector matches.** The text counted four and
  excluded one.
- **The trees of the DOM and Boxes tabs leave `page.ts` structured.** What comes from a student
  piece goes as text (`String(...)`): a `NaN` becomes `null` in the JSON, and the whole panel stops
  updating.
- **The side hidden in the narrow window uses `visibility: hidden`, not `display: none`.** The
  WebKit snapshot measures the iframe's rectangles, and without layout they would all be zero. The
  cutoff width (520px) is in `browser.css` and in `page.ts`, and the two change together.
- **The bar calls `__page.open`, and links `go`.** Only in the bar is `exemplo.com` a site; in a
  link it is a page alongside.
- **The rows of the panel trees have their own id (`TreeRowID`).** The panel scrolls to the chosen
  element by id, and a bare `Int` would be confused with the index of the differences, which are in
  the same scroll view.
- **The testkit shows the object when the answer does not have the expected shape.** A `shown…`
  that reads the field of a wrong token writes `undefined`, and the panel does not say what came.
  `shownToken` and `shownCSSToken` return the object; lists of texts reach the panel one line per
  item (`lines`, in `harness.ts`).

## The HTML and CSS figures and readings (December 29)

- **A figure that runs a machine has its own engine in Swift, and the test compares it with the
  reference one.** `TokenizerSketch`, `TreeSketch`, `SelectorSketch`, `CssSketch` and those of the
  values go through all the course's html5lib cases and through thousands of shuffled pages
  (`MachineFigureTests`, `StyleFigureTests`). If you changed the reference, run both.
- **The stack of open elements is not a path in the tree.** A `<title>` after `</head>` goes into
  the `head`, which has already left the stack. What always holds is that each element on the stack
  is inside the one below.
- **Top margins are no good for showing what would happen if `margin` were inherited**: they
  collapse, and the result is the same. The figure uses `margin-left`.
- **A missing quote is not a good recovery example in the course**: `valid` accepts a strange
  `font-family`, and the damage does not show. The figure uses the comment that never closes.
- **An inherited `currentcolor` differs from WebKit on purpose.** `computeStyle` resolves it right
  away, and in a browser it is inherited as a keyword. The reading says so; do not record a test
  page with `border: inherit` over a `currentcolor`.
- **The border colors were in the WebKit snapshot and nobody compared them**: using the top color on
  all four sides passed everything. Today `webkitDifferences` compares the top one and the left one.
- **The home page numbers quoted in the readings come from a test**
  (`readingsCountTheHomePageRight`). If you touched `site/*/index.html` or what paint generates,
  the test says which number in the table changed.

## The layout and paint figures and readings (December 29)

- **The background of `html` or `body` paints the canvas, not the box.** The one that does it is
  whoever draws the list (`canvasColor`, in `kernel.ts`, called by `page.ts` and by
  `paint.swift`). One more item in `paint` would break the piece of those who already solved it.
- **The WebKit snapshot comes out at the screen's scale.** `paint.swift` compared a 2x snapshot
  with a 1x canvas and reported correct pages; its canvas now follows `devicePixelRatio`.
- **The code block in the readings is `ts`, never `js`.** `CodePalette` does not know `js`, and
  `everyCodeFenceHasColor` fails.
- **`ChangeData.swift` comes out of the engine.** Changing `worldwideweb.html`, the cascade, layout
  or paint changes the data of the `change-cost` figure; the test
  `changeCostFigureCountsWhatTheEngineChanges` runs the same script and says what changed.

## The Pocket Browser and the student's loops (December 29)

- **A WebKit page has no `Watchdog`.** An endless loop in a piece hung the page, and the Reference
  button, which runs on the same page, hung with it. `LoopGuard` (`Sources/PieceCore`) puts a clock
  on every student loop and applies to the two labs that use `pageScript`, this one and the Pocket
  Editor. Left out are the regular expression that backtracks endlessly and exponential recursion;
  that is why `PocketView` opens a new `WKWebView` on each mount.
- **The endless loop test replaces the whole piece.** Finding the body of a solution function by
  the first `{` lands on the type annotation of a parameter (`at: { x: number }`), which sucrase
  erases, and the test ends up running the solution intact.
- **The reading column is narrower than the full figure of the steps.** At a 1440 point window,
  `url-to-pixel` falls back to the fourteen stacked steps, over a thousand points. The mode that
  follows one chunk has its own drawing, about 300. Measure the height of the shot at 780 and at
  388 before putting steps in a tall figure.
- **The solution is also checked against its own statement.** `paint` said that transparent text
  does not become an item, and the solution painted it. It only showed up when writing a wrong
  answer for each sentence. `conform.swift` does not catch it: the pixel is the same.
- **WebKit's pixel sum truncates, and `layoutUnit` rounds down.** They differ by -0.3 px, and only
  for negative positions. Do not create a test in that range: it would pin the divergence.
- **"Transparent paints nothing" applies to the background, to each side of the border and to the
  text.** The test only had the first two, and no recorded page has `color: transparent`.
