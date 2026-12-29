## Two points, two paths

Mark A at `(60, 90)` and B at `(300, 160)`. To go from one to the other over the grid, the simplest way to describe the route is in two legs: go across until you are right below or above B, then go vertically until you arrive. Step 2 of the guided path shows the legs one at a time precisely so you can measure each of them before seeing the segment.

The leg across only touches the first number. The leg down only touches the second. That independence is what makes the arithmetic easy: each coordinate is solved on its own.

## The step from A to B

How long is each leg? The destination minus the start, coordinate by coordinate:

```figure step-vector
From A to B in two legs: the sideways one is the first number of the vector, the vertical one is the second.
```

The pair `(240, 70)` is the **vector** from A to B. It has the same shape as a point, two numbers, but it answers another question. A point says where something is. A vector says how far to go and which way, and it works anywhere on the sheet: added to A it gives B, and added to another point it draws an equal arrow somewhere else.

The rule for not getting lost is short: point minus point gives a vector, point plus vector gives a point. The piece `subtract(b, a)` does the first half of it.

Adding two points means nothing: where is Paris plus Rome? The average of two points does have a meaning, and it is the spot halfway between them. It fits the rule, because it is A plus half of the vector from A to B: point plus vector.

## The order of the subtraction

`subtract(b, a)` is the step from `a` to `b`. The destination comes first, as in "B minus A". Swapping the order gives the step back: from B to A the vector is `(−240, −70)`, the same sizes with the signs flipped.

The sign carries the direction. A negative first number means "to the left", and a negative second number means "upward", because on screen y grows downward. Drag B to the left of A in step 2 and watch the step across change sign with nothing else needing special treatment.

Subtracting a point from itself gives `(0, 0)`: the step of someone who never left.

## The straight path

The two legs add up to 240 + 70 = 310 units. The segment that joins A to B directly is shorter, and you can tell by how much without measuring on screen. The legs meet at a right angle, so the two of them and the segment form a right triangle, and for it the **Pythagorean theorem** holds: the square of the longest side is the sum of the squares of the other two.

```figure squares-on-sides
One square on each side of the triangle: the two smaller areas add up to the largest, and its side is the length.
```

The straight path measures 250, and the legs measured 310. A smaller example to do in your head: the vector `(4, 3)` measures the square root of 16 + 9 = 25, which is 5.

Since each component is squared, the sign disappears. The vector there and the vector back have the same length, and a length is never negative. When one of the legs is zero, the length is the size of the other: `(−12, 0)` measures 12.

## With three numbers

Nothing in the calculation depends on there being only two numbers. With three, add three squares: the vector `(2, 3, 6)` measures the square root of 4 + 9 + 36 = 49, which is 7. The subtraction also stays component by component: from `(1, 2, 3)` to `(4, 6, 9)` the step is `(3, 4, 6)`.

That is why the two pieces of this step are written for lists of any size. In part 2 the points gain height as a third number, and `subtract` and `lengthOf` keep working without a single new line.

## Where this comes back

Almost every later step starts with a vector. The position partway along, in step 3, is the starting point plus a fraction of the step. The arrow perpendicular to a face, in step 8, comes from two steps along its borders. The camera, in step 10, measures each point by the step that goes from the eye to it. And the length of the signal route, in the last step, is the sum of the lengths of its stretches, each one measured with the two pieces you write now.
