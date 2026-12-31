// Tests of the IPv4 packet. The header is that of ana's first SYN in the pocket network.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const HEADER = '45 00 00 28 00 00 40 00 40 06 69 1c 0a 00 00 02 c0 a8 07 0a';
const PAYLOAD = Array.from({ length: 20 }, (_, i) => i + 1);
const PACKET: RawPacket = { src: '10.0.0.2', dst: '192.168.7.10', ttl: 64, protocol: 6, payload: PAYLOAD };

/* A header with some bytes changed and the sum redone, so that only the change is wrong. */
function changed(changes: Record<number, number>, extra: number[] = [], payload = PAYLOAD): number[] {
  const header = [...bytes(HEADER), ...extra];
  for (const [at, value] of Object.entries(changes)) header[Number(at)] = value;
  header[10] = 0;
  header[11] = 0;
  const sum = internetChecksum(header.slice(0, (header[0] & 0x0f) * 4));
  header[10] = sum >>> 8;
  header[11] = sum & 0xff;
  return [...header, ...payload];
}

test('The header of a SYN', (t, P) => {
  t.expect('first 20 bytes of buildIPv4', () => hex(P.buildIPv4(PACKET).slice(0, 20)), HEADER);
});

test('The payload comes right after', (t, P) => {
  t.expect('from byte 20 on', () => P.buildIPv4(PACKET).slice(20), PAYLOAD);
});

test('The total length counts the header', (t, P) => {
  t.expect('bytes 2 and 3 with 1000 of payload', () => P.buildIPv4({ ...PACKET, payload: new Array(1000).fill(0) }).slice(2, 4), [3, 252]);
  t.expect('bytes 2 and 3 with no payload', () => P.buildIPv4({ ...PACKET, payload: [] }).slice(2, 4), [0, 20]);
});

test('The sum follows the TTL and does not see the payload', (t, P) => {
  t.expect('bytes 10 and 11 with TTL 63', () => hex(P.buildIPv4({ ...PACKET, ttl: 63 }).slice(10, 12)), '6a 1c');
  t.expect('bytes 10 and 11 with another payload', () => hex(P.buildIPv4({ ...PACKET, payload: PAYLOAD.map(() => 0xff) }).slice(10, 12)), '69 1c');
});

test('Reading a packet', (t, P) => {
  t.expect('parseIPv4', () => P.parseIPv4([...bytes(HEADER), ...PAYLOAD]), PACKET);
});

test('The filler of the frame stays out', (t, P) => {
  t.expect('payload, with 6 zeros after the packet', () => P.parseIPv4([...bytes(HEADER), ...PAYLOAD, 0, 0, 0, 0, 0, 0])?.payload, PAYLOAD);
});

test('A header with options', (t, P) => {
  const packet = changed({ 0: 0x46, 3: 44 }, [1, 1, 1, 0]);
  t.expect('payload, with a header of 24 bytes', () => P.parseIPv4(packet)?.payload, PAYLOAD);
});

test('A flipped bit in the header', (t, P) => {
  const packet = [...bytes(HEADER), ...PAYLOAD];
  packet[15] ^= 1;
  t.expect('parseIPv4', () => P.parseIPv4(packet), null);
});

test('A flipped bit in the payload is not seen here', (t, P) => {
  const packet = [...bytes(HEADER), ...PAYLOAD];
  packet[25] ^= 1;
  t.expect('parseIPv4(...).src', () => P.parseIPv4(packet)?.src, '10.0.0.2');
});

test('Not version 4', (t, P) => {
  t.expect('parseIPv4 of a version 6', () => P.parseIPv4(changed({ 0: 0x65 })), null);
});

test('Sizes that do not add up', (t, P) => {
  t.expect('header of 4 words', () => P.parseIPv4(changed({ 0: 0x44 })), null);
  t.expect('total of 19', () => P.parseIPv4(changed({ 3: 19 })), null);
  t.expect('total of 41, with 40 bytes', () => P.parseIPv4(changed({ 3: 41 })), null);
  t.expect('19 bytes', () => P.parseIPv4(bytes(HEADER).slice(0, 19)), null);
});
