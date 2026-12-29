## What the course built

There are still three pieces to write: painting, hit testing and navigation. It is worth seeing first where they fit, because with them the engine is complete. The twelve pieces take a page from text to pixels and back: the tokenizer and the tree builder read the markup, the CSS parser, the selectors and the cascade give every element its style, the boxes, blocks, lines and inline layout give everything a place, painting makes a list to draw, hit testing turns a click into an element, and the address parser and the history take you to the next page. The styles, the layout and the clicks were checked against WebKit, the markup against the html5lib tests and the addresses against the URL tests of the web platform.

A real browser has the same stages, and each thing that is missing goes into one of them. This reading walks the path again and shows what a browser adds at each one.

## Before the text: the network

The first step of the course is handed finished HTML, because the Pocket Browser reads its pages from inside the app. A real browser resolves the name, opens TCP or QUIC, negotiates TLS, speaks HTTP/1.1, HTTP/2 or HTTP/3, follows redirects, keeps a cache and sends cookies. The TCP course in Learn Things builds some of that in a pocket network: TCP itself, the layers below it down to a router, and an HTTP/1.1 server on top.

The text does not arrive in one piece either. The tokenizer works on the first bytes while the others are still traveling, and the page appears bit by bit. Yours keeps its state from one character to the next, which is what this takes.

## In the tree: JavaScript

In the course the tree is finished and never changes again. A script reads it and alters it at any moment, and with that the path is no longer walked just once: that is where the marks and the frames of "What a change costs" come from. The **event loop**, defined in the HTML standard, decides when scripts, timers, network answers and painting take their turns.

A JavaScript engine, like JavaScriptCore, V8 or SpiderMonkey, is a large project of its own. Its first step, from text to tree, is what the Parsers course builds.

## In the boxes: images and fonts

An `<img>` is a **replaced element**: a box whose content comes from outside the document and which has a size of its own before layout touches it. The browser downloads the file, decodes the PNG, JPEG or WebP into pixels and, if the HTML did not give the width and height, redoes layout when the size arrives. That is the jump a page makes under your finger, and the `width` and `height` attributes are there to prevent it.

Web fonts change the widths in the same way. `@font-face` points to a file, and the text waits for it or swaps fonts when it comes, with lines breaking somewhere else.

## In layout: other ways to arrange a page

Normal flow is the oldest layout of the web and still the default, and pages today use others too. **Floats** let text wrap around a box, and **positioning** moves a box from its place, or takes it out of the flow, to put it at given coordinates. **Flexbox** lays out children along one line, sharing the free space, and **grid** on rows and columns at once. **Tables** have a layout of their own. They all take a width and return a height, like `layoutBlock`, and that is why one fits inside another.

Inside a line, the course left out `vertical-align`, `white-space` other than `normal`, right-to-left text and vertical writing. Real text also goes through a **shaper**, HarfBuzz in Chrome and Firefox and CoreText in WebKit on Apple systems, which turns characters into glyphs for scripts where a letter's shape depends on its neighbors.

## Around everything: processes and safety

A browser runs code from any site, and a bug in that code must not bring down the rest or read what belongs to others. So it splits into processes: one for the interface, one for the network, one for the GPU and several for the **content** of pages. Each content process runs in a **sandbox**: the system does not let it open files or connections, and it asks the other processes for what it needs.

```figure browser-processes
Each content process runs in a sandbox. Crash a site and see what stays up in each browser.
```

The difference is in the frames. In WebKit, by default, an `<iframe>` from another site lives in the process of the page that contains it. Chrome has **site isolation**, which gives it a process of its own. Attacks like Spectre use a processor flaw to read anything in the memory of their own process, and with isolation the data of the page around it is not there. The price is memory, because each process repeats part of the engine.

Inside the process, what keeps pages apart is the **same-origin policy**: a script reads only what came from the same scheme, host and port as itself.

## The next step, on the same engine

Four things fit on top of your pieces, from the smallest to the largest. The first two were written into the course's engine for this reading, and gave the same positions as WebKit on five test pages.

1. **`box-sizing: border-box`**, about 6 lines. The cascade accepts one more property, and `layoutBlock` takes the border and padding out of the requested width and height instead of adding them.
2. **`position: relative`**, about 12 lines. Layout does not change; after it, one walk adds `left` and `top` to the box and to everything inside. What is left is painting, where these boxes go to line 6 of the complete order.
3. **`display: inline-block`**. A block enters `breakLines` as an unbreakable unit. The new part is the width of a block that does not declare one: its content has to be laid out once to find out how much room it takes.
4. **Single-line flexbox**. Each child says how wide it wants to be, and what is left over is shared in proportion to `flex-grow`. It uses the measurement from the previous item, and opens the door to the rest of the specification.

## Where to read next

*Web Browser Engineering*, by Pavel Panchekha and Chris Harrelson, which can be read at [browser.engineering](https://browser.engineering), builds a browser in Python and covers the network, JavaScript and the compositor that this course leaves out. The HTML standard at [html.spec.whatwg.org](https://html.spec.whatwg.org) is long but readable, and its parsing chapter is the one the course followed.

WebKit's own source, in `Source/WebCore`, has the real versions of every piece: `html/parser` for the tokenizer and the tree builder, `css` for the CSS parser, `style` for the cascade, `rendering` and `layout` for the boxes, painting and hit testing, and `page` for the event handling that starts a hit test.
