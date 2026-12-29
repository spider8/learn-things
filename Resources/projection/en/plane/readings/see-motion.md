## A point partway along

The segment from A to B has two ends and infinitely many points between them. One number is enough to pick one: what fraction of the way has been walked. Zero is the start, one is the arrival, a half is the middle. That number is usually called `t`.

In step 3 of the guided path, the `t` bar moves the point P along the segment. The three small marks sit at a quarter, half and three quarters of the way, so you can check the arithmetic against the drawing.

## One coordinate at a time

Start with a single number. From 10 to 30 the step is 30 − 10 = 20. At `t = 0.25` a quarter of the step has been walked, 5, and the value is 10 + 5 = 15. At `t = 0.5` it is 10 + 10 = 20.

```ts
function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}
```

The formula reads the same way as in step 2: the start plus a fraction of the step. It does not need to know whether the path goes up or down. From 30 to 10 the step is −20, and at `t = 0.25` the value is 30 − 5 = 25.

This calculation is **linear interpolation**. "Linear" because twice the `t` covers twice the path. The short name, `lerp`, comes from *linear interpolation* and shows up in almost every graphics engine.

## The whole point

A point has two coordinates, and step 2 showed that they are independent. So interpolating a point means interpolating each coordinate with the **same** `t`. From A at `(60, 90)` to B at `(300, 160)`:

```figure lerp-point
P between A and B: the same t gives the fraction already covered in x and in y.
```

If each coordinate used a different `t`, the point would leave the segment. With the same `t`, it moves in a straight line and at a steady pace. The calculation works the same with three coordinates, and that is how it will be used from part 2 on.

## Past the ends

The formula does not stop at 0 or at 1. `lerp(10, 30, 1.5)` is 40 and `lerp(10, 30, -0.5)` is 0: the point stays on the same line, beyond B or before A. Your piece should not clamp `t`. Whoever calls it decides whether a value outside the range makes sense.

At the far end there is a detail about decimal numbers. `lerp(0.2, 0.9, 1)` returns 0.8999999999999999 instead of 0.9, because `0.9 - 0.2` was already rounded. That is why the tests compare with a little slack, and code that needs the exact value on arrival uses `b` directly.

## The clock

So far you are the one choosing `t`. For the point to move on its own, swap your hand for a clock: if the trip lasts 4 seconds and 1.5 have gone by, then `t` is 1.5 / 4 = 0.375. The app does that division and calls your piece on every frame.

There is another way to animate, which looks simpler: on every frame, add a little to the position. It has two flaws. The first is that the speed starts to depend on how many frames the display draws per second. The second is that the position becomes a memory: to go back two seconds you would have to undo each addition, or to have stored the path.

An example with numbers: adding 2 units per frame, a display running at 60 frames per second covers 120 units in one second, and one running at 120 covers 240. With the clock, both ask where the point is at second 1 and get the same answer; the faster display only asks more often.

The first flaw can be fixed: instead of adding a fixed number, multiply the speed by how long the frame lasted, usually called `dt`. With `x = x + 120 * dt`, a frame of 1/60 of a second adds 2, one of 1/120 adds 1, and both displays cover 120 per second. The second flaw stays, because the position still depends on every addition before it.

```figure frame-or-clock
The same second on two displays: adding per frame covers different distances, and only the position read from the clock goes back without storing anything.
```

Games use `dt` and live with the memory, because the player changes the speed all the time and there is no formula for what they will do next. Here the path is known from start to finish, so you can ask about any instant of it.

Computing the position from the instant has neither flaw. Pausing is stopping the clock. Going back is asking for a smaller `t`. Jumping to the end is asking for `t = 1`. The same question always gets the same answer, and that is why the pieces of this step keep nothing between one call and the next.

## Where this comes back

Interpolation shows up three more times. In the clipping of step 12, it finds the point where an edge crosses the limit of the camera. In the passage from map to globe, each place moves from its flat position to its position on the sphere with a `lerp`. And the signal of the last step is this idea taken all the way: its position at any second, forward or backward, comes from a calculation that depends only on the clock.
