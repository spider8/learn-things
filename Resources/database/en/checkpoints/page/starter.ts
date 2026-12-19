// A b-tree page: the page header, then the cell pointers growing forward from it, then free
// space, then the cells, written from the end of the page backward. Everything lives in the
// bytes of `data`; getU16, putU16, getU32, putU32 and getVarint are ready.

var PageKind = { TABLE_INTERIOR: 5, TABLE_LEAF: 13, INDEX_INTERIOR: 2, INDEX_LEAF: 10 };

class Page {
  readonly number: number;
  readonly data: Uint8Array;
  // Where the page header starts: 100 on page 1, 0 on every other page.
  readonly start: number;

  constructor(number: number, data: Uint8Array) {
    this.number = number;
    this.data = data;
    this.start = 0; // TODO
  }

  // Turns the page into an empty page of this kind.
  init(kind: number): void {
    // TODO
  }

  get kind(): number {
    return 0; // TODO
  }

  get isLeaf(): boolean {
    return false; // TODO
  }

  get isTable(): boolean {
    return false; // TODO
  }

  // 8 bytes on a leaf, 12 on an interior page.
  get headerSize(): number {
    return 0; // TODO
  }

  get cellCount(): number {
    return 0; // TODO
  }

  // Interior pages only: the child to the right of every cell.
  get rightChild(): number {
    return 0; // TODO
  }

  set rightChild(page: number) {
    // TODO
  }

  // The bytes between the last pointer and the first cell.
  freeSpace(): number {
    return 0; // TODO
  }

  // The bytes of cell i, exactly as long as the cell.
  cell(i: number): Uint8Array {
    return new Uint8Array(0); // TODO
  }

  // Puts the cell at position i of the pointers. False, with nothing changed, if it does not fit.
  insertCell(i: number, cell: Uint8Array): boolean {
    return false; // TODO
  }

  // Takes out cell i and leaves the free space in one piece.
  removeCell(i: number): void {
    // TODO
  }

  // A copy of every cell, in order.
  cells(): Uint8Array[] {
    return []; // TODO
  }

  // Writes these cells again from the end of the page, keeping the kind and the right child.
  rewrite(cells: Uint8Array[]): void {
    // TODO
  }
}
