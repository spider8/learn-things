// The IPv4 and TCP checksum. Bytes are numbers from 0 to 255.

// The sum of the 16-bit words, with carries added back and the bits flipped.
function internetChecksum(bytes: number[]): number {
  return 0; // TODO
}

// bytes already has the checksum in place: the sum must come to 0xFFFF.
function checksumHolds(bytes: number[]): boolean {
  return false; // TODO
}

// The checksum of a TCP segment, with the pseudo-header in front.
function tcpChecksum(src: string, dst: string, segment: number[]): number {
  return 0; // TODO
}
