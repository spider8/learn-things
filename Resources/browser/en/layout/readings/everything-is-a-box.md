## From elements to boxes

The DOM is the page as the author wrote it. Layout needs something else: a tree of **boxes**, each with a place and a size. Most elements get one box, but the two trees are not the same. An element with `display: none` gets no box at all, and neither does anything inside it. A `<br>` becomes a box of its own kind. And layout sometimes makes boxes that belong to no element.

Every box has the same four layers, from the inside out: the **content**, where the text or the children go; the **padding**, some air around the content; the **border**; and the **margin**, which keeps other boxes away. The background paints the content and the padding and runs under the border, which you only notice when the border has gaps, as a dashed one does. The margin is always transparent.

`width` and `height` are the size of the content alone. A `div` with `width: 200px; padding: 10px; border: 5px solid` takes 5 + 10 + 200 + 10 + 5 = 230 pixels across. That is the original rule of CSS, called `content-box`. A later property, `box-sizing: border-box`, makes the width include the padding and the border: the same box takes 200, and the content shrinks to 170. Many style sheets turn that rule on for the whole page, because with it a box with `width: 100%` and some padding still fits its parent. The course keeps the original rule.

```figure box-model
The four layers of a box. Change each one and watch the sum: with `content-box`, `width: 200px` takes up 230; with `border-box`, 200, and the content is what shrinks.
```

## Who arranges the children

Without floats or positioning, boxes are laid out in **normal flow**, and how a block arranges its children depends on what it holds. A region where boxes follow one set of rules is called a **formatting context**, and normal flow has two of them.

In a **block formatting context**, boxes stack from top to bottom, each one as wide as the content of its parent unless it says otherwise. In an **inline formatting context**, boxes run from left to right inside lines, and the lines stack. A block that holds only blocks arranges them the first way, as a column. A block that holds only text and inline elements uses the second, and its lines are the subject of the next reading.

A block can't hold both side by side. When the page mixes them, as in `<div>text<p>para</p>more</div>`, layout wraps each run of inline content in an **anonymous block**. The `div` then holds three stacked blocks: an anonymous one with "text", at `y = 8`, the `p`, at 42, and another anonymous one with "more", at 76. An anonymous block inherits what its parent passes down, the font and the color, and has no margin, padding or border of its own.

The mix also happens the other way around: a block inside an inline element, like a whole card that is a link in `<a>see <div>card</div> here</a>`. CSS 2.1 (§9.2.1.1) says to break the box of the `<a>` in two, one part before the block and one after, and each half goes into an anonymous block. In WebKit that fragment is three stacked lines, 54 pixels tall. The course does not make that split: here the `div` stays inside the line, and all the text runs on a single line of 18.

A block can also open a **new** block formatting context. The rules inside are the same, but the boundary is closed: the children's margins do not get out, and floats do not spill. `display: flow-root` exists only for that; `overflow: hidden`, a float and `inline-block` do it as a side effect. Flexbox and grid are contexts with other rules: their children do not stack, and margins do not collapse.

## Where the spaces go

HTML is full of whitespace that nobody means to show: the newline and the indentation between `</p>` and `<p>`. CSS has a rule that makes most of it go away. Inside a block of text, every run of spaces, tabs and newlines becomes one space; a space right after another space disappears, even when the two are in different elements; and the spaces at the start and the end of the block go too, as do those before a forced break.

A run of inline content that is only spaces, between two blocks, produces no anonymous block at all. If it did, every newline between two paragraphs would become an empty line on the page.

```figure dom-to-boxes
The page's tree and the tree of boxes. Some nodes get no box, like the space between tags and `display: none`, and some boxes have no node: the anonymous ones.
```

## The width comes from the parent, and a sum has to close

Layout of a block runs in two directions, and the **width** comes from above. It is measured against the **containing block**, which in normal flow is the content area of the block around it. That is where `auto` widths and percentages come from: `width: 50%` inside 744 pixels of content is 372.

Seven measurements have to add up to the width of the container (CSS 2.1, §10.3.3): left margin, border, padding, width, padding, border and right margin. The values the page asks for almost never do, and the rule says which one gives way. In an 800 pixel window, `body` has 784 pixels of content, and a box in it with no border or padding ends up like this:

- `width: auto`: the width gives way and becomes 784.
- `width: 300px; margin: 0 auto`: the margins split the 484 left over, 242 each. The box is centered, at `x = 250`.
- `width: 300px; margin-left: auto`: the left margin takes all 484. The box sits against the right side, at `x = 492`.
- `width: 300px`, with no `auto`: no value is free, and the sum is 300. The specification calls this **over-constrained** and ignores the right margin, which becomes 484. The box stays on the left, at `x = 8`.
- `width: 900px; margin: 0 auto`: it does not fit. The `auto` margins count as 0, and the box starts at `x = 8` and sticks out by 116 on the right, instead of being centered with 58 on each side.

```figure width-equation
The sum always closes at 784. Pick the rule, change the `width`, and see which term gives way to make it so.
```

## The height comes from the children

The **height** comes from below: a block is as tall as its children stacked, unless `height` says otherwise. The order is not a choice. Only with the width can you tell how many lines a text breaks into, and only with the lines can you tell its height. That is why layout goes down the tree with the widths and comes back up with the heights, and why a parent's height is only known once every child is placed.

```figure widths-down-heights-up
Each box takes its width from its parent on the way down and its height from its children on the way back. Narrow the window: the widths change, then the lines, and only then the heights.
```

That order explains why `height: 100%` seems not to work. The parent's height is waiting for the child's, and the child's percentage is waiting for the parent's. The specification cuts the circle: when the height of the container depends on its content, a percentage height counts as `auto` (§10.5). In a window 600 pixels tall, a `div` with `height: 100%` and one line of text is 18 tall. With `height: 100%` on `html` and `body` too, every percentage has something to be a percentage of, and the `div` is 600 tall.

Each box is visited once on the way down and once on the way back, so the cost of block layout grows in proportion to the number of boxes. Flexbox and tables measure their children before sharing out the space, sometimes more than once, and when nested they repeat that measuring at every level. It is one of the reasons engines keep the result of each measurement.

## Why margins collapse

Paragraphs have a margin above and below, `1em` each in the browser's sheet. If two paragraphs in a row simply added their margins, the gap between them would be twice the gap above the first one. CSS avoids that: vertical margins that touch **collapse** into one. Two margins touch when they are in the same block formatting context and nothing stands between them: no line of text, no padding, no border (CSS 2.1, §8.3.1).

The margin that results is the largest positive one plus the most negative one. With blocks 18 pixels tall and the first at `y = 8`, margins of 20 and 30 give a gap of 30, and the second block starts at `y = 56`, not at 76. With 20 and −10, the gap is 10. With −20 and −10, only the −20 counts, and the second block moves up to `y = 6` and covers the first.

The sum is over the whole set of margins that touch, because going pair by pair gets it wrong. With 20, −10 and 30, the first two would give 10, and 10 with 30 would give 30; the right answer is 30 − 10 = 20. That is why an engine carries two numbers as it goes down the page, the largest positive and the most negative, and adds them only when it is time to place the block.

## The margin that escapes its parent

Margins touch in more places than between siblings. A parent's top margin touches its first child's when nothing separates them, and the child's margin seems to come out of the parent. Put a child with `margin-top: 30px` in a `section` with no border: `body`, `section` and child all start at `y = 30`. It is what happens when a heading's margin pushes its whole section down, background included.

Anything between the two acts as a wall. With `border-top: 1px solid` on the `section`, it goes back to `y = 8` and the child sits at 39, with the margin inside. `display: flow-root` does the same without spending the pixel, because margins do not cross the boundary of a context: the `section` at 8, the child at 38. The same goes for the bottom margin and the last child, when the parent's height is `auto`.

An **empty** block, with no content, border, padding or height, lets its own top and bottom margins touch, and the margins on both sides collapse through it. An empty block with margins of 10 and 40, between a block with 20 below it and another with 30 above, joins all four into one, of 40.

```figure margin-collapse
Margins that touch become one. Give the parent a 1 pixel border and the child's margin stops escaping.
```

The root element is the exception: the margins of `html` never collapse with its children. Horizontal margins never collapse at all.

## What the course leaves out

Floats, which take a box out of the flow and let text wrap around it, and positioning (`relative`, `absolute`, `fixed`, `sticky`). Flexbox and grid, with their own contexts and algorithms. `min-width`, `max-width`, `overflow`, `box-sizing` and `flow-root`. Splitting an inline element around a block. Each of them changes where boxes go, but none changes the shape of the work: build the box tree, push widths down, bring heights up.
