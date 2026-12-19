// O pager: páginas na memória, no máximo `capacity` delas a não ser que as outras estejam
// sujas, e a lista de livres do arquivo. Disk, Page, newFirstPage, Header e getU32/putU32 vêm prontos.

class Pager {
  readonly disk: Disk;
  readonly capacity: number;

  constructor(disk: Disk, capacity: number) {
    this.disk = disk;
    this.capacity = capacity;
    // TODO: um disco vazio ganha a página 1
  }

  get pageCount(): number {
    return 0; // TODO
  }

  // A página n, da memória se estiver lá, senão do disco.
  page(n: number): Page {
    return new Page(n, new Uint8Array(PAGE_SIZE)); // TODO
  }

  // A página mudou: fica na memória até o flush().
  markDirty(page: Page): void {
    // TODO
  }

  isDirty(n: number): boolean {
    return false; // TODO
  }

  // As páginas na memória, a usada há mais tempo primeiro.
  cachedPages(): number[] {
    return []; // TODO
  }

  // Grava as páginas sujas no disco, na ordem das páginas, depois de atualizar o cabeçalho do arquivo.
  flush(): void {
    // TODO
  }

  // Uma página em branco: da lista de livres se houver, senão uma página nova no fim do arquivo.
  allocate(): Page {
    return new Page(0, new Uint8Array(PAGE_SIZE)); // TODO
  }

  // A página n vai para a lista de livres.
  free(n: number): void {
    // TODO
  }
}
