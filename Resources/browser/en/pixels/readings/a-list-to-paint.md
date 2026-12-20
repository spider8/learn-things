## Why layout does not draw

When layout is done, every box has a place and every word has a spot on a line, but nothing has been drawn yet. The last step of the pipeline turns the box tree into a **display list**: a flat list of things to paint, in order, each one a rectangle of a color or a piece of text at a point. Then something else draws the list.

Keeping painting apart from drawing pays off in every engine. The same list can be drawn again without running layout, sent to another thread or process, or cut into tiles that are drawn separately. WebKit records display lists to hand its drawing to a separate GPU process; Chrome's paint step makes lists that its compositor turns into pixels on other threads; Firefox's WebRender takes a display list and draws it on the GPU. In the course, the Pocket Browser draws the list in an HTML canvas, and that is the only place it touches pixels.

## The order things are painted in

A display list is drawn from first to last, so whatever comes later covers what came before. The order is not left to each engine: Appendix E of CSS 2.1 spells it out. For the boxes in normal flow it comes down to two passes. First the **backgrounds and borders** of every block, in tree order, so a child's background covers its parent's. Then the **inline content** of every block: the backgrounds of inline elements, and over them the text.

That second pass is why text is never hidden by the background of a block that comes after it. If a block is too short for its text, the lines spill into the next block, and they are painted on top of its background, not under it. Painting the two passes one block at a time would get that wrong.

Floats, positioned boxes, opacity and transforms add more steps to that list. Each of them can start a **stacking context**, a group of boxes painted together in the same order and then put on the page as one piece, ordered by `z-index`. The course has none of them, so a page is one stacking context, painted in two passes.

## Borders are four rectangles

A solid border is four rectangles: the top and the bottom as wide as the box, the left and the right between them. When two sides of different colors meet, browsers divide the corner along its diagonal, so each side ends in a slanted edge; the course lets the top and bottom cover the corners. The difference is a few pixels at each corner, and the pixel check of the course allows that many.

Dotted, dashed, double and rounded borders are where real engines spend their border code. The course keeps `solid` and `none`.

## Text in the list

A text item carries the text, the point on its baseline where it starts, its font and its color. It has no box of its own: the glyphs hang from the baseline, above it by the font's ascent and below by its descent. The canvas draws it with `fillText`, on the alphabetic baseline, through the same CoreText that WebKit uses, which is why the letters on both sides of the Pocket Browser come out the same, down to the edge of each glyph.

## Layers

WebKit does not paint the whole page into one picture. It groups boxes into **layers**, one for the page and one for each box that scrolls, moves, fades or is transformed by itself, and on the Mac each layer becomes a Core Animation layer that the GPU composites. Scrolling then moves layers instead of painting again. That is the work of the compositor, and the course leaves it out: when anything changes, the Pocket Browser paints the whole list again.
