<h1 align="center">Build Your Browser</h1>

<p align="center"><em>from markup to pixels, checked against WebKit</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A course where you build the rendering engine of a browser in TypeScript, one piece at a time:<br>
the HTML tokenizer and tree, the CSS parser, selectors and cascade, block and line layout, painting, clicks and links.<br>
Every piece is checked against WebKit, Safari's engine, which opens the same pages on your Mac.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
  <img src="https://img.shields.io/badge/WebKit-WKWebView-8E8E93?logo=safari&logoColor=white" alt="WebKit">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![Pocket Browser: the course engine and WebKit draw the front page of the pocket site side by side, with the DOM tab open in the inspector](../../screenshots/browser.png)

## What's inside

- **12 checkpoints in four parts, with 121 tests.** Each checkpoint is one stage of the engine, from `tokenize` to `History`. You write it in TypeScript inside the app. The pieces you haven't written yet are the reference ones, so the browser works from the first minute and you can start with any piece.
- **12 chapters**, two to four per part, that explain the why before the code, from *From URL to pixel* to *What a real browser still needs*.
- **31 figures** in the chapters: step the tokenizer one character at a time, make margins collapse, decide who wins a cascade, change a property and see which stages run again.
- **Pocket Browser:** an address bar and the same page drawn twice, by the course engine on the left and by WebKit on the right. The inspector shows the page's tokens, DOM, cascade, boxes and lines.
- **The pocket site:** 11 pages in each language, all inside the course's subset, with seven short stories about browser history and a torture page of the cases that are hardest to get right. Nothing is fetched from the internet.
- **WebKit as the judge:** the tests carry 6 pages recorded from WebKit (the tree, every computed style, the boxes, the words, the text runs and the element under 40 points of each page), plus 1,843 html5lib tokenizer cases, 316 tree cases and 198 WPT address cases, filtered to the subset.
- **Pocket fonts:** Helvetica, Georgia, Times, Verdana and Menlo, four styles each, as a table taken from CoreText: the advance of every character, the kerning pairs, the ligatures and the vertical metrics. Your layout measures text in plain JavaScript and gets the widths WebKit gets.
- **267 wrong answers:** plausible mistakes, each one caught by at least one test, in both languages.
- **English and Brazilian Portuguese:** statements, hints, tests, chapters and the pocket site exist in both.

## The pieces

Each piece uses only the ones before it. A piece that calls another receives `P`, the pieces in use, so your own code is what runs once it passes. The last test of every checkpoint runs your piece against the outside judge:

| # | Piece | What you write | Last test |
| --- | --- | --- | --- |
| 1 | `tokenize` | tags, attributes, comments, the doctype, character references, the raw text of `style` and `script` | 1,843 html5lib tokenizer cases |
| 2 | `buildTree` | the stack of open elements, the insertion modes, the `html`, `head` and `body` a page leaves out, the `p` a block closes | 316 html5lib tree cases |
| 3 | `tokenizeCSS`, `parseStylesheet` | CSS tokens, rules and declarations, and the recovery that drops a broken one | the computed styles of the WebKit pages |
| 4 | `parseSelectors`, `matches` | type, class, id, `*`, descendant and child combinators, lists, specificity | the computed styles of the WebKit pages |
| 5 | `cascade`, `computeStyle` | origins, `!important`, specificity and order, inheritance, `em` and `%` in 1/64 px, colors, shorthands | the computed styles of the WebKit pages |
| 6 | `buildBoxes` | the layout tree: `display: none`, anonymous blocks, collapsed whitespace | the boxes of the WebKit pages |
| 7 | `layoutBlock` | auto and fixed widths, `auto` margins, heights, margins that collapse | the boxes of the WebKit pages |
| 8 | `breakLines` | each word measured with the space after it, greedy breaking, hyphens, `<br>`, widths cut to 1/64 px | the words on each line of the WebKit pages |
| 9 | `layoutInline` | line height (with the Helvetica and Times rule for `normal`), the baseline with mixed sizes, `text-align` | the boxes of the WebKit pages |
| 10 | `paint` | the display list: backgrounds, four rectangles per border, text on its baseline, in painting order | the reference, itself checked against WebKit pixel by pixel |
| 11 | `hitTest`, `linkAt` | the deepest element under a pixel, in reverse painting order, and the link above it | the element under 40 points of each WebKit page |
| 12 | `parseURL`, `serializeURL`, `History` | addresses in parts, relative addresses resolved against the page, back and forward | 198 WPT address cases |

The subset is stated on screen. HTML without forms, tables, images, scripts or frames. CSS with `display` (`block`, `inline`, `none`), margins, padding, solid borders, `width`, `height`, `color`, `background-color`, the `font-*` properties, `line-height` and `text-align`. No `float`, `position`, flexbox, grid or pseudo-classes.

## Checkpoints

A checkpoint opens with its statement and the starter code in a TypeScript editor with suggestions after a dot. The statement ends with what comes ready for that piece (the types and the helper functions), and the four largest pieces (`tokenizer`, `tree`, `cascade` and `navigation`) come with a plan of attack in the order of the tests. **Test** (⌘↩) runs every test; a test is a list of steps, and the one that fails shows the expected value, the actual one and the line in your file. Each checkpoint has five hints, shown one at a time, and the solution is a click away, after a confirmation.

![The Lines checkpoint with the starter code: the first test fails and shows the three lines WebKit makes of a sentence in a block 120 pixels wide](../../screenshots/courses/browser/checkpoint.png)

The inspector has two panels: **Reading**, with the idea behind the piece and its rules in a few lines, and **Prompt**. When a test fails or the file doesn't compile, **Explain** asks the Mac's on-device model what went wrong. Once every test passes, **Try in lab** opens the Pocket Browser running your pieces.

## WebKit as the judge

The inputs of the tests were opened in WebKit on the Mac when they were written, and the recorded pages carry WebKit's answers, so the suite runs without opening WebKit. The tokenizer and the tree end with the html5lib suites, the cases browser makers use to check their HTML parsers, reduced to what the course covers. The pieces from the CSS parser to hit testing end with the recorded pages: the computed style of every element, the box of every block and inline element, the line each word lands on, and the element under 40 points of each page. Painting is compared there with the reference engine, whose display list a separate script checks against WebKit's pixels.

![The Tokenizer checkpoint with the solution: all 15 tests pass, the last one with the 1,843 html5lib cases](../../screenshots/courses/browser/tokenizer.png)

Some of what WebKit does is written in no specification, and the statements and chapters say it: layout in units of 1/64 of a pixel, cut and not rounded; a word measured together with the space after it; font metrics in 32-bit floats; Helvetica and Times adding 15% of their height to the ascent; a break after every hyphen followed by a letter or by another hyphen.

## Overview

The Overview shows the engine as a map of its twelve pieces in four layers, with the state of each one: yours (it passes every test), started, or the reference. Selecting a piece shows what you write in it, its chapter and how many of its tests pass. Above the map, a card opens the first chapter you haven't read or the next piece to build.

![Overview: the map of the twelve pieces in four parts, with the selected piece in the inspector](../../screenshots/courses/browser/overview.png)

## Pocket Browser

The lab has back, forward, reload, home and an address bar, and the same page twice, at the same width. On the left, the course engine draws the display list on a canvas; on the right, WebKit draws the same HTML. Above the left side, **Same as WebKit** or the number of differences. A link clicked on either side is followed by the pieces: on the left, `hitTest` and `linkAt` find it; `parseURL` and `serializeURL` resolve it against the page, and `History` keeps the way back and forward. Clicking anything else, or Option-clicking a link, selects the element and outlines it on both sides.

![Pocket Browser with My pieces on: every piece comes from the solutions, and the left side is titled Your pieces](../../screenshots/courses/browser/pocket-mine.png)

The inspector has five tabs: **Tokens**, **DOM**, **Style** (the rules that match the selected element, in cascade order, with origin and specificity, then its declared values and its computed style), **Boxes** (each box with x, y, width and height) and **Lines** (the lines of each block). When the engine and WebKit disagree, the differences come first, in text, with the value on each side.

Each difference is also outlined over the page, on both sides: the box, the line or the element where the two disagree. Clicking one, on the page or in the list, selects its element, shows the value on each side, and draws dashed where the other side put the same thing. The button at the end of the address bar turns the outlines off when they get in the way of reading; with **Same as WebKit** there is nothing to outline.

![The differences over the page: a cascade piece that ignores text-align leaves the centered and right-aligned text of the torture page on the left; each difference is outlined on both sides, and the selected one shows the value of each side in the inspector](../../screenshots/courses/browser/differences.png)

![The Style tab with the front page's h1 selected and outlined on both sides: the three rules that match it, with origin and specificity, then its declared values and its computed style](../../screenshots/courses/browser/style.png)

![The Boxes tab: the layout tree of the front page, each box with x, y, width and height](../../screenshots/courses/browser/boxes.png)

![The Lines tab: each block of the front page and its lines, with the position, the size and the text of each one](../../screenshots/courses/browser/lines.png)

**Reference** and **My pieces** switch the engine. With **My pieces**, every piece of yours that has passed all its tests replaces the reference one, in the last version that passed: editing a piece never breaks the page halfway, and the new code goes in once it passes again. A note lists which ones are in use. If one of them doesn't compile, the browser goes back to the reference pieces and says which file failed; an exception thrown by one of your pieces appears above the page, and a loop that runs for more than 3 seconds is stopped, with the name of the piece.

### The pocket site

The site lives at `http://pocket.test/`. Its front page leads to seven short stories: WorldWideWeb, Mosaic, the CSS proposal, KHTML becoming WebKit, Acid2, the WHATWG writing down how browsers really read HTML, and Blink. The torture page puts side by side the cases that each needed a fix in the reference engine: margins that collapse through the parent, hyphens and long words, kerning before a space, Helvetica with a normal line height, mixed sizes on one line, and borders, padding and `auto` margins. An unknown page opens **Page not found**, and any address outside the site opens a page that says the browser has no network.

## Chapters

| Part | Chapters |
| --- | --- |
| 1. From Text to Tree | *From URL to pixel*, *A machine that reads tags*, *Why HTML never fails* |
| 2. From CSS to Style | *Reading a style sheet*, *The cascade*, *Specified, computed and used values* |
| 3. Boxes and Lines | *Everything is a box*, *How text becomes lines* |
| 4. Pixels and Clicks | *A list of things to paint*, *What a change costs*, *What an address says*, *What a real browser still needs* |

The last chapter lists what a real browser adds (floats, flexbox and grid, images and web fonts, the network, JavaScript, processes and sandboxes) and where to read next, starting with [Web Browser Engineering](https://browser.engineering/) by Pavel Panchekha and Chris Harrelson.

## How it's checked

`swift test` checks, in English and in Portuguese, that:

- every checkpoint's solution passes all its tests, and its starter code fails on an expectation, not on an exception or a timeout;
- each of the 267 wrong answers fails at least one test;
- the reference engine matches the 6 recorded WebKit pages, and the judge catches a tokenizer that changes the text;
- the reference passes the 1,843 tokenizer, 316 tree and 198 address cases, and the tokenizer and tree statements state those counts;
- both languages have the same checkpoints, tests and chapters, with no Portuguese in the English text and no English in the Portuguese prose;
- the Pocket Browser page builds with the reference and with the student's pieces, refuses a piece that doesn't compile, and every link of the pocket site leads to a page that exists.

```bash
swift test --filter BrowserCoreTests
```

The same tests run in Node, against the solution and the starter code of each checkpoint, and so do the wrong answers:

```bash
node tools/browser/check.mjs lines -v
```

```bash
node tools/browser/wrong.mjs
```

Three Swift scripts compare the reference engine with WebKit itself, in an offscreen `WKWebView`. `conform.swift` compares the tree, the styles, the boxes, the lines and the element under 40 points on 300 random pages; `--site` does the same with every page of the pocket site, in both languages, and `--write` records the pages the tests use:

```bash
swift tools/browser/conform.swift --site
```

`paint.swift` draws the reference display list on a canvas and compares it with WebKit's pixels:

```bash
swift tools/browser/paint.swift
```

`fonts.swift` generates the pocket fonts from CoreText, and `--check` measures a corpus of 51,358 words at many sizes and compares every width with CoreText's (about two and a half minutes):

```bash
swift tools/browser/fonts.swift --check
```

`tools/browser/suites.mjs` filters the html5lib and WPT suites, from clones kept outside the project, and writes the cases the tests use.

## How it's built

- [`Resources/browser`](../../../Resources/browser): the statements, starter code and tests in `en/` and `pt/`, the pocket site in `site/`, the lab page in `web/`, and in `js/` the reference pieces, the shared kernel, the pocket fonts and the recorded cases.
- [`Sources/BrowserCore`](../../../Sources/BrowserCore) loads those sources and builds the lab page; [`Sources/BrowserUI`](../../../Sources/BrowserUI) has the Overview, the Pocket Browser and its inspector.
- [`Sources/PieceCore`](../../../Sources/PieceCore) and [`Sources/PieceUI`](../../../Sources/PieceUI) are shared with the TCP, Database, Editor and 3D Projection courses: TypeScript stripped of its types and run in JavaScriptCore, with a one-second limit per test, and the checkpoint screen.
- [`tools/browser`](../../../tools/browser): the Node and Swift scripts above.
