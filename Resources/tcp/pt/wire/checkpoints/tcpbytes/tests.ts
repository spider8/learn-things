// Testes do segmento TCP. O primeiro é o SYN de ana na rede de bolso.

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

/* Um segmento com a soma refeita depois de uma troca. */
function sealed(list: number[]): number[] {
  const all = [...list];
  all[16] = 0;
  all[17] = 0;
  const sum = tcpChecksum(ANA, WEB, all);
  all[16] = sum >>> 8;
  all[17] = sum & 0xff;
  return all;
}

test('O SYN em bytes', (t, P) => {
  t.expect('buildTCP', () => hex(P.buildTCP(ANA, WEB, segment({ SYN: true }))), SYN_BYTES);
});

test('O número de confirmação', (t, P) => {
  t.expect('bytes 8 a 13', () => hex(P.buildTCP(ANA, WEB, segment({}, { ackno: 1204555301 })).slice(8, 14)), '47 cc 0e 25 50 10');
});

test('Um ackno 0 ainda é um ACK', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({}, { ackno: 0 })), '10');
});

test('Dados vão com PSH', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({ payload: 'GET' }, { ackno: 1 })), '18');
  t.expect('do byte 20 em diante', () => P.buildTCP(ANA, WEB, segment({ payload: 'GET\xff' })).slice(20), [71, 69, 84, 255]);
});

test('FIN e ACK juntos', (t, P) => {
  t.expect('byte 13', () => flags(P, segment({ FIN: true }, { ackno: 1 })), '11');
});

test('RST de qualquer lado', (t, P) => {
  t.expect('pedido pelo emissor', () => flags(P, segment({ RST: true })), '04');
  t.expect('pedido pelo receptor', () => flags(P, segment({}, { RST: true })), '04');
});

test('Ler o SYN', (t, P) => {
  t.expect('parseTCP', () => P.parseTCP(ANA, WEB, bytes(SYN_BYTES)), segment({ SYN: true }));
});

test('Ida e volta com dados e ack', (t, P) => {
  const s = segment({ payload: 'GET / HTTP/1.1\r\n', FIN: true }, { ackno: 1204555301 });
  t.expect('parseTCP(buildTCP(...))', () => P.parseTCP(ANA, WEB, P.buildTCP(ANA, WEB, s)), s);
});

test('O RST se lê nos dois lados', (t, P) => {
  const list = bytes(SYN_BYTES);
  list[13] = 0x04;
  t.expect('emissor e receptor', () => {
    const s = P.parseTCP(ANA, WEB, sealed(list));
    return [s?.sender.RST, s?.receiver.RST];
  }, [true, true]);
});

test('As opções são puladas', (t, P) => {
  const list = [...bytes(SYN_BYTES), 2, 4, 5, 0xb4, 0x68, 0x69];
  list[12] = 0x60;
  t.expect('dados, com um cabeçalho de 24 bytes', () => P.parseTCP(ANA, WEB, sealed(list))?.sender.payload, 'hi');
});

test('Um bit virado, ou outro endereço', (t, P) => {
  const damaged = bytes(SYN_BYTES);
  damaged[7] ^= 0x10;
  t.expect('um bit virado', () => P.parseTCP(ANA, WEB, damaged), null);
  t.expect("parseTCP('10.0.0.3', ...)", () => P.parseTCP('10.0.0.3', WEB, bytes(SYN_BYTES)), null);
});

test('Tamanhos que não fecham', (t, P) => {
  t.expect('19 bytes', () => P.parseTCP(ANA, WEB, sealed(bytes(SYN_BYTES).slice(0, 19))), null);
  const short = bytes(SYN_BYTES);
  short[12] = 0x40;
  t.expect('cabeçalho de 4 palavras', () => P.parseTCP(ANA, WEB, sealed(short)), null);
  const long = bytes(SYN_BYTES);
  long[12] = 0x60;
  t.expect('cabeçalho de 6 palavras, com 20 bytes', () => P.parseTCP(ANA, WEB, sealed(long)), null);
});
