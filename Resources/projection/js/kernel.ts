/* What comes ready-made for the pieces of the projection course: the types and the drawing area.
   Runs before pieces.ts. Nothing here is a learner piece. */

/* A pair on screen and a triple in the world. They are plain lists: p[0], p[1], p[2]. */
type Vec2 = number[];
type Vec3 = number[];

type Size = { width: number; height: number };

/* The eight corners of a box and, for each face, the indices of its corners in edge order. */
type Box = { vertices: Vec3[]; faces: number[][] };

/* Where the camera points its right, its up and its forward, in world coordinates. */
type CameraBasis = { right: Vec3; up: Vec3; forward: Vec3 };

/* Where the signal is and which end of the route it reached last: 0 is the start, 1 is the end. */
type Signal = { position: Vec3; lit: number };

/* The course's drawing area: the SVG viewBox. */
const VIEW: Size = { width: 640, height: 400 };
