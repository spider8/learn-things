// O datagrama UDP, em bytes.
//
// Já definidos, prontos para usar:
//   interface UDPDatagram { srcPort: number; dstPort: number; payload: number[] }
//   const PROTOCOL_UDP = 17
//   internetChecksum(bytes), checksumHolds(bytes), ipBytes(ip), writeU16(n), readU16(bytes, at)

function buildUDP(src: string, dst: string, datagram: UDPDatagram): number[] {
  return []; // TODO
}

function parseUDP(src: string, dst: string, bytes: number[]): UDPDatagram | null {
  return { srcPort: -1, dstPort: -1, payload: [] }; // TODO
}
