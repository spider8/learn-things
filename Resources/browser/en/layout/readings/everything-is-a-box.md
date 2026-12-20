## From elements to boxes

The DOM is the page as the author wrote it. Layout needs something else: a tree of **boxes**, each with a place and a size. Most elements get one box, but the two trees are not the same. An element with `display: none` gets no box at all, and neither does anything inside it. A `<br>` becomes a box of its own kind. And layout sometimes makes boxes that belong to no element.

Every box has the same four layers, from the inside out: the **content**, where the text or the children go; the **padding**, which takes the background; the **border**; and the **margin**, which is transparent and keeps other boxes away. `width` and `height` are the size of the content alone, so a `div` with `width: 200px; padding: 10px; border: 5px solid` takes 230 pixels across. That was the rule of CSS1, and when it confused enough people CSS3 added `box-sizing: border-box` to make the width include the padding and the border. The course keeps the original rule.

## Normal flow

Without floats or positioning, boxes are laid out in **normal flow**, and there are only two directions in it. **Block** boxes stack from top to bottom, each one as wide as the content of its parent unless it says otherwise. **Inline** boxes run from left to right inside lines, and the lines stack inside their block.

A block that holds only inline content is a block of text, and its lines are the next piece of the course. A block that holds only blocks is a column of them. A block can't hold both side by side, so when the page mixes them, as in `<div>text<p>para</p>more</div>`, layout wraps each run of inline content in an **anonymous block**. The `div` then holds three blocks: an anonymous one with "text", the `p`, and another anonymous one with "more". An anonymous block inherits what its parent passes down, the font and the color, and has no margin, padding or border of its own.

## Where the spaces go

HTML is full of whitespace that nobody means to show: the newline and the indentation between `</p>` and `<p>`. CSS has a rule that makes most of it go away. Inside a block of text, every run of spaces, tabs and newlines becomes one space; a space right after another space disappears, even when the two are in different elements; and the spaces at the start and the end of the block go too, as do those before a forced break. A run of inline content that is only spaces, between two blocks, produces no anonymous block at all.

## Widths go down, heights come up

Layout of a block runs in two directions at once. The **width** comes from above: a block with `width: auto` takes the width of its parent's content, minus its own margins, borders and padding. A block with a fixed width leaves some room, and margins set to `auto` share that room, which is how `margin: 0 auto` centers a block.

The **height** comes from below: a block is as tall as its children stacked, unless `height` says otherwise. That is why layout goes down the tree with the widths and comes back up with the heights, and why a parent's height is only known once every child is placed.

## Why margins collapse

Paragraphs have a margin above and below, `1em` each in the browser's sheet. If two paragraphs in a row simply added their margins, the gap between them would be twice the gap above the first one. Typography wants one paragraph space, so CSS makes vertical margins that touch **collapse** into one: the larger wins. With negative margins, the largest positive one and the most negative one are added.

Margins touch in more places than between siblings. A parent's top margin touches its first child's top margin when nothing separates them: no border, no padding, no text before the child. Then the two collapse, and the child's margin seems to come out of the parent, a classic surprise when a heading's margin pushes its whole section down. The same goes for the bottom margin and the last child, when the parent's height is `auto`. An **empty** block, with no content, border, padding or height, lets its own top and bottom margins touch, and the margins on both sides collapse through it.

The root element is the exception: the margins of `html` never collapse with its children. Horizontal margins never collapse at all.

## What the course leaves out

Floats, which take a box out of the flow and let text wrap around it, and positioning (`relative`, `absolute`, `fixed`, `sticky`). Flexbox and grid, which are newer formatting contexts with their own algorithms. `min-width`, `max-width`, `overflow` and `box-sizing`. Each of them changes where boxes go, but none changes the shape of the work: build the box tree, push widths down, bring heights up.
