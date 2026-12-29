## Four paints

The lab of this step has four ways to paint the same box, and it is worth going through them in order.

The **wireframe** is what you already had: only the edges. The **silhouette** fills the visible faces with a single color, and the result disappoints: the three faces melt into a six-sided blob, and the volume is gone. The **three fixed tones** solve it with a draftsman's trick, a light top, one medium wall and one dark wall. It works as long as nothing moves. Turn the light and nothing happens, because the tones were chosen beforehand. The **computed light** is the paint that responds.

The difference between the third and the fourth is the difference between memorizing an answer and knowing how to do the calculation.

## How much light a face gets

Hold a sheet of paper near a lamp. Facing the lamp it looks bright. Tilt the sheet and it darkens, because the same beam of light spreads over a larger area. Edge-on, the light only grazes it and the sheet gets nothing.

What rules is the angle between two arrows: the normal of the face, from step 8, and the direction that goes from the face to the light. When the two coincide, full light. At a right angle, none. The calculation that is 1 in the first case and 0 in the second already exists: it is the dot product, as long as both arrows have length 1. Under that condition it is the **cosine** of the angle between them, the same cosine as in step 4.

```figure light-angle
The same beam on a face: straight on it is concentrated, tilted it spreads out, and the cosine says how much light arrives.
```

## Length 1

The normal that `faceNormal` returns does not have length 1: its size is the area of the face. The direction of the light also arrives with any length. Without taking care of that, a larger face would look brighter just for being larger, and the values would easily go past 1: `(0, 0, 40)` and `(0, 8.66, 5)` are the same directions as in the example above and give 200.

**Normalizing** means dividing each component by the length of the arrow. The direction stays the same and the length becomes 1:

```figure unit-length
An arrow and its version of length 1, with the tip on the circle of radius 1.
```

The third case, `[0, 0, 0]`, deserves attention. An arrow of length zero points nowhere, and dividing by zero would give `NaN`, which contaminates every calculation it enters. The piece returns the arrow as it came, and the face gets only the ambient light. A box of height zero has walls like that.

## The ambient share

A face turned away from the light gives a negative cosine. Using that number would darken the face beyond black, which does not exist. Cut it at zero with `Math.max(0, cosine)`.

Even so, zero is too dark. In a real room the light hits the walls and comes back from every side, and no object goes completely black on its shadow side. Simulating that is expensive. The shortcut is a fixed share that every face gets, the **ambient light**, and the remainder is left for the direct light:

```ts
const tone = ambient + (1 - ambient) * Math.max(0, cosine);
```

With ambient 0.2, a facing face gets 0.2 + 0.8 × 1 = 1, a face at 60° gets 0.2 + 0.8 × 0.5 = 0.6, and one turned away gets 0.2. The tone never leaves the range between the ambient share and 1. Take the control to 1 in the lab and every face looks the same: the silhouette again. Take it to 0 and the shadow goes black.

The tone multiplies each channel of the color of the part: `(126, 151, 242)` with tone 0.6 becomes `(76, 91, 145)`. The lab then brightens the result by 15%, only to keep the drawing from looking dull. It is an adjustment of appearance, the same for every face, and not part of the light calculation.

## Turning the light, turning the view

The last two controls ask different questions.

Turning the light with the view still changes the tones. The faces you see are the same, and the brightest tone passes from one wall to the other as the light goes around. The top does not change, because the light turns around it without rising or falling.

Turning the view with the light still changes no tone at all. Each face carries its own, and what changes is which faces show: a bright wall leaves the scene and a dark one enters. This reveals something about the calculation. The normal and the direction of the light go into it, and both are in the world. The eye does not appear. This model, in which the tone does not depend on where you look from, is **diffuse** lighting, the kind matte surfaces such as paper and plaster show. The shine of polished metal depends on the eye, and it stays outside this course.

The same separation organizes the next step: the scene and the light stay in the world, and the camera is only a way of looking at them.
