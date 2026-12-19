// Registros: uma linha de valores em bytes, do jeito que o SQLite escreve dentro de uma página.
// varintLength, putVarint e getVarint vêm prontos do checkpoint anterior, e também utf8Encode e
// utf8Decode. Um DataView lê e escreve float64 em big-endian.

// Os bytes de um registro: o cabeçalho (o tamanho dele, depois um tipo serial por valor), depois os valores.
function encodeRecord(values: Value[]): Uint8Array {
  return new Uint8Array(0); // TODO
}

// Os valores de um registro, na ordem das colunas.
function decodeRecord(bytes: Uint8Array): Value[] {
  return []; // TODO
}
