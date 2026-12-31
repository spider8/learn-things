# Projection course gotchas

What cost time in the "3D Projection" course (an engine that turns 3D points into SVG drawings) and
the rule that keeps it from happening again. Read the root `gotchas.md` too, which applies to every
course. The spec is `docs/3d-projection.md`.

## The math

- **The drawn board is left-handed, and the globe is right-handed.** X goes down to the right, Y
  goes down to the left and Z goes up: with v pointing down, that triple is left-handed. Geographic
  coordinates (Greenwich, east, north) are right-handed. No `cameraBasis` gives both the course's
  isometric view and the vectors of the globe lesson. The first version hid this by silently swapping
  x with y in the basis, only for the board, and the text called the world "right-handed". Today the
  learner's `cameraBasis` is the board's, and the swap of the first two components happens in a
  single place, with a name: `globeView` in `globe.ts`. When you touch any camera math, run
  `isometricCameraReproducesTheIsometricDrawing` and `theInitialViewHasTheVectorsOfTheLesson`: the
  two conventions have to keep holding together.
- **30° is not the camera's elevation.** 30° is the angle of the floor axes in the drawing. The
  camera that produces the drawing is at asin(1/√3) ≈ 35.264°, at 45° of orbit, and the result is
  scaled up by √1.5. The three constants live in `draw.ts` (`ISO_*`) and in `LabScene`
  (`isoElevation`); the text of the readings cites the same numbers.
- **The camera basis comes from sines and cosines, not from a cross product with the world's "up".**
  With the cross product, looking straight down gives the null vector and the top view disappears.
  That is why the elevation goes up to 90° with no special case.
- **The painting order is per piece, with towers and levels.** Sorting all the boxes by their center
  fails in a visible way: the low contacts next to the CPU were covered by its wall. The rule is the
  floor first, then each tower from the farthest to the nearest, from bottom to top
  (`paintSequence`). What sits on top of a piece (traces, contacts, holes) is a flat drawing painted
  along with it, not a box. A new piece on the board needs the right tower and level, or has to be a
  flat drawing.
- **`cos 90°` is not zero.** It gives 6 × 10⁻¹⁷, sometimes negative. A place on the rim of the globe
  flickered. Every comparison of `cosc` goes through `horizon` first.
- **Division by zero in the globe transition.** The antipode has a deadline `1 + cosc = 0`, and a
  flat point right at the center has no direction to the rim. `transition` handles both before
  dividing; there is a test for each.

## The scene

- **Only the path being taught goes through the learner's pieces.** Arrowheads, grid, thumbnails and
  labels use `V` (the app's math in `draw.ts`). When the decoration called the pieces, a wrong
  `subtract` bent the arrows and the learner did not know where to look.
- **The guided scene and the free lab scene are separate.** `PocketLab.guided` and `PocketLab.free`.
  With a single scene, advancing along the path undid the board the learner had left in the projector.
- **Inside `lab.change { scene in … }`, read `scene`, and not `step`, `stage` or `lab`.** `change`
  passed the scene itself to the closure, and reading the lab there was a double access to the same
  value: Swift aborted, and a click on stages 1 to 3 or a pinch closed the app. Today the closure gets
  a copy, written back at the end (test: `readingTheLabInsideAChangeDoesNotCrash`), and what you read
  from the lab in there is the previous scene.
- **Entering a stage turns on what the earlier ones built** (`LabScene.enter`): from 9 onwards the
  back faces disappear, from 10 onwards the painting is the lit one. Without this, whoever jumps
  straight to the camera sees a wireframe box and does not understand the stage.
- **The `step:` of the `Slider` draws one tick per step.** With 360 steps (the orbit, from −180° to
  180°) the ticks become a second track under the control. The value is rounded in the `Binding`, and
  the `Slider` gets no `step:`.
- **The comparison with the reference outlines only what differs.** Overlaying the whole reference
  frame covered the board in dashes, even with everything right. `Drawing.shapes(missingFrom:)` gives
  the shapes the reference draws and the learner does not.
- **What comes from JavaScript is validated before becoming a shape.** `Drawing.isValid` rejects the
  whole frame. Do not try to repair an invalid shape in Swift: the message on screen is what takes
  the learner to the piece.
- **A `CourseModel` opened at a checkpoint with `-test` runs the tests in the background**, and the
  `CheckpointSession` holds the course with `unowned`. In a test, a model that goes out of scope
  before the run finishes brings down the whole process ("unowned reference … already destroyed"),
  and the error shows up in another test. Open at `welcome` and change the route afterwards.

- **Every scene comparison goes through `settled`.** In the isometric view the three visible faces
  tie in depth, and `(degrees / 360) * 2 * Math.PI` differs from the reference in the last digit: the
  painting order changed and a correct piece was blamed at stage 11.
  `anotherOrderOfTheSameMathDrawsTheSame` covers the equivalent forms, and
  `wrongMathStillDrawsSomethingElse`, the wrong ones. New math that compares numbers goes in rounded.
- **Whoever throws in the drawing may not be the guilty piece.** A piece returns `undefined` and the
  next one throws when reading it. The engine draws again, checking what each piece returns, and
  names the first that returned something unusable.
- **"Laboratory" does not say where.** The text cites stage N of the guided path or the Pocket
  Projector, and the reading's shortcut (`practice(for:)`) opens the same screen. The globe is an
  extra of stage 10.

## The content

- **`tests.ts` is generated.** The source of the tests of the thirteen checkpoints, in both
  languages, is `tools/projection/cases.mjs`; `node tools/projection/tests.mjs` writes the 26 files
  and `--check` reports whichever was edited by hand. The expected values are worked out by hand, not
  the reference's output.
- **The checkpoint screen only draws a figure on a step that has a snapshot.** `TestPanel` looks for
  the last step with `snap`; a test made only of `t.expect` has none, and the isometric drawing
  existed in the code and never appeared. The generator wraps the `projectIso` steps in
  `pictured(t, point, value)`, which stores the snapshot in the current step. A new drawing for
  another checkpoint needs the same, and has to be seen on screen.
- **A wrong answer that passes is a missing test.** "The point on the plane is thrown away" (`>`
  instead of `>=`) passed everything until there was a case of a segment lying on the near plane.
  When you add a piece, write the mistakes into `WrongAnswers.json` before calling the tests done and
  run `node tools/projection/wrong.mjs`.
- **The shade that appears is not the `shade` value.** In computed lighting, `solid.ts` multiplies the
  result by 1.15 before painting. The number in the panel is that of `shade`; the color on screen is
  15% lighter. A text that cites the final color has to say so.
- **One term per thing:** the top face is "tampo" and "top", the bottom one is "base" in both
  languages; 90° is "ângulo reto" and "right angle"; u and v are the screen numbers and only apply
  from stage 5 onwards.
- **The clipped polygon can repeat a corner.** With a corner on the plane and its neighbor behind, the
  reference keeps the corner and also the intersection, which falls on the same spot. It does not show
  in the drawing; do not write a test that requires or forbids the repetition.
- **The guess cards (`guide.json`) have the same answer in both languages**, and the parity test
  checks it. Do not change the order of the options in only one language.
- **To look at the scenes without opening the app:** `node tools/projection/render.mjs <folder>`
  writes an SVG and a `.txt` with each scene's math. `sips` converts to PNG, but does not draw
  `paint-order`: that is why the text comes out as two elements, the outline and the letter.
- **A text only cites what the learner has already seen.** "Studied version", "local variant" and
  "dotted-map" were names from the study that gave rise to the globe comparison, and they appeared in
  the drawing and in the guess. The name says what the thing does: "a single deadline" and "a deadline
  for each point". The origin stays in the spec.
- **Red in the drawing is an error in plain sight, not an option turned off.** Stage 12 painted the
  triangle red with clipping off even with every corner in front of the plane.
- **A label does not sit on top of the edge it names, and text uses a darker shade than the stroke.**
  The color that works for a line does not give 4.5:1 as lettering on light paper. After touching a
  scene, draw them all with `render.mjs`, in both languages and both appearances: a label that fits in
  English may hit an edge in Portuguese.
- **A piece's name line also takes up space.** At stage 13 it struck through the number 4, and only
  the app screenshot showed it: `render.mjs` did not draw the initial orbit with vertices turned on.
- **Before drawing a view, check which coordinate it shows.** The text said "from the side", but the
  proportion is about x, which can only be seen from above.
- **The figures in the readings do not run the learner's pieces.** Their math is in `FigureMath.swift`,
  and `FigureMathTests` compares each one with the reference piece. A new figure goes into both.
- **The course's purple is almost `TokenPalette.keyword`.** In a figure that uses `figureAccent`, the
  second color is `TokenPalette.op`: with the keyword purple, P and the vertical leg looked like the
  same thing.
- **A figure with two frames is up to 424 pt.** Above that it scrolls sideways in the minimum window.
- **The initial scene must not answer the guess.** Stage 5 showed P in the right place, 7 started with
  the height at 0 and 10 with the 35.3° elevation written in the thumbnail and in the control. Today
  `PocketLab.hideAnswer` opens those three in another state, and `answer` shows the answer in the
  drawing as soon as the learner guesses. A new stage goes through `lab.go(to:)`, not through
  `guided.enter`, which hides nothing.
- **A number on the drawing reserves its place.** `taken`, in `solid.ts`, stores the highlights and
  badges already written, and each vertex number looks for a free gap or disappears. Without this "7"
  next to "0.35" read as 70.35. A new text in the scene goes into `taken` before `drawVertices`.
- **A test that the input does not change checks the input before anything else.** With the result
  checked first, a wrong calculation failed the test without the point's value appearing.
- **The stage title and the guess ask the same question.** The title is the `concept` in
  `checkpoint.json` and the guess lives in `guide.json`: when you change one, reread the other, in
  both languages.
- **A test's setup appears as a step.** `tests.mjs` writes a `t.do` for each setup line in
  `cases.mjs`. Without it the learner read `flat.slice(4)` without knowing what `flat` was.
- **A number after a sign goes through `sketch.after`,** which puts a negative in parentheses. And a
  control's number uses `AppLanguage.number`: `formatted()` writes the minus as a hyphen, different
  from the one in the math.
- **A comment in `pieces.ts` is at most 78 columns, not counting the `en: `.** The solution sheet
  wraps anything longer, and the remainder ends up without the `//`.
- **The screenshots of stages 5, 7 and 10 with `-test starter` are taken before the guess,** with the
  scene that hides the answer. The README caption has to describe that scene, or the screenshot is
  taken after guessing.
- **A straight view is the worst case for a silhouette.** With the orbit at 0° or 90°, corners on the
  same vertical arrive with x 1e−15 apart from each other, sorting by x shuffles them and the outline
  lost a corner. The painter's figure stopped marking an error of 132 units. `FigureMath.hull` rounds
  before sorting, and the test rotates in 15-degree steps.
- **What a figure predicts is checked by another route.** The painter predicts where the painting goes
  wrong from the silhouettes alone, and the test measures depth point by point. It was that comparison
  that found the lost corner.
- **How much the camera's right vector rises is not how much the horizon tilts.** The former is
  asin(sen a · sen e), and what you see on screen is atan(sen a · tan e): 24.1° and 26.6° in the
  isometric view.
- **A section bookmark is stored by the position of the `##`.** New text in an existing reading goes
  inside its sections; a `##` in the middle moves the learner's bookmark to another subject.
- **`onDrag: condition ? nil : function` inside a scene breaks the compiler's diagnostics.** It only
  says "failed to produce diagnostic". Move the choice into a `let` with the type written out.
- **A box can be cut by the near plane without any of its edges passing there.** If it is larger than
  the aperture, what cuts the edges are the four sides. `Frustum.crosses` looks at depth and width,
  not at the edges.
- **A `WeightMatrix` with three columns does not fit in 388 pt at the normal font size.** It tries
  three sizes with `ViewThatFits`; a wider table needs its own grid, like `matrix-chain`'s.
- **A perspective up to `far` = 1000 does not fit to scale.** With f = 200 the frustum is 3200 wide at
  the back, and a point near the eye ends up a few points from the axis. The figures stop the scene at
  depth 400.
- **On the board, the camera's `up` is "alto" in Portuguese.** "Cima" is a direction on screen or the
  top view.
- **The eye in a camera test needs all three coordinates different from zero.** With the eye at
  `(0, 10, 0)`, only the forward vector sees it: whoever forgot to subtract it in the right and up
  vectors passed everything. The same goes for angles that are only positive and numbers that are only
  integers: each stage now has a case with a fraction, one with a negative and one beyond a full turn.
- **A test route must not go in a straight line.** With the segments aligned, skipping the first gives
  the same point.
- **Looking straight down, the horizon has no angle.** The `atan2` of two rounding errors gives any
  value: the line came out at 45° with "level horizon" written below. The drawing and the label call
  the same `horizonSlope`, which returns zero there.
- **"Does not change what it receives" also needs to check the answer.** The starter code changes
  nothing and passed the test without a line being written. The test first asks for the right value
  and then the lists; `CheckpointTests` no longer accepts any test that the starter code passes.
- **Keep the first answer and call again.** Whoever always returns the same list, rewritten, gets each
  call right on its own and ruins the previous one. It only shows with both in hand.
