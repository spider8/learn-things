// An index is a b-tree of keys: the indexed values followed by the rowid. Ready for you:
// encodeRecord, decodeRecord, varintLength, putVarint, getVarint, getU32, putU32, PageKind,
// Page, the pager, and splitPoint, fits and fill, the helpers of the table split. The statement
// says what each one does.

// Negative if a comes first, 0 if they are equal as far as the shorter one goes, positive if b comes first.
function compareKeys(a: Value[], b: Value[]): number {
  return 0; // TODO
}

// Inserts a key into the index whose root is page `root`.
function indexInsert(pager: Pager, root: number, key: Value[]): void {
  // TODO
}

class IndexCursor {
  readonly pager: Pager;
  readonly root: number;

  constructor(pager: Pager, root: number) {
    this.pager = pager;
    this.root = root;
  }

  // True while the cursor is on an entry.
  get valid(): boolean {
    return false; // TODO
  }

  // Goes to the first entry >= key. True if that entry equals key.
  seek(key: Value[]): boolean {
    return false; // TODO
  }

  // Goes to the first entry. False if the index is empty.
  first(): boolean {
    return false; // TODO
  }

  // Goes to the next entry in key order. False when there is none.
  next(): boolean {
    return false; // TODO
  }

  // The key of the current entry.
  key(): Value[] {
    return []; // TODO
  }
}
