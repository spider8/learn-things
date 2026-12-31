// Tests of UDP. ana asks something of the DNS, at 192.168.7.53.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const ANA = '10.0.0.2';
const SERVER = '192.168.7.53';
const QUESTION: UDPDatagram = { srcPort: 53000, dstPort: 53, payload: [0x68, 0x69, 0x21] };
const QUESTION_BYTES = 'cf 08 00 35 00 0b d5 51 68 69 21';
/* A datagram whose sum comes to zero. */
const ZERO: UDPDatagram = { srcPort: 53000, dstPort: 53, payload: [0x5e, 0xbd] };

test('A datagram in bytes', (t, P) => {
  t.expect('buildUDP', () => hex(P.buildUDP(ANA, SERVER, QUESTION)), QUESTION_BYTES);
});

test('The length counts the header', (t, P) => {
  t.expect('bytes 4 and 5 with no data', () => P.buildUDP(ANA, SERVER, { ...QUESTION, payload: [] }).slice(4, 6), [0, 8]);
  t.expect('bytes 4 and 5 with 500 bytes', () => P.buildUDP(ANA, SERVER, { ...QUESTION, payload: new Array(500).fill(1) }).slice(4, 6), [1, 252]);
});

test('The addresses are in the sum', (t, P) => {
  t.expect('bytes 6 and 7 going to 192.168.7.54', () => hex(P.buildUDP(ANA, '192.168.7.54', QUESTION).slice(6, 8)), 'd5 50');
});

test('A sum of zero travels as ffff', (t, P) => {
  t.expect('bytes 6 and 7', () => hex(P.buildUDP(ANA, SERVER, ZERO).slice(6, 8)), 'ff ff');
});

test('And that ffff is accepted', (t, P) => {
  t.expect('parseUDP', () => P.parseUDP(ANA, SERVER, bytes('cf 08 00 35 00 0a ff ff 5e bd')), ZERO);
});

test('Reading a datagram', (t, P) => {
  t.expect('parseUDP', () => P.parseUDP(ANA, SERVER, bytes(QUESTION_BYTES)), QUESTION);
});

test('Without a checksum there is nothing to check', (t, P) => {
  t.expect('parseUDP', () => P.parseUDP(ANA, SERVER, bytes(QUESTION_BYTES.replace('d5 51', '00 00'))), QUESTION);
});

test('A flipped bit in the data', (t, P) => {
  t.expect('parseUDP', () => P.parseUDP(ANA, SERVER, bytes(QUESTION_BYTES.replace('68 69', '69 69'))), null);
});

test('Delivered to the wrong computer', (t, P) => {
  t.expect("parseUDP('10.0.0.2', '192.168.7.99', ...)", () => P.parseUDP(ANA, '192.168.7.99', bytes(QUESTION_BYTES)), null);
});

test('Bytes left over at the end', (t, P) => {
  t.expect('parseUDP', () => P.parseUDP(ANA, SERVER, [...bytes(QUESTION_BYTES), 9, 9, 9]), QUESTION);
});

test('Sizes that do not add up', (t, P) => {
  t.expect('7 bytes', () => P.parseUDP(ANA, SERVER, bytes(QUESTION_BYTES).slice(0, 7)), null);
  t.expect('length 7', () => P.parseUDP(ANA, SERVER, bytes('cf 08 00 35 00 07 00 00 68 69 21')), null);
  t.expect('length 12, with 11 bytes', () => P.parseUDP(ANA, SERVER, bytes('cf 08 00 35 00 0c 00 00 68 69 21')), null);
});
