<h1 align="center">Build Your 3D Projection</h1>

<p align="center"><em>from one point on an empty panel to a circuit board you can orbit</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A course where you write, piece by piece in TypeScript, a small engine that turns 3D points into SVG drawings:<br>
the isometric view, a box and its visible faces, light, a camera, perspective, clipping, and a signal that crosses a board.<br>
Each step starts with something to see and a guess to make, and gives the technique its name only after the math.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
  <img src="https://img.shields.io/badge/output-SVG-FFB13B?logo=svg&logoColor=white" alt="SVG output">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![Pocket Projector: a board with a CPU and a RAM in the isometric view, the camera and light controls below it, and the math of the selected vertex in the inspector](../../screenshots/projection.png)

## What's inside

- **13 checkpoints in five parts, with 125 tests.** You write 31 functions in all, from `toPanel` to `signal`, inside the app. The pieces you haven't written yet are the reference ones, so every scene works from the first minute.
- **A guided path**, one scene per checkpoint: mark a point, tilt the axes, raise a box, turn a light, walk around with a camera. Each step has a guess to make before you touch the controls, and the math with the numbers you chose.
- **Pocket Projector:** the finished board, with a CPU, a RAM and the signal between them. Orbit it, click a vertex or a face to follow its numbers, swap pieces, and export the frame as SVG.
- **From map to globe:** four stages, opened from the camera step, that reuse your pieces on a sphere.
- **17 chapters** that explain the why with worked numbers, from *A point is two numbers* to *A signal that depends only on the clock*.
- **44 figures** in the chapters: turn a point and read its sines and cosines, get closer or narrow the field of view, cut a face at the near plane, fill a depth buffer pixel by pixel.
- **101 wrong answers:** plausible mistakes, each one caught by at least one test, in both languages.
- **English and Brazilian Portuguese:** statements, hints, tests, chapters and guess cards exist in both.

You need no linear algebra to start. The matrix gets its name in step 5, after each of its six weights has been an arrow on screen.

## The pieces

Later pieces use the earlier ones: `isoToScreen` calls `projectIso` and `subtract`, clipping calls `lerp`, and the signal calls `lerpPoint` and `lengthOf`. The scene is a single one that keeps growing, so each piece has something on screen that proves it:

| # | Piece | What you write | The proof on screen |
| --- | --- | --- | --- |
| 1 | `toPanel`, `toDrawing` | fit a 640 × 400 drawing in a panel of any size, and take a click back to the drawing | the ring of the round trip lands on P in a window of any size |
| 2 | `subtract`, `lengthOf` | the step from one point to another, and its length | the sideways step, the vertical one and the segment |
| 3 | `lerp`, `lerpPoint` | the position between two values at any instant | P goes from A to B with the slider and with the clock, and back |
| 4 | `radians`, `direction` | a step of length 1 at any angle | with the floor axes at 30°, the three gaps read 120° |
| 5 | `projectIso`, `isoToScreen` | a point of the world, with three numbers, to a point on screen | (40, 40, 15) lands on (0, 25): the sideways steps of X and Y cancel |
| 6 | `square`, `ringEdges` | the corners of a square on the floor, and the order that joins them | the diamond closes; swapping two indices crosses the outline |
| 7 | `box` | eight corners and six faces by indices | at height 0 the top falls on the base; raised, it has twelve edges |
| 8 | `dot`, `cross`, `faceNormal`, `isFacing`, `paintOrder` | which faces look at the eye, and the order to paint the parts | nine edges are left, and a bar split in four stops covering the cube |
| 9 | `normalize`, `shade` | the tone of a face from the angle of the light | turning the light changes the tones; turning the view changes none |
| 10 | `cameraBasis`, `toCamera`, `sphere` | who is looking, as three directions, and each point as that camera sees it | from 45° and 35.264° the box fits the dashed isometric outline |
| 11 | `focalLength`, `projectOrtho`, `projectPerspective` | camera space to the screen, with or without depth | the box twice as far away is half the size |
| 12 | `clipSegment`, `clipPolygon` | cut edges and faces at the near plane, before dividing | the edge ends on the plane, and the face gains a corner |
| 13 | `pathLength`, `pointAt`, `signal` | the position of the signal at any second, and the chip it lights | the RAM lights up at 4.28 s from any camera |

## Overview

The course opens on the map of your projector: the thirteen pieces in their five parts, each one marked as yours, started, or still the reference. Above the map, a card leads to the first chapter you haven't read or to the next piece; below it are the guided path, at the step where you stopped, the five parts, and the Pocket Projector. Picking a piece shows, in the inspector, what you write in it, its chapter, how many tests pass, and a button that opens its step in the guided path.

![Overview: the map of the thirteen pieces in five parts, the cards that start the course above it, and the selected piece in the inspector](../../screenshots/courses/projection/overview.png)

## The guided path

Every step goes in the same order: a problem you can see in the drawing, a guess, the controls to check it, the math with your own numbers, and only then the name of the technique and the function to write. **Write the piece** opens the checkpoint and **Read the explanation** its chapter.

![Step 5 of the guided path: the X arrow taking the point to P, the guess card waiting for an answer, and in the inspector the sum that takes the point to the screen](../../screenshots/courses/projection/path.png)

The height you give the box in step 7 follows it into the light of step 9 and the camera of step 10. Two miniatures in the corners of the camera step show the scene from above, with the eye and the direction it looks in, and from the side, with the elevation.

![Step 10: the shaded box seen by the camera, the miniatures from above and from the side, and the inspector with the eye, the three dot products and the directions of the camera](../../screenshots/courses/projection/camera.png)

In step 11, two equal boxes sit at different depths. In the orthographic projection both measure the same on screen, because depth doesn't enter the math. Switch to **Perspective** and the inspector shows the division that shrinks the far one.

![Step 11 in the orthographic projection: two boxes at depths 376.5 and 474.6 that measure the same 85.7 on screen](../../screenshots/courses/projection/perspective.png)

## Checkpoints

A checkpoint opens with its statement and the starter code in a TypeScript editor with suggestions after a dot. The statement says what already exists, the functions to write with their inputs and outputs, and what will change on screen. **Test** (⌘↩) runs every test; the one that fails shows the expected value and the actual one. In the isometric checkpoint the test is also a drawing: the arrows of the point, the place where the sum ends, where your piece put it, and whether the first difference is in `u` or in `v`.

![The isometric checkpoint with the starter code: the first test fails, and the picture shows the X arrow, the expected place and the point the piece returned](../../screenshots/courses/projection/checkpoint.png)

Each checkpoint has three hints, shown one at a time, and the solution sits behind a confirmation. The inspector switches between **Reading**, with the idea behind the piece and its rules in a few lines, and **Prompt**. When a test fails or the file doesn't compile, **Explain** asks the Mac's on-device model what went wrong. The cube in the toolbar opens the scene of that step.

![The clipping checkpoint with the solution: all 13 tests pass, from the segment that is all in front to clipping before the division](../../screenshots/courses/projection/clipping.png)

## Pocket Projector

The lab opens on the whole board. Drag to orbit, Shift-drag to slide sideways, pinch to zoom; the arrows, `+` and `−` do the same from the keyboard, and `1`, `2`, `3` and `0` go to the top, side and isometric views and reset. The controls choose between orthographic and perspective, the field of view, the distance, the painting (wireframe, one color, three tones or light) and the layers: grid, axes, vertices, labels, normals, faces, outlines and light.

Click a vertex and the inspector follows it from its own box to the panel, one transformation at a time: local, world, camera, projection, screen, panel. The signal has a clock with pause, speed and frame-by-frame steps. Moving the camera doesn't touch it, because the signal travels in the world: 137 units at 32 per second.

![Pocket Projector running on the student's pieces: every checkpoint solved, and the inspector says the drawing and the math are the same as the reference](../../screenshots/courses/projection/pocket-mine.png)

Each piece of yours that passes all its tests replaces the reference one, in the last version that passed, and the inspector switches any of them back to compare. When yours and the reference disagree, the inspector points at the first line of the math where they part, which names the transformation at fault, and an outline marks in the drawing what the reference draws and yours doesn't. A piece that returns an invalid coordinate stops the frame and shows a message instead of a broken drawing.

**Export SVG** saves the current frame as a file, always in the light palette.

### From map to globe

On a globe seen facing Greenwich, 30° east and 150° east on the equator land on the same pixel. The experience starts there and goes through four stages: longitude and latitude become a direction, the sphere goes to the screen with two dot products, the sign of a third one hides the far side, and the flat map closes into a globe. It asks for no new piece: it runs on `radians`, `direction`, `dot`, `sphere`, `cameraBasis` and `lerp`. The board waits underneath as you left it.

![Stage 3 of From map to globe: A and B on the same pixel, and the inspector with the cosine that tells them apart, 0.866 in front and −0.866 behind](../../screenshots/courses/projection/globe.png)

## Chapters

| Part | Chapters |
| --- | --- |
| 1. A point on screen | *A point is two numbers*, *From A to B*, *A point between two points* |
| 2. Tilting the plane | *Three axes on a flat screen*, *Adding three arrows*, *Points and the order that joins them* |
| 3. Seeing volume | *Eight corners, six faces*, *What faces the eye*, *One tone per face* |
| 4. Camera and perspective | *Turning a point*, *A camera is three directions*, *From map to globe*, *Dividing by the depth*, *What stays in front of the camera*, *One number per pixel*, *Four numbers and one division* |
| 5. The circuit board | *A signal that depends only on the clock* |

## What it leaves out

The engine paints whole parts from far to near, the painter's algorithm, so boxes that cross each other come out in the wrong order, and the camera stays above the floor. Step 8 shows a case where sorting by the center fails and how splitting the part fixes it. Larger engines keep the depth of every pixel instead. The chapter *One number per pixel* shows how, with a figure to fill, but this engine has no depth buffer, textures or cast shadows.

## How it's checked

The expected values in the tests are worked out by hand or are properties that hold for any camera; none comes from the output of the reference. `swift test` checks, in English and in Portuguese, that:

- every checkpoint's solution passes all its tests, and its starter code fails on an expectation, not on an exception or a timeout;
- each of the 101 wrong answers fails at least one test, among them a flipped Z, degrees used as radians, corners in the wrong order and dividing before clipping;
- the camera at 45° and 35.264° reproduces the isometric drawing, looking straight down works, and doubling the depth halves the size only in perspective;
- on the globe, the dot product matches the formula written out, and neither the antipode nor the center divides by zero;
- no invalid coordinate reaches the drawing or the SVG, and the signal depends only on the simulation time;
- the numbers in the figures come out of the reference pieces or of the formula worked out in the test;
- both languages have the same checkpoints, chapters and guess cards, with no Portuguese in the English text and no English in the Portuguese prose.

```bash
swift test --filter ProjectionCoreTests
```

The checkpoint tests also run in Node, against the solution and the starter code, and so do the wrong answers:

```bash
node tools/projection/check.mjs
```

```bash
node tools/projection/wrong.mjs
```

`render.mjs` draws every scene without opening the app, one SVG and one text file with the math for each:

```bash
node tools/projection/render.mjs build/projection en
```

## How it's built

- [`Resources/projection`](../../../Resources/projection): the statements, starter code, tests, chapters and guess cards in `en/` and `pt/`, and in `js/` the reference pieces and the scenes.
- [`Sources/ProjectionCore`](../../../Sources/ProjectionCore) runs the pieces and checks every frame before it reaches the screen; [`Sources/ProjectionUI`](../../../Sources/ProjectionUI) has the Overview, the guided path, the Pocket Projector and its inspector.
- [`Sources/PieceCore`](../../../Sources/PieceCore) and [`Sources/PieceUI`](../../../Sources/PieceUI) are shared with the TCP, Database, Editor and Browser courses: TypeScript stripped of its types and run in JavaScriptCore, with a time limit per test, and the checkpoint screen.
- [`tools/projection`](../../../tools/projection): the Node scripts above. The `tests.ts` files are generated from `cases.mjs`.
- [`docs/3d-projection.md`](../../3d-projection.md): the design notes, in Portuguese, with the math conventions and the contract of each piece.
