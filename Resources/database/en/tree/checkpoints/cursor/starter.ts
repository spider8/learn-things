// A cursor walks a table b-tree in rowid order. The pages come from pager.page(n), and each
// one is a Page from the page checkpoint; getU32, getVarint and decodeRecord are ready.
//
// Interior cell: the left child (4 bytes), then a key (varint): no rowid in that child is above it.
// Leaf cell: the payload size (varint), the rowid (varint), then the record.

class Cursor {
  readonly pager: Pager;
  readonly root: number;

  constructor(pager: Pager, root: number) {
    this.pager = pager;
    this.root = root;
  }

  // True while the cursor is on a row.
  get valid(): boolean {
    return false; // TODO
  }

  // Goes to the smallest rowid. False if the table is empty.
  first(): boolean {
    return false; // TODO
  }

  // Goes to the largest rowid. False if the table is empty.
  last(): boolean {
    return false; // TODO
  }

  // Goes to the first row whose rowid is >= target. True if that rowid is target.
  seek(target: number): boolean {
    return false; // TODO
  }

  // Goes to the next row in rowid order. False when there is none.
  next(): boolean {
    return false; // TODO
  }

  rowid(): number {
    return 0; // TODO
  }

  record(): Value[] {
    return []; // TODO
  }
}
