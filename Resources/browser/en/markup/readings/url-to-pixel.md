## Two jobs behind one address bar

You type an address, press Enter, and a moment later there is a page. In between, the browser does two different jobs. The first one **fetches**: it turns the address into a connection and the connection into bytes. The second one **renders**: it turns those bytes into pixels and, when you click, turns a pixel back into a link.

The second job is the **rendering engine**. Safari's is WebKit, Chrome's is Blink, which started as a copy of WebKit, and Firefox's is Gecko. This course builds one, piece by piece, in TypeScript. Fetching has its own course: the TCP course goes from bytes to a router and on to an HTTP server.

## The stages

The engine is a line of stages. Each one reads only what the earlier ones have already produced, and none goes back to change what it was given.

Follow one small page through them:

```html
<!doctype html>
<style>p { color: navy }</style>
<p>Hello, <b>world</b>!</p>
```

```figure url-to-pixel
What each stage hands to the next. Pick a piece of the page and follow it: the `<style>` is gone before the boxes, and the `<html>` nobody wrote is born in the tree.
```

Before the first stage, bytes become characters. The network delivers numbers from 0 to 255, and the same numbers are different letters depending on the **encoding**: `C3 A9` is `é` in UTF-8 and `Ã©` in windows-1252, which is where the garbled text of so many old pages comes from. The browser goes by a mark at the start of the file, the BOM; without one, by the `charset` in the `Content-Type` header; and without that, by a `<meta charset>` it looks for in the first 1024 bytes. The course gets the page already decoded, so no piece reads the `<meta charset="utf-8">` that the site's pages carry.

The **tokenizer** cuts the characters into tokens: `<!DOCTYPE html>`, a newline, `<style>`, the text `p { color: navy }`, `</style>`, a newline, `<p>`, `Hello, `, `<b>`, `world`, `</b>`, `!` and `</p>`. Quotes, `&amp;` and line endings are settled here, and no later stage sees them again.

The **tree builder** turns the tokens into the DOM, the tree a page's scripts walk. The page never wrote `<html>`, `<head>` or `<body>`, and the tree has them anyway: the `style` goes into the head, the paragraph into the body, and `b` sits inside `p` between two texts.

The **CSS parser** reads `p { color: navy }` into a rule, and the **cascade** decides each property of each element. The paragraph is navy because of the page's rule. The `b` is navy because color is inherited, and bold because the browser has its own stylesheet that says `b { font-weight: bolder }`.

**Layout** builds a box for each element that is displayed and places it. The paragraph is a block, as wide as the page minus its margins. Its text is measured word by word and broken into lines that fit that width.

**Paint** walks the boxes and writes a display list: draw `Hello, ` at x 8, baseline 30, in 16 px Times, navy; draw `world` at 51.55, in bold; draw `!`. A separate drawer turns the list into pixels.

**Hit testing** runs the other way. Given the point of a click, it finds the deepest element painted there. If that element is inside a link, **navigation** resolves the link against the page's URL, and the history remembers where you were, so Back works.

## How much work each stage does

These are the numbers for the home page of the pocket site, in an 800 px window, counted in the course's engine:

| Stage | Takes | Gives |
|---|---|---|
| Tokenizer | 2,990 characters | 160 tokens |
| Tree | 160 tokens | 44 elements |
| CSS parser | two sheets, the browser's and the page's | 29 rules, with 56 selectors |
| Cascade | 44 elements and 56 selectors | 44 styles |
| Layout | 44 styled elements | 65 boxes, with 158 pieces of text on 20 lines |
| Paint | 65 boxes | 194 items in the display list |

The tokenizer trades almost three thousand characters for 160 tokens, and the tree already works with the second number. Most stages grow along with the page: twice the text gives twice the tokens and twice the lines. The cascade is the exception, because it multiplies. Asking every element whether every selector fits it would take 44 × 56 = 2,464 questions on a small page, and the chapter on reading a style sheet shows the shortcut that brings them down.

## In a browser, the stages do not wait for the whole page

The course runs the stages once, with the complete page in hand. A browser cannot wait that long. Its parser consumes the bytes as they come in, the tree is a valid document at every moment, and so the top of a long page shows up before its end has arrived.

Two things hold that race back. An external style sheet holds back **painting**: without it, the page would show up bare and change clothes a moment later. A `<script>` with neither `defer` nor `async` holds back the **parser**, because a script can call `document.write` and add characters right there, in the middle of what is still to be read.

## The doctype asks for the standard rules

The first line of the page, `<!doctype html>`, does not become an element. It is a request. Pages from the 1990s were written around the bugs of the browsers of their day, and fixing the bugs would break the pages. The way out was to keep both behaviors: without the doctype, the browser turns on **quirks mode**. In it, for example, the class `.a` of a sheet matches `class="A"`, and the `body` takes the full height of the window even with a single line of text.

The course has only the standard mode. That is why every test page that goes to WebKit to be checked starts with the doctype.

## What each piece gets for free

Because each stage only reads what it is given, any stage can be swapped. That is how the course works: every piece starts as the reference one, and when yours passes its tests it takes the reference's place. The engine runs from the first minute, and you can start from any piece. Your tokenizer feeds the reference tree builder, and the tests check what comes out the far end.

## What this course leaves out

The engine renders a deliberate subset, small enough to build and large enough to be honest:

- **HTML:** no forms, tables, images, scripts or frames. The tokenizer still reads `<script>` correctly, because skipping over it is part of reading a page.
- **CSS:** `display` (block, inline and none), margins, padding, solid borders, width, height, colors, five font families with bold and italic, `line-height` and `text-align`. No floats, positioning, flex, grid or transforms. Margins, padding and borders count only on blocks, and the browser's own sheet is a short one: lists have no style in it, so `ul` and `li` flow like a `span`.
- **Everything around the engine:** the network, a JavaScript engine, tabs and the compositor that scrolls a page smoothly. The last chapter says where each one is explained.

## WebKit is the judge

The positions, sizes and styles the tests expect were checked against WebKit. Many tests carry cases recorded from it: the elements it built from a page, the boxes it placed, where it broke each line and which element it found under a point. When a test says a word starts at x 51.546875, that is where WebKit put it.

Matching a real engine to the fraction of a pixel takes care in places you might not expect. WebKit lays out in units of 1/64 of a pixel, so widths are cut to that grid before it decides whether a word fits. Fonts come from a table measured from the same system fonts WebKit uses, kerning and ligatures included. The chapters point out each of these where it matters.

## The first stage

Everything starts with the tokenizer, because every other stage wants something the characters do not give directly. The tree builder wants to know that `<p class=big>` is a start tag named `p` with one attribute, not thirteen characters in a row. The next chapter shows the machine that makes that cut, one character at a time.
