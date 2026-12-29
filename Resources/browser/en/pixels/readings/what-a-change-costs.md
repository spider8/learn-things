## Sixteen thousandths of a second

So far the page has been put together once, from text to pixels. A real page does not stand still: a menu opens, a counter changes, a card slides. Every change has to reach the screen, and the screen is redrawn 60 times a second. That is 1000 / 60 = 16.7 milliseconds per **frame**, and the browser needs part of them for its own work. Chrome's performance guide recommends keeping your code within 10. Miss the deadline and the frame is lost, and the motion stutters.

Redoing the whole path for every change would be simple and expensive. What decides the cost is how far back the change goes.

## Three ways back

The path has stages in order: style, layout, paint and, at the end, **compositing**, where the GPU puts the layers together on the screen. A change enters at one of them and redoes everything from there on.

- **Reflow**, redoing layout: `width`, `font-size`, `display` or new text change the size of something. The browser redoes layout, then paint and compositing.
- **Repaint**, only painting again: `color` and `background-color` change the ink and no size. The previous layout still holds.
- **Compositing only**: `transform` and `opacity`, on a box that already has a GPU layer, change where the finished image ends up, or how much of it shows.

```figure change-cost
Each little square is one result of the course's engine for the WorldWideWeb page, lit when the change makes it different. Changing the width redoes almost everything; changing the color skips layout; moving with `transform` only recomposites.
```

WebKit has a name for each path. When an element's style changes, it compares the old one with the new and arrives at a value of the `DifferenceResult` enum: `Equal`, `RecompositeLayer`, `Repaint`, `Layout` and a few in between. That value says which stages run.

Look at the text case. The heading grew, and only one of the boxes changed, but layout had to run to find that out. What the figure shows is what came out different, and a browser always does a little more: it does not know the answer before doing the sum.

## Marking dirty, cleaning up

A script that changes ten styles does not set off ten layouts. Each change only makes what it touched **dirty**: the box is marked as having an old layout, and the boxes around it are marked as having something old inside them. Nothing is computed at that moment.

At the end of the frame, the browser goes down from the root through the marked branches only and redoes what is in them, once, with all the changes together. A box with no mark, given the same width as before, keeps its old result. It is the idea behind `make`, the program that recompiles only the files that depend on what changed.

The damage travels in two directions. Width goes down, and changing the parent's makes the children dirty. Height goes up, and a paragraph that gains a line pushes every sibling below it and stretches the parent. A box with `contain: strict` cuts this off, because it promises that nothing inside it changes its size.

## A question that costs a layout

Waiting for the end of the frame only works if nobody asks earlier. If the script changes a style and then reads `offsetHeight`, the answer depends on the change, and the browser has to redo layout right there, in the middle of the script. This is **forced layout**. This loop makes each paragraph 10 pixels taller:

```ts
for (const p of paragraphs) {
  const height = p.offsetHeight;
  p.style.height = height + 10 + 'px';
}
```

Each turn reads and writes. The read in the second turn finds layout made dirty by the write in the first, and the one in the third by the write in the second. There are as many layouts as paragraphs. The fix is to separate the two: read every height, and only then write.

```ts
const heights = paragraphs.map(p => p.offsetHeight);
paragraphs.forEach((p, i) => {
  p.style.height = heights[i] + 10 + 'px';
});
```

```figure forced-layout
Reading after writing forces the browser to redo layout on the spot. With the reads first, the five changes wait together for a single layout.
```

Measured in WebKit on a Mac with an M4 Pro, the first loop took 20 ms with 1,000 paragraphs, more than a whole frame, and the second took 2. With 2,000 it was 70 against 4. Twice the paragraphs cost more than three times as much in the first, because there are twice as many layouts and each one goes through a list twice as long: the cost grows with the square.

`offsetWidth`, `getBoundingClientRect()`, `scrollTop`, `getComputedStyle` when you read a size from it, and `focus()` also force layout. None of them is forbidden. The problem is alternating.

## Why the course redoes everything

The Pocket Browser has no marks. When you change the width of the window, it goes back to the text of the page and redoes everything, from the tokenizer to painting. For the WorldWideWeb page that takes 0.6 ms on the same Mac, well within the frame, and it lets each piece be a simple function that takes the whole previous stage and returns its own.

The price shows up with size. A page a hundred times larger would take around 60 ms, almost four frames, for every letter typed into it. To avoid redoing everything, `layoutBlock` would store in each box the width it was called with and the height it reached, and would return on its first line when the width was the same and nothing inside was marked. Much of the difficulty of a real engine is there: not in computing layout, but in knowing when the old one still holds.
