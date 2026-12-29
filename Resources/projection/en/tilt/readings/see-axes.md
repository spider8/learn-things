## Three directions, two dimensions

So far the drawing has been flat: a point, a segment, a point in motion. The world that the board at the end of the course lives in has three directions. Two lie on the floor, X and Y, and the third is the height, Z. The screen still has the usual two.

There is no way to show three perpendicular directions on a sheet without bending something. The oldest trick of draftsmen is to pick three arrows on screen, one per axis, and agree that walking in the world along X means walking on screen along the X arrow. The question of this step is where those three arrows point.

## Why 30°

Z is the height, so its arrow points up. For the floor axes there are many choices left, and step 4 of the guided path lets you wander through them. At 0° the two lie on the same line, and the floor becomes a stroke. At 60° they almost close up below Z. Somewhere in between there is an angle where the three arrows are equally spread.

A full turn has 360°. Three equal gaps measure 120°. Leaving Z and turning 120°, the X arrow sits 30° below the horizontal, going down to the right. Another 120° and the Y arrow sits 30° below the horizontal on the other side, going down to the left. Another 120° and you are back at Z.

Screen angles are measured from the direction "to the right", and they grow turning downward, because downward is where the second screen number grows. In that measure, X is at 30°, Y at 150° and Z at −90°.

## A triangle cut in half

How far right and how far down does a step of length 1 along the X arrow go? A drawing is enough to find out.

Take a triangle with three equal sides, of side 2. Its three angles measure 60°. Cut it in half with a line from the top corner to the middle of the base. Each half is a triangle with a right angle, a 60° angle and a 30° angle, which is half of the angle at the top. The slanted side still measures 2. The base was cut in half and measures 1. The cut, by the Pythagorean theorem, measures the square root of 2² − 1² = 3, about 1.732.

Lay that half down with its 30° angle at the origin: the slanted side is the step, the side of length √3 is how far it goes across, and the side of length 1 is how far it goes down. For a step of length 1 instead of 2, divide everything by 2: √3/2 across, about 0.866, and 1/2 down.

## Sine and cosine

Those two numbers have names. For any angle, the **cosine** is how far a step of length 1 goes along the reference direction, and the **sine** is how far it goes perpendicular to it. At 30°, the cosine is √3/2 and the sine is 1/2. The piece `direction` returns the two together:

```figure unit-direction
A step of length 1 at any angle: the cosine is how far it goes sideways and the sine is how far it goes down. Drag the arrow, or choose an axis.
```

Notice the symmetry between X and Y: both go down by the same amount and move to opposite sides. The next step depends on it. And every result has length 1, at any angle, because the sine and the cosine are the two shorter sides of a triangle whose longest side measures 1. Written with Pythagoras: cosine squared plus sine squared is 1. At 30°, 0.75 + 0.25 = 1.

## Degrees and radians

`Math.cos` and `Math.sin` do not take degrees. They measure the angle by the length of the arc it cuts out of a circle of radius 1: **radians**. The full turn of that circle measures 2π, so half a turn, 180°, is π. The conversion is a simple proportion:

```ts
function radians(degrees: number): number {
  return (degrees * Math.PI) / 180;
}
```

Thirty degrees are π/6, about 0.5236. Forgetting the conversion is a mistake that gives no warning: `Math.cos(30)` returns 0.154, the cosine of 30 radians, almost five turns, and the X arrow comes out pointing almost straight up. That is why one habit pays off: the controls of the guided path show degrees, which is how people think, and each piece says in its statement which unit it expects. When in doubt, the name of the parameter tells you: `degrees` are degrees.

## Where this comes back

Step 5 multiplies the three directions by the coordinates of a point and adds them. Before the camera, the reading **Turning a point** uses the sine and the cosine to turn anything: a point is x steps along one arrow and y steps along another, and turning the point is turning the two arrows. The camera of step 10 swaps the three fixed arrows for directions computed with sines and cosines of two angles. The field of view of step 11 arrives in radians. And on the globe the same idea gains a second angle: the latitude gives the height and the radius of the parallel, and the longitude turns around it.
