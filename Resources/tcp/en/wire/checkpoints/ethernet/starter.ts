// The Ethernet frame and the ARP message, in bytes.
//
// Already defined, ready to use:
//   interface RawFrame { dst: string; src: string; type: number; payload: number[] }
//   interface ARPMessage { op: 'request' | 'reply'; senderMac: string; senderIp: string; targetMac: string; targetIp: string }
//   const ETHERTYPE_IPV4 = 0x0800
//   macBytes(mac), macText(bytes), ipBytes(ip), ipText(bytes), writeU16(n), readU16(bytes, at)

function buildEthernet(frame: RawFrame): number[] {
  return []; // TODO
}

function parseEthernet(bytes: number[]): RawFrame | null {
  return { dst: '', src: '', type: 0, payload: [] }; // TODO
}

function buildARP(message: ARPMessage): number[] {
  return []; // TODO
}

function parseARP(bytes: number[]): ARPMessage | null {
  return { op: 'request', senderMac: '', senderIp: '', targetMac: '', targetIp: '' }; // TODO
}
