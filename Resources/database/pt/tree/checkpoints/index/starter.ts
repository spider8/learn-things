// Um índice é uma b-tree de chaves: os valores indexados seguidos do rowid. Vêm prontos:
// encodeRecord, decodeRecord, varintLength, putVarint, getVarint, getU32, putU32, PageKind,
// Page, o pager, e splitPoint, fits e fill, os ajudantes da divisão da tabela. O enunciado diz
// o que cada um faz.

// Negativo se a vem antes, 0 se são iguais até onde a mais curta vai, positivo se b vem antes.
function compareKeys(a: Value[], b: Value[]): number {
  return 0; // TODO
}

// Insere uma chave no índice cuja raiz é a página `root`.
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

  // Verdadeiro enquanto o cursor está numa entrada.
  get valid(): boolean {
    return false; // TODO
  }

  // Vai para a primeira entrada >= key. Verdadeiro se essa entrada for igual a key.
  seek(key: Value[]): boolean {
    return false; // TODO
  }

  // Vai para a primeira entrada. Falso se o índice estiver vazio.
  first(): boolean {
    return false; // TODO
  }

  // Vai para a próxima entrada na ordem das chaves. Falso quando não há.
  next(): boolean {
    return false; // TODO
  }

  // A chave da entrada atual.
  key(): Value[] {
    return []; // TODO
  }
}
