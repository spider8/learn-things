// Tests of the TCP segment. The first one is ana's SYN in the pocket network.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const ANA = '10.0.0.2';
const WEB = '192.168.7.10';

function segment(sender: Partial<TCPSenderMessage> = {}, receiver: Partial<TCPReceiverMessage> = {}): TCPSegment {
  return {
    srcPort: 50000,
    dstPort: 80,
    sender: { seqno: 4294966796, SYN: false, payload: '', FIN: false, RST: false, ...sender },
    receiver: { ackno: null, windowSize: 32000, RST: false, ...receiver },
  };
}

const SYN_BYTES = 'c3 50 00 50 ff ff fe 0c 00 00 00 00 50 02 7d 00 9f 80 00 00';

function flags(P: TestPieces, s: TCPSegment): string {
  return hex(P.buildTCP(ANA, WEB, s).slice(13, 14));
}

/* A segment with the sum redone after a change. */
function sealed(list: number[]): number[] {
  const all = [...list];
  all[16] = 0;
  all[17] = 0;
  const sum = tcpChecksum(ANA, WEB, all);
  all[16] = sum >>> 8;
  all[17] = sum & 0xff;
  return all;
}

test('The SYN in bytes', (t, P) => {
  t.expect('buildTCP', () => hex(P.buildTCP(ANA, WEB, segment({ SYN: true }))), SYN_BYTES);
});

test('The acknowledgment number', (t, P) => {
  t.expect('bytes 8 to 13', () => hex(P.buildTCP(ANA, WEB, segment({}, { ackno: 1204555301 })).slice(8, 14)), '47 cc 0e 25 50 10');
});

test('An ackno of 0 is still an ACK', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({}, { ackno: 0 })), '10');
});

test('Data go with PSH', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({ payload: 'GET' }, { ackno: 1 })), '18');
  t.expect('from byte 20 on', () => P.buildTCP(ANA, WEB, segment({ payload: 'GET\xff' })).slice(20), [71, 69, 84, 255]);
});

test('FIN and ACK together', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({ FIN: true }, { ackno: 1 })), '11');
});

test('RST from either side', (t, P) => {
  t.expect('asked by the sender', () => flags(P, segment({ RST: true })), '04');
  t.expect('asked by the receiver', () => flags(P, segment({}, { RST: true })), '04');
});

test('Reading the SYN', (t, P) => {
  t.expect('parseTCP', () => P.parseTCP(ANA, WEB, bytes(SYN_BYTES)), segment({ SYN: true }));
});

test('There and back with data and ack', (t, P) => {
  const s = segment({ payload: 'GET / HTTP/1.1\r\n', FIN: true }, { ackno: 1204555301 });
  t.expect('parseTCP(buildTCP(...))', () => P.parseTCP(ANA, WEB, P.buildTCP(ANA, WEB, s)), s);
});

test('RST is read on both sides', (t, P) => {
  const list = bytes(SYN_BYTES);
  list[13] = 0x04;
  t.expect('sender and receiver', () => {
    const s = P.parseTCP(ANA, WEB, sealed(list));
    return [s?.sender.RST, s?.receiver.RST];
  }, [true, true]);
});

test('Options are skipped', (t, P) => {
  const list = [...bytes(SYN_BYTES), 2, 4, 5, 0xb4, 0x68, 0x69];
  list[12] = 0x60;
  t.expect('data, with a header of 24 bytes', () => P.parseTCP(ANA, WEB, sealed(list))?.sender.payload, 'hi');
});

test('A flipped bit, or another address', (t, P) => {
  const damaged = bytes(SYN_BYTES);
  damaged[7] ^= 0x10;
  t.expect('one flipped bit', () => P.parseTCP(ANA, WEB, damaged), null);
  t.expect("parseTCP('10.0.0.3', ...)", () => P.parseTCP('10.0.0.3', WEB, bytes(SYN_BYTES)), null);
});

test('Sizes that do not add up', (t, P) => {
  t.expect('19 bytes', () => P.parseTCP(ANA, WEB, sealed(bytes(SYN_BYTES).slice(0, 19))), null);
  const short = bytes(SYN_BYTES);
  short[12] = 0x40;
  t.expect('header of 4 words', () => P.parseTCP(ANA, WEB, sealed(short)), null);
  const long = bytes(SYN_BYTES);
  long[12] = 0x60;
  t.expect('header of 6 words, with 20 bytes', () => P.parseTCP(ANA, WEB, sealed(long)), null);
});
