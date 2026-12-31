// O segmento TCP, em bytes.
//
// Já definidos, prontos para usar:
//   interface TCPSegment { srcPort: number; dstPort: number; sender: TCPSenderMessage; receiver: TCPReceiverMessage }
//   interface TCPSenderMessage { seqno: number; SYN: boolean; payload: string; FIN: boolean; RST: boolean }
//   interface TCPReceiverMessage { ackno: number | null; windowSize: number; RST: boolean }
//   FIN, SYN, RST, PSH, ACK
//   tcpChecksum(src, dst, segment), textBytes(text), bytesText(bytes)
//   writeU16(n), readU16(bytes, at), writeU32(n), readU32(bytes, at)

function buildTCP(src: string, dst: string, segment: TCPSegment): number[] {
  return []; // TODO
}

function parseTCP(src: string, dst: string, bytes: number[]): TCPSegment | null {
  return { // TODO
    srcPort: -1,
    dstPort: -1,
    sender: { seqno: -1, SYN: false, payload: '', FIN: false, RST: false },
    receiver: { ackno: -1, windowSize: -1, RST: false },
  };
}
