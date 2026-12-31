// Testes do quadro e do ARP. Os bytes aparecem em hexadecimal, como numa captura.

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

test('Os 14 bytes do cabeçalho', (t, P) => {
  t.expect('14 primeiros bytes de buildEthernet',
    () => hex(P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(50) }).slice(0, 14)), '02 00 00 00 00 01 02 00 00 00 00 02 08 00');
});

test('Uma carga de 46 bytes ou mais vai como está', (t, P) => {
  t.expect('tamanho com 46', () => P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(46) }).length, 60);
  t.expect('tamanho com 100', () => P.buildEthernet({ dst: R1, src: ANA, type: 0x0800, payload: big(100) }).length, 114);
});

test('Uma carga curta ganha zeros no fim', (t, P) => {
  const payload = [1, 2, 3];
  const frame = { dst: BROADCAST, src: ANA, type: 0x0806, payload };
  t.expect('do byte 14 em diante', () => P.buildEthernet(frame).slice(14), [1, 2, 3, ...new Array(43).fill(0)]);
  t.expect('a carga depois', () => payload, [1, 2, 3]);
});

test('Ler um quadro', (t, P) => {
  t.expect('parseEthernet', () => P.parseEthernet(bytes('ff ff ff ff ff ff 02 00 00 00 00 02 08 06 aa bb')),
    { dst: BROADCAST, src: ANA, type: 0x0806, payload: [0xaa, 0xbb] });
});

test('Menor que um cabeçalho', (t, P) => {
  t.expect('parseEthernet de 13 bytes', () => P.parseEthernet(big(13)), null);
  t.expect('parseEthernet de 14 bytes, carga', () => P.parseEthernet(big(14))?.payload, []);
});

test('A pergunta em bytes', (t, P) => {
  t.expect('buildARP', () => hex(P.buildARP(QUESTION)), QUESTION_BYTES);
});

test('A resposta em bytes', (t, P) => {
  t.expect('buildARP', () => hex(P.buildARP(ANSWER)), ANSWER_BYTES);
});

test('Ler a pergunta e a resposta', (t, P) => {
  t.expect('parseARP da pergunta', () => P.parseARP(bytes(QUESTION_BYTES)), QUESTION);
  t.expect('parseARP da resposta', () => P.parseARP(bytes(ANSWER_BYTES)), ANSWER);
});

test('O enchimento do quadro vem junto', (t, P) => {
  t.expect('parseARP com 18 zeros depois', () => P.parseARP([...bytes(ANSWER_BYTES), ...new Array(18).fill(0)]), ANSWER);
});

test('O que não é um ARP inteiro', (t, P) => {
  t.expect('parseARP de 27 bytes', () => P.parseARP(bytes(ANSWER_BYTES).slice(0, 27)), null);
});

test('Outro hardware, outro protocolo, outra operação', (t, P) => {
  t.expect('hardware 6', () => P.parseARP(bytes(ANSWER_BYTES.replace('00 01 08', '00 06 08'))), null);
  t.expect('protocolo 0x86dd', () => P.parseARP(bytes(ANSWER_BYTES.replace('08 00', '86 dd'))), null);
  t.expect('operação 3', () => P.parseARP(bytes(ANSWER_BYTES.replace('04 00 02', '04 00 03'))), null);
});
