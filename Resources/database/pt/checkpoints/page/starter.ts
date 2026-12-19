// Uma página de b-tree: o cabeçalho da página, depois os ponteiros das células crescendo para a
// frente, depois o espaço livre, depois as células, escritas do fim da página para trás. Tudo
// mora nos bytes de `data`; getU16, putU16, getU32, putU32 e getVarint vêm prontos.

var PageKind = { TABLE_INTERIOR: 5, TABLE_LEAF: 13, INDEX_INTERIOR: 2, INDEX_LEAF: 10 };

class Page {
  readonly number: number;
  readonly data: Uint8Array;
  // Onde começa o cabeçalho da página: 100 na página 1, 0 em todas as outras.
  readonly start: number;

  constructor(number: number, data: Uint8Array) {
    this.number = number;
    this.data = data;
    this.start = 0; // TODO
  }

  // Transforma a página numa página vazia deste tipo.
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

  // 8 bytes numa folha, 12 numa página interna.
  get headerSize(): number {
    return 0; // TODO
  }

  get cellCount(): number {
    return 0; // TODO
  }

  // Só em páginas internas: o filho à direita de todas as células.
  get rightChild(): number {
    return 0; // TODO
  }

  set rightChild(page: number) {
    // TODO
  }

  // Os bytes entre o último ponteiro e a primeira célula.
  freeSpace(): number {
    return 0; // TODO
  }

  // Os bytes da célula i, exatamente do tamanho da célula.
  cell(i: number): Uint8Array {
    return new Uint8Array(0); // TODO
  }

  // Põe a célula na posição i dos ponteiros. Falso, sem mudar nada, se não couber.
  insertCell(i: number, cell: Uint8Array): boolean {
    return false; // TODO
  }

  // Tira a célula i e deixa o espaço livre num pedaço só.
  removeCell(i: number): void {
    // TODO
  }

  // Uma cópia de cada célula, em ordem.
  cells(): Uint8Array[] {
    return []; // TODO
  }

  // Escreve estas células de novo a partir do fim da página, mantendo o tipo e o filho da direita.
  rewrite(cells: Uint8Array[]): void {
    // TODO
  }
}
