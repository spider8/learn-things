## Why layout does not draw

When layout is done, every box has a place and every word has a spot on a line, but nothing has been drawn yet. The last step of the pipeline turns the box tree into a **display list**: a flat list of things to paint, in order, each one a rectangle of a color or a piece of text at a point. Then something else draws the list.

Keeping painting apart from drawing pays off. The same list can be drawn again without running layout, sent to another thread or process, or cut into tiles that are drawn separately. WebKit does it: its `DisplayList::Recorder` records what a page paints, and a separate GPU process can do the drawing. In the course, the Pocket Browser draws the list in an HTML canvas, and that is the only place it touches pixels.

## The order things are painted in

A display list is drawn from first to last, so whatever comes later covers what came before. The order is not left to each engine: Appendix E of CSS 2.1 spells it out. For the boxes in normal flow it comes down to two passes. First the **backgrounds and borders** of every block, in tree order, so a child's background covers its parent's. Then the **inline content** of every block: the backgrounds of inline elements, and over them the text.

That second pass is why text is never hidden by the background of a block that comes after it. If a block is too short for its text, the lines spill into the next block, and they are painted on top of its background, not under it. Painting the two passes one block at a time would get that wrong.

Floats, positioned boxes, opacity and transforms add more steps to that list. Opacity, transforms and a positioned box with a `z-index` each start a **stacking context**, a group of boxes painted together in the same order and then put on the page as one piece, ordered by `z-index`. The course has none of them, so a page is one stacking context, painted in two passes.

## Borders are four rectangles

A solid border is four rectangles: the top and the bottom as wide as the box, the left and the right between them. When two sides of different colors meet, WebKit divides the corner along its diagonal, so each side ends in a slanted edge; the course lets the top and bottom cover the corners. The difference is a few pixels at each corner, and the pixel check of the course allows that many.

Dotted, dashed, double and rounded borders need much more than four rectangles. The course keeps `solid` and `none`.

## Text in the list

A text item carries the text, the point on its baseline where it starts, its font and its color. It has no box of its own: the glyphs hang from the baseline, above it by the font's ascent and below by its descent. The canvas draws it with `fillText`, on the alphabetic baseline. The canvas is WebKit's too, so the same text code draws the letters on both sides of the Pocket Browser, and they land in the same place: when the two pictures were compared pixel by pixel to check the course, what differed was a few pixels at the edges of glyphs and at the corners of borders.

## Layers

WebKit does not paint the whole page into one picture. It groups boxes into **layers**, one for the page and one for each box that scrolls, moves, fades or is transformed by itself, and on the Mac each layer becomes a Core Animation layer that the GPU composites. Scrolling then moves layers instead of painting again. That is the work of the compositor, and the course leaves it out: when anything changes, the Pocket Browser paints the whole list again.
