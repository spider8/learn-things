// Testes das funções de flags, com os bits do byte de flags do TCP.

const F = 0x01;
const S = 0x02;
const A = 0x10;

function hex(n: unknown): string {
  return typeof n === 'number' && n >= 0 ? '0x' + n.toString(16).padStart(2, '0') : String(n);
}

test('Um SYN tem o bit SYN', (t, P) => {
  t.expect('hasFlag(0x02, 0x02)', () => P.hasFlag(0x02, S), true);
  t.expect('hasFlag(0x02, 0x10)', () => P.hasFlag(0x02, A), false);
});

test('O bit entre outros', (t, P) => {
  t.expect('hasFlag(0xc2, 0x02)', () => P.hasFlag(0xc2, S), true);
  t.expect('hasFlag(0xc2, 0x01)', () => P.hasFlag(0xc2, F), false);
});

test('Uma máscara de dois bits pede os dois', (t, P) => {
  t.expect('hasFlag(0x12, 0x12)', () => P.hasFlag(0x12, S | A), true);
  t.expect('hasFlag(0x10, 0x12)', () => P.hasFlag(0x10, S | A), false);
});

test('Ligar mantém o resto', (t, P) => {
  t.expect('setFlag(0x02, 0x10)', () => hex(P.setFlag(S, A)), '0x12');
  t.expect('setFlag(0x80, 0x01)', () => hex(P.setFlag(0x80, F)), '0x81');
});

test('Ligar duas vezes é o mesmo que uma', (t, P) => {
  t.expect('setFlag(0x12, 0x10)', () => hex(P.setFlag(0x12, A)), '0x12');
  t.expect('setFlag(0x12, 0x11)', () => hex(P.setFlag(0x12, F | A)), '0x13');
});

test('Desligar mantém o resto', (t, P) => {
  t.expect('clearFlag(0x13, 0x01)', () => hex(P.clearFlag(0x13, F)), '0x12');
  t.expect('clearFlag(0xff, 0x12)', () => hex(P.clearFlag(0xff, S | A)), '0xed');
});

test('Desligar o que já está desligado', (t, P) => {
  t.expect('clearFlag(0x12, 0x01)', () => hex(P.clearFlag(0x12, F)), '0x12');
});

test('Trocar vai e volta', (t, P) => {
  t.expect('toggleFlag(0x10, 0x01)', () => hex(P.toggleFlag(A, F)), '0x11');
  t.expect('toggleFlag(0x11, 0x01)', () => hex(P.toggleFlag(0x11, F)), '0x10');
});

test('Trocar dois bits de uma vez', (t, P) => {
  t.expect('toggleFlag(0x12, 0x03)', () => hex(P.toggleFlag(0x12, F | S)), '0x11');
});

test('O bit mais alto não deixa o número negativo', (t, P) => {
  t.expect('setFlag(0x00, 0x80)', () => hex(P.setFlag(0, 0x80)), '0x80');
  t.expect('toggleFlag(0x7f, 0xff)', () => hex(P.toggleFlag(0x7f, 0xff)), '0x80');
});
