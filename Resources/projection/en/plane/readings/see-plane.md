## A blank sheet

The course ends with a computer board seen from any angle, with a signal running between the CPU and the RAM. All of that will be made of points, and every point will end up in the same place: a flat drawing area. That is why the first step has nothing 3D in it. It starts with the area empty and a single question: how do you say where a point is?

The answer is two numbers. Pick a corner to be the start of everything, the **origin**, and say how far to go from it in two directions. With the grid on in step 1 of the guided path, each line sits 40 units from its neighbor, and you can count: a point three lines to the right and two down is `(120, 80)`.

## The origin and the two directions

On screen, the origin is the top left corner. The first number, x, grows to the right. The second, y, grows **downward**. Anyone coming from school graphs finds this odd, because there y goes up. Screens inherited the direction of writing: the first line of a text sits at the top and the following ones come below it.

This choice will follow the whole course. When the height of the world shows up, in part 2, going up in the world will mean making the second screen number smaller, and there will be a minus sign in each projection as a reminder.

## The units of the drawing

The window of the app changes size. If points were stored in panel pixels, a drawing made in a small window would be squeezed into a corner of a large one. The way out is to draw on an area of fixed size and only then fit it into the panel. In SVG that area is called the `viewBox`:

```svg
<svg viewBox="0 0 640 400">
  <circle cx="320" cy="200" r="6" />
</svg>
```

The circle is at the center, at `(320, 200)`, whatever the size of the panel. In this course the drawing is always 640 by 400 units, and the constant `VIEW` holds those two numbers.

SVG takes corners as numbers with decimals. Deciding which screen pixels fall inside each outline is up to the program that opens the file, and that job is called **rasterization**. Our engine stops right before it, and the reading **One number per pixel**, in the camera part, shows what happens next.

## From the drawing to the panel

Fitting the drawing into the panel takes one scale and two margins. The scale is how many panel units each drawing unit takes up. There is one candidate for the width and another for the height, and the **smaller** one wins: with the larger one, the drawing would spill out of the panel in the other direction.

A panel of 1000 × 400 gives the ratios 1000 / 640 = 1.5625 and 400 / 400 = 1. The winner is 1. The drawing takes 640 units of width and 360 are left over, which get split: 180 on each side. In height nothing is left.

```figure fit-viewbox
The 640 × 400 drawing inside a panel: the smaller of the two ratios is the scale, and what is left over becomes two equal margins. Change the size of the panel.
```

A point of the drawing goes to the margin plus the coordinate times the scale. The center `(320, 200)` lands on `(180 + 320, 0 + 200)`, which is `(500, 200)`: the center of the panel. On a tall panel, 320 × 600, the scale is 0.5, the leftover goes above and below, and `(100, 100)` lands on `(50, 250)`. Using a single scale in both directions is what keeps a circle from turning into an ellipse.

## From the panel to the drawing

A click arrives in panel units. To find out which point of the drawing it hit, undo the two steps in reverse order: first remove the margin, then divide by the scale. On the 1000 × 400 panel, a click at `(500, 200)` becomes `((500 − 180) / 1, (200 − 0) / 1)`, back to `(320, 200)`.

The order matters. Dividing before removing the margin gives another number whenever the scale is not 1. And a click on the margin gives a coordinate outside the drawing: at `(90, 200)` the result is `(−90, 200)`. That is not an error, it is the right answer for a click that missed the drawing.

Going there and back has to land on the same point. Step 1 shows that check all the time: the ring around P is the point after going through `toPanel` and coming back through `toDrawing`.

## What comes next

The next twelve steps produce points in drawing units, and none of them thinks about the size of the window again. When you export a frame as SVG, at the end of the course, the file will carry the same 640 by 400 `viewBox` and the same numbers you see in the calculations.

With one point in place, the next question is what lies between two points.
