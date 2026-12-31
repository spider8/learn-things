// The IPv4 packet, in bytes.
//
// Already defined, ready to use:
//   interface RawPacket { src: string; dst: string; ttl: number; protocol: number; payload: number[] }
//   internetChecksum(bytes), checksumHolds(bytes)
//   ipBytes(ip), ipText(bytes), writeU16(n), readU16(bytes, at)

function buildIPv4(packet: RawPacket): number[] {
  return []; // TODO
}

// null if the header does not make sense or does not check.
function parseIPv4(bytes: number[]): RawPacket | null {
  return { src: '', dst: '', ttl: 0, protocol: 0, payload: [] }; // TODO
}
