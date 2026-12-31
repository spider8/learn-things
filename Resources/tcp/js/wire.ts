/* The pieces that turn headers into the bytes a cable carries, and back. Runs after bits.ts, whose
   readU16, writeU16 and the others it uses. The rest of the stack works with objects: these pieces
   are the border between the two. */

function __useWire(mine: Record<string, any>): void {
  if (mine.internetChecksum) internetChecksum = mine.internetChecksum;
  if (mine.checksumHolds) checksumHolds = mine.checksumHolds;
  if (mine.tcpChecksum) tcpChecksum = mine.tcpChecksum;
  if (mine.buildEthernet) buildEthernet = mine.buildEthernet;
  if (mine.parseEthernet) parseEthernet = mine.parseEthernet;
  if (mine.buildARP) buildARP = mine.buildARP;
  if (mine.parseARP) parseARP = mine.parseARP;
  if (mine.buildIPv4) buildIPv4 = mine.buildIPv4;
  if (mine.parseIPv4) parseIPv4 = mine.parseIPv4;
  if (mine.buildPing) buildPing = mine.buildPing;
  if (mine.answerPing) answerPing = mine.answerPing;
  if (mine.readReply) readReply = mine.readReply;
  if (mine.buildUDP) buildUDP = mine.buildUDP;
  if (mine.parseUDP) parseUDP = mine.parseUDP;
  if (mine.buildQuery) buildQuery = mine.buildQuery;
  if (mine.parseAnswer) parseAnswer = mine.parseAnswer;
  if (mine.buildTCP) buildTCP = mine.buildTCP;
  if (mine.parseTCP) parseTCP = mine.parseTCP;
}

/* What an Ethernet frame carries, by the number in its type field. */
const ETHERTYPE_IPV4 = 0x0800;
const ETHERTYPE_ARP = 0x0806;

/* What an IPv4 packet carries, by the number in its protocol field. */
const PROTOCOL_ICMP = 1;
const PROTOCOL_TCP = 6;
const PROTOCOL_UDP = 17;

interface RawFrame {
  dst: string;
  src: string;
  type: number;
  payload: number[];
}

interface RawPacket {
  src: string;
  dst: string;
  ttl: number;
  protocol: number;
  payload: number[];
}

interface PingReply {
  kind: 'reply' | 'expired' | 'unreachable';
  id: number;
  sequence: number;
}

interface UDPDatagram {
  srcPort: number;
  dstPort: number;
  payload: number[];
}

/* Ready to use: addresses and text to bytes, and back. */
function macBytes(mac: string): number[] {
  return mac.split(':').map(part => parseInt(part, 16));
}

function macText(bytes: number[]): string {
  return bytes.map(byte => byte.toString(16).padStart(2, '0')).join(':');
}

function ipBytes(ip: string): number[] {
  return ip.split('.').map(Number);
}

function ipText(bytes: number[]): string {
  return bytes.join('.');
}

/* In the TCP stack a string carries bytes: one character is one byte. */
function textBytes(text: string): number[] {
  const bytes: number[] = [];
  for (let i = 0; i < text.length; i++) bytes.push(text.charCodeAt(i) & 0xff);
  return bytes;
}

function bytesText(bytes: number[]): string {
  let text = '';
  for (let i = 0; i < bytes.length; i += 4096) text += String.fromCharCode(...bytes.slice(i, i + 4096));
  return text;
}

/* ---------- Checkpoint 1 ---------- */

// en: The 16-bit sum with every carry added back, before the bits are flipped.
// pt: A soma de 16 bits com todo vai-um somado de volta, antes de virar os bits.
function onesComplementSum(bytes: number[]): number {
  let sum = 0;
  // en: An odd length is completed with a zero byte at the end.
  // pt: Um tamanho ímpar se completa com um byte zero no fim.
  for (let i = 0; i < bytes.length; i += 2) sum += bytes[i] * 256 + (bytes[i + 1] ?? 0);
  while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);
  return sum;
}

function internetChecksum(bytes: number[]): number {
  return 0xffff - onesComplementSum(bytes);
}

function checksumHolds(bytes: number[]): boolean {
  return onesComplementSum(bytes) === 0xffff;
}

function tcpChecksum(src: string, dst: string, segment: number[]): number {
  const address = (ip: string) => ip.split('.').map(Number);
  const length = [segment.length >>> 8, segment.length & 0xff];
  return internetChecksum([...address(src), ...address(dst), 0, 6, ...length, ...segment]);
}

/* ---------- Checkpoint 2 ---------- */

function buildEthernet(frame: RawFrame): number[] {
  const payload = [...frame.payload];
  // en: The shortest payload Ethernet carries is 46 bytes: zeros fill what is missing.
  // pt: A menor carga que o Ethernet leva tem 46 bytes: zeros completam o que falta.
  while (payload.length < 46) payload.push(0);
  return [...macBytes(frame.dst), ...macBytes(frame.src), ...writeU16(frame.type), ...payload];
}

function parseEthernet(bytes: number[]): RawFrame | null {
  if (bytes.length < 14) return null;
  return {
    dst: macText(bytes.slice(0, 6)),
    src: macText(bytes.slice(6, 12)),
    type: readU16(bytes, 12),
    payload: bytes.slice(14),
  };
}

function buildARP(message: ARPMessage): number[] {
  return [
    ...writeU16(1), ...writeU16(ETHERTYPE_IPV4), 6, 4,
    ...writeU16(message.op === 'request' ? 1 : 2),
    ...macBytes(message.senderMac), ...ipBytes(message.senderIp),
    ...macBytes(message.targetMac), ...ipBytes(message.targetIp),
  ];
}

function parseARP(bytes: number[]): ARPMessage | null {
  // en: Longer than 28 is normal: the frame's filler comes along.
  // pt: Mais de 28 é normal: o enchimento do quadro vem junto.
  if (bytes.length < 28) return null;
  if (readU16(bytes, 0) !== 1 || readU16(bytes, 2) !== ETHERTYPE_IPV4) return null;
  const op = readU16(bytes, 6);
  if (op !== 1 && op !== 2) return null;
  return {
    op: op === 1 ? 'request' : 'reply',
    senderMac: macText(bytes.slice(8, 14)),
    senderIp: ipText(bytes.slice(14, 18)),
    targetMac: macText(bytes.slice(18, 24)),
    targetIp: ipText(bytes.slice(24, 28)),
  };
}

/* ---------- Checkpoint 3 ---------- */

function buildIPv4(packet: RawPacket): number[] {
  const header = [
    0x45, 0, ...writeU16(20 + packet.payload.length),
    0, 0, 0x40, 0,
    packet.ttl, packet.protocol, 0, 0,
    ...ipBytes(packet.src), ...ipBytes(packet.dst),
  ];
  // en: The sum is done with zero in its own field, and only then written there.
  // pt: A soma é feita com zero no campo dela, e só depois escrita ali.
  const sum = internetChecksum(header);
  header[10] = sum >>> 8;
  header[11] = sum & 0xff;
  return [...header, ...packet.payload];
}

function parseIPv4(bytes: number[]): RawPacket | null {
  if (bytes.length < 20 || bytes[0] >>> 4 !== 4) return null;
  const header = (bytes[0] & 0x0f) * 4;
  const total = readU16(bytes, 2);
  if (header < 20 || total < header || total > bytes.length) return null;
  if (!checksumHolds(bytes.slice(0, header))) return null;
  return {
    src: ipText(bytes.slice(12, 16)),
    dst: ipText(bytes.slice(16, 20)),
    ttl: bytes[8],
    protocol: bytes[9],
    // en: Up to the total length: past it there is only Ethernet filler.
    // pt: Até o tamanho total: depois dele só há enchimento do Ethernet.
    payload: bytes.slice(header, total),
  };
}

/* ---------- Checkpoint 4 ---------- */

// en: Writes the checksum of a whole ICMP message into bytes 2 and 3.
// pt: Escreve o checksum da mensagem ICMP inteira nos bytes 2 e 3.
function sealICMP(message: number[]): number[] {
  const sealed = [...message];
  sealed[2] = 0;
  sealed[3] = 0;
  const sum = internetChecksum(sealed);
  sealed[2] = sum >>> 8;
  sealed[3] = sum & 0xff;
  return sealed;
}

function buildPing(id: number, sequence: number, data: number[]): number[] {
  return sealICMP([8, 0, 0, 0, ...writeU16(id), ...writeU16(sequence), ...data]);
}

function answerPing(message: number[]): number[] | null {
  if (message.length < 8 || message[0] !== 8 || !checksumHolds(message)) return null;
  return sealICMP([0, 0, 0, 0, ...message.slice(4)]);
}

function readReply(message: number[]): PingReply | null {
  if (message.length < 8 || !checksumHolds(message)) return null;
  if (message[0] === 0) return { kind: 'reply', id: readU16(message, 4), sequence: readU16(message, 6) };
  if (message[0] !== 11 && message[0] !== 3) return null;
  // en: An error quotes the packet that caused it: its IP header, and at least 8 bytes of the ping.
  // pt: Um erro cita o pacote que o causou: o cabeçalho IP dele e pelo menos 8 bytes do ping.
  const quoted = message.slice(8);
  const ping = quoted.slice((quoted[0] & 0x0f) * 4);
  if (ping.length < 8 || quoted[9] !== PROTOCOL_ICMP || ping[0] !== 8) return null;
  return { kind: message[0] === 11 ? 'expired' : 'unreachable', id: readU16(ping, 4), sequence: readU16(ping, 6) };
}

/* ---------- Checkpoint 5 ---------- */

function udpPseudoHeader(src: string, dst: string, length: number): number[] {
  return [...ipBytes(src), ...ipBytes(dst), 0, PROTOCOL_UDP, ...writeU16(length)];
}

function buildUDP(src: string, dst: string, datagram: UDPDatagram): number[] {
  const length = 8 + datagram.payload.length;
  const bytes = [
    ...writeU16(datagram.srcPort), ...writeU16(datagram.dstPort), ...writeU16(length), 0, 0,
    ...datagram.payload,
  ];
  // en: Zero in this field means "no checksum", so a sum of zero travels as 0xffff.
  // pt: Zero neste campo quer dizer "sem checksum", então uma soma zero viaja como 0xffff.
  const sum = internetChecksum([...udpPseudoHeader(src, dst, length), ...bytes]) || 0xffff;
  bytes[6] = sum >>> 8;
  bytes[7] = sum & 0xff;
  return bytes;
}

function parseUDP(src: string, dst: string, bytes: number[]): UDPDatagram | null {
  if (bytes.length < 8) return null;
  const length = readU16(bytes, 4);
  if (length < 8 || length > bytes.length) return null;
  const own = bytes.slice(0, length);
  if (readU16(own, 6) !== 0 && !checksumHolds([...udpPseudoHeader(src, dst, length), ...own])) return null;
  return { srcPort: readU16(own, 0), dstPort: readU16(own, 2), payload: own.slice(8) };
}

/* ---------- Checkpoint 6 ---------- */

function buildQuery(id: number, name: string): number[] {
  const labels = name.split('.').flatMap(label => [label.length, ...textBytes(label)]);
  // en: 0x0100 asks the server to go and find the answer; then one question and no records.
  // pt: 0x0100 pede que o servidor vá buscar a resposta; depois, uma pergunta e nenhum registro.
  const header = [0x0100, 1, 0, 0, 0].flatMap(n => writeU16(n));
  return [...writeU16(id), ...header, ...labels, 0, ...writeU16(1), ...writeU16(1)];
}

// en: The index just past a name that starts at `at`.
// pt: O índice logo depois de um nome que começa em `at`.
function skipName(bytes: number[], at: number): number {
  while (at < bytes.length) {
    // en: Both top bits on: the name goes on elsewhere, and here there are only 2 bytes of pointer.
    // pt: Os dois bits de cima ligados: o nome continua em outro lugar, e aqui há só 2 bytes de ponteiro.
    if (bytes[at] >= 0xc0) return at + 2;
    if (bytes[at] === 0) return at + 1;
    at += bytes[at] + 1;
  }
  return at;
}

function parseAnswer(bytes: number[], id: number): string[] | null {
  if (bytes.length < 12 || readU16(bytes, 0) !== id || (bytes[2] & 0x80) === 0) return null;
  let at = 12;
  for (let i = 0; i < readU16(bytes, 4); i++) at = skipName(bytes, at) + 4;
  const addresses: string[] = [];
  for (let i = 0; i < readU16(bytes, 6); i++) {
    at = skipName(bytes, at);
    // en: The answer was cut before the end of this record.
    // pt: A resposta foi cortada antes do fim deste registro.
    if (at + 10 > bytes.length) return null;
    const type = readU16(bytes, at);
    const size = readU16(bytes, at + 8);
    if (at + 10 + size > bytes.length) return null;
    if (type === 1 && size === 4) addresses.push(ipText(bytes.slice(at + 10, at + 14)));
    at += 10 + size;
  }
  return addresses;
}

/* ---------- Checkpoint 7 ---------- */

const FIN = 0x01;
const SYN = 0x02;
const RST = 0x04;
const PSH = 0x08;
const ACK = 0x10;

function buildTCP(src: string, dst: string, segment: TCPSegment): number[] {
  const { sender, receiver } = segment;
  let flags = 0;
  if (sender.FIN) flags |= FIN;
  if (sender.SYN) flags |= SYN;
  if (sender.RST || receiver.RST) flags |= RST;
  if (sender.payload.length > 0) flags |= PSH;
  if (receiver.ackno !== null) flags |= ACK;
  const bytes = [
    ...writeU16(segment.srcPort), ...writeU16(segment.dstPort),
    ...writeU32(sender.seqno),
    ...writeU32(receiver.ackno ?? 0),
    // en: The header length is counted in 4-byte words, in the high half of the byte.
    // pt: O tamanho do cabeçalho é contado em palavras de 4 bytes, na metade alta do byte.
    5 << 4, flags, ...writeU16(receiver.windowSize),
    0, 0, 0, 0,
    ...textBytes(sender.payload),
  ];
  const sum = tcpChecksum(src, dst, bytes);
  bytes[16] = sum >>> 8;
  bytes[17] = sum & 0xff;
  return bytes;
}

function parseTCP(src: string, dst: string, bytes: number[]): TCPSegment | null {
  if (bytes.length < 20) return null;
  // en: With the checksum in place, the sum is all ones, and its inverse is zero.
  // pt: Com o checksum no lugar, a soma dá todos os bits em 1, e o avesso dela é zero.
  if (tcpChecksum(src, dst, bytes) !== 0) return null;
  const header = (bytes[12] >>> 4) * 4;
  if (header < 20 || header > bytes.length) return null;
  const flags = bytes[13];
  const reset = (flags & RST) !== 0;
  return {
    srcPort: readU16(bytes, 0),
    dstPort: readU16(bytes, 2),
    sender: {
      seqno: readU32(bytes, 4),
      SYN: (flags & SYN) !== 0,
      payload: bytesText(bytes.slice(header)),
      FIN: (flags & FIN) !== 0,
      RST: reset,
    },
    receiver: {
      ackno: (flags & ACK) !== 0 ? readU32(bytes, 8) : null,
      windowSize: readU16(bytes, 14),
      RST: reset,
    },
  };
}
