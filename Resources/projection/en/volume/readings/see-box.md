## From the floor up

The square of step 6 is the floor plan of a box. To gain volume it needs three things: the lower corners, the same corners raised, and something that says which corners make up each side. None of that asks for new math. The projection is still the one from step 5, one point at a time.

In step 7 of the guided path the height goes to zero on purpose as soon as you make your guess. The box is there, whole, flattened on the floor. Raising the height shows what each part of the description does.

## Eight corners

In 3D, a corner like these is called a **vertex**, and the list of them is the field `vertices`. A box of width 2, depth 3 and height 5 starts with its base. Take the square of side 1, stretch it by 2 along X and by 3 along Y, and put zero for the height. Then copy the four corners with 5 for the height:

```figure box-corners
The box and its corners: 0 to 3 are the base and 4 to 7 are the top, each one above its pair. In the other mode, the corner order of each face, which reverses when you see the face from inside.
```

The order of the list is a convention that holds for the whole course: indices 0 to 3 are the base and indices 4 to 7 are the top, in the same order. With that, corner `i + 4` always sits above corner `i`, and the difference between the two is `(0, 0, 5)`: height only. On screen, from step 5, changing only z leaves the first coordinate alone. That is why, as the height goes up, the upper corners rise in a straight line.

The box is born with one corner at the origin. Those are its **local** coordinates. To put a part somewhere else in the scene, the projector adds the position of the part to each corner, and the result is the **world** coordinates. The shape does not change with that.

Corner 6 of `box(2, 3, 5)` is `(2, 3, 5)` in local coordinates. With the part at `(10, 0, 0)`, it is at `(12, 3, 5)` in the world. This pays off with repeated parts: two identical CPUs on a board can use the same list of eight corners and store just two positions. When the part also turns, the turn comes before the sum, and the reading **Turning a point** shows why.

## Six faces

A face is a list of four indices, around its border, like the ring of edges of the diamond. The top is `[4, 5, 6, 7]`. Each wall stands on one edge of the base: from edge `[1, 2]` comes the wall `[1, 2, 6, 5]`, which walks along the base from corner 1 to 2, climbs to 6 and comes back along the top to 5.

```ts
const faces = [[0, 3, 2, 1], [4, 5, 6, 7]];
for (const [i, j] of ringEdges(4)) faces.push([i, j, j + 4, i + 4]);
```

That makes six faces: the base, the top and four walls. Each corner shows up in exactly three of them, and the borders, counted without repeating, give twelve edges. Points in one list and faces by indices in another: this structure is the **mesh**, and it is how almost every 3D program stores what it is going to draw.

Our faces have four corners, and the graphics card takes triangles. The reason is that three points always lie in one plane, and four may not: move a single corner of the top and it stops being flat, and then there is no single answer to which way that face is turned. Cutting along the diagonal settles it. The face `[4, 5, 6, 7]` becomes `[4, 5, 6]` and `[4, 6, 7]`, and both go around their border the same way as the original.

With triangles you can count how much the list of indices saves. The box has 12 triangles. Writing the three coordinates of every corner of every one of them, at 4 bytes per number, takes 12 × 3 × 3 × 4 = 432 bytes. Storing the 8 corners once (96 bytes) and 36 indices of 2 bytes (72 bytes) takes 168. The gain shrinks when a corner also stores something that differs from face to face, such as the direction the face is turned. A corner of the box belongs to three faces, so it needs three copies, and the list goes from 8 to 24.

The numbers also work as a check. Corners minus edges plus faces gives 8 − 12 + 6 = 2. That is **Euler's** formula, and it gives 2 for every closed mesh without a hole going right through it, like the one in a doughnut. If your box gives 1, a face is missing.

## The direction of each face

The base is written as `[0, 3, 2, 1]`, not `[0, 1, 2, 3]`. The reason is a convention that looks like fussiness now and becomes a tool in the next step: looking at the box **from outside**, every face lists its corners turning the same way. In this course, on screen, that way is clockwise.

The top is seen from above, and `[4, 5, 6, 7]` turns the right way. The base can only be seen from below, and from below the same loop seems to turn the opposite way. For it to match the others when seen from outside, the list has to be reversed. The walls already come out the right way from the rule `[i, j, j + 4, i + 4]`.

Go back to the figure with the eight corners, choose **direction of the faces** and turn the box. The outline of a wall goes clockwise while you see it from outside, and becomes counterclockwise the moment it moves to the far side. The list did not change: what changed is the side you read it from.

One of the tests of this step checks that without looking at the screen: for each face, it computes an arrow perpendicular to it from the order of the corners, and demands that all six point away from the middle of the box.

## Height zero

At height zero, the top falls onto the base. The drawing shows four points, and each one carries two labels, like 0/4, because two corners of the mesh share the same place. The list still has eight corners and six faces. The walls became strokes with no area, and the base and the top are the same diamond seen from both sides.

No calculation breaks in this case, and that is a good habit to carry forward: a degenerate shape should give a poor drawing, not an error. The same concern returns when a vector has length zero, in step 9, and when a stretch of the signal route has no length, in step 13.

## Where this comes back

Everything the final scene shows is made of this piece. The board is a wide, low box. The CPU is a box on top of it, and the RAM modules are boxes on top of another box. Step 8 uses the order of the corners of each face to decide which ones show, step 9 uses the same faces to pick the tone of each one, and the math panel of the projector shows, for any face you select, its indices in this same order.
