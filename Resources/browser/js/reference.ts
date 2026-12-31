/* The pieces the learner writes, each with its reference. Runs after kernel.ts and pieces.ts and
   before the harness, which swaps them for the learner's; each one's name is also what the
   learner's file exports. var, not const: Swift and the harness read __reference as a property of
   the global object. */

type TestPieces = {
  tokenize: typeof tokenize;
  buildTree: typeof buildTree;
  tokenizeCSS: typeof tokenizeCSS;
  parseStylesheet: typeof parseStylesheet;
  parseSelectors: typeof parseSelectors;
  matches: typeof matches;
  cascade: typeof cascade;
  computeStyle: typeof computeStyle;
  buildBoxes: typeof buildBoxes;
  layoutBlock: typeof layoutBlock;
  breakLines: typeof breakLines;
  layoutInline: typeof layoutInline;
  paint: typeof paint;
  hitTest: typeof hitTest;
  linkAt: typeof linkAt;
  parseURL: typeof parseURL;
  serializeURL: typeof serializeURL;
  History: typeof History;
};

var __reference: TestPieces = {
  tokenize, buildTree, tokenizeCSS, parseStylesheet, parseSelectors, matches, cascade, computeStyle,
  buildBoxes, layoutBlock, breakLines, layoutInline, paint, hitTest, linkAt, parseURL, serializeURL, History,
};
