// Testes do checksum. Os bytes vêm em hexadecimal, em palavras de 16 bits, como nos desenhos das RFCs.

/* O cabeçalho IP do primeiro SYN de ana, com o checksum em zero. */
const SYN_IP = '4500 0028 0000 4000 4006 0000 0A00 0002 C0A8 070A';
/* O segmento TCP dele: portas 50000 e 80, seq 4294966796, SYN, janela 32000. */
const SYN_TCP = 'C350 0050 FFFF FE0C 0000 0000 5002 7D00 0000 0000';

function bytes(words: string): number[] {
  return (words.match(/[0-9A-F]{2}/g) ?? []).map(pair => parseInt(pair, 16));
}

function hex(n: number): string {
  return typeof n === 'number' && n >= 0 ? n.toString(16).toUpperCase().padStart(4, '0') : String(n);
}

function sums(t: TestContext, P: TestPieces, words: string, expected: string): void {
  t.expect(`internetChecksum(${words || 'nenhum byte'})`, () => hex(P.internetChecksum(bytes(words))), expected);
}

test('Uma palavra: os bits virados', (t, P) => {
  sums(t, P, '4500', 'BAFF');
  sums(t, P, 'FFFF', '0000');
});

test('O primeiro byte é a metade alta', (t, P) => {
  sums(t, P, '0001', 'FFFE');
  sums(t, P, '0100', 'FEFF');
});

test('O vai-um volta para baixo', (t, P) => {
  /* FFFF + 0002 = 10001; o 1 da frente volta e a soma fica 0002. */
  sums(t, P, 'FFFF 0002', 'FFFD');
});

test('Um vai-um que gera outro', (t, P) => {
  /* FFFF + FFFF + 0001 = 1FFFF, que vira FFFF + 1 = 10000, que vira 0001. */
  sums(t, P, 'FFFF FFFF 0001', 'FFFE');
});

test('O cabeçalho IP do SYN', (t, P) => {
  sums(t, P, SYN_IP, '691C');
});

test('r1 tirou 1 do TTL', (t, P) => {
  sums(t, P, SYN_IP.replace('4006', '3F06'), '6A1C');
});

test('Tamanho ímpar', (t, P) => {
  sums(t, P, '45', 'BAFF');
  sums(t, P, '4745 54', '64BA');
});

test('A lista recebida não muda', (t, P) => {
  // O byte zero só existe na conta: o segmento vai para a rede logo depois disto.
  const odd = bytes('4745 54');
  t.expect('internetChecksum(4745 54)', () => hex(P.internetChecksum(odd)), '64BA');
  t.expect('a lista depois de internetChecksum', () => odd, [0x47, 0x45, 0x54]);
  const segment = [...bytes(SYN_TCP), 0x47];
  t.expect("tcpChecksum('10.0.0.2', '192.168.7.10', SYN com 1 byte de dados)", () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', segment)), '587F');
  t.expect('bytes no segmento depois de tcpChecksum', () => segment.length, 21);
});

test('Nada para somar', (t, P) => {
  sums(t, P, '', 'FFFF');
});

test('Quem recebe confere', (t, P) => {
  const header = SYN_IP.replace('4006 0000', '4006 691C');
  t.expect('checksumHolds com 691C no lugar', () => P.checksumHolds(bytes(header)), true);
  t.expect('checksumHolds com 691D no lugar', () => P.checksumHolds(bytes(header.replace('691C', '691D'))), false);
});

test('Um bit virado sempre é pego', (t, P) => {
  const header = bytes(SYN_IP.replace('4006 0000', '4006 691C'));
  t.expect('checksumHolds sem estrago', () => P.checksumHolds(header), true);
  t.expect('quantos dos 160 bits, virados um de cada vez, passam', () => {
    let missed = 0;
    for (let bit = 0; bit < 160; bit++) {
      const damaged = [...header];
      damaged[bit >> 3] ^= 128 >> (bit & 7);
      if (P.checksumHolds(damaged)) missed++;
    }
    return missed;
  }, 0);
});

test('Duas palavras trocadas passam', (t, P) => {
  /* Não é defeito da sua peça: a soma não olha a ordem. */
  const swapped = SYN_IP.replace('4006 0000', '4006 691C').replace('0A00 0002', '0002 0A00');
  t.expect('checksumHolds com o endereço de ana embaralhado', () => P.checksumHolds(bytes(swapped)), true);
});

test('O checksum do TCP cobre os endereços', (t, P) => {
  t.expect("tcpChecksum('10.0.0.2', '192.168.7.10', SYN)", () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', bytes(SYN_TCP))), '9F80');
});

test('O NAT precisa refazer o do TCP', (t, P) => {
  /* A mesma mensagem depois do roteador da casa: outro IP de origem e a porta 61001. */
  const outside = bytes(SYN_TCP.replace('C350', 'EE49'));
  t.expect("tcpChecksum('203.0.113.5', '192.168.7.10', SYN da porta 61001)", () => hex(P.tcpChecksum('203.0.113.5', '192.168.7.10', outside)), '4283');
});

test('O tamanho no pseudocabeçalho é o do segmento', (t, P) => {
  const withData = (data: string) => [...bytes(SYN_TCP), ...[...data].map(c => c.charCodeAt(0))];
  t.expect('com os 3 bytes de "GET"', () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', withData('GET'))), '0438');
  t.expect('com 1000 bytes de "a"', () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', withData('a'.repeat(1000)))), '6966');
});
