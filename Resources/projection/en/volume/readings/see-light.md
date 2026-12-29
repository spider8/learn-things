## Four paints

Step 9 of the guided path has four ways to paint the same box, and it is worth going through them in order.

The **wireframe** is what you already had: only the edges. The **silhouette** fills the visible faces with a single color, and the result disappoints: the three faces melt into a six-sided blob, and the volume is gone. The **three fixed tones** solve it with a draftsman's trick, a light top, one medium wall and one dark wall. It works as long as nothing moves. Turn the light and nothing happens, because the tones were chosen beforehand. The **computed light** is the paint that responds.

The difference between the third and the fourth is the difference between memorizing an answer and knowing how to do the calculation.

## How much light a face gets

Hold a sheet of paper near a lamp. Facing the lamp it looks bright. Tilt the sheet and it darkens, because the same beam of light spreads over a larger area. Edge-on, the light only grazes it and the sheet gets nothing.

What rules is the angle between two arrows: the normal of the face, from step 8, and the direction that goes from the face to the light. When the two coincide, full light. At a right angle, none. The calculation that is 1 in the first case and 0 in the second already exists: it is the dot product, as long as both arrows have length 1. Under that condition it is the **cosine** of the angle between them, the same cosine as in step 4.

Cut the beam to a width of 1 and see how much of the face it covers. Straight on, it covers 1. With the face tilted by an angle θ, it covers 1/cos θ: at 60°, 1 / 0.5 = 2. The same light lands on twice the area, so each point gets half of it, which is the cosine. At 30° the beam covers 1.15 and each point gets 87%. At 75° it covers 3.86 and 26% is left. At 90° it runs parallel to the face and covers nothing.

```figure light-angle
The same beam of width 1 covers 1 divided by the cosine: at 60 degrees it covers 2, and each point of the face gets half.
```

This proportion is **Lambert's cosine law**, published by Johann Heinrich Lambert in 1760. A surface that follows it and looks equally bright from every side is called **Lambertian**.

The calculation uses a single light direction for the whole scene. That is a **directional** light, like the Sun's: the source is so far away that the direction is the same at every face. The lamp near the paper is a **point** light. Its direction changes from face to face, `subtract(lamp, point)`, and its strength falls with the square of the distance, because the same light crosses larger and larger spheres: at 2 meters you get a quarter of what reaches 1 meter.

## Length 1

The normal that `faceNormal` returns does not have length 1: its size is the area of the face. The direction of the light also arrives with any length. Without taking care of that, a larger face would look brighter just for being larger, and the values would easily go past 1: `(0, 0, 40)` and `(0, 8.66, 5)` are the same directions as in the example above and give 200.

**Normalizing** means dividing each component by the length of the arrow. The direction stays the same and the length becomes 1:

```figure unit-length
Drag the tip of the arrow: its version of length 1 always ends on the circle of radius 1.
```

The third case, `[0, 0, 0]`, deserves attention. An arrow of length zero points nowhere, and dividing by zero would give `NaN`, which contaminates every calculation it enters. The piece returns the arrow as it came, and the face gets only the ambient light. A box of height zero has walls like that.

## The ambient share

A face turned away from the light gives a negative cosine. Using that number would darken the face beyond black, which does not exist. Cut it at zero with `Math.max(0, cosine)`.

Even so, zero is too dark. In a real room the light hits the walls and comes back from every side, and no object goes completely black on its shadow side. Simulating that is expensive. The shortcut is a fixed share that every face gets, the **ambient light**, and the remainder is left for the direct light:

```ts
const tone = ambient + (1 - ambient) * Math.max(0, cosine);
```

With ambient 0.2, a facing face gets 0.2 + 0.8 × 1 = 1, a face at 60° gets 0.2 + 0.8 × 0.5 = 0.6, and one turned away gets 0.2. The tone never leaves the range between the ambient share and 1. Take the control to 1 in step 9 and every face looks the same: the silhouette again. Take it to 0 and the shadow goes black.

The tone multiplies each channel of the color of the part: `(126, 151, 242)` with tone 0.6 becomes `(76, 91, 145)`. The projector then brightens the result by 15%, only to keep the drawing from looking dull. It is an adjustment of appearance, the same for every face, and not part of the light calculation.

Multiplying the color like this is a shortcut, because its number on screen is not proportional to light: half the light is written as something close to 188, not 128. An engine that wants the right light converts the color to light, multiplies, and converts back, and the same tone 0.6 would give `(99, 119, 193)`, which is brighter. Multiplying directly leaves about a third of the light. The shortcut stays here because what matters is the difference between the faces.

## Turning the light, turning the view

The last two controls ask different questions.

Turning the light with the view still changes the tones. The faces you see are the same, and the brightest tone passes from one wall to the other as the light goes around. The top does not change, because the light turns around it without rising or falling.

Turning the view with the light still changes no tone at all. Each face carries its own, and what changes is which faces show: a bright wall leaves the scene and a dark one enters. This reveals something about the calculation. The normal and the direction of the light go into it, and both are in the world. The eye does not appear.

```figure lambert-orbit
Turning the view changes no number in the table, only which faces show. Turning the light changes the tone of the walls and leaves the top alone.
```

Leaving the eye out is right only because the surface is matte. It scatters light equally in every direction, so someone looking at a slant sees the same tone as someone looking straight at it. This is **diffuse** lighting, the kind paper and plaster show. The shine of polished metal changes with the view, its calculation also needs the direction of the eye, and it stays outside this course.

There is a third case: changing the part itself. If it turns, the normal turns with it, and the calculation holds unchanged. If it stretches along a single axis, the normal cannot stretch the same way. A ramp that goes down by the step `(1, 0, −1)` has normal `(1, 0, 1)`, and their product is 0, as it must be. Stretched 2 times in X, the step becomes `(2, 0, −1)`, and a normal stretched along with it, `(2, 0, 1)`, gives 3: it is no longer perpendicular. The right one is `(0.5, 0, 1)`. The projector avoids this because it takes the normal from the corners already in their final place.

One tone per face works for boxes. A sphere made of flat faces shows steps, and there are two ways out: calculate the tone at each corner and interpolate it across the face, as Henri Gouraud proposed in 1971, or interpolate the normal and calculate the tone at every pixel, as Bui Tuong Phong published in 1975. The second is what is used today. And nothing in this calculation knows whether another part stands in the way of the light: in the projector, the CPU casts no shadow on the board.

The separation between the light and the view organizes the next step: the scene and the light stay in the world, and the camera is only a way of looking at them.
