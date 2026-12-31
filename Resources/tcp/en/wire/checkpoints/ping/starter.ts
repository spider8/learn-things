// Ping and traceroute, over ICMP.
//
// Already defined, ready to use:
//   interface PingReply { kind: 'reply' | 'expired' | 'unreachable'; id: number; sequence: number }
//   const PROTOCOL_ICMP = 1
//   internetChecksum(bytes), checksumHolds(bytes), writeU16(n), readU16(bytes, at)

function buildPing(id: number, sequence: number, data: number[]): number[] {
  return []; // TODO
}

// The answer to a ping, or null if there is nothing to answer.
function answerPing(message: number[]): number[] | null {
  return []; // TODO
}

// What came back: an answer, or an error about one of our pings.
function readReply(message: number[]): PingReply | null {
  return { kind: 'reply', id: -1, sequence: -1 }; // TODO
}
