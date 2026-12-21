## The whole scene

Look at the board and count what is yours. The green board is a wide, low box. The CPU is a box on top of it, and the RAM is another, with its modules on top, as smaller boxes. Every corner went through `toCamera`, through clipping and through one of the two projections. The faces turned away were discarded by the sign of a dot product, the parts were painted from the farthest to the nearest, and the tone of each face came from `shade`. If the twelve earlier pieces already pass their tests, no reference piece is left along the way.

One thing still has to move. A signal will leave the CPU, run along a trace to the RAM, light it up and come back. And it has to do that properly even while you turn the camera, pause and wind the time back.

## A route in the world

The trace is a list of points in world coordinates, joined in order by straight stretches: a **route**. It is the same structure as the outline of the diamond, only open. Its length is the sum of the lengths of the stretches, each one measured with `subtract` and `lengthOf`:

```ts
const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
pathLength(route); // 30 + 40 = 70
```

The important point is where the measuring is done. In the world, the stretch of 40 always measures 40. On screen it can measure 40, 25 or almost nothing, depending on the camera: seen end-on, a long stretch shrinks down to a point. A signal moving at constant speed **on screen** would arrive earlier or later depending on where you look from. The board does not work like that, and neither should the engine.

## From distance to point

Given a distance covered since the start, where is the signal? Spend the distance stretch by stretch. While it is larger than the stretch, take the whole stretch off and move to the next. When it fits, what is left divided by the length of the stretch is the fraction of the way inside it, and `lerpPoint` from step 3 does the rest.

```ts
pointAt(route, 15); // [15, 0, 0]: on the first stretch
pointAt(route, 30); // [30, 0, 0]: exactly at the corner
pointAt(route, 50); // [30, 20, 0]: 30 spent, 20 left of the 40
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

In the first half of the cycle the position is `travelled` from the start. In the second, the signal is coming back, and the position is `2 * total - travelled` from the start. The field `lit` keeps which end it touched last: it becomes 1 at the exact instant of arrival at the end and goes back to 0 when it returns to where it left. The lab uses that number to change the color of the chip.

On the board, the route measures 137 and the speed is 32. The RAM lights up at 137 / 32 = 4.28125 s, and the CPU lights up again at 8.5625 s. Do the arithmetic before playing the animation and check it against the clock of the panel.

## The clock rules

Notice what `signal` receives: the route, the speed and the seconds. There is no camera in the list, no previous frame, no stored position. Every guarantee of this step comes from that.

Turning the camera during the trip changes where the signal shows on screen, and does not change where it is on the board or when it arrives. Pausing is the clock no longer moving. Stepping frame by frame is adding a fixed fraction of a second. Winding the time back is asking for a smaller number, and the signal reappears where it was, because the same question always gets the same answer. Slowing the simulation down changes the clock, not the calculation.

It is the idea of step 3, a point between A and B computed from `t`, with the whole engine built around it. From here on the lab is yours: pick a vertex and follow its numbers from local space to the panel, swap any piece for the reference one to compare, and export the frame on screen as an SVG, with the points your functions computed.
