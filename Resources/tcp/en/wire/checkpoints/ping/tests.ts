// Tests of ping and traceroute. The bytes appear in hexadecimal.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const QUESTION = '08 00 33 91 00 07 00 01 61 62 63 04';
const ANSWER = '00 00 3b 91 00 07 00 01 61 62 63 04';

/* An ICMP message with the right sum. */
function sealed(message: number[]): number[] {
  const all = [...message];
  all[2] = 0;
  all[3] = 0;
  const sum = internetChecksum(all);
  all[2] = sum >>> 8;
  all[3] = sum & 0xff;
  return all;
}

/* The IPv4 header of the packet that died. */
function died(protocol = 1, words = 5): number[] {
  return [0x40 | words, 0, 0, 32, 0, 0, 0x40, 0, 1, protocol, 0, 0, 10, 0, 0, 2, 192, 168, 7, 10, ...new Array((words - 5) * 4).fill(1)];
}

const PING = bytes('08 00 12 34 00 09 00 02');

function error(type: number, quoted: number[]): number[] {
  return sealed([type, 0, 0, 0, 0, 0, 0, 0, ...quoted]);
}

test('A question in bytes', (t, P) => {
  t.expect('buildPing(7, 1, [0x61, 0x62, 0x63, 0x04])', () => hex(P.buildPing(7, 1, [0x61, 0x62, 0x63, 0x04])), QUESTION);
});

test('With no data there are 8 bytes', (t, P) => {
  t.expect('buildPing(1, 1, [])', () => hex(P.buildPing(1, 1, [])), '08 00 f7 fd 00 01 00 01');
});

test('An odd number of bytes', (t, P) => {
  t.expect('buildPing(1, 1, [0x61])', () => hex(P.buildPing(1, 1, [0x61])), '08 00 96 fd 00 01 00 01 61');
});

test('The answer: same data, new sum', (t, P) => {
  t.expect('answerPing', () => hex(P.answerPing(bytes(QUESTION))), ANSWER);
});

test('What is not answered', (t, P) => {
  t.expect('an answer', () => P.answerPing(bytes(ANSWER)), null);
  t.expect('7 bytes', () => P.answerPing(sealed([8, 0, 0, 0, 0, 1, 0])), null);
});

test('A question that arrived damaged', (t, P) => {
  const damaged = bytes(QUESTION);
  damaged[9] ^= 1;
  t.expect('answerPing', () => P.answerPing(damaged), null);
});

test('The question you received does not change', (t, P) => {
  const question = bytes(QUESTION);
  t.expect('first byte of the answer', () => P.answerPing(question)?.[0], 0);
  t.expect('the question afterwards', () => hex(question), QUESTION);
});

test('Reading an answer', (t, P) => {
  t.expect('readReply', () => P.readReply(bytes(ANSWER)), { kind: 'reply', id: 7, sequence: 1 });
});

test('The TTL ran out on the way', (t, P) => {
  t.expect('readReply', () => P.readReply(error(11, [...died(), ...PING])), { kind: 'expired', id: 9, sequence: 2 });
});

test('Unreachable destination', (t, P) => {
  t.expect('readReply', () => P.readReply(error(3, [...died(), ...PING])), { kind: 'unreachable', id: 9, sequence: 2 });
});

test('The quoted header has options', (t, P) => {
  t.expect('readReply', () => P.readReply(error(11, [...died(1, 6), ...PING])), { kind: 'expired', id: 9, sequence: 2 });
});

test('An error about something else', (t, P) => {
  t.expect('quotes a UDP', () => P.readReply(error(11, [...died(17), ...PING])), null);
  t.expect('quotes only 7 bytes of the ping', () => P.readReply(error(11, [...died(), ...PING.slice(0, 7)])), null);
  t.expect('quotes an answer', () => P.readReply(error(11, [...died(), 0, ...PING.slice(1)])), null);
});

test('Other messages and damaged ones', (t, P) => {
  t.expect('a question', () => P.readReply(bytes(QUESTION)), null);
  const damaged = bytes(ANSWER);
  damaged[7] ^= 2;
  t.expect('an answer with a flipped bit', () => P.readReply(damaged), null);
});
