## What the course built

Twelve pieces take a page from text to pixels and back: the tokenizer and the tree builder read the markup, the CSS parser, the selectors and the cascade give every element its style, the boxes, blocks, lines and inline layout give everything a place, painting makes a list to draw, hit testing turns a click into an element, and the address parser and the history take you to the next page. The styles, the layout and the clicks were checked against WebKit, the markup against the html5lib tests and the addresses against the URL tests of the web platform. What follows is what a real browser has on top of that, and where to read about each part.

## More ways to lay out a page

Normal flow is the oldest layout of the web and still the default, and pages today use others too. **Floats** let text wrap around a box, and **positioning** moves a box from its place, or takes it out of the flow, to put it at given coordinates. **Flexbox** lays out children along one line, sharing the free space, and **grid** on rows and columns at once. **Tables** have a layout of their own. Each one has its own specification, and flexbox is a natural one to build after this course, on the same boxes.

Inside a line, the course left out `vertical-align`, `white-space` other than `normal`, right-to-left text and vertical writing. Real text also goes through a **shaper**, HarfBuzz in Chrome and Firefox and CoreText in WebKit on Apple systems, which turns characters into glyphs for scripts where a letter's shape depends on its neighbors.

## Images and fonts

An `<img>` is a **replaced element**: its content comes from outside the document, and it has a size of its own before layout touches it. A browser downloads the file, decodes PNG, JPEG or WebP into pixels, and lays the page out again when the size arrives. Web fonts work the same way: `@font-face` points to a file, and the text waits for it or swaps fonts when it comes.

## The network

The Pocket Browser reads its pages from the app, so the course never opens a connection. A real browser resolves the name, opens TCP or QUIC, negotiates TLS, speaks HTTP/1.1, HTTP/2 or HTTP/3, follows redirects, keeps a cache and sends cookies. The TCP course in Learn Things builds some of that in a pocket network: TCP itself, the layers below it down to a router, and an HTTP/1.1 server on top.

## JavaScript

A script can read and change the DOM at any moment, and that changes how everything in the course runs. The engine marks what is out of date and runs the cascade and layout again only for what changed, instead of from scratch. A JavaScript engine, like JavaScriptCore, V8 or SpiderMonkey, is a large project of its own; its first step, from text to tree, is what the Parsers course builds. The **event loop**, defined in the HTML standard, decides when scripts, timers, network answers and painting take their turns.

## Processes and safety

A browser runs code from any site, so it keeps sites apart. WebKit splits itself into processes: for web content, for the network and for the GPU. Chrome has **site isolation**, which puts pages of different sites in different processes. Each content process runs in a sandbox, and the **same-origin policy** keeps a page from reading what another site sent.

## Where to read next

*Web Browser Engineering*, by Pavel Panchekha and Chris Harrelson, which can be read at [browser.engineering](https://browser.engineering), builds a browser in Python and covers the network, JavaScript and the compositor that this course leaves out. The HTML standard at [html.spec.whatwg.org](https://html.spec.whatwg.org) is long but readable, and its parsing chapter is the one the course followed. WebKit's own source, in `Source/WebCore`, has the real versions of every piece: `html/parser` for the tokenizer and the tree builder, `css` for the CSS parser, `style` for the cascade, `rendering` and `layout` for the boxes, painting and hit testing, and `page` for the event handling that starts a hit test.
