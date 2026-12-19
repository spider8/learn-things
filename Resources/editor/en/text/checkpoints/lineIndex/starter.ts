class LineIndex {
  // Where each line starts, in characters from the start of the text.
  starts: number[] = [0];

  constructor(text: string) {}

  get count(): number {
    return 0;
  }

  start(row: number): number {
    return 0;
  }

  rowOf(offset: number): number {
    return 0;
  }

  insert(at: number, text: string): void {}

  delete(from: number, to: number): void {}
}
