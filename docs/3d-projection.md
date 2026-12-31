# 3D projection

The `projection` course ("Projeção 3D" / "3D Projection"): the student writes, piece by piece in
TypeScript, a small engine that turns 3D points into SVG drawings. It starts with the drawing area
empty and a click that marks a point; it ends orbiting a board with a CPU and RAM while a signal
travels from one to the other.

It is a piece course, like Browser and Text editor: `ProjectionCore` (engine, no interface),
`ProjectionUI` (screens) and what they share with the others in `PieceCore`/`PieceUI`. What cost
time here is in `docs/gotchas/projection.md`.

## How each step teaches

Every step follows the same order, and the text and the screen respect it:

1. a problem you can see in the drawing;
2. a bet, before touching any control (the **Your guess** card);
3. the controls, to check;
4. the math with the numbers the student chose (the math panel);
5. only then the name of the technique and the request for the function.

Nothing appears on screen before it has been built or presented in an earlier step. The matrix is
only named at step 5, after each of the six weights has been explained as an arrow.

## The sequence

Thirteen checkpoints in five parts. There is a single scene and it keeps being completed: the point
of step 1 is the A of step 2, the box of step 7 is the one that gets light in 9 and a camera in 10.
The chosen height follows the box. If it is still flat, steps 8 to 10 use a height of 70 units so the
walls are visible.

| # | id | Part | What the student writes | The proof on screen |
|---|---|---|---|---|
| 1 | `plane` | A point on the screen | `toPanel`, `toDrawing` | the round-trip ring lands on P at any window size |
| 2 | `line` | | `subtract`, `lengthOf` | the step sideways, the step down and the segment with its length |
| 3 | `motion` | | `lerp`, `lerpPoint` | P walks from A to B by the slider and by the clock, and comes back |
| 4 | `axes` | Tilting the plane | `radians`, `direction` | the three gaps between the axes mark 120° with the floor axes at 30° |
| 5 | `iso` | | `projectIso`, `isoToScreen` | (40, 40, 15) lands at (0; 25); the X and Y arrows cancel horizontally |
| 6 | `diamond` | | `square`, `ringEdges` | the diamond closes; swapping two indices crosses the outline |
| 7 | `box` | Seeing volume | `box` | with height 0 the lid falls on the base (labels 0/4…); going up, twelve edges |
| 8 | `visibility` | | `dot`, `cross`, `faceNormal`, `isFacing`, `paintOrder` | 9 edges remain; the inverted face disappears; the split bar stops covering the cube |
| 9 | `light` | | `normalize`, `shade` | turning the light changes the shades; turning the view changes none |
| 10 | `camera` | Camera and perspective | `cameraBasis`, `toCamera`, `sphere` | the camera at 45° and 35.264° lands on the dashed outline of the isometric |
| 11 | `perspective` | | `focalLength`, `projectOrtho`, `projectPerspective` | the box twice as far gets half the size |
| 12 | `clip` | | `clipSegment`, `clipPolygon` | the edge ends at the near plane and the face gains a corner |
| 13 | `signal` | The board | `pathLength`, `pointAt`, `signal` | the RAM lights up at 4.28 s with any camera |

Step 10 offers, in a button, the extra **From map to globe**: four stages that reapply pieces 3, 4,
8 and 10 and do not count as a checkpoint. It keeps the board scene underneath: on return, the camera,
the instant and the student's code are as they left them.

## Math conventions

- **Drawing.** viewBox of 640 × 400 (`VIEW`). `u` grows to the right, `v` grows downward.
- **Panel.** `toPanel` fits the whole drawing without distortion: the scale is the smaller of the
  ratios between panel and drawing, and the spare room becomes two equal margins. `toDrawing` undoes
  it in reverse order.
- **World.** As drawn in part 2: X goes down to the right, Y goes down to the left, Z goes up. This
  trio is **left-handed**. It is not a defect to fix: it is the consequence of v growing downward and
  of X being on the right in the drawing.
- **Isometric.** `u = (x - y) * Math.sqrt(3) / 2`, `v = (x + y) / 2 - z`. Per unit, X adds
  (√3/2, ½), Y adds (−√3/2, ½) and Z adds (0, −1). `isoToScreen` subtracts the center, projects,
  scales and only then adds the screen origin.
- **30° and 35.264°.** 30° is the angle of the floor axes in the drawing. The camera that produces
  this drawing is at 45° of orbit and asin(1/√3) ≈ 35.264° of elevation, and the drawing is also
  scaled by √1.5 ≈ 1.2247 (`ISO_AZIMUTH`, `ISO_ELEVATION`, `ISO_STRETCH` in `draw.ts`).
- **Camera.** `cameraBasis(azimuth, elevation)` in degrees. Azimuth turns around Z from the Y axis,
  toward X; elevation rises from the floor, from 0° to 90°. `right = [cos a, −sin a, 0]`,
  `up = [−sin a·sin e, −cos a·sin e, cos e]`,
  `forward = [−sin a·cos e, −cos a·cos e, −sin e]`. All three come straight from sines and cosines,
  with no cross product with a fixed "up": looking from above (90°) is not a special case.
  Eye = target − forward × distance + right × lateral offset.
- **Camera space.** `toCamera` returns `[x, y, depth]`: x to the right, y up, depth positive
  forward.
- **Projections.** Orthographic: `u = cx + scale * x`, `v = cy - scale * y`. Perspective:
  `f = (viewportHeight / 2) / Math.tan(fovY / 2)` with `fovY` in radians, `u = cx + f * x / d`,
  `v = cy - f * y / d`. The `−` in `v` is where the camera's y (up) meets the screen's v (down).
- **Near plane.** Depth 10 in the scene. Segments and polygons are clipped in camera space, before
  the division. Before step 12, anything with a corner behind the plane is not drawn.
- **Visibility.** The normal of a face is `(B − A) × (C − A)`; the face shows when
  `dot(normal, toEye) > 1e-9`. Seen from outside, every face of the box lists its corners in the
  same turning direction.
- **Paint order.** `paintOrder(depths)` goes from the farthest to the nearest, with a stable tie.
  Supported scenes: convex boxes that do not intersect, towers with declared levels (the floor first,
  then each tower from bottom to top) and a camera above the floor. The counterexample of step 8, a
  long bar with a cube in front of one end, shows where ordering by the center fails and how splitting
  the piece fixes it.
- **Light.** Directional plus ambient: `ambient + (1 − ambient) * max(0, dot(n̂, l̂))`, with both
  vectors normalized first. The light turns around the scene at a fixed elevation of 50°.
- **Signal.** A route of 137 units at 32 per second: arrival at 4.28125 s, round trip in 8.5625 s.
  `signal(route, speed, seconds)` depends only on the simulation time.
- **Tolerance.** The tests compare with `TOLERANCE = 1e-6` (`near` in `testkit.ts`).

### The globe and the change of hand

The geographic coordinates (Greenwich, east, north) form a right-handed trio, and
`sphere(λ, φ) = [cos φ cos λ, cos φ sin λ, sin φ]` uses them that way. The board is left-handed. No
camera function gives at once the course's isometric and the vectors of the globe lesson
(right = (0, 1, 0), up = (0, 0, 1), toViewer = (1, 0, 0)). The bridge is to swap the first two
components: `globeView` calls the student's `cameraBasis(λ₀, φ₀)` and swaps x with y. With that,
`toViewer` is `sphere(λ₀, φ₀)` itself.

- Screen: `u = cx + R * dot(p, right)`, `v = cy − R * dot(p, up)`.
- Visibility: `cosc = dot(p, toViewer)`, equal to
  `sin φ₀ sin φ + cos φ₀ cos φ cos Δλ`. It shows when `cosc ≥ 0`, after `horizon` cleans the number:
  clamped between −1 and 1, and a residue smaller than 1e-9 becomes zero.
- A = (30° E, 0°) and B = (150° E, 0°) land on the same pixel, (cx + 50, cy) with R = 100; the cosc
  of one is +√3/2 and of the other, −√3/2.
- Transition (`transition`): t = 0 is the map, t = 1 is the globe, with the camera still. In front,
  `lerp(map, globe, t)`. Behind, two rules side by side: "Single deadline" drops the point when
  t ≥ 0.01; "A deadline per point" gives each point the deadline `1 + cosc`, takes it to the rim
  (distance R from the center, in the direction of the flat position) at the fraction `t / deadline`
  and drops it when `t ≥ deadline`. The antipode has a zero deadline and never enters the division; a
  flat point right at the center uses the +u direction.

### References and choices of the demo

The experiments of `svg-do-zero.html` inspired the step-by-step construction and the live math. The
board, the light and the clock come from the study of `motor-interativo.html`. As in
`estudo-dilum.md`, the measurements and colors here are choices of the demo.

The loop of the land points of [DottedMap.tsx at the studied commit](https://github.com/spider8/dotted-map/blob/f3683d97cd82f973dc9c0065de608a1ea6d3aced/src/DottedMap.tsx#L269-L345)
paints circles on the 2D Canvas. The `fix/smooth-transition` variant at `2177cb0` and the demo
`construindo-o-globo-v2.html` motivated the path to the rim. The course compares only the rules of
the back hemisphere. It keeps the front interpolation over the whole interval, including at the
extremes where the component takes shortcuts. It uses a synthetic cloud and shares the camera basis
between the two views. The map has 48 units per radian and the radius is limited to 130 in the
comparison so it fits in each half. The on-screen drawing and the SVG get the same geometry. None of
these external materials needs to be installed.

## Piece contracts

The source of truth is `Resources/projection/js/pieces.ts`, cut by `Checkpoint N` markers. Points are
ordinary lists (`number[]`); the types are in `kernel.ts`.

| Piece | Input → output |
|---|---|
| `toPanel(p, view, panel)`, `toDrawing(q, view, panel)` | point and two sizes `{width, height}` → point |
| `subtract(b, a)`, `lengthOf(v)` | lists of any size → list; list → number |
| `lerp(a, b, t)`, `lerpPoint(p, q, t)` | numbers → number; lists → list |
| `radians(degrees)`, `direction(degrees)` | number → number; number → `[cos, sin]` |
| `projectIso(point)`, `isoToScreen(point, center, scale, origin)` | `[x, y, z]` → `[u, v]` |
| `square(side)`, `ringEdges(n)` | → four corners on the floor; → `[[0, 1], …, [n − 1, 0]]` |
| `box(width, depth, height)` | → `{vertices, faces}`: 8 corners (base 0 to 3, lid 4 to 7) and 6 faces by indices |
| `dot`, `cross`, `faceNormal(a, b, c)`, `isFacing(normal, toEye)`, `paintOrder(depths)` | → number, vector, vector, boolean, indices |
| `normalize(v)`, `shade(normal, toLight, ambient)` | → vector of length 1 (the null one stays null); → brightness from `ambient` to 1 |
| `cameraBasis(azimuth, elevation)`, `toCamera(point, eye, basis)`, `sphere(λ, φ)` | → `{right, up, forward}`; → `[x, y, depth]`; radians → unit vector |
| `focalLength(height, fovY)`, `projectOrtho(p, scale, center)`, `projectPerspective(p, f, center)` | → number; camera point → `[u, v]` |
| `clipSegment(a, b, near)`, `clipPolygon(points, near)` | → two ends or `null`; → the corners that remain |
| `pathLength(route)`, `pointAt(route, distance)`, `signal(route, speed, seconds)` | → number; → point; → `{position, lit}` |

Each checkpoint declares, in `checkpoint.json`, what already exists, what the student implements
(with the signature), the inputs and outputs and the change on screen that proves the result. The
later pieces use the earlier ones: `isoToScreen` calls `projectIso` and `subtract`, `box` calls
`square` and `ringEdges`, the clipping calls `lerp`, the signal calls `lerpPoint` and `lengthOf`.

## From the student's code to the screen

- The student's TypeScript runs in JavaScriptCore, without type checking (`sucrase` only strips the
  annotations), on the serial queue of `PieceRunner` and with the `Watchdog` time limit.
- `ProjectionEngine` loads `kernel`, `pieces`, `reference`, `testkit` and on top the scene: `draw`,
  `flat`, `solid`, `globe`, `scene`. The student's pieces take the place of the reference ones, only
  the functions the checkpoint declares.
- Swift sends a `LabScene` (numbers and switches) and receives a `Drawing`: explicit shapes (`line`,
  `area`, `dot`, `text`), the paper color and the math (`trace`). No student code runs in the
  interface context, and there is no DOM anywhere.
- A frame only reaches the screen and the SVG after `Drawing.isValid`: finite coordinates within a
  limit, the right point count for each shape, plain texts. A `NaN` becomes `null` in the JSON and the
  whole frame is refused, with the message on screen.
- In the scene, only the path the step teaches goes through the student's pieces. The decoration
  (arrowheads, grid, labels, thumbnails) uses the app's math (`V` in `draw.ts`): a wrong piece spoils
  what it computes, and not the rest of the drawing.
- When a student piece is in use, the projector also draws the reference frame. The math panel shows
  the first line where the two diverge, and the math comes in the order of the point's path (Local,
  World, Camera, Projection, Screen, Panel): the section of the first difference points to the
  transformation that was wrong.
- In the isometric tests, the step that projects a point keeps the point and what the piece returned
  (`pictured` in `testkit.ts`). The checkpoint screen draws the three arrows, the expected place and
  the student's point, and says whether the first difference is in `u` or in `v` (`IsoPicture`).

## The Pocket Projector

Two screens over the same engine, with separate scenes saved in the progress. The Overview
(`projection/welcome`) is the one of the other piece courses and leads to both:

- **Guided path** (`projection/guide`): the current step, the bet card
  (`Resources/projection/<language>/guide.json`), the controls of that step and the buttons to read
  the explanation, write the piece and go on.
- **Pocket Projector** (`projection/pocket`): the whole board from the start, with the reference
  pieces. Each piece the student solves takes the place of the reference one (the last version that
  passed all tests), and the panel lets you swap one for the other.

In both: click a vertex or a face to follow the math; drag to orbit, Shift and drag to slide
sideways, pinch to zoom; arrows, `+` and `−`, `1` from above, `2` from the side, `3` isometric, `0`
restores; orthographic or perspective, field of view and distance; layers (grid, axes, vertices,
labels, normals, faces, outlines, light); clock with pause, speed, frame by frame and "reduce
motion"; dashed outline of what the reference draws and the student's pieces do not; export of the
frame as SVG, always in the light palette.

The clock advances by the time that passed, not by frame drawn. Changing the camera does not touch
the instant or the state of the signal.

## How to check

| What | How |
|---|---|
| Solutions pass, starter code fails some check | `node tools/projection/check.mjs` |
| Each plausible wrong answer is caught | `node tools/projection/wrong.mjs` (`Tests/ProjectionCoreTests/WrongAnswers.json`) |
| The `tests.ts` match the source | `node tools/projection/tests.mjs --check` (the source is `cases.mjs`) |
| Look at all scenes without opening the app | `node tools/projection/render.mjs <folder> [en\|pt] [dark]` writes an SVG and the math of each scene |
| All of the above and the rest | `swift test --filter ProjectionCoreTests` |

The Swift tests: `CheckpointTests` (solutions, starter code, wrong answers, in both languages),
`ContentParityTests` (same shape and no language leftovers, bet cards included), `EngineTests`
(isometric, box, camera, perspective, clipping, drawing validation, first divergence, signal, all
scenes), `GlobeTests` (projection and visibility separately, rim, pole, the formula written out,
transition) and `LabTests` (routes, saving, going to the globe and back, clock, whose each piece is).
The expected values are math done by hand or properties that hold for any camera; none comes from the
reference.

To open on a screen: `-route projection/guide -view 9` opens the path at step 9; `-view 10 -step 3`
opens stage 3 of the globe; `-route projection/pocket -test solution` opens the projector with the
solutions as the student's pieces; `-route projection/checkpoint:iso -test starter` runs the tests
of the starter code.

## Known limits

- The paint order is the painter's, per piece. Boxes that intersect, or a camera below the floor,
  come out in the wrong order; that is why the elevation goes from 0° to 90°.
- The signal is drawn on top of everything, like the labels: it stays visible even with the CPU in
  front of it.
- At step 9 the view turns by an app computation (the scene rotates around Z before the isometric):
  it is a preview of the camera, which the student only writes at step 10.
- There is no zoom by mouse scroll; there is the trackpad pinch, the control and the keys.
