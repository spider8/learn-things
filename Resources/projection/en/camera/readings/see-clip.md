## A point behind the eye

The perspective of step 11 works well as long as the whole scene is in front of the camera. Get close enough and that stops being true: a long edge can have one end in front and the other beside the eye, or behind it.

See what the division does in those cases, with `f = 200` and a point 10 to the right. At depth 2 it lands 1000 from the center. At depth 0.1, 20000 away. At depth zero the calculation divides by zero. At depth −1 it returns −2000: the point, which is on the right, shows up on the left side. An edge with an end like that crosses the whole screen the wrong way.

The formula is not to blame. It describes a sheet of glass before the eye, and a point behind the eye has no way to pierce that glass. The mistake is handing it a point that should never get there.

## The near plane

The way out is a limit. Pick a minimum depth, `near`, and agree that only what is at it or beyond it exists for the camera. That limit is an upright plane before the eye, the **near plane**. It sits a little in front of the eye, not at the eye itself, to keep the results of the division at reasonable sizes.

Throwing away the points behind it is not enough. If an edge loses one end, it vanishes whole, and half of it was visible. You have to cut: find where the edge pierces the plane and keep the stretch in front. That is **clipping**.

## Cutting an edge

Take the edge from `a = (0, 0, −1)` to `b = (6, 3, 2)`, with `near = 1`. The third number is the depth. Walking from `a` to `b` it goes from −1 to 2, three units, and passes through 1 after walking two. The fraction of the way is 2/3.

```ts
const t = (near - a[2]) / (b[2] - a[2]);
const point = [lerp(a[0], b[0], t), lerp(a[1], b[1], t), near];
```

It is the interpolation of step 3, now with a `t` that is computed instead of chosen. The visible part goes from `(4, 2, 1)` to `b`. The piece `clipSegment` returns the two ends in the order they came, replacing only the one that was behind.

```figure clip-edge
The edge from A to B from the side: t is the fraction of the way at which the depth reaches near, and only the solid stretch is drawn.
```

Three easy cases are left. With both ends in front, the edge comes back as it came. With both behind, there is nothing to draw and the answer is `null`. And a point exactly on the plane counts as in front: an edge lying on it, with both depths equal to `near`, is returned whole, without going through the calculation of `t`, which would divide by zero.

## Cutting a face

A face is a closed outline, and cutting it can change the number of corners. Walk the ring of edges, with `ringEdges` from step 6, and apply two rules to each one. If the starting corner is in front, it stays. If the edge crosses the plane, in either direction, the intersection joins the list.

```figure clip-face
A triangle against the near plane, seen from above: the corners behind it leave, and each edge that crosses it leaves a new corner on the plane.
```

The triangle had one corner behind. That corner left, and the two edges that reached it each left a new corner: three corners became four. With two corners behind, the result is a smaller triangle. With all of them behind, an empty list. In the lab, drag corner A across the line and watch the count change at the moment of crossing. Walking the border like this, against one plane, is the Sutherland–Hodgman algorithm.

The order of the corners is preserved. A clipped face still turns the same way, and the test of step 8 still holds for it.

## Before dividing

Clipping happens in camera space, **before** the projection. After it is too late: a point that went through the division with negative depth is already on the wrong side, and nothing on screen says where it came from. The full order for a corner to become a drawing is this: from the world to the camera, clipping, projection.

After clipping, every depth that reaches the division is at least `near`. The results can land off screen, like the `(1120, −200)` of one of the tests, and that is no problem. They are valid numbers, and what goes past the borders of the drawing is cut by SVG itself. What can never reach the SVG is an infinity or a `NaN`.

## Three different questions

The engine now asks three questions about visibility, and it pays not to mix them. The one from step 8, per face: is it turned toward the eye? The answer comes from the sign of a dot product with the normal. In perspective, the other arrow in that product is no longer the same for every face, like the `(1, 1, 1)` of the isometric view: it goes from a point on the face to the eye, and the lab works it out again for each one. The painter's, between parts: which one is in front of which? The answer comes from the order of the depths. And the one from this step, per point: is it in front of the camera? The answer comes from the comparison with `near`.

A face can pass one and fail another. The globe of step 10 had a fourth question that looked similar, the one about the far side of the sphere, and it was also of the first kind: a sign, not a distance to the camera.
