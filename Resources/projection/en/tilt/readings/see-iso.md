## A point with three numbers

A point of the world is a recipe for a walk: go x along the X axis, then y along Y, then climb z. The point `(40, 40, 15)` means 40 along X, 40 along Y and 15 of height. Step 4 already said where each axis points on screen. What is left is following the recipe.

Step 5 of the guided path does it in the open. Each coordinate has its own arrow, in one color, and each arrow starts where the previous one ended. Hiding an arrow shows what it was contributing.

## One arrow per axis

A step of length 1 along X is worth `(√3/2, 1/2)` on screen: it is `direction(30)`. Forty steps are worth forty times that, (34.64, 20). The X arrow goes down to the right.

A step along Y is worth `(−√3/2, 1/2)`, which is `direction(150)`. Forty steps are worth (−34.64, 20). The Y arrow goes down to the left, and since it leaves from the tip of the X arrow, it ends at (34.64 − 34.64, 20 + 20), that is, (0, 40). The two sideways steps cancelled, and the two downward steps added up. Whoever walks the same amount along X and along Y ends up right below where they started.

A step along Z is worth `(0, −1)`: upward, and on screen upward is minus. Fifteen steps take the tip from (0, 40) to (0, 25). Z never touches the first screen coordinate.

## The formula

To keep the three numbers of the world apart from the two of the screen, the screen ones get letters of their own from here on: **u** grows to the right and **v** grows downward. Collect the three arrows by coordinate, with x, y and z in place of the numbers:

```ts
const u = (x * Math.sqrt(3)) / 2 - (y * Math.sqrt(3)) / 2;
const v = x / 2 + y / 2 - z;
```

Factoring out what repeats, it becomes `u = (x - y) * Math.sqrt(3) / 2` and `v = (x + y) / 2 - z`. Each part tells a piece of the story. The `x - y` says X and Y pull to opposite sides. The `x + y` says the two go down together. The `- z` says height goes up.

The name of this projection is **isometric**, "of equal measure": one unit along any of the three axes takes the same length on screen, 1. That is why you can measure an isometric drawing with a ruler, as long as you measure along the axes. In any other direction the ruler misleads you, and step 6 shows two equal diagonals that come out with different sizes.

## A table of weights

Look at the formula as a table. Each screen coordinate is a sum of x, y and z, each one with a weight:

```figure iso-weights
The two-row matrix: each column is the arrow of one axis, and the point on screen is the sum of the three, each one times its coordinate.
```

This table is a **matrix** of two rows and three columns. Each column is the arrow of one axis, and each row is the recipe of one screen coordinate. Applying the matrix to a point means multiplying each row by `(x, y, z)` and adding. There is nothing new in it: it is the sum of the three arrows, tidied up. The shape is worth knowing because the camera of step 10 is another table like this one, with weights that change as you turn.

A weighted sum has a property the drawing relies on all the time: it respects averages. The middle of the edge from `(0, 0, 0)` to `(40, 40, 15)` is `(20, 20, 7.5)`, which lands on (0, 12.5), and that is also the middle between (0, 0) and (0, 25), the two ends on screen. The same holds for a quarter of the way or any other fraction. That is why it is enough to project the two corners of an edge and join them with a straight line. In step 11, with perspective, the line stays straight, but the middle no longer lands in the middle.

## Center, scale and origin

The projection at scale 1 with the origin at zero is rarely the drawing you want. Three adjustments are missing, and their order matters.

First remove the **center** of the scene from the point, still in the world. That way the center becomes `(0, 0, 0)` and lands on the origin of the projection. Then project. Then multiply u and v by the same **scale**, which enlarges the drawing around the origin without distorting it. Last, add the **origin**, the place on screen where the center should sit.

With center zero, scale 4 and origin `(320, 110)`, the point `(40, 40, 15)` goes to `(320 + 4 × 0, 110 + 4 × 25)`, which is (320, 210). If the origin were added before the scale, changing the size would drag the whole drawing across the screen.

## Blending is not turning

The bar in step 5 goes from the plan, which is the floor seen from above with `u = x` and `v = y`, to the isometric view. It shows two paths between the same extremes.

The straight path blends the two finished positions with a `lerp`. For the point `(40, 0, 0)`, the plan gives (40, 0), the isometric view gives (34.64, 20) and halfway is (37.32, 10). The dashed path is what a camera would do if it really turned from the top view to the isometric one: halfway through the turn the same point is near (41, 15), outside the segment between the two extremes. Turning recomputes the directions with sines and cosines, and a point that turns moves along an arc. The blend is useful for transitions, but it passes through no intermediate view that exists.

## What is lost

Three numbers went in and two came out. The point `(1, 1, 1)` lands on `(0, 0)`, the same place as the origin of the world. A whole row of points, one behind the other in the direction of the eye, takes up a single point of the screen.

```figure line-of-sight
Five points along the direction of the eye: in the isometric view they all land on the same spot, and turning the view is enough to pull them apart.
```

The direction that gets lost is always the direction of the eye. Seen from above, the same five points land on five spots, and what disappears is the height: two points one on top of the other become one. Changing the view changes the lost direction, and no view shows all three.

The projection has no way to undo that, and the steps of part 3 exist because of this loss: deciding what stays in front and what stays hidden.
