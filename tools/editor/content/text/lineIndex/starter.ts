class LineIndex {
  // en: Where each line starts, in characters from the start of the text.
  // pt: Onde cada linha começa, em caracteres desde o começo do texto.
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
