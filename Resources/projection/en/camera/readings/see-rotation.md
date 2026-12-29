## A point is a recipe

The point `(40, 20)` says where it is, and it also says how to get there: walk 40 steps along the X arrow and 20 along the Y arrow, each step of length 1. That is how step 5 put the isometric view together, with three arrows instead of two.

Read this way, turning a point is almost solved. If you turn the sheet, both arrows turn with it, and the recipe stays the same: 40 steps along the X arrow, wherever it points now, and 20 along the Y arrow. Turning a point means turning the arrows and following the same recipe.

## Where each arrow goes

Call the angle of the turn θ, the Greek letter theta. The X arrow pointed right, so now it points to `direction(θ)`, the piece from step 4: cosine sideways, sine down. The Y arrow was 90° ahead of X and stays 90° ahead of it. It goes to `direction(θ + 90)`.

With θ = 30°, the X arrow goes to (0.866, 0.5) and the Y arrow goes to (−0.5, 0.866). They are the same two numbers, swapped and with a minus sign. The sign comes from the way the Y arrow tips over: it pointed down, with nothing sideways, and as it turns it leans toward negative x. This holds for any angle, and the Y arrow always goes to (−sin θ, cos θ).

What is left is following the recipe, x steps along the first arrow and y along the second, and collecting by coordinate:

```ts
const [cos, sin] = direction(angle);
const turned = [x * cos - y * sin, x * sin + y * cos];
```

The point `(40, 20)` turned by 30° is 40 × (0.866, 0.5) + 20 × (−0.5, 0.866), which gives (24.64, 37.32).

```figure turn-point
Turning the point is turning the two arrows and following the same recipe: each column of the table says where one arrow went.
```

Two checks come for free. The distance to the origin is 44.72 before and after, because a turn stretches nothing. And some angles you can predict without any calculation: at 90° the point goes to `(−20, 40)`, at 180° it goes to `(−40, −20)`.

The most common mistake here is writing the new x over the old one and then using it to compute y. At 90°, x becomes −20, and y comes out as −20 instead of 40. Both lines need the x and the y from before the turn.

## Which way it turns

A positive angle takes the X arrow toward the Y arrow. In a school notebook, with Y going up, that is counterclockwise. On screen the second number grows downward, and the same turn comes out clockwise. The calculation is identical in both cases.

To undo a turn, turn by −θ. The cosine does not change, and the sine flips its sign. The table for the way back is therefore the original one with the minus sign at the other end, which is the same as swapping rows and columns.

## Around an axis

In space, a turn happens around an axis, and whatever lies on the axis stays put. Turning around Z is the turn on the sheet, done with x and y, and the height takes no part: at 90°, `(40, 20, 7)` goes to `(−20, 40, 7)`.

Turning around X leaves x alone and does the same calculation with y and z, taking the Y arrow toward Z. There is only one formula. What changes is the pair of numbers that goes into it.

## Order matters

On the sheet, turning by 30° and then by 50° gives 80°, and so does the opposite order, because the angles add up. With different axes that is over. Take `(1, 0, 0)`. A 90° turn around Z takes it to `(0, 1, 0)`, and another 90° around X takes that to `(0, 0, 1)`. In the opposite order, the turn around X does nothing, because the point lies on that very axis, and the turn around Z leaves it at `(0, 1, 0)`.

The camera in the next reading is made of two turns, and their order shows in the picture. First it tilts around its own right, and then it goes around the Z axis of the world. Going around does not raise either side of the camera, and the horizon stays level. In the swapped order it goes around first, and by the time it tilts, the X axis of the world is no longer its right: one side rises more than the other.

```figure rotation-order
The same two angles in both orders: tilting before going around keeps the horizon level, and in the opposite order it leans.
```

## Turning and moving

All these calculations turn around the origin. While the part is still at the origin, that is what you expect. Once the part is in its place in the scene, the turn carries it along.

Take the corner `(10, 0, 0)` of a part, a 90° turn around Z and a shift of 100 along X. Turning and then moving, it goes to `(0, 10, 0)` and ends at `(100, 10, 0)`. Moving and then turning, it goes to `(110, 0, 0)` and ends at `(0, 110, 0)`, on the other side of the scene.

```figure turn-or-move
The same two operations in swapped order: turning then moving leaves the part turned in its new place, and moving then turning swings it around the origin.
```

That is why a scene is put together in this order: the part is born around the origin, in the local coordinates of step 7, turns right there, and only then receives its position. To turn around some other point, subtract that point, turn, and add it back. It is the arrangement from **Center, scale and origin**, in step 5, with the turn in the middle.

## Keep the angle, not the result

A part spinning on screen can be computed in two ways. One turns the point left by the previous frame by 1° on every frame. The other keeps the original point and turns it by the angle the clock asks for. It is the choice from step 3 all over again, and the first way has the same two flaws.

It gains a third one, because each turn rounds a little and the next one starts from the rounded value. With 4-byte numbers, common in games, and 60 frames per second, one hour of this takes the distance from `(40, 20)` to the origin from 44.72 to 44.86. The part grows without anyone asking.

Three turns in a row can put a part in any orientation, and many programs ask for three angles. There is a known limit: when the middle turn reaches 90°, the first and the last end up turning around the same line, and one of the three movements is lost. Game engines avoid this by storing the turn as four numbers, a **quaternion**. The camera of this course has only two angles and does not need one.
