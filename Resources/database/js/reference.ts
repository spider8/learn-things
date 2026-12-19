/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de kernel.ts e
   pieces.ts e antes do harness, que as troca pelas do aluno; o nome de cada uma é também o que o
   arquivo do aluno exporta. var, e não const: o Swift e o harness leem __reference como
   propriedade do objeto global. */

type TestPieces = {
  varintLength: typeof varintLength;
  putVarint: typeof putVarint;
  getVarint: typeof getVarint;
  encodeRecord: typeof encodeRecord;
  decodeRecord: typeof decodeRecord;
  Page: typeof Page;
  Pager: typeof Pager;
  Cursor: typeof Cursor;
  insertRow: typeof insertRow;
  deleteRow: typeof deleteRow;
  compareKeys: typeof compareKeys;
  indexInsert: typeof indexInsert;
  IndexCursor: typeof IndexCursor;
};

var __reference: TestPieces = {
  varintLength, putVarint, getVarint, encodeRecord, decodeRecord, Page, Pager, Cursor,
  insertRow, deleteRow, compareKeys, indexInsert, IndexCursor,
};
