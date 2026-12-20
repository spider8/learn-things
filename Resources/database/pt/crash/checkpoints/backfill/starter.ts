// O checkpoint leva páginas do log de volta para o arquivo do banco. Prontos: walFind (do
// checkpoint anterior), nextSalt e as classes Wal e Disk.

// Copia para `disk` a versão mais nova de cada página entre os primeiros `limit` quadros, e recomeça
// o log quando tudo foi copiado e ninguém o lê. Devolve quantas páginas copiou.
function walCheckpoint(wal: Wal, disk: Disk, limit: number): number {
  return 0; // TODO
}
