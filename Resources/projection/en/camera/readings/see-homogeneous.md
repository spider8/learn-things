## What the table cannot do

Step 5 put the three arrows of the axes in a matrix, and **Turning a point** did the same with a turn. Each number that comes out is a sum of three products: one weight times x, another times y, another times z. That is enough to turn, stretch and tilt.

It is not enough to move. With x, y and z at zero every sum is zero, and the origin always goes to the origin. Taking a part to `(30, 0, 0)` needs a separate calculation, outside the table. That is why `toCamera` has two steps: subtract the eye, and only then measure along the three arrows.

The trouble shows up over the whole line. A part turns, goes to its place, enters camera space and is projected, and there are additions and a division along the way. If you want to fold everything into a single calculation, to repeat it over thousands of corners, you need a table that can do those things too.

## A fourth number

The way out is to give each point a fourth number, w, equal to 1, and the table a fourth column. The 1 multiplies that column, and whatever is in it is added to the result, no matter which point it is. That is a shift.

```ts
const out = m.map(row => row[0] * x + row[1] * y + row[2] * z + row[3] * w);
```

With 100 in the fourth column, on the row of x, the point `(10, 0, 0, 1)` goes to `(110, 0, 0, 1)`. The fourth row, `(0, 0, 0, 1)`, just hands w back, so the result can enter the next table. The four numbers are the **homogeneous coordinates** of the point.

A vector takes 0 instead of 1, and the fourth column does not reach it: `(10, 0, 0, 0)` stays as it is. That is right, because walking 10 sideways is the same step anywhere in the scene. The rule of step 2 also comes out of the arithmetic. Point minus point has w = 1 − 1 = 0, a vector, and point plus vector has w = 1, a point.

## The line becomes a single table

Turning 90° around Z and then moving 100 in X fit in the same table. The first three columns say where each arrow goes, and the fourth says where the origin of the part goes:

```ts
const m = [
  [0, -1, 0, 100],
  [1,  0, 0,   0],
  [0,  0, 1,   0],
  [0,  0, 0,   1],
];
```

The corner `(10, 0, 0, 1)` comes out at `(100, 10, 0, 1)`, the place **Turning a point** reached in two calculations. Moving before turning gives another table, with `(0, 100, 0, 1)` in the fourth column, and the corner ends at `(0, 110, 0, 1)`.

```figure matrix-chain
The operations become a single table: the first three columns say where each axis goes, and the fourth says where the origin goes.
```

To join two tables, apply the second to each column of the first. The columns are three arrows and an origin, with w = 0 in the arrows and w = 1 in the origin, and they transform like any vector and any point. This is the **matrix product**. It is written with the operation that happens first on the right, next to the point: in `move × turn × point`, the part turns and then moves.

The gain is in the quantity. The table is built once per part in each frame. After that, each corner costs 16 multiplications, whether the line has two steps or ten.

## The division lives in w

Perspective is still missing: it divides by the depth, and a table does not divide. The fourth number solves that too. Agree that `(x, y, z, w)` means the point `(x / w, y / w, z / w)`. With w equal to 1 nothing changes, and `(2, 4, 6, 2)` and `(1, 2, 3, 1)` become the same point. The perspective table then **copies the depth into w**, and the division waits until the end.

With `f = 200`, a 640 × 400 drawing, `near = 10` and `far = 1000`, it is this one:

```ts
const perspective = [
  [0.625, 0, 0,        0],
  [0,     1, 0,        0],
  [0,     0, 1.0101, -10.101],
  [0,     0, 1,        0],
];
```

The 0.625 is `f` divided by 320, half the width, and the 1 in the second row is `f` divided by 200, half the height. That puts the borders of the screen at −1 and 1, whatever the size of the drawing. The last row is the one that copies z into w.

The camera point `(80, 20, 100)` leaves the table at `(50, 20, 90.91, 100)`. Divided by 100, it is `(0.5, 0.2, 0.909)`. The last step spreads that over the screen: 320 + 320 × 0.5 = 480, and 200 − 200 × 0.2 = 160. It is the same as `projectPerspective([80, 20, 100], 200, [320, 200])` returns.

```figure clip-to-panel
The same point before and after dividing by w: the pyramid without a tip becomes a box, and what is far away gets squeezed at the back of it.
```

The third row has already appeared in the course in another form. It gives 1.0101 × z − 10.101, which divided by z is 0 at `near` and 1 at `far`. The 0.909 is what the card stores for depth 100, in **One number per pixel**. The stored depth goes through the same division as x and y, and that is why it crowds at the back.

## Clipping before dividing

Between the table and the division, the card clips. After dividing, the screen goes from −1 to 1, and x / w falls in that range when x is between −w and w. You can ask beforehand: a point stays if it has x and y between −w and w, and z between 0 and w. These are the six planes of **What stays in front of the camera**, each one reduced to a comparison.

Asking beforehand matters behind the eye. The point `(10, 0, −1)` leaves the table at `(6.25, 0, −11.11, −1)`. With w equal to −1, x would have to be greater than 1 and less than −1, and the point is discarded. Divided anyway, it would land at 320 − 2000 = −1680, on the wrong side of the screen, and the sign that gave it away would already be gone in the division.

An edge with one end inside and the other outside is cut right there, with the usual interpolation done on the four numbers. At the near plane, `t` comes from z, which is zero on it. At the right side, it comes from w − x. Only then is each point divided by its own w.

The engine of this course reaches the same drawing without the fourth number. It clips in `clipSegment` and `clipPolygon`, only against the near plane, and divides in `projectPerspective`.

## Conventions that flip signs

Programs have not all agreed on the same thing. In OpenGL the camera usually looks toward −Z, so the last row of the table is `(0, 0, −1, 0)`, and w is −z. The divided depth goes from −1 to 1 in OpenGL and WebGL, and from 0 to 1 in Direct3D, Vulkan, Metal and WebGPU.

The writing also varies. This text puts the point to the right of the table. Some books put it to the left, and in them the same table appears with rows in place of columns and the products in the opposite order.

The idea is one, and what changes is signs and layout. When you copy a matrix from a book, run a point with a known answer through it before trusting it. The table in this reading, for example, has to return the numbers your `projectPerspective` already returns.
