// Um cursor percorre a b-tree de uma tabela na ordem do rowid. As páginas vêm de pager.page(n),
// e cada uma é uma Page do checkpoint da página; getU32, getVarint e decodeRecord vêm prontos.
//
// Célula interna: o filho da esquerda (4 bytes), depois uma chave (varint): nenhum rowid nele passa dela.
// Célula de folha: o tamanho do payload (varint), o rowid (varint), depois o registro.

class Cursor {
  readonly pager: Pager;
  readonly root: number;

  constructor(pager: Pager, root: number) {
    this.pager = pager;
    this.root = root;
  }

  // Verdadeiro enquanto o cursor está numa linha.
  get valid(): boolean {
    return false; // TODO
  }

  // Vai para o menor rowid. Falso se a tabela estiver vazia.
  first(): boolean {
    return false; // TODO
  }

  // Vai para o maior rowid. Falso se a tabela estiver vazia.
  last(): boolean {
    return false; // TODO
  }

  // Vai para a primeira linha com rowid >= target. Verdadeiro se esse rowid for target.
  seek(target: number): boolean {
    return false; // TODO
  }

  // Vai para a próxima linha na ordem do rowid. Falso quando não há.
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
