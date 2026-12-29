## When there is no order

Step 8 ended with three bars in a cycle, and no painting order got all three crossings right. The trouble is in the question. "Which part is in front?" asks for one answer for the whole screen, and with bars like those the answer changes from one crossing to the next.

At a single spot, the question always has an answer. Pick a pixel and look at what passes through it: of the parts that cover it, one is nearest to the eye. If each pixel decides for itself, nobody has to line the parts up.

## Comparing instead of sorting

Next to the image, keep a second sheet of the same size, with one number per pixel: the smallest depth that has arrived there so far. It is called the **z-buffer**, because z is what many programs call the depth. At the start of the frame every number is infinity. Then, for each face, rasterization says which pixels it covers, and at each of them this runs:

```ts
if (depth < buffer[i]) {
  buffer[i] = depth;
  color[i] = tone;
}
```

The image comes out the same in any order, because the smallest number in a list does not depend on how you walk through it. The exception is a tie: with two faces at the same depth, the first to arrive stays. Parts that go through each other, which the painter could not handle, come out right with no extra care.

The price is memory and work per pixel. A 1920 × 1080 screen with 4 bytes per pixel takes 8.3 MB, and each face pays for one comparison at every pixel it covers, even where it loses. Wolfgang Straßer and Edwin Catmull described the idea in 1974, each in his own thesis, when that much memory cost a lot. Today every graphics card comes with it.

## The depth between two corners

Rasterization receives only the corners of a face, each with its depth. At the pixels in between, something has to compute it, and the first idea is a `lerp`. It goes wrong.

Take `f = 200` and an edge seen from above. One end is 50 to the left, at depth 100, and the other is 200 to the right, at depth 400. On screen they land on −100 and 100. At the center of the screen, halfway between the two depths is 250. But what lands there is the point of the edge that sits right on the axis of the camera, and its depth is 160. The near half of the edge takes up much more screen than the far half, so the center of the screen does not show its middle.

What moves in a straight line on screen is **1 divided by the depth**. At the ends it is 0.01 and 0.0025, the average is 0.00625, and 1 / 0.00625 is 160. In the figure, the edge competes for eight pixels with a wall that faces the camera at depth 160:

```figure depth-scanline
One line of eight pixels: each one keeps the smallest depth that has arrived, and the result is the same in any painting order.
```

With the right calculation the edge wins the first four pixels. Interpolating the depth in a straight line, it wins only the first two, and its meeting with the wall comes out two pixels off.

## Why 1 divided by the depth moves in a straight line

The points of a flat face satisfy an equation: a·x + b·y + c·z = d, where (a, b, c) is the normal of the face and d is a fixed number. Here x, y and z are the camera coordinates, with z as the depth.

Now take that to the screen. Counting u and v from the center, with v going up, the perspective of step 11 says that u = f·x / z, and so x = u·z / f. In the same way, y = v·z / f. Put both into the equation of the face, and every term on the left ends up multiplied by z. Divide both sides by d·z:

```ts
const inverse = (a * u / f + b * v / f + c) / d; // 1 / z
```

The right side has only fixed numbers, u and v. It is a weighted sum, like the rows of the matrix in step 5, and weighted sums respect averages. Moving one pixel sideways always changes `inverse` by the same amount. The depth is 1 divided by that, and does not have this property.

The calculation needs d to be different from zero. When d is zero, the plane of the face goes through the eye: the face is edge-on, and there is nothing to paint.

## The number the card stores

Since 1/z is what moves in a straight line, the card stores a number made from it. It needs two limits, the near plane of step 12 and a **far** plane, beyond which nothing is drawn. The depth z becomes `(1/near − 1/z) / (1/near − 1/far)`, which is 0 at the near plane and 1 at the far one.

With `near = 10` and `far = 1000`, depth 20 becomes 0.505, depth 100 becomes 0.909 and depth 500 becomes 0.990. Half of the values are spent on the first ten units, and the entire second half of the scene shares the last hundredth.

```figure depth-precision
The stored values crowd near the eye: pushing the near plane away is what gives precision back to the far end of the scene.
```

A 24-bit number has 16,777,216 values. At depth 500, with `near = 10`, two neighboring values are 0.0015 apart. With `near = 0.1`, they are 0.15 apart, a hundred times more. Two faces closer than that get the same number at some pixels and different numbers at others, and one flickers through the other as the camera moves. The flaw is called *z-fighting*.

The rule of thumb is to push the near plane as far as the scene allows. Moving the far plane changes almost nothing: with `near = 10`, taking `far` from 1000 to 100000 only widens the interval by 1%. Many engines store the number the other way around, 1 at the near plane and 0 at the far one, in floating point. That format has more values near zero, and they go to the far end of the scene, where they were missing.

## What it does not solve

Glass mixes its color with the one already in the pixel, so whatever is behind it must have been painted before. Opaque faces go in in any order, and transparent ones come after them, from the farthest to the nearest. The painter still has a job there.

Back-face culling is still worth doing too. The z-buffer would get the image right without it, but each culled face saves one comparison at every pixel it would have covered.

The engine of this course writes outlines into an SVG and never gets to see pixels, so it stays with the painter and with the limits step 8 agreed on for the scene. On a graphics card, your pieces would hand over the projected corners, and the rest would happen as in this reading.
