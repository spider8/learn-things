// Muitos leitores e um escritor dividem o log. Prontos: a interface Snapshot { mark }, BusyError,
// e os campos wal.readers e wal.writer.

// Um leitor novo: ele vai ver o log até o último commit que existe agora.
function beginRead(wal: Wal): Snapshot {
  return { mark: 0 }; // TODO
}

// Este leitor terminou.
function endRead(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// O leitor `snapshot` quer escrever: ele vira o escritor, ou BusyError.
function beginWrite(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// O escritor `snapshot` terminou de escrever.
function endWrite(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// O último quadro que um checkpoint pode copiar sem tirar uma página de baixo de um leitor.
function checkpointLimit(wal: Wal): number {
  return 0; // TODO
}
