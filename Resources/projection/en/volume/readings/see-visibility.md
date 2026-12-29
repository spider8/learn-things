## The wireframe lies

Draw the twelve edges of a box and look for a few seconds. The middle corner seems the nearest one, then the farthest, and the box flips inside out with nothing in the drawing changing. The projection threw the depth away, and with every edge showing both readings are equally valid.

A real box does not let you see its back. Of the six faces, at most three are turned toward the viewer. The job of this step is to find out which, with a calculation that does not depend on looking at the drawing.

## The normal of a face

Picture a nail stuck into a face, perpendicular to it, pointing out of the box. That nail is the **normal**. The normal of the top points up, the normal of the base points down, and each wall's normal points to its own side.

To compute the normal, two steps over the face are enough: from the first corner to the second, and from the first to the third. There is a calculation that takes two arrows and returns a third, perpendicular to both, the **cross product**:

```ts
function cross(a: Vec3, b: Vec3): Vec3 {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
```

Each component of the result ignores its own position and crosses the other two. On the top of `box(2, 3, 5)` the steps are `(2, 0, 0)` and `(2, 3, 0)`, and the result is `(0, 0, 6)`: nothing along X or Y, and 6 upward. The size, 6, is the area of the 2 by 3 rectangle, and for now it does not matter. The direction does.

## Facing or turned away

Now compare the normal with the direction the eye is in. In the isometric view the eye sits in the direction `(1, 1, 1)`: toward positive X, positive Y and up. The calculation that compares two arrows is the **dot product**: multiply component by component and add.

```figure facing-sign
The normal of a face and the direction of the eye, at their real angle, with the dot product worked out component by component.
```

The sign is the answer. Positive means the two arrows point the same way, and the face looks at the eye. Negative means opposite ways. Zero means a right angle: the face is edge-on and would become a stroke. The piece `isFacing` returns `true` only in the positive case, with a tiny slack, because after sines and square roots a zero rarely arrives as an exact zero.

The same product is a way to check the normal, because between perpendicular arrows it gives zero. The normal of the top, `(0, 0, 6)`, gives zero with both steps, `(2, 0, 0)` and `(2, 3, 0)`. This example is not a lucky one: in `dot(a, cross(a, b))` every product of three numbers shows up twice, once with a plus and once with a minus, and everything cancels.

Hiding the faces that fail this test is **back-face culling**.

```figure facing-orbit
Turn the box: the product of each normal with the direction of the eye changes sign at the very moment the face disappears.
```

For a box on its own, culling settles everything: of the six faces, the top and two walls remain, and the three never cover each other. That happens because the box is **convex**. It has no inward corner, and the straight line between two of its points never leaves it, so nothing in the part itself stands in front of a face turned toward the eye. With an L-shaped part this is over:

```figure convex-or-not
On a box every face turned toward you shows whole. On the L shape the inner wall can face you and still be hidden by the other arm.
```

Culling removes only what certainly does not show, and does not promise that the rest does. Even so, it is almost always worth doing: in a closed mesh, about half of the faces are turned away, and they leave the calculation before anything is painted.

## The order of the corners

How does the calculation know what "outside" is? From the order in which the face lists its corners. Swapping the two steps in the cross product flips the result, so walking the face the opposite way gives a normal pointing inward. That is why step 7 insisted on listing every face in the same direction, seen from outside.

Step 8 of the guided path has a control that reverses the order of one face. It vanishes, because it is now treated as if it were turned away, and it opens a hole in the box. The points are still correct. It is the same kind of mistake as the crossed diamond, now with a consequence in 3D.

Clockwise on screen and a positive product are the same test done in two places. With the corners already projected, compute `u1 * v2 - u2 * v1` for each edge of the outline, add everything and divide by 2. The result is the area of the face on screen, with a sign: positive when the list goes clockwise, negative when it goes counterclockwise. In the figure that turns, switch the column to **area on screen** and the numbers stay put.

They agree because the length of the normal is the area of the face, and the product with an arrow of length 1 tells how much of that area is left when seen from that side. The top has area 6 and takes up 3.464 in the isometric view. In an enlarged drawing the area grows along, and the sign stays the same.

The area is what a graphics card goes by, because corners are what it receives. In OpenGL and WebGL the default convention is the opposite of ours, with the front going counterclockwise, and culling is off until the program asks for it.

## Between two parts

With more than one part in the scene, facing faces of different parts can cover each other. The simplest way out is to paint the way a painter paints a canvas: first what is far, then what is near, and the paint on top covers the paint below. This is the **painter's algorithm**. The piece `paintOrder` takes the depth of each part, measured at its center along the viewing direction, and returns the indices from the largest to the smallest. In a tie it keeps the order of the list, so the drawing does not flicker between two frames.

## Where sorting by the center fails

One number per part is not much for parts of very different sizes. The scene with two parts in step 8 shows it: a long bar and a small cube standing in front of one of its ends. The center of the bar is in its middle, closer to the eye than the center of the cube. The painter concludes that the cube is behind, paints the cube first and the bar over it.

The dot product lets you check. The center of the bar is `(0, −7, 17)`, and its product with `(1, 1, 1)` is 10. The center of the cube is `(−77, 37, 15)`, and the product is −25. The larger the product, the closer to the eye. The panel shows the same number with the sign flipped, so that growing means moving away: depth −10 for the bar and 25 for the cube.

The fix is to split the bar. Each piece has its own center, the piece that passes behind the cube gets a depth of 65, larger than the 25 of the cube, and the order comes out right.

```figure painter-order
The painter sorts by center: the whole bar covers the cube standing in front of it, and split in four each piece goes in at the right time.
```

Splitting helps when the mistake comes from measuring at the center. There is a case in which **no** order works: three bars where the first passes over the second, the second over the third and the third over the first. Whichever one you paint last will cover one that should be covering it. Two parts that go through each other have no order either.

```figure painter-cycle
Three bars in a cycle: in the isometric view, in any painting order at least one crossing comes out wrong, and only cutting one of them or comparing pixel by pixel fixes it.
```

In 1972 Newell, Newell and Sancha published a painter that notices these cases and cuts one of the parts until an order exists. The price is redoing the order whenever the camera turns, and sorting n parts takes close to n × log₂ n comparisons: some 10 thousand for a thousand parts, not counting the cuts.

The engine of this course keeps the simple painter and agrees on the limits of the scene: boxes apart from each other, towers in which each part declares the floor it is on, and a camera always above the ground. The reading **One number per pixel** shows the other way out, the one graphics cards use, which depends on no order at all.

The pair of products of this step comes back soon. The dot product measures light in step 9 and the camera coordinates in step 10, and on the globe it decides which half of the sphere is turned toward you.
