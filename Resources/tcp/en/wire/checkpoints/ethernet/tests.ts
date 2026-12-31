// Tests of the frame and of ARP. The bytes appear in hexadecimal, as in a capture.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const ANA = '02:00:00:00:00:02';
const R1 = '02:00:00:00:00:01';
const ZERO = '00:00:00:00:00:00';

const QUESTION: ARPMessage = { op: 'request', senderMac: ANA, senderIp: '10.0.0.2', targetMac: ZERO, targetIp: '10.0.0.1' };
const QUESTION_BYTES = '00 01 08 00 06 04 00 01 02 00 00 00 00 02 0a 00 00 02 00 00 00 00 00 00 0a 00 00 01';
const ANSWER: ARPMessage = { op: 'reply', senderMac: R1, senderIp: '10.0.0.1', targetMac: ANA, targetIp: '10.0.0.2' };
const ANSWER_BYTES = '00 01 08 00 06 04 00 02 02 00 00 00 00 01 0a 00 00 01 02 00 00 00 00 02 0a 00 00 02';

function big(n: number): number[] {
  return Array.from({ length: n }, (_, i) => i % 256);
}

test('The 14 bytes of the header', (t, P) => {
  t.expect('first 14 bytes of buildEthernet',
    () => hex(P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(50) }).slice(0, 14)), '02 00 00 00 00 01 02 00 00 00 00 02 08 00');
});

test('A payload of 46 bytes or more goes as it is', (t, P) => {
  t.expect('size with 46', () => P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(46) }).length, 60);
  t.expect('size with 100', () => P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(100) }).length, 114);
});

test('A short payload gets zeros at the end', (t, P) => {
  const payload = [1, 2, 3];
  const frame = { dst: BROADCAST, src: ANA, type: 0x0806, payload };
  t.expect('from byte 14 on', () => P.buildEthernet(frame).slice(14), [1, 2, 3, ...new Array(43).fill(0)]);
  t.expect('the payload afterwards', () => payload, [1, 2, 3]);
});

test('Reading a frame', (t, P) => {
  t.expect('parseEthernet', () => P.parseEthernet(bytes('ff ff ff ff ff ff 02 00 00 00 00 02 08 06 aa bb')),
    { dst: BROADCAST, src: ANA, type: 0x0806, payload: [0xaa, 0xbb] });
});

test('Shorter than a header', (t, P) => {
  t.expect('parseEthernet of 13 bytes', () => P.parseEthernet(big(13)), null);
  t.expect('parseEthernet of 14 bytes, payload', () => P.parseEthernet(big(14))?.payload, []);
});

test('The question in bytes', (t, P) => {
  t.expect('buildARP', () => hex(P.buildARP(QUESTION)), QUESTION_BYTES);
});

test('The answer in bytes', (t, P) => {
  t.expect('buildARP', () => hex(P.buildARP(ANSWER)), ANSWER_BYTES);
});

test('Reading the question and the answer', (t, P) => {
  t.expect('parseARP of the question', () => P.parseARP(bytes(QUESTION_BYTES)), QUESTION);
  t.expect('parseARP of the answer', () => P.parseARP(bytes(ANSWER_BYTES)), ANSWER);
});

test('The filler of the frame comes along', (t, P) => {
  t.expect('parseARP with 18 zeros after it', () => P.parseARP([...bytes(ANSWER_BYTES), ...new Array(18).fill(0)]), ANSWER);
});

test('What is not a whole ARP', (t, P) => {
  t.expect('parseARP of 27 bytes', () => P.parseARP(bytes(ANSWER_BYTES).slice(0, 27)), null);
});

test('Another hardware, another protocol, another operation', (t, P) => {
  t.expect('hardware 6', () => P.parseARP(bytes(ANSWER_BYTES.replace('00 01 08', '00 06 08'))), null);
  t.expect('protocol 0x86dd', () => P.parseARP(bytes(ANSWER_BYTES.replace('08 00', '86 dd'))), null);
  t.expect('operation 3', () => P.parseARP(bytes(ANSWER_BYTES.replace('04 00 02', '04 00 03'))), null);
});
