## The wireframe lies

Draw the twelve edges of a box and look for a few seconds. The middle corner seems the nearest one, then the farthest, and the box flips inside out with nothing in the drawing changing. The projection threw the depth away, and with every edge showing both readings are equally valid.

A real box does not let you see its back. Of the six faces, at most three are turned toward the viewer. The job of this step is to find out which, with a calculation that does not depend on looking at the drawing.

## The normal of a face

Picture a nail stuck into a face, perpendicular to it, pointing out of the box. That nail is the **normal**. The one of the top points up, the one of the base points down, the one of each wall points to its own side.

To compute the normal, two steps over the face are enough: from the first corner to the second, and from the first to the third. There is a calculation that takes two arrows and returns a third, perpendicular to both, the **cross product**:

```ts
function cross(a: Vec3, b: Vec3): Vec3 {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
```

Each component of the result ignores its own position and crosses the other two. On the top of `box(2, 3, 5)` the steps are `(2, 0, 0)` and `(2, 3, 0)`, and the result is `(0, 0, 6)`: nothing along X or Y, and 6 upward. The size, 6, is the area of the 2 by 3 rectangle, and for now it does not matter. The direction does.

## Facing or turned away

Now compare the normal with the direction the eye is in. In the isometric view the eye sits in the direction `(1, 1, 1)`: toward positive X, positive Y and up. The calculation that compares two arrows is the **dot product**: multiply component by component and add.

```ts
dot([0, 0, 6], [1, 1, 1]);  // 6: the top is facing
dot([0, 0, -6], [1, 1, 1]); // -6: the base is turned away
dot([1, -1, 0], [1, 1, 1]); // 0: edge-on
```

The sign is the answer. Positive means the two arrows point the same way, and the face looks at the eye. Negative means opposite ways. Zero means a right angle: the face is edge-on and would become a stroke. The piece `isFacing` returns `true` only in the positive case, with a tiny slack, because after sines and square roots a zero rarely arrives as an exact zero.

Hiding the faces that fail this test is **back-face culling**. For a box on its own it settles everything: of the six faces, the top and two walls remain, and the three never cover each other.

## The order of the corners

How does the calculation know what "outside" is? From the order in which the face lists its corners. Swapping the two steps in the cross product flips the result, so walking the face the opposite way gives a normal pointing inward. That is why step 7 insisted on listing every face in the same direction, seen from outside.

The lab has a control that reverses the order of one face. It vanishes, because it is now treated as if it were turned away, and it opens a hole in the box. The points are still correct. It is the same kind of mistake as the crossed diamond, now with a consequence in 3D.

## Between two parts

With more than one part in the scene, facing faces of different parts can cover each other. The simplest way out is to paint the way a painter paints a canvas: first what is far, then what is near, and the paint on top covers the paint below. This is the **painter's algorithm**. The piece `paintOrder` takes the depth of each part, measured at its center along the viewing direction, and returns the indices from the largest to the smallest. In a tie it keeps the order of the list, so the drawing does not flicker between two frames.

## Where sorting by the center fails

One number per part is not much for parts of very different sizes. The scene with two parts in the lab shows it: a long bar and a small cube standing in front of one of its ends. The center of the bar is in its middle, closer to the eye than the center of the cube. The painter concludes that the cube is behind, paints the cube first and the bar over it.

The dot product lets you check. The center of the bar is `(0, −7, 17)`, and its product with `(1, 1, 1)` is 10. The center of the cube is `(−77, 37, 15)`, and the product is −25. The larger the product, the closer to the eye. The panel shows the same number with the sign flipped, so that growing means moving away: depth −10 for the bar and 25 for the cube.

The fix is to split the bar. Each piece has its own center, the piece that passes behind the cube gets a depth of 65, larger than the 25 of the cube, and the order comes out right. That is why this course agrees on the limits of the scene: boxes apart from each other, towers in which each part declares the floor it is on, and a camera always above the ground. Larger engines store the depth of every pixel so as not to depend on any order, and that stays outside what we build here.

The pair of products of this step comes back soon. The dot product measures light in step 9 and the camera coordinates in step 10, and on the globe it decides which half of the sphere is turned toward you.
