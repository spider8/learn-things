/* The pieces the learner writes, each with its reference. Runs after kernel.ts, pieces.ts, sql.ts,
   query.ts, wal.ts, closer.ts, alter.ts, shm.ts, commands.ts and processes.ts, and before the
   harness, which swaps them for the learner's; each one's name is also what the learner's file
   exports. var, not const: Swift and the harness read __reference as a property of the global
   object. */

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
  Catalog: typeof Catalog;
  evaluate: typeof evaluate;
  Filter: typeof Filter;
  Project: typeof Project;
  Sort: typeof Sort;
  Limit: typeof Limit;
  NestedLoopJoin: typeof NestedLoopJoin;
  HashJoin: typeof HashJoin;
  GroupBy: typeof GroupBy;
  planAccess: typeof planAccess;
  planJoin: typeof planJoin;
  walChecksum: typeof walChecksum;
  walAppend: typeof walAppend;
  walOpen: typeof walOpen;
  walFind: typeof walFind;
  walCheckpoint: typeof walCheckpoint;
  beginRead: typeof beginRead;
  endRead: typeof endRead;
  beginWrite: typeof beginWrite;
  endWrite: typeof endWrite;
  checkpointLimit: typeof checkpointLimit;
  typeAffinity: typeof typeAffinity;
  applyAffinity: typeof applyAffinity;
  compareAffinity: typeof compareAffinity;
  storeValue: typeof storeValue;
  renameTable: typeof renameTable;
  renameColumn: typeof renameColumn;
  addColumn: typeof addColumn;
  dropColumn: typeof dropColumn;
  shmAppend: typeof shmAppend;
  shmFind: typeof shmFind;
  shmWriteHeader: typeof shmWriteHeader;
  shmReadHeader: typeof shmReadHeader;
  shmBeginRead: typeof shmBeginRead;
};

var __reference: TestPieces = {
  varintLength, putVarint, getVarint, encodeRecord, decodeRecord, Page, Pager, Cursor,
  insertRow, deleteRow, compareKeys, indexInsert, IndexCursor,
  Catalog, evaluate, Filter, Project, Sort, Limit, NestedLoopJoin, HashJoin, GroupBy, planAccess, planJoin,
  walChecksum, walAppend, walOpen, walFind, walCheckpoint, beginRead, endRead, beginWrite, endWrite, checkpointLimit,
  typeAffinity, applyAffinity, compareAffinity, storeValue,
  renameTable, renameColumn, addColumn, dropColumn,
  shmAppend, shmFind, shmWriteHeader, shmReadHeader, shmBeginRead,
};
