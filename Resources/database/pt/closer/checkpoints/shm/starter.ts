// O -shm, o índice que deixa processos dividirem um log. Pronto: ShmFile, as interfaces Shm e
// ShmLocks, WalIndexHeader, as constantes SHM_ e ShmInfo, WAL_READ_LOCK(i), shmBlockOf, shmZero,
// getU16LE, putU16LE, getU32LE, putU32LE, e o walChecksum do checkpoint 13.

// O quadro `frame` guarda `page`: grava a página na lista do bloco e uma vaga do hash que aponta de volta.
function shmAppend(shm: Shm, frame: number, page: number): void {
  // TODO
}

// O quadro mais novo de min a max que guarda a página, ou 0.
function shmFind(shm: Shm, page: number, min: number, max: number): number {
  return 0; // TODO
}

// O cabeçalho duas vezes no começo do bloco 0: a cópia 2 primeiro, depois a cópia 1.
function shmWriteHeader(shm: Shm, header: WalIndexHeader): void {
  // TODO
}

// O cabeçalho, ou null quando as cópias diferem, ele nunca foi gravado, ou a soma está errada.
function shmReadHeader(shm: Shm): WalIndexHeader | null {
  return null; // TODO
}

// Um leitor que vê o log até `frames` segura uma marca de leitura: o número dela, ou -1 para tentar de novo.
function shmBeginRead(shm: Shm, frames: number): number {
  return -1; // TODO
}
