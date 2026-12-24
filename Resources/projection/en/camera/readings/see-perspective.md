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

To turn that into arithmetic, stand a sheet of glass at a distance `f` before the eye and draw each point where the line from the eye to it pierces the glass. Look at the scene from above. The eye, the axis of the camera and the hole form a small triangle. The eye, the axis and the point form a large triangle. The two have the same angles, and triangles like that, **similar** ones, have proportional sides:

```figure similar-triangles
The eye, the glass and the point seen from above: in both triangles, the side across the axis divided by the side along it gives the same number, so offset on the glass / f = x / depth.
```

So the offset on the glass is `f × x / depth`. With `f = 200`, a point 10 to the right, at depth 100, lands 20 from the center. At depth 200, it lands 10 away. Twice the depth gives half the offset, and the same goes for the height. This is the **perspective** projection, and the only new thing in it compared to the orthographic one is a division.

A point right on the axis of the camera, with x and y equal to zero, lands on the center of the screen at any depth. And a point at depth `f` does not change size: it is already on the glass.

## The focal length

What is left is choosing `f`, the **focal length**. Nobody thinks about that number directly. What you choose is the **field of view**: the angle, from top to bottom, that the camera takes in.

The screen is 400 units tall, so its top edge is 200 above the center. The line from the eye to that edge makes half the field of view with the axis. In the triangle formed, the tangent of that half angle is the opposite side, 200, divided by the adjacent side, `f`:

```figure field-of-view
The field of view from the side: half of it, 200 above the axis and the focal length f make a right triangle.
```

A narrower field, a longer focal length, everything larger on screen. That is what a telephoto lens does. The field arrives in radians, and the control in the lab, which shows degrees, converts with your `radians`.

## Getting closer or narrowing the field

There are two ways to make a box grow on screen, and they do not give the same drawing. Take two boxes 100 wide, at depths 400 and 800, with `f = 200`. On screen they measure 50 and 25: the one at the back is half as wide as the other.

Move 200 closer. The depths become 200 and 600, and the widths, 100 and 33. The front one doubled and the back one grew by a third: now the ratio is three to one. Getting closer exaggerates the difference between what is near and what is far.

Go back and double `f` to 400 instead. The widths become 100 and 50. The front one doubled just the same, but the ratio is still two to one. Narrowing the field enlarges the whole picture, without changing the relation between its parts. Photographers use that difference on purpose, and the lab has the two controls side by side for you to compare.

## What the division cannot take

Take the distance to its minimum in the lab and think about what happens if a corner of the box reaches depth zero. The calculation divides by zero. A little beyond, at negative depth, it returns a number with the sign flipped, and the point that was on the right shows up on the left. The pieces of this step leave that alone on purpose. They project points that are in front of the camera, and making sure of that is the job of step 12.
