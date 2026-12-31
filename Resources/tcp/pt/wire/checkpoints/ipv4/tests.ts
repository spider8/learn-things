// Testes do pacote IPv4. O cabeçalho é o do primeiro SYN de ana na rede de bolso.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const HEADER = '45 00 00 28 00 00 40 00 40 06 69 1c 0a 00 00 02 c0 a8 07 0a';
const PAYLOAD = Array.from({ length: 20 }, (_, i) => i + 1);
const PACKET: RawPacket = { src: '10.0.0.2', dst: '192.168.7.10', ttl: 64, protocol: 6, payload: PAYLOAD };

/* Um cabeçalho com alguns bytes trocados e a soma refeita, para que só a troca esteja errada. */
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

test('O cabeçalho de um SYN', (t, P) => {
  t.expect('20 primeiros bytes de buildIPv4', () => hex(P.buildIPv4(PACKET).slice(0, 20)), HEADER);
});

test('A carga vem logo depois', (t, P) => {
  t.expect('do byte 20 em diante', () => P.buildIPv4(PACKET).slice(20), PAYLOAD);
});

test('O tamanho total conta o cabeçalho', (t, P) => {
  t.expect('bytes 2 e 3 com 1000 de carga', () => P.buildIPv4({ ...PACKET, payload: new Array(1000).fill(0) }).slice(2, 4), [3, 252]);
  t.expect('bytes 2 e 3 sem carga', () => P.buildIPv4({ ...PACKET, payload: [] }).slice(2, 4), [0, 20]);
});

test('A soma acompanha o TTL e não vê a carga', (t, P) => {
  t.expect('bytes 10 e 11 com TTL 63', () => hex(P.buildIPv4({ ...PACKET, ttl: 63 }).slice(10, 12)), '6a 1c');
  t.expect('bytes 10 e 11 com outra carga', () => hex(P.buildIPv4({ ...PACKET, payload: PAYLOAD.map(() => 0xff) }).slice(10, 12)), '69 1c');
});

test('Ler um pacote', (t, P) => {
  t.expect('parseIPv4', () => P.parseIPv4([...bytes(HEADER), ...PAYLOAD]), PACKET);
});

test('O enchimento do quadro fica de fora', (t, P) => {
  t.expect('carga, com 6 zeros depois do pacote', () => P.parseIPv4([...bytes(HEADER), ...PAYLOAD, 0, 0, 0, 0, 0, 0])?.payload, PAYLOAD);
});

test('Um cabeçalho com opções', (t, P) => {
  const packet = changed({ 0: 0x46, 3: 44 }, [1, 1, 1, 0]);
  t.expect('carga, com um cabeçalho de 24 bytes', () => P.parseIPv4(packet)?.payload, PAYLOAD);
});

test('Um bit virado no cabeçalho', (t, P) => {
  const packet = [...bytes(HEADER), ...PAYLOAD];
  packet[15] ^= 1;
  t.expect('parseIPv4', () => P.parseIPv4(packet), null);
});

test('Um bit virado na carga não se vê aqui', (t, P) => {
  const packet = [...bytes(HEADER), ...PAYLOAD];
  packet[25] ^= 1;
  t.expect('parseIPv4(...).src', () => P.parseIPv4(packet)?.src, '10.0.0.2');
});

test('Não é a versão 4', (t, P) => {
  t.expect('parseIPv4 de uma versão 6', () => P.parseIPv4(changed({ 0: 0x65 })), null);
});

test('Tamanhos que não fecham', (t, P) => {
  t.expect('cabeçalho de 4 palavras', () => P.parseIPv4(changed({ 0: 0x44 })), null);
  t.expect('total de 19', () => P.parseIPv4(changed({ 3: 19 })), null);
  t.expect('total de 41, com 40 bytes', () => P.parseIPv4(changed({ 3: 41 })), null);
  t.expect('19 bytes', () => P.parseIPv4(bytes(HEADER).slice(0, 19)), null);
});
