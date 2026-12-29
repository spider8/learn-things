## Four corners

The projection of step 5 takes one point of the world to the screen. A shape has several points, and the simplest one that fits on the floor is a square. With side 100 and one corner at the origin of the world, the corners are:

```figure square-corners
The same four corners seen from above and in the isometric, each with its index.
```

The third number of all of them is zero: the square lies on the floor. The list starts at the origin, goes 100 along X, then 100 along Y, then back 100 along X. The last stretch, back to the origin, is left implied. Repeating the first corner at the end of the list would mean storing the same point twice.

## From square to diamond

Project one corner at a time, as step 6 of the guided path does. The origin lands on (0, 0). The corner `(100, 0, 0)` lands on (86.6, 50), to the right and down. The corner `(100, 100, 0)` went the same amount along X and along Y, so it lands right below the origin, on (0, 100). And `(0, 100, 0)` lands on (−86.6, 50).

On screen the four sides still measure 100, because in the isometric view one unit along an axis takes one unit on screen. It is the corners that changed: in the world they all measure 90°, and on screen two measure 120° and two measure 60°. The diagonals, equal in the world, came out different: the one that goes side to side measures 173.2 on screen, and the one that goes down from the origin measures 100. A figure with four equal sides and corners like these is a **diamond**. Every square on the floor with its sides along X and Y becomes a diamond like this in the isometric view, and diamonds are how you recognize the floor in a drawing of this kind.

## The order of the border

Four loose points are not an outline. To draw the border you have to join each corner to the next, and the list from `square` is already in the right order: each corner is a neighbor of the next one, one side away. The tests of this step check that by measuring with `subtract` and `lengthOf`.

If the list came in another order, say with the second and third corners swapped, the points would be the same and the border would not. The stretch from the first to the second corner of the list would cut across the square along the diagonal.

## Edges are pairs of indices

Instead of changing the list of points, keep a separate record of who joins whom. An **edge** is a pair of indices: `[0, 1]` means "from corner 0 to corner 1". For a closed outline of `n` corners, edge `i` goes from corner `i` to the next corner, and the last one has to return to 0. The remainder of the division does that without an `if`:

```ts
function ringEdges(count: number): number[][] {
  const edges: number[][] = [];
  for (let i = 0; i < count; i++) edges.push([i, (i + 1) % count]);
  return edges;
}
```

For 4 corners, `(3 + 1) % 4` is 0, and the list is `[[0, 1], [1, 2], [2, 3], [3, 0]]`. For 3, it is the edges of a triangle. Each corner shows up once as a start and once as an end.

Keeping points and indices apart has a practical advantage. The projection works only on the list of points, four calculations for four corners, and does not even know they form a square. The edges say which results to join. In step 7, with a whole box, you can count how much memory this split saves.

## Swapping two indices

Step 6 has a control that swaps two indices in the joining order: instead of 0 → 1 → 2 → 3, the outline becomes 0 → 2 → 1 → 3. No point moves. The drawing turns into a crossed loop, and in the numbers two edges go from 100 to 141.4, the size of the diagonal of the square.

```figure ring-order
The same four points in another order: swapping two indices crosses the outline, and walking the list backwards only changes the direction.
```

This is the most common mistake of anyone building shapes by hand, and it does not show when you look at the points one by one. They are all correct. What is wrong is the second list.

Leaving aside which corner the list starts from, two orders do not cross: the one from `square` and the same list read backwards. Both draw the same outline, one clockwise and the other counterclockwise. For now it makes no difference which one you use.

## Where this comes back

The box of step 7 has eight corners and six faces, and each face is a list of four indices. The base and the top are two squares like this one. From step 8 on, the order stops being only a matter of not crossing: the direction in which the corners of a face are listed decides which way it is turned, and with that whether it shows or not. And the clipping of step 12 walks the corners of a polygon with the same ring of edges you write now.
