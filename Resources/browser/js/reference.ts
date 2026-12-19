/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de kernel.ts e
   pieces.ts e antes do harness, que as troca pelas do aluno; o nome de cada uma é também o que o
   arquivo do aluno exporta. var, e não const: o Swift e o harness leem __reference como
   propriedade do objeto global. */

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
