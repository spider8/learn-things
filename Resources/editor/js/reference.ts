/* The pieces the learner writes, each with its reference. Runs after kernel.ts and pieces.ts and
   before the harness, which swaps them for the learner's; each one's name is also what the
   learner's file exports. var, not const: Swift and the harness read __reference as a property of
   the global object. */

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
