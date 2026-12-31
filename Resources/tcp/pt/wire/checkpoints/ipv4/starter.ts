// O pacote IPv4, em bytes.
//
// Já definidos, prontos para usar:
//   interface RawPacket { src: string; dst: string; ttl: number; protocol: number; payload: number[] }
//   internetChecksum(bytes), checksumHolds(bytes)
//   ipBytes(ip), ipText(bytes), writeU16(n), readU16(bytes, at)

function buildIPv4(packet: RawPacket): number[] {
  return []; // TODO
}

// null se o cabeçalho não faz sentido ou não confere.
function parseIPv4(bytes: number[]): RawPacket | null {
  return { src: '', dst: '', ttl: 0, protocol: 0, payload: [] }; // TODO
}
