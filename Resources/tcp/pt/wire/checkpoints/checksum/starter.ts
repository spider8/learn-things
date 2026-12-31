// O checksum do IPv4 e do TCP. Os bytes são números de 0 a 255.

// A soma das palavras de 16 bits, com o vai-um de volta e os bits virados.
function internetChecksum(bytes: number[]): number {
  return 0; // TODO
}

// bytes já traz o checksum no lugar: a soma tem de dar 0xFFFF.
function checksumHolds(bytes: number[]): boolean {
  return false; // TODO
}

// O checksum de um segmento TCP, com o pseudocabeçalho na frente.
function tcpChecksum(src: string, dst: string, segment: number[]): number {
  return 0; // TODO
}
