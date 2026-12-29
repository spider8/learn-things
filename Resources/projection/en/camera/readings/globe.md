## Two places, one pixel?

Step 5 ended with a warning: three numbers go in, two come out, and different points of the world can land on the same point of the screen. On a globe that becomes impossible to ignore. Mark two places on the equator, A at 30° east and B at 150° east. On the map they are well apart. On a globe seen facing Greenwich, where does each one show up? Make a prediction before opening part B.

This reading follows the four parts of **From map to globe**, an extra scene of the guided path. The button in the panel on the right opens it, and in step 10 it shows up after you make your guess. None of the parts asks for a new piece. They use `radians` and `direction` from step 4, `dot` from step 8, `sphere` and `cameraBasis` from step 10 and `lerp` from step 3.

## A · From rectangle to sphere

The simplest map puts the longitude λ across and the latitude φ upward, both in radians, times a scale:

```figure map-place
The rectangle map: the longitude moves the place sideways and the latitude moves it up, both in radians times the scale 50.
```

At the scale of 50 that scene uses, A sits 26.2 to the right of the center, because 30° is 0.524 radians, and B sits 130.9 away. On this map the meridians are upright lines, the same distance apart from the equator to the pole. On Earth they meet at the poles, and that is the error the globe will fix.

For that, each place becomes a direction from the center of the sphere. Seen from the side, the latitude gives two measures: the height, sin φ, and the radius of the parallel, cos φ. At 60° of latitude the parallel has half the radius of the equator. Seen from above, the longitude turns around that smaller circle:

```figure sphere-place
The sphere from the side and from above: the latitude gives the height and the radius of the parallel, and the longitude turns on that radius.
```

The first number points to where Greenwich crosses the equator, the second to 90° east and the third to the north pole. At the pole the radius of the parallel is zero, and every longitude gives the same point.

The radius of the parallel also measures the error of the rectangle map. It draws every parallel as wide as the equator, and the one at latitude φ comes out 1/cos φ times wider than it is: 1.15 at 30°, 2 at 60° and 5.76 at 80°. At 60°, a country shows up twice as wide as it really is. It is the calculation of the tilted beam in **One tone per face**.

## B · The sphere on screen

Seeing the globe head-on is an orthographic projection, and all it takes is saying who is looking. Facing Greenwich, the right of the viewer is `(0, 1, 0)`, up is `(0, 0, 1)` and the direction from the sphere to the viewer is `(1, 0, 0)`:

```ts
const u = cx + R * dot(p, right);
const v = cy - R * dot(p, up);
const cosc = dot(p, toEye);
```

With R = 100, the product of A with right is 0.5, and A lands on (cx + 50, cy). B's product is also 0.5, and B lands on the same place. Two places 120° apart take up the same pixel. What separates them is the third product: +0.866 for A and −0.866 for B. That number is the cosine of the angle between the place and the center of the view.

```figure globe-orbit
Turn the globe: A and B share one pixel seen from Greenwich or from the opposite side, separate in any other view, and cosc says who is in front.
```

To look from another point, with the center of the view at `λ₀` and `φ₀`, the three vectors come from the same `cameraBasis` as the board, with one caveat. The geographic trio, Greenwich, east and north, is right-handed, and the drawn world of the board is left-handed. The app swaps the first two components, putting east on X and Greenwich on Y, and with that `cameraBasis(λ₀, φ₀)` returns the right, the up and the forward of whoever is looking at the globe. Forward goes from the viewer to the sphere, and `toEye` is forward with its three signs flipped. Written out in full, the third product is the formula cartography books give ready-made:

```figure two-places
A and B on the equator: seen from Greenwich they land on the same pixel, and the sign of cosc says which one is in front. Turn the view.
```

The inspector shows both calculations, the one with vectors and the expanded one, and they give the same number at any rotation.

## C · The far side

On a sphere, the normal at a point is the arrow from the center to it: `p` itself. So `cosc` is the test of step 8. Positive, the place is turned toward you. Negative, it is on the other side and is not drawn. Switch the hiding on and off: A stays, B goes.

The rim needs care. A place 90° from the center of the view should give zero, and after sines and cosines it arrives as 0.00000000000000006, sometimes with a minus sign. The rule is to keep `cosc ≥ 0` after treating as zero any value within a billionth of it. Without that the points on the rim flicker as you turn. A place at 90° lands exactly on the rim. The antipode, at 180°, lands on the center of the disc with `cosc = −1`, hidden.

Do not confuse this test with the near plane of step 12. It clips anything whose depth is below the minimum distance, including points between the camera and the plane. Here everything is in front of it, and B is hidden by the sphere itself.

With that, in come the parallels, the meridians and the cloud of points. The sines and cosines of each place do not change and are computed once. On every frame only the basis changes, computed once per frame. The profile shows the sphere from the side, with the line that separates the two halves, and the inspector keeps showing the calculations of a point even after it hides.

## D · From map to globe

The bar takes `t` from 0, the map, to 1, the globe, with the camera still. For a place on the near side, the position is `lerpPoint(flat, globe, t)`. Each trajectory is a straight line, and together they look like a sheet rolling up. It is a blend of positions, as in step 5, not a turn.

The far side needs a decision. The scene shows two, side by side. The simpler one, on the left, gives the whole hidden hemisphere a single deadline: at `t = 0.01` all the points on the far side vanish together. The other, on the right, gives each place a deadline and a destination. The deadline is `1 + cosc`, which is 1 at the rim and 0 at the antipode. The destination is the rim of the disc, at a distance R from the center, in the direction of the flat position.

```ts
const deadline = 1 + cosc;
if (t >= deadline) return null;
return lerpPoint(flat, rim, t / deadline);
```

With `cosc = −0.5` the deadline is 0.5: at `t = 0.25` the place is halfway to the rim, and at `t = 0.5` it is gone. The places near the rim go last, and the sheet seems to slide in under the disc.

The precautions are the usual ones. Handle `t = 0` before anything else and show the whole map. Compare `t` with the deadline before dividing, and the antipode, with a deadline of zero, never divides by zero. Clamp `cosc` to the range from −1 to 1. A place whose flat position lands on the center has no direction: use a fixed one. And the automatic animation comes from the elapsed time, like the point of step 3, so it moves the same on any display and can go back.

## Back to the board

When you close the globe, the board is as you left it: the same camera, the same instant, your code. Three operations did all the work here. Two dot products projected a point onto the screen. The sign of a dot product decided what shows. And an interpolation took each point from one place to another. Before moving on to step 11, answer: in which pieces of the board has each of the three already appeared, and where do you think they return before the signal reaches the RAM?
