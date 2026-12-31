// Ping e traceroute, em cima do ICMP.
//
// Já definidos, prontos para usar:
//   interface PingReply { kind: 'reply' | 'expired' | 'unreachable'; id: number; sequence: number }
//   const PROTOCOL_ICMP = 1
//   internetChecksum(bytes), checksumHolds(bytes), writeU16(n), readU16(bytes, at)

function buildPing(id: number, sequence: number, data: number[]): number[] {
  return []; // TODO
}

// A resposta a um ping, ou null se não há o que responder.
function answerPing(message: number[]): number[] | null {
  return []; // TODO
}

// O que voltou: uma resposta, ou um erro sobre um ping nosso.
function readReply(message: number[]): PingReply | null {
  return { kind: 'reply', id: -1, sequence: -1 }; // TODO
}
