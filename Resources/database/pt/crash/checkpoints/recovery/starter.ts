// Depois de uma queda, o log no disco é tudo o que existe. Prontos: walChecksum e walAppend (do
// checkpoint anterior), getU32, as constantes do WAL e as classes Wal e WalFile.

// Um Wal sobre `file` com todo quadro de todo commit inteiro, e nada depois do último.
function walOpen(file: WalFile): Wal {
  const wal = new Wal(file);
  // TODO
  return wal;
}

// O quadro mais novo de `page` entre os primeiros `limit` quadros, ou 0.
function walFind(wal: Wal, page: number, limit: number): number {
  return 0; // TODO
}
