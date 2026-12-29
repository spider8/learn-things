## A point behind the eye

The perspective of step 11 works well as long as the whole scene is in front of the camera. Get close enough and that stops being true: a long edge can have one end in front and the other beside the eye, or behind it.

See what the division does in those cases, with `f = 200` and a point 10 to the right. At depth 2 it lands 1000 from the center. At depth 0.1, 20000 away. At depth zero the calculation divides by zero. At depth −1 it returns −2000: the point, which is on the right, shows up on the left side. An edge with an end like that crosses the whole screen the wrong way.

The formula is not to blame. It describes a sheet of glass before the eye, and a point behind the eye has no way to pierce that glass. The mistake is handing it a point that should never get there.

## The near plane

The way out is a limit. Pick a minimum depth, `near`, and agree that only what is at it or beyond it exists for the camera. That limit is an upright plane before the eye, the **near plane**. It sits a little in front of the eye, not at the eye itself, to keep the results of the division at reasonable sizes.

The distance to it has a price on each side. The largest possible magnification is `f / near`: with `f = 200`, it is 20 when `near` is 10, and 2000 when it is 0.1. A very small `near` also hurts anyone who stores the depth of each pixel, as the reading **One number per pixel** shows. A `near` that is too large cuts away what is close and should show up.

Throwing away the points behind it is not enough. If an edge loses one end, it vanishes whole, and half of it was visible. You have to cut: find where the edge pierces the plane and keep the stretch in front. That is **clipping**.

## Cutting an edge

Take the edge from `a = (0, 0, −1)` to `b = (6, 3, 2)`, with `near = 1`. The third number is the depth. Walking from `a` to `b` it goes from −1 to 2, three units, and passes through 1 after walking two. The fraction of the way is 2/3.

```ts
const t = (near - a[2]) / (b[2] - a[2]);
const point = [lerp(a[0], b[0], t), lerp(a[1], b[1], t), near];
```

It is the interpolation of step 3, now with a `t` that is computed instead of chosen. The visible part goes from `(4, 2, 1)` to `b`. The piece `clipSegment` returns the two ends in the order they came, replacing only the one that was behind.

```figure clip-edge
The edge from A to B seen from the side and on screen: without clipping the stroke goes the opposite way, and with clipping it runs to the point where the depth reaches near.
```

On screen, with `f = 40`, B lands at `(120, −60)` and the cut at `(160, −80)`: whatever nears the eye runs outward. Without clipping, A lands at `(0, 0)`, and the stroke that leaves B goes inward.

Three easy cases are left. With both ends in front, the edge comes back as it came. With both behind, there is nothing to draw and the answer is `null`. And a point exactly on the plane counts as in front: an edge lying on it, with both depths equal to `near`, is returned whole, without going through the calculation of `t`, which would divide by zero.

## Cutting a face

A face is a closed outline, and cutting it can change the number of corners. Walk the ring of edges, with `ringEdges` from step 6, and apply two rules to each one. If the starting corner is in front, it stays. If the edge crosses the plane, in either direction, the intersection joins the list.

```figure clip-face
A triangle against the near plane, seen from above: walk the three edges and drag the corners to see what each one leaves in the list.
```

The triangle had one corner behind. That corner left, and the two edges that reached it each left a new corner: three corners became four. With two corners behind, the result is a smaller triangle. With all of them behind, an empty list. In step 12 of the guided path, drag corner A across the line and watch the count change at the moment of crossing. Walking the border like this, against one plane, is the Sutherland–Hodgman algorithm.

It was published in 1974, and it has a limit. An L-shaped outline, cut by a plane that goes through both arms, should become two pieces. The algorithm returns a single outline, with a stretch folded over the plane. The faces of this engine have no notches, so it never happens to them.

The order of the corners is preserved. A clipped face still turns the same way, and the test of step 8 still holds for it.

## Before dividing

Clipping happens in camera space, **before** the projection. After it is too late: a point that went through the division with negative depth is already on the wrong side, and nothing on screen says where it came from. The full order for a corner to become a drawing is this: from the world to the camera, clipping, projection.

It is worth following one corner down the whole line. On the part it is at `(20, 0, 10)`. The part turns 90° around Z and adds `(30, 0, 0)`, and in the world the corner is at `(30, 20, 10)`. The eye is at `(0, 120, 0)`, with both angles at zero, and in the camera the corner is `(30, 10, 100)`. With `f = 200` and the center at `(320, 200)`, it lands at `(380, 180)` on the screen. In a 1000 × 400 panel, with a left margin of 180, it shows at `(560, 180)`.

Each space answers one question: where the corner is on the part, where the part is, where you look from, how large it appears and where it sits in the window. Clipping goes between the camera and the screen, while the sign of the depth still says which side of the eye the point is on.

```figure space-chain
The same corner in five spaces: changing the part, the camera or the window only alters the numbers from that point of the line onward.
```

After clipping, every depth that reaches the division is at least `near`. The results can land off screen, like the `(1120, −200)` of one of the tests, and that is no problem. They are valid numbers, and what goes past the borders of the drawing is cut by SVG itself. What can never reach the SVG is an infinity or a `NaN`.

A graphics card clips at the same moment, before dividing, with the four numbers of the reading **Four numbers and one division**. The fourth, w, is the depth. What stays has x and y between −w and w. The z goes from −w to w in WebGL, and from 0 to w in Direct3D, Vulkan and WebGPU. A point behind the eye has a negative w and never gets through, because with w = −1 it would have to be greater than 1 and less than −1.

## Three different questions

The engine now asks three questions about visibility, and it pays not to mix them. The one from step 8, per face: is it turned toward the eye? The answer comes from the sign of a dot product with the normal. In perspective, the other arrow in that product is no longer the same for every face, like the `(1, 1, 1)` of the isometric view: it goes from a point on the face to the eye, and the projector works it out again for each one. The painter's, between parts: which one is in front of which? The answer comes from the order of the depths. And the one from this step, per point: is it in front of the camera? The answer comes from the comparison with `near`.

A face can pass one and fail another. The globe of step 10 had a fourth question that looked similar, the one about the far side of the sphere, and it was also of the first kind: a sign, not a distance to the camera.

## The other five planes

The piece of the world the camera sees is a pyramid without its tip, the **view frustum**. Six planes close it: the near one, the far one and four sides, which go through the eye and the borders of the screen. A camera point is inside when its depth z is between `near` and `far`, |y| is at most z × tan(field / 2), and |x| is at most that times 640 / 400. With a 60° field and depth 100, the limits are 57.7 and 92.4.

```figure frustum-orbit
The piece of the world the camera sees is a pyramid without its tip: turn it from outside, move the planes and see which edges each one cuts.
```

The algorithm for the face works for all six, with the output of one plane as the input of the next. Only two calculations change: whether the corner is inside and where the edge crosses. At the near plane both come from `z − near`, which is positive inside and zero on the plane. At the right side they come from z × tan(field / 2) × 1.6 − x, which behaves the same way.

This engine only does the near one. The sides are cut by SVG itself. The far one matters to those who store depths with limited precision. The near plane is the only one that prevents a wrong result, and the others save work.

That work can be large. If all eight corners of a box are outside the same plane, it does not show, and it can be thrown away before projecting a single corner. The test only errs on the safe side: a box near a corner of the frustum can be outside without being entirely beyond any one of the planes, and then it is drawn for nothing.
