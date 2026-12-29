## One view is not enough

The isometric projection of step 5 has its weights written inside it. The √3/2 and the 1/2 say where each axis points on screen, and there is no way to ask for another view without rewriting the formula. A scene you can walk around needs another idea: instead of memorizing where the axes go, describe **who is looking** and compute the rest.

The math is already in your hands. A camera is one point and three arrows, and measuring a scene with it uses only `subtract` and `dot`.

## Three directions

Stand in front of the scene. You have a place, the **eye**, and three directions that are yours: your right, your up and your forward. All three have length 1 and form right angles with each other. This trio is the **basis** of the camera, and it is written in world coordinates.

Facing the Y axis, with the eye at floor level, the basis is easy to read: right is `(1, 0, 0)`, along X; up is `(0, 0, 1)`, along Z; and forward is `(0, −1, 0)`, against the Y axis, because you are looking at the origin from the side of positive Y.

## Measuring with the dot product

Where is a point, the way the camera sees it? First subtract the eye from the point: the result is the step from the eye to it. Then ask how much of that step runs along each direction of the basis. The dot product with an arrow of length 1 answers exactly that.

```figure camera-axes
The step from the eye to the point, measured along the right, the up and the forward. Move the eye: the point stays in the world and slides in the image.
```

The step is `(3, −6, 5)`. Along right it is worth 3. Along up, 5. Along forward, (−6) × (−1) = 6. The point is 3 to the right, 5 up and 6 ahead. Those three numbers are the coordinates in **camera space**, and the third has a name of its own, **depth**: positive in front, zero at the eye, negative behind.

The answer to the question of this step comes from here. If the eye walks 2 to the right, the step to the point loses 2 in that direction, and the point shows up 2 farther left. The scene did not move. The place it is measured from changed.

The same picture comes from the opposite route, with the eye still and the scene moving 2 to the left. Turns work the same way: taking the camera around in one direction or turning the scene by the same amount in the other draws the same thing. That is why many engines join the place of the part and the place of the camera in a single calculation, the **model-view matrix**.

## Orbit and elevation

Two angles are enough to aim the camera. The **azimuth** says where on the loop around the scene it is: zero is facing the Y axis, and the angle grows toward the X axis. The **elevation** says how far it has climbed: zero is at floor level, 90° is right above.

The three directions come from two turns, one for each angle. Start with the camera facing the Y axis: right `(1, 0, 0)`, up `(0, 0, 1)`, forward `(0, −1, 0)`.

First, climb. The camera tilts around its own right, so right does not change. Up and forward turn in the YZ plane: up becomes `(0, −sin e, cos e)`, and forward, `(0, −cos e, −sin e)`. Check it at 90°: up `(0, −1, 0)` and forward `(0, 0, −1)`, looking at the floor.

Now go around the Z axis, which leaves the third number alone. It is the turn from **Turning a point** with the sign of the angle flipped, because the azimuth grows from Y toward X: `(x, y)` goes to `(x · cos a + y · sin a, −x · sin a + y · cos a)`. Right becomes `(cos a, −sin a, 0)`. In up and forward, which only had a y, that number is split between x and y. With the piece `direction` from step 4, the result is this:

```ts
const [cosA, sinA] = direction(azimuth);
const [cosE, sinE] = direction(elevation);
const right = [cosA, -sinA, 0];
const up = [-sinA * sinE, -cosA * sinE, cosE];
const forward = [-sinA * cosE, -cosA * cosE, -sinE];
```

```figure camera-orbit
The camera seen from outside and what it sees. Turning the trio changes the three measures of the point, and they always have the length of the step to it.
```

Right never leaves the floor: its third number is always zero, and that is what keeps the horizon level. The order of the turns guarantees that zero, with the loop around the Z of the world coming last. With the order swapped, in the isometric view, the horizon would lean 26.6°.

Forward tilts down as the elevation rises. And since no calculation divides anything, looking straight down is not a special case: with elevation 90° forward becomes `(0, 0, −1)`, up lies down on the floor and the screen shows the plan.

A turn neither stretches nor skews anything, so the three arrows keep length 1 and right angles for any pair of angles. Two things follow. The first is that measuring does not change sizes. With azimuth 30° and elevation 20°, the step from the eye `(94, 162.8, 68.4)` to `(40, 0, 30)` measures 175.72 in the world, and the measures `(34.64, 21.35, 170.95)`, taken as an arrow, also measure 175.72.

The second is that you can go back without any new math: the eye + 34.64 × right + 21.35 × up + 170.95 × forward returns the point. Written as three rows, as in the table of the figure, the arrows are the turn of the **view matrix**. The table that undoes it is the same one, with rows and columns swapped.

## Where the eye is

Step 10 of the guided path does not ask for the eye directly. It asks for a **target**, the point the camera looks at, a distance and a sideways offset, and builds the eye with your basis: target − forward × distance + right × offset. Backing up along forward moves the camera away from the target. Adding a little of right slides the camera sideways without turning it. The miniature seen from above shows those three things: the target, the eye and the arrows of the basis.

Many programs go the other way: they take the eye and the target and get the basis from them, in a function usually called `lookAt(eye, target, up)`. Forward is the step to the target, normalized. Right is the cross product of the up of the world, `(0, 0, 1)`, and forward, also normalized. The up of the camera is the product of forward and right. The order inside each product depends on the handedness of the axes, the subject at the end of this reading.

This route has a hole. Looking straight down, forward and the up of the world lie on the same line, the cross product gives `(0, 0, 0)`, and there is no right left. The two angles of this course avoid the case.

## The isometric view, again

Look in step 10 for the view in which the box fits the dashed outline. It shows up with azimuth 45° and an elevation of about 35.264°. The azimuth is the expected one: the camera sits on the diagonal between X and Y. The elevation is a surprise, because the isometric drawing is known for its 30°.

They are angles of different things. The 30° measure, **on screen**, the tilt of the arrows of the floor axes. The 35.264° measure, **in the world**, how far the camera has climbed. It looks along the diagonal `(1, 1, 1)`, which rises 1 for every √3 of length, and the angle whose sine is 1/√3 is that one.

One detail is left. Seen by this camera, one unit along X takes cos 45° × 1 ≈ 0.707 across on screen, and the formula of step 5 gave √3/2 ≈ 0.866. The ratio between the two is √1.5, about 1.2247. The isometric drawing is the picture from this camera enlarged by that factor, so that each axis measures exactly 1.

## Left hand

One last note about the world of this course. Point your thumb along X and your index finger along Y, as they have been drawn since part 2: X going down to the right, Y going down to the left. The middle finger only points up, like Z, on the **left** hand. Many books and programs use a right-handed trio, and that changes some signs. Here everything is consistent with the drawing you made. The difference shows when you compare with other systems, as it did with the direction of the corners in OpenGL, and it comes back in **From map to globe**, where geographic coordinates follow the other hand.
