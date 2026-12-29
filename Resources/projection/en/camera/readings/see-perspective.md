## Two equal boxes

The camera of step 10 already measures each point in three numbers: how far right, how far up and how far ahead. So far the third, the depth, has only served to decide the painting order. The drawing used the first two and that was it.

The scene of this step shows what that costs. Two equal boxes, one near and one far, show up exactly the same size. No photograph would do that. The depth still has to go into the calculation.

## The orthographic view ignores depth

The drawing you had is called the **orthographic** projection. It multiplies camera x and y by a scale and adds the center of the screen:

```figure ortho-depth
The orthographic projection seen from above: the point moves away and reaches the same place on the screen.
```

Take the slider from 100 to 900: the point is nine times as far away and reaches the same place on the screen. The 190 comes from 200 − 2 × 5: camera y grows upward and screen v grows downward, and the minus sign makes the swap.

This is not a flaw. It is what you want in a floor plan, a technical drawing or a diagram, where two equal parts should measure the same on the sheet. The isometric view is an orthographic one seen from an agreed angle. It just is not what an eye sees.

## Similar triangles

Close one eye and stretch out your arm with your thumb up. It covers a whole building across the street. The thumb is not the size of the building: it is closer, and what counts is the angle each thing takes up.

To turn that into arithmetic, stand a sheet of glass at a distance `f` before the eye and draw each point where the line from the eye to it pierces the glass. Look at the scene from above. The eye, the axis of the camera and the hole form one triangle, the triangle of the glass. The eye, the axis and the point form another, the triangle of the point. The two have the same angles, and triangles like that, **similar** ones, have proportional sides:

```figure similar-triangles
The eye, the glass and the point seen from above: in both triangles, the side across the axis divided by the side along it gives the same number, so offset on the glass / f = x / depth.
```

So the offset on the glass is `f × x / depth`. With `f = 200`, a point 10 to the right, at depth 100, lands 20 from the center. At depth 200, it lands 10 away. Twice the depth gives half the offset, and the same goes for the height. This is the **perspective** projection, and the only new thing in it compared to the orthographic one is a division.

A point right on the axis of the camera, with x and y equal to zero, lands on the center of the screen at any depth. And a point at depth `f` does not change size: it is already on the glass.

The glass can be before or after the point. With the point at 100 and the glass at 200, the line goes through the point and continues until it pierces the glass, and the drawing comes out twice the size. The `f` is in units of the drawing and only sets the scale of the picture. It does not decide what exists: that is the job of the near plane, in step 12.

## The focal length

What is left is choosing `f`, the **focal length**. Nobody thinks about that number directly. What you choose is the **field of view**: the angle, from top to bottom, that the camera takes in.

The screen is 400 units tall, so its top edge is 200 above the center. The line from the eye to that edge makes half the field of view with the axis. In the triangle formed, the tangent of that half angle is the opposite side, 200, divided by the adjacent side, `f`:

```figure field-of-view
The field of view from the side: half of it, 200 above the axis and the focal length f make a right triangle.
```

A narrower field, a longer focal length, everything larger on screen. That is what a telephoto lens does. The field arrives in radians, and the control in step 11 of the guided path, which shows degrees, converts with your `radians`.

That angle is the vertical one. The width uses the same `f`, and the horizontal field comes from it: the tangent of half that field is 320, half the width, divided by `f`. With 60° vertically, the horizontal field is 85.5°. With 90°, it is 116°. It is not 60 × 1.6 = 96, because the tangent does not grow evenly with the angle. The proportion 640 / 400 = 1.6 is called the **aspect ratio**. Many programs fix the vertical field, as this one does, so a wider window shows more of the sides without anything changing size.

A wide field stretches the edges. With `f = 200`, an angle of 10° takes up 35 units at the center of the screen and 70.5 around 45° off the axis. The picture is right for an eye 200 away from the glass, and it looks stretched to anyone farther back. That is why the control in step 11 stops at 100°.

## Getting closer or narrowing the field

There are two ways to make a box grow on screen, and they do not give the same drawing. Take two boxes 100 wide, at depths 400 and 800, with `f = 200`. On screen they measure 50 and 25: the one at the back is half as wide as the other.

Move 200 closer. The depths become 200 and 600, and the widths, 100 and 33. The front one doubled and the back one grew by a third: now the ratio is three to one. Getting closer exaggerates the difference between what is near and what is far.

Go back and double `f` to 400 instead. The widths become 100 and 50. The front one doubled just the same, but the ratio is still two to one. Narrowing the field enlarges the whole picture, without changing the relation between its parts. Photographers use that difference on purpose, and step 11 has the two controls side by side for you to compare.

```figure near-or-narrow
Moving in changes the ratio between the two boxes. Narrowing the field enlarges both equally and leaves the ratio as it was.
```

The two together give a well-known film effect, the *dolly zoom*. Move in by 200 and widen the field until `f = 100`. The front box stays at 50, and the back one falls from 25 to 16.7: the background moves away while the foreground stays put.

## What the division cannot take

Take the distance to its minimum in the Pocket Projector, with perspective on, and think about what happens if a corner of the box reaches depth zero. The calculation divides by zero. A little beyond, at negative depth, it returns a number with the sign flipped, and the point that was on the right shows up on the left. The pieces of this step leave that alone on purpose. They project points that are in front of the camera, and making sure of that is the job of step 12.

## The middle that is not in the middle

Perspective takes a straight line to a straight line, but it does not take the middle to the middle. Look from above, with `f = 200`, at an edge that goes from A, 50 to the left at depth 100, to B, 200 to the right at depth 400. On screen A lands at −100 and B at +100. The middle of the edge is 75 to the right, at depth 250, and lands at 60. At the center of the screen, at 0, is the point of depth 160, one fifth of the way along.

```figure screen-midpoint
Half of the edge does not land at half of the screen: the near part takes more room, and what moves evenly on screen is 1 divided by the depth.
```

The near half takes 160 of the 200 units of the screen, and the far half, 40. This matters to anyone filling a face. A color or a texture handed out in even screen steps slides over the surface. The first PlayStation did that simplified calculation, and its textures warped on walls seen from up close.

What moves in even steps on screen is 1/depth. The average of 1/100 and 1/400 is 1/160, and 160 is indeed the depth that shows at the center. The reading **One number per pixel** shows why. The orthographic projection has no division, and the middle stays in the middle.

## Where parallel lines go

Two rails run forward, 40 to the left and 40 to the right of the eye, 60 below it. With `f = 200` and the center of the screen at (320, 200), they pass through u = 186.7 and 453.3 at depth 60, with v = 400. At depth 240 they pass through 286.7 and 353.3, with v = 250. At 4800, through 318.3 and 321.7, with v = 202.5. Both are heading for (320, 200).

The calculation shows it is no accident. A point that leaves `(x0, z0)` and moves s along the direction `(dx, dz)` lands `f × (x0 + s × dx) / (z0 + s × dz)` from the center. The larger s is, the less x0 and z0 weigh, and the result gets close to `f × dx / dz`. The starting point is gone from the calculation. Every line with the same direction goes to the same place on the screen, the **vanishing point** of that direction.

```figure vanishing-point
Parallel edges extended meet at one point per direction: turning the box moves those points, and moving the box somewhere else does not.
```

A line parallel to the glass has dz equal to zero, and it has no vanishing point. In the orthographic projection no line has one, because it does not divide. The directions of the floor all run to the same line, the **horizon**, which passes through everything at the height of the eye. And the drawings with one, two or three vanishing points from art class are the same box from different sides: the number is how many of its axes are not parallel to the glass.

## The direction of the eye changes from face to face

In step 8 the direction `(1, 1, 1)` worked for the whole box, because in an orthographic projection the eye is infinitely far away. With the eye at a place in the scene, the arrow leaves a point of the face and goes to it: `subtract(eye, corner)`. Any corner of the face will do, because moving over the face does not change the product with the normal.

Take the wall x = 2 of `box(2, 3, 5)`, with normal `(15, 0, 0)`. With the eye at `(3, 1, 2)`, the product is 15 × (3 − 2) = 15, and the wall faces you. With the eye at `(1, 1, 20)`, it is 15 × (1 − 2) = −15: turned away, even with the eye that high. The projector makes this switch by itself when perspective is on.

The slack of `1e-9` in `isFacing` is a fixed number, and the product grows with the size of the face and with the distance. It works for boxes like ours. If you work in kilometers or in millimeters, normalize both arrows before comparing.
