## Why layout does not draw

When layout ends, every box has a place and every word has a position on a line, but nothing has been drawn yet. The last step of the path turns the box tree into a **display list**: a flat list of what to paint, in order, where each item is a rectangle of one color or a piece of text at a point. Then something else draws the list. The WorldWideWeb page of the Pocket Browser, with its 40 boxes, becomes 200 items in an 800 pixel window.

Keeping the list apart from the drawing pays off. The same list can be drawn again without redoing layout, sent to another thread or another process, or cut into tiles drawn separately. WebKit does this: its `DisplayList::Recorder` records what a page paints, and a separate GPU process can do the drawing. In the course, the Pocket Browser draws the list on an HTML canvas, and that is the only place where it touches pixels.

## Backgrounds first, text after

The list is drawn from the first item to the last, so what comes later covers what came before. The most natural order would be to paint one whole block, background and text, and move on to the next. That goes wrong when text leaves its block. A block with `height: 18px` and two lines of 18 leaves the second one on top of the next block, and the next block's background, painted afterwards, would wipe it out.

So painting ordinary text takes two passes. The first paints the **backgrounds and borders** of every block, in tree order, so a child's background covers its parent's. The second paints the **inline content** of every block: the backgrounds of inline elements and, on top of them, the text. No block background comes after any text, and no text disappears.

```figure paint-order
Each item covers the ones before it. In two passes, the overflowing text stays above the next block's background; painting one block at a time, it disappears.
```

## The complete order

The order is not up to each engine. CSS 2 defines it in section 9.9 and in Appendix E, for a group of boxes painted together, the **stacking context**. The whole page is one of them, opened by `html`. From back to front:

1. the background and border of the element that opens the context;
2. the contexts inside it with a negative `z-index`, most negative first;
3. the backgrounds and borders of blocks in normal flow;
4. the floats;
5. the inline content: inline backgrounds and text;
6. the positioned boxes with `z-index` `auto` or `0`, in document order;
7. the contexts inside it with a positive `z-index`, lowest first.

The course has no floats and no positioning, and does 1, 3 and 5. Your two passes are the third and fifth lines of that list, with `html` at the head of the first pass.

The background of `html` has a rule of its own: it does not paint its box but the whole window, the page's **canvas**. When `html` has no background, the one on `body` goes to the canvas instead (CSS Backgrounds 3, section 2.11). That is why `body { background-color: pink }` turns everything pink, even the margins and the space below the last line, although the `body` box ends well before that. In the course, the Pocket Browser paints the canvas before it draws your list, and `paint` treats `body` like any other block.

## Why `z-index: 9999` sometimes loses

A menu has `z-index: 9999` and still shows up behind a header with `2`. The number is right, but the comparison is not the one it seems to be. A stacking context is **atomic**: the boxes inside it are ordered among themselves, and the result enters the outer context as a single piece, with the `z-index` of the element that opened it. If the menu is inside a box with `z-index: 1`, the contest is 1 against 2, and the 9999 only counts in there.

```figure stacking-contexts
C's `9999` only counts inside A. As long as A is a context at `1`, B at `2` goes in front of both; set A to `auto` and C wins.
```

A context is opened by the root, by a positioned box whose `z-index` is not `auto`, by `fixed` and `sticky` boxes always, and by any box with `opacity` below 1, `transform`, `filter`, `clip-path` or `mask`. A flex or grid item with a `z-index` opens one too, even without positioning. There is also `isolation: isolate`, which does nothing else, and serves to keep a component's `z-index` values inside it.

`auto` and `0` look the same, because they paint at the same height, line 6 of the list. The difference is that only `0` closes the context. A `position: relative` box with no `z-index` lets its children compete directly with what is outside it.

## The way back: from a click to an element

A click arrives as a point, and the browser has to know which element it landed on. The answer is whatever is on top at that point, and the paint order already says what is on top: the last painted item that covers it. The **hit test** walks the same order backwards and stops at the first hit. It includes the blocks with no background, which paint nothing but take up a place.

```figure hit-test-order
A click walks the list from the end and stops at the first item that covers the point. Then it climbs the parents looking for a link.
```

Text belongs to the element that holds it, not to the block it is drawn over. In the figure, the line that spills over is the `div`'s, even on top of the yellow background of the `p`. Margins belong to no box, and a click on the margin of `body` lands on `html`.

The element that was hit is rarely the one that handles the click. In a link with a bold word, the hit is the `b`, and the address is on the `a` around it. So the browser climbs the parents until something answers. That is what your `linkAt` does with the `href`, and it is also the path a JavaScript event takes, where it is called **bubbling**. A box with `pointer-events: none` stays out of the search, and the click goes to whatever is behind it.

The cost is linear: at worst, a click on the WorldWideWeb page asks every text and every block on it. Engines cut this down by subtree. Each box knows the rectangle that contains everything it and its children draw, and if the point is outside that rectangle no child needs to be asked.

## Borders are four rectangles

A solid border is four rectangles: the top and the bottom as wide as the box, the left and the right between them. Where two sides of different colors meet, WebKit splits the corner along the diagonal, and each side ends in a slanted cut; the course lets the top and bottom sides cover the corners. The difference is a few pixels in each corner, and the course's pixel check allows for that much.

Dotted, dashed, double and rounded borders need far more than four rectangles. The course keeps `solid` and `none`.

## From a fractional position to a pixel

Layout works in multiples of 1/64, and a box can start at 21.4375. The screen has no such place. Painted there, a rectangle would cover only part of its first row of pixels, and its edge would come out blurred, a shade between its color and the one behind. So engines **snap** each side of the rectangle to the nearest pixel of the screen: 21 on an ordinary display, 21.5 on a Retina one, which has two pixels for each CSS pixel. Only the drawing snaps, and the layout arithmetic goes on with 21.4375.

Text snaps vertically only. A text item carries the text, the point on the **baseline** where it starts, the font and the color, and the glyphs hang from that line. The line goes to the nearest pixel, and horizontally each letter stays where it fell, with smoothed edges; snapping the letters as well would leave uneven gaps between them. The Pocket Browser's canvas draws with the same text code as WebKit, and when the two pictures were compared pixel by pixel, to check the course, what differed was a few pixels at the edges of glyphs and in the corners of borders.

## Layers, and why not to use many

WebKit does not paint the whole page into a single picture, and it has two kinds of layer that are easy to mix up. The `RenderLayer`s take care of order: there is one for each box that is positioned, transparent, transformed or scrolls, and they hold the stacking described in this reading. The `GraphicsLayer`s take care of pixels: each one is an image of its own, which on the Mac becomes a Core Animation layer, and the GPU puts them together on the screen. Only some of the first kind get one of the second.

An image of its own goes to a video, a canvas, a box with a 3D transform, with `will-change: transform` or with a running animation of `transform` or `opacity`, a `fixed` or `sticky` box on a page that scrolls, and whatever sits on top of one of these, which would otherwise end up underneath. A still `opacity: 0.5` or a `transform: translate(10px)` gets none: they are painted along with everything else.

What you gain is moving without painting: the GPU redraws the finished image somewhere else. The price is the memory of the image, width times height times 4 bytes. An 800 by 600 layer on a Retina display has 1600 by 1200 pixels, and 1600 × 1200 × 4 is 7.68 million bytes. Twenty of them take more than 150 MB, and that is why `will-change` on everything makes a page slower instead of faster. The course has no layers: when something changes, the Pocket Browser paints the whole list again. The next reading shows what a browser does to avoid that.
