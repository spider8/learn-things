/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de kernel.ts e pieces.ts
   e antes do harness e da cena, que as trocam pelas do aluno; o nome de cada uma é também o que o
   arquivo do aluno exporta. var, e não const: o Swift e o harness leem __reference como
   propriedade do objeto global. */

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
