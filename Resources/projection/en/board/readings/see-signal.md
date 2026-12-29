## The whole scene

Look at the board and count what is yours. The green board is a wide, low box. The CPU is a box on top of it, and the RAM is another, with its modules on top, as smaller boxes. Every corner went through `toCamera`, through clipping and through one of the two projections. The faces turned away were discarded by the sign of a dot product, the parts were painted from the farthest to the nearest, and the tone of each face came from `shade`. If the twelve earlier pieces already pass their tests, no reference piece is left along the way.

One thing still has to move. A signal will leave the CPU, run along a trace to the RAM, light it up and come back. And it has to do that properly even while you turn the camera, pause and wind the time back.

## A route in the world

The trace is a list of points in world coordinates, joined in order by straight stretches: a **route**. It is the same structure as the outline of the diamond, only open. Its length is the sum of the lengths of the stretches, each one measured with `subtract` and `lengthOf`. From `(0, 0, 0)` to `(30, 0, 0)` and on to `(30, 40, 0)`, the route measures 30 + 40 = 70.

The important point is where the measuring is done. In the world, the stretch of 40 always measures 40. On screen it can measure 40, 33 or almost nothing, depending on the camera: seen end-on, a long stretch shrinks down to a point. A signal moving at constant speed **on screen** would arrive earlier or later depending on where you look from. The board does not work like that, and neither should the engine.

```figure route-orbit
Two signals on the same route: the one measured in the world turns the corner at 3 seconds in any view, and the one measured on screen changes its time when the camera turns.
```

At 10 units per second, the 30 of the first stretch take 3 seconds. Seen from the front and almost from the ground, at 10° of elevation, the route measures 30 and 6.9 on screen, and a signal that spent the same 7 seconds evenly along the image would only turn the corner at 5.68 s. Seen from the side, it would turn at 0.81 s. In the isometric view the two agree, because it shrinks X and Y in the same proportion, and that is why the mistake goes unnoticed until the camera turns.

## From distance to point

Given a distance covered since the start, where is the signal? Spend the distance stretch by stretch. While it is larger than the stretch, take the whole stretch off and move to the next. When it fits, what is left divided by the length of the stretch is the fraction of the way inside it, and `lerpPoint` from step 3 does the rest.

```figure route-distance
The route seen from above: the distance covered is spent stretch by stretch, and what is left says how far into the last one the signal is.
```

Three edge cases need a decision. A negative distance stays at the start. A distance larger than the total stays at the end. And a stretch of length zero, two equal points in a row, is skipped: dividing what is left by zero would give `NaN`, and that value cannot reach the drawing.

## Constant speed

It would be shorter to give each stretch the same duration and interpolate inside it. The signal would then race along the long stretches and crawl along the short ones, changing speed at every corner. Going through the distance fixes that: the speed times the seconds gives the distance, and the distance does not know where the corners are.

On the example route, at 10 units per second, the signal is at `(15, 0, 0)` at 1.5 s, at `(25, 0, 0)` at 2.5 s and at `(30, 5, 0)` at 3.5 s. One more second, ten more units, in a straight line or around the corner.

## Out, back, and the arrival

The signal goes to the end of the route, comes back to the start and repeats. A round trip measures twice the length, and the remainder of the division by that double brings any instant inside a single cycle:

```ts
const travelled = (seconds * speed) % (2 * total);
const returning = travelled >= total;
```

In the first half of the cycle the position is `travelled` from the start. In the second, the signal is coming back, and the position is `2 * total - travelled` from the start. The field `lit` keeps which end it touched last: it becomes 1 at the exact instant of arrival at the end and goes back to 0 when it returns to where it left. The projector uses that number to change the color of the chip.

On the board, the route measures 137 and the speed is 32. The RAM lights up at 137 / 32 = 4.28125 s, and the CPU lights up again at 8.5625 s. Do the arithmetic before playing the animation and check it against the clock of the panel.

## The clock rules

Notice what `signal` receives: the route, the speed and the seconds. There is no camera in the list, no previous frame, no stored position. Every guarantee of this step comes from that.

Turning the camera during the trip changes where the signal shows on screen, and does not change where it is on the board or when it arrives. Pausing is the clock no longer moving. Stepping frame by frame is adding a fixed fraction of a second. Winding the time back is asking for a smaller number, and the signal reappears where it was, because the same question always gets the same answer. Slowing the simulation down changes the clock, not the calculation.

It is the idea of step 3, a point between A and B computed from `t`, with the whole engine built around it. From here on the **Pocket Projector** is yours: pick a vertex and follow its numbers from local space to the panel, swap any piece for the reference one to compare, and export the frame on screen as an SVG, with the points your functions computed.

## From your engine to a graphics card

You can count the work of one frame. Getting to camera space costs each corner three subtractions and three dot products, which add up to nine multiplications. Perspective asks for two more multiplications and two divisions. The board in the projector has 8 boxes, or 64 corners, not counting traces and contacts: 704 multiplications per frame. A game scene can have millions of corners, 60 times a second, and that is why this arithmetic got a processor of its own.

Your engine picks faces, sorts parts and writes outlines. A graphics card receives the same corners and does the same arithmetic with four numbers per point, as in the reading **Four numbers and one division**. Instead of sorting, it stores a depth for each pixel, as in **One number per pixel**, and paints the pixels itself. The path from the part to the screen is what you have already written.
