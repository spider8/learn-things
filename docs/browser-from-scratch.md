# A browser from scratch

Feasibility study for Learn Things · December 19, 2026

The six recommendations were approved the same day. The spec is in `docs/browser.md`.

**It is feasible, if the course is the rendering engine and not the whole browser.** The student
writes, in TypeScript, the path from the text of a page to the pixels: the HTML tokenizer and tree,
the CSS parser, the selectors, the cascade, block and line layout, and the paint list. Networking
stays with the TCP course, and the page's JavaScript stays with JavaScriptCore.

The course would have what Database has with `sqlite3` and Editor with Vim: **a real judge that is
already on the Mac.** WebKit opens the same page in a `WKWebView`, and the boxes and line breaks of
the student's browser are compared with its own. I checked this in a prototype before writing this
text, and the comparison is exact.

## What I checked in real WebKit

I built a throwaway engine of 188 lines of JavaScript (`~/Learn/navegador-prova`). It does HTML,
DOM, CSS with descendant selectors, cascade with specificity and inheritance, block layout with
margin collapsing and line layout with bold and italic. I ran the engine in a `JSContext`, as the
app runs the pieces, and the same page in an offscreen `WKWebView`. The text width comes from
CoreText through a `measure(texto, fonte)` function that Swift answers.

I compared **300 random pages**, with 32,132 words and 3,105 boxes in four system fonts (Helvetica,
Georgia, Times and Verdana), from 11 to 24 px, with randomly drawn widths, margins, borders and
padding. **All 300 match:** the boxes with a maximum difference of 0.02 px, all line breaks equal
and the position of each word within 1 px. WebKit rounds the rectangle of a run in the middle of a
text node to the whole pixel, hence the 1 px tolerance. The engine took 2.4 s for the 300 pages,
including 940 thousand text measurements that pass from JavaScript to Swift.

None of the four differences that showed up along the way was a defect of WebKit. Each one is a
lesson of the course:

| The prototype got wrong | What WebKit does | Where it goes in the course |
|---|---|---|
| Heights 0.03 px larger (`0.67em` of `h1`) | Keeps measurements in multiples of 1/64 px (`LayoutUnit`) | `cascade` piece |
| Lines 1.3 px shorter in Helvetica | Measures each word together with the following space. Applies kerning between the last letter and the space, but not between the space and the next word | `lines` piece |
| `yo-yo` went whole to the next line | Also breaks after a hyphen followed by a letter or another hyphen | `lines` piece |
| A word that was over by 0.003 px | Rounds the line width to 1/64 px before deciding whether it fits | `lines` piece |

There is a fifth lesson, which I checked separately. In Georgia, Verdana, Menlo, Avenir Next and the
system font, `line-height: normal` is the sum of CoreText's ascent, descent and line gap, each one
rounded. In Helvetica and Times, WebKit adds 15% of the font height to the ascent, for old
compatibility. With this rule, the 42 combinations tested match.

To repeat the proof:

```bash
cd ~/Learn/navegador-prova && swiftc -O harness.swift -o harness && ./harness "$PWD" 300
```

### What was not tested

- Fonts of different sizes on the same line. This involves the baseline and `vertical-align`.
- Blocks and text mixed in the same parent, which require anonymous boxes.
- Painting. Comparing pixels with WebKit runs into the smoothing of text edges. The proposal is to
  compare the paint list, that is, rectangles, borders and runs of text with position, and not the
  image.
- The HTML tokenizer and tree with the html5lib cases (MIT license, updated in November 2026). The
  full algorithm is enormous. The course would use a filtered subset.

## Why it is not the Parsers course or the TCP course again

| Built here | Another course already explains |
|---|---|
| HTML tokenizer as a state machine | Parsers (lexer, states) |
| CSS parser with error recovery | Parsers (recursive descent) |
| Fetching the page | TCP and HTTP (the HTTP client is already a piece there) |
| Keyboard and DOM events | Editor (the lab is already a `WKWebView`) |

The part no course has is the one most asked for by people who want to understand the web: how CSS
turns into boxes and how text turns into lines.

## The course

Four parts and 12 pieces, in the piece family (`PieceCore` and `PieceUI`), like Database and Editor.
Each piece uses only the previous ones. The ones the student has not done yet are the reference
ones, so the browser works from the first minute. Every piece starts with a reading of the why.

| Part | Pieces | The judge |
|---|---|---|
| 1. From text to tree | `tokenizer` (states, attributes, comments, `&amp;` and `&#39;`), `tree` (stack of open elements, implicit `html`/`head`/`body`, `<p>` that closes by itself, void elements) | filtered html5lib cases and WebKit's DOM serialization |
| 2. From CSS to style | `cssParser` (rules, declarations, error recovery), `selectors` (matching and specificity), `cascade` (origin, order, inheritance, `em` to px, 1/64 px) | WebKit's `getComputedStyle` |
| 3. Boxes and lines | `boxes` (layout tree, `display`, anonymous boxes), `blocks` (automatic width, margins and collapsing), `lines` (measuring and breaking), `inline` (inline boxes, `line-height`, baseline) | `getBoundingClientRect` and WebKit's text ranges |
| 4. Pixels and clicks | `paint` (paint list: background, border, text, order), `hitTest` (point to element), `navigation` (link, relative URL, back and forward) | WebKit's paint list and `elementFromPoint`, and the WPT URL cases |

Suggested readings, two per part: *From URL to pixel*, *Why HTML never fails*, *The cascade*,
*Specified, computed and used values*, *Everything is a box*, *How text becomes lines*, *A list of
things to paint* and *What a real browser still needs* (flex, grid, `float`, images, JavaScript,
networking, tabs). The last one points to the TCP and Parsers courses.

**The subset, stated on screen:** HTML without forms and without tables; `display` `block`, `inline`
and `none`; margins, borders, padding, `width`, colors, `font-*` and `line-height`; left-aligned
text. No `float`, `position`, flex, grid or images.

### The Pocket Browser

The lab has an address bar and the page open twice, side by side. On the left, the student's
browser, which the app draws from the paint list. On the right, WebKit. The difference appears
overlaid, and a panel shows the chosen stage: the tokens, the DOM, the rules that matched the
clicked element, the boxes and the lines. A selector switches "reference" for "my pieces".

The pages come with the course. It would be a small site where all links work and everything is
inside the subset, checked by an authoring tool (`tools/browser/conform.mjs`). It would not open
internet URLs: what leaves the Mac is your decision, and real pages would break at the first
`display: flex`.

## Risks

1. **Scope.** A browser has no end. The subset needs a fence: a page outside it shows what is not
   supported, instead of showing a difference the student cannot resolve.
2. **WebKit changes with macOS.** The piece tests use results recorded at authoring time, like the
   Vim cases, and do not depend on live WebKit. The side by side uses live WebKit. If it changes,
   the conformance tool shows the difference when it runs again, at the end of each phase and after
   each macOS update.
3. **Fonts.** Only system fonts, measured by CoreText, which is what WebKit uses on the Mac. On a
   Mac without one of them, the page falls back to Helvetica.
4. **Baseline and `vertical-align`** are the hardest part to match to the hundredth, and were not
   tested. If they do not match, the `inline` piece stays with a single font per line.
5. **Shortcuts.** On `editor-vim`, Editor is the eighth course, and this would be the ninth, with
   ⌃⌘9. The tenth course crashes the app (`Character("10")`) if nobody changes the shortcuts first.

## Size

Similar to Editor: 12 pieces and 8 readings, against 16 and 8, but the lab is bigger. It draws the
paint list in SwiftUI, keeps a `WKWebView` side by side and has the stage panel. Following the
phases of Database:

1. Reference engine of the four parts and conformance tools, checked against WebKit and html5lib.
   Course registered with `tokenizer` and the first reading.
2. Prototype of the Pocket Browser in Claude Design (the only pause).
3. Part 1 and the lab with the token and DOM panel.
4. Part 2 and the rules panel.
5. Part 3, the side by side and the difference overlay.
6. Part 4, links and history.
7. Wrap-up: READMEs, screenshots, `PLAN.md` and texts that count courses.

## Open decisions

1. **Scope:** only the rendering engine, with no networking and no JavaScript engine. *I recommend
   this.* Scripts on the page, with the student writing the DOM bindings (`getElementById`,
   `textContent`, `addEventListener`) in a second `JSContext`, can become a fifth part later.
2. **Judge:** recorded WebKit cases in the tests and live WebKit in the lab. *I recommend this.*
3. **Pages:** a pocket site that comes with the course, without internet. *I recommend this.*
4. **Language and mechanics:** TypeScript in the piece family. *I recommend this.* It is what
   Database and Editor already use.
5. **When:** after `editor-vim` goes to `main`, because Editor brings the first `WKWebView` and the
   eighth place in `CourseID`. *I recommend waiting.*
6. **Size:** the four parts, or only parts 1 to 3 with a minimal painting done by the reference, as
   in the cut of Database. *I recommend all four.* Without `paint` and `hitTest`, the student neither
   sees nor clicks the browser they built.

## To study first

- [Web Browser Engineering](https://browser.engineering/), by Pavel Panchekha and Chris Harrelson,
  is the book that most resembles this course (in Python). It helps to order the topics. Its text
  would not be copied.
- [Let's build a browser engine](https://limpet.net/mbrubeck/2014/08/08/toy-layout-engine-1.html),
  by Matt Brubeck, shows the same path in Rust, in seven short parts.
- [HTML Standard, section 13.2](https://html.spec.whatwg.org/multipage/parsing.html) has the
  tokenizer and the tree. [CSS 2.2, chapters 8 to 10](https://www.w3.org/TR/CSS22/box.html) cover
  boxes, margin collapsing and lines.
- [html5lib-tests](https://github.com/html5lib/html5lib-tests) (MIT) and the URL cases of
  [WPT](https://github.com/web-platform-tests/wpt) (3-clause BSD). Before using Simon Sapin's CSS
  parsing cases, the license needs to be checked, because GitHub does not say which it is.
