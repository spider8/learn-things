/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de kernel.ts e
   pieces.ts e antes do harness, que as troca pelas do aluno; o nome de cada uma é também o que o
   arquivo do aluno exporta. var, e não const: o Swift e o harness leem __reference como
   propriedade do objeto global. */

type TestPieces = {
  openText: typeof openText;
  saveText: typeof saveText;
  LineBuffer: typeof LineBuffer;
  GapBuffer: typeof GapBuffer;
  PieceTable: typeof PieceTable;
  LineIndex: typeof LineIndex;
  keyName: typeof keyName;
  parseKeys: typeof parseKeys;
  cursorMotion: typeof cursorMotion;
  startInsert: typeof startInsert;
  insertKey: typeof insertKey;
  leaveInsert: typeof leaveInsert;
  screenColumn: typeof screenColumn;
  layoutScreen: typeof layoutScreen;
  charClass: typeof charClass;
  forwardWord: typeof forwardWord;
  backWord: typeof backWord;
  endWord: typeof endWord;
  backEndWord: typeof backEndWord;
  wordMotion: typeof wordMotion;
  findMotion: typeof findMotion;
  parseCommand: typeof parseCommand;
  operatorRange: typeof operatorRange;
  applyOperator: typeof applyOperator;
  put: typeof put;
  textObject: typeof textObject;
  History: typeof History;
  isChange: typeof isChange;
  dotKeys: typeof dotKeys;
};

var __reference: TestPieces = {
  openText, saveText, LineBuffer, GapBuffer, PieceTable, LineIndex, keyName, parseKeys, cursorMotion,
  startInsert, insertKey, leaveInsert, screenColumn, layoutScreen, charClass, forwardWord, backWord,
  endWord, backEndWord, wordMotion, findMotion, parseCommand, operatorRange, applyOperator, put,
  textObject, History, isChange, dotKeys,
};
