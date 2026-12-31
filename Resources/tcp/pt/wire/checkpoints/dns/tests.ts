// Testes do DNS. As letras dos nomes aparecem como são.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const ID = 0x1d05;
const NAME = [3, ...textBytes('web'), 7, ...textBytes('example'), 0];
const POINTER = [0xc0, 12];

/* Um registro: nome, tipo, classe 1, 300 segundos, e os dados. */
function record(name: number[], type: number, data: number[]): number[] {
  return [...name, 0, type, 0, 1, 0, 0, 1, 44, 0, data.length, ...data];
}

function answer(records: number[][], id = ID, questions = 1, flags = 0x81): number[] {
  const asked = Array.from({ length: questions }, () => [...NAME, 0, 1, 0, 1]).flat();
  return [id >>> 8, id & 0xff, flags, 0x80, 0, questions, 0, records.length, 0, 0, 0, 0, ...asked, ...records.flat()];
}

test('O cabeçalho da pergunta', (t, P) => {
  t.expect("12 primeiros bytes de buildQuery(0x1d05, 'web.example')", () => hex(P.buildQuery(ID, 'web.example').slice(0, 12)), '1d 05 01 00 00 01 00 00 00 00 00 00');
});

test('O nome, uma parte por vez', (t, P) => {
  t.expect('do byte 12 em diante', () => P.buildQuery(ID, 'web.example').slice(12), [...NAME, 0, 1, 0, 1]);
});

test('Nomes de uma e de quatro partes', (t, P) => {
  t.expect("tamanho de buildQuery(1, 'localhost')", () => P.buildQuery(1, 'localhost').length, 27);
  t.expect("tamanhos das partes de 'a.bb.ccc.dddd'", () => {
    const q = P.buildQuery(1, 'a.bb.ccc.dddd');
    return [q[12], q[14], q[17], q[21], q[26]];
  }, [1, 2, 3, 4, 0]);
});

test('Um endereço', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(POINTER, 1, [192, 168, 7, 10])]), ID), ['192.168.7.10']);
});

test('Vários endereços, na ordem', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([
    record(POINTER, 1, [10, 0, 0, 9]), record(POINTER, 1, [10, 0, 0, 8]), record(POINTER, 1, [10, 0, 0, 7]),
  ]), ID), ['10.0.0.9', '10.0.0.8', '10.0.0.7']);
});

test('O nome escrito por inteiro', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(NAME, 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('Um nome que começa com letras e acaba num ponteiro', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record([3, ...textBytes('www'), 0xc0, 16], 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('Um apelido antes do endereço', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([
    record(POINTER, 5, [5, ...textBytes('front'), 0xc0, 16]), record(POINTER, 1, [10, 0, 0, 9]),
  ]), ID), ['10.0.0.9']);
});

test('Um endereço IPv6 não é do tipo pedido', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(POINTER, 28, new Array(16).fill(1)), record(POINTER, 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('O nome não existe', (t, P) => {
  t.expect('parseAnswer sem registro', () => P.parseAnswer(answer([]), ID), []);
});

test('Resposta de outra pergunta', (t, P) => {
  t.expect('outro id', () => P.parseAnswer(answer([record(POINTER, 1, [6, 6, 6, 6])], 0x1d06), ID), null);
  t.expect('é uma pergunta', () => P.parseAnswer(answer([], ID, 1, 0x01), ID), null);
});

test('Uma resposta que não repete a pergunta', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(NAME, 1, [10, 0, 0, 9])], ID, 0), ID), ['10.0.0.9']);
});

test('Cortada no meio', (t, P) => {
  const whole = answer([record(POINTER, 1, [10, 0, 0, 9])]);
  t.expect('11 bytes', () => P.parseAnswer(whole.slice(0, 11), ID), null);
  t.expect('sem o último byte do endereço', () => P.parseAnswer(whole.slice(0, -1), ID), null);
  t.expect('sem o tamanho dos dados', () => P.parseAnswer(whole.slice(0, -5), ID), null);
});
