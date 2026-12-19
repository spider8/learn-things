// Varints: inteiros de 0 a 2^53 - 1 em 1 a 8 bytes, do jeito que o SQLite escreve.

// Quantos bytes value ocupa como varint.
function varintLength(value: number): number {
  return 1; // TODO
}

// Escreve value em buffer a partir de `at` e devolve quantos bytes usou.
function putVarint(buffer: Uint8Array, at: number, value: number): number {
  return 0; // TODO
}

// Lê a varint que começa em `at`: o valor e quantos bytes ela ocupa.
function getVarint(buffer: Uint8Array, at: number): { value: number; size: number } {
  return { value: 0, size: 1 }; // TODO
}
