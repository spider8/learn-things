/* The pieces the learner writes, each with its reference. Runs after kernel.ts and pieces.ts and
   before the harness and the scene, which swap them for the learner's; each one's name is also what
   the learner's file exports. var, not const: Swift and the harness read __reference as a property
   of the global object. */

type TestPieces = {
  toPanel: typeof toPanel;
  toDrawing: typeof toDrawing;
  subtract: typeof subtract;
  lengthOf: typeof lengthOf;
  lerp: typeof lerp;
  lerpPoint: typeof lerpPoint;
  radians: typeof radians;
  direction: typeof direction;
  projectIso: typeof projectIso;
  isoToScreen: typeof isoToScreen;
  square: typeof square;
  ringEdges: typeof ringEdges;
  box: typeof box;
  dot: typeof dot;
  cross: typeof cross;
  faceNormal: typeof faceNormal;
  isFacing: typeof isFacing;
  paintOrder: typeof paintOrder;
  normalize: typeof normalize;
  shade: typeof shade;
  cameraBasis: typeof cameraBasis;
  toCamera: typeof toCamera;
  sphere: typeof sphere;
  focalLength: typeof focalLength;
  projectOrtho: typeof projectOrtho;
  projectPerspective: typeof projectPerspective;
  clipSegment: typeof clipSegment;
  clipPolygon: typeof clipPolygon;
  pathLength: typeof pathLength;
  pointAt: typeof pointAt;
  signal: typeof signal;
};

var __reference: TestPieces = {
  toPanel, toDrawing, subtract, lengthOf, lerp, lerpPoint, radians, direction, projectIso, isoToScreen,
  square, ringEdges, box, dot, cross, faceNormal, isFacing, paintOrder, normalize, shade,
  cameraBasis, toCamera, sphere, focalLength, projectOrtho, projectPerspective,
  clipSegment, clipPolygon, pathLength, pointAt, signal,
};
