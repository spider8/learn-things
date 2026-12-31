// Testes da recepção, com buffers de 40 bytes. O teste faz o papel da placa e os enche.

const SIZE = 40;

interface Bench { slots: Slot[]; rx: FrameReceiver; delivered: number[][]; notified: number; next: number }

function bench(P: TestPieces, size: number): Bench {
  const slots: Slot[] = Array.from({ length: size }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
  const b: Bench = { slots, delivered: [], notified: 0, next: 0, rx: null as unknown as FrameReceiver };
  b.rx = new P.FrameReceiver(new DescriptorRing(slots), SIZE, () => { b.notified++; }, frame => { b.delivered.push(frame); });
  return b;
}

/* A placa escreve um quadro de n bytes iguais na próxima vaga. length é o que ela diz ter escrito. */
function arrive(t: TestContext, b: Bench, byte: number, n: number, length = 12 + n): void {
  t.do(`um quadro de ${n} × ${byte} chega, length = ${length}`, () => {
    const slot = b.slots[b.next];
    b.next = (b.next + 1) % b.slots.length;
    if (!slot.buffer) return;
    for (let i = 0; i < n; i++) slot.buffer[12 + i] = byte;
    slot.length = length;
    slot.owner = 'driver';
  });
}

function of(byte: number, n: number): number[] {
  return new Array(n).fill(byte);
}

test('Buffers vazios em todas as vagas', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('tamanho de cada buffer', () => b.slots.map(s => s.buffer?.length), [SIZE, SIZE, SIZE]);
  t.expect('de quem é cada vaga', () => b.slots.map(s => s.owner), ['card', 'card', 'card']);
});

test('Cada vaga tem o próprio buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('buffers diferentes', () => new Set(b.slots.map(s => s.buffer).filter(Boolean)).size, 3);
});

test('Um aviso, e só quando algo foi entregue', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('chamadas a notify', () => b.notified, 1);
  t.do('fill() de novo, com o anel cheio', () => { b.rx.fill(); });
  t.expect('chamadas a notify', () => b.notified, 1);
});

test('Sem os 12 bytes da placa e sem a sobra do buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 16);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('quadros entregues', () => b.delivered, [of(7, 16)]);
});

test('Nada chegou', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('receive(8)', () => b.rx.receive(8), 0);
  t.expect('quadros entregues', () => b.delivered, []);
  t.expect('chamadas a notify', () => b.notified, 1);
});

test('A vaga recolhida ganha outro buffer vazio', (t, P) => {
  const b = bench(P, 2);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 16);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('de quem é cada vaga', () => b.slots.map(s => s.owner), ['card', 'card']);
  t.expect('length na vaga 0', () => b.slots[0].length, SIZE);
  t.expect('chamadas a notify', () => b.notified, 2);
});

test('Na ordem em que chegaram, por mais de uma volta', (t, P) => {
  const b = bench(P, 2);
  t.do('fill()', () => { b.rx.fill(); });
  for (const byte of [1, 2, 3, 4, 5]) {
    arrive(t, b, byte, 14);
    t.expect('receive(8)', () => b.rx.receive(8), 1);
  }
  t.expect('primeiro byte de cada quadro', () => b.delivered.map(f => f[0]), [1, 2, 3, 4, 5]);
});

test('Não mais que o limite', (t, P) => {
  const b = bench(P, 4);
  t.do('fill()', () => { b.rx.fill(); });
  for (const byte of [1, 2, 3]) arrive(t, b, byte, 14);
  t.expect('receive(2)', () => b.rx.receive(2), 2);
  t.expect('quadros entregues', () => b.delivered.length, 2);
  t.expect('receive(2)', () => b.rx.receive(2), 1);
});

test('O quadro entregue não muda depois', (t, P) => {
  const b = bench(P, 1);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 1, 14);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  arrive(t, b, 9, 14);
  t.expect('o primeiro quadro, com o segundo já na memória', () => b.delivered[0], of(1, 14));
});

test('Um tamanho pequeno demais', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 13);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('quadros entregues', () => b.delivered, []);
  t.expect('stats()', () => b.rx.stats(), { frames: 0, bytes: 0, errors: 1 });
});

test('Um tamanho maior que o buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 28, SIZE + 1);
  arrive(t, b, 8, 28);
  t.expect('receive(8)', () => b.rx.receive(8), 2);
  t.expect('quadros entregues', () => b.delivered, [of(8, 28)]);
  t.expect('stats()', () => b.rx.stats(), { frames: 1, bytes: 28, errors: 1 });
});

test('Um ruim ocupa lugar no limite', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 0, 0);
  arrive(t, b, 8, 14);
  t.expect('receive(1)', () => b.rx.receive(1), 1);
  t.expect('quadros entregues', () => b.delivered.length, 0);
  t.expect('receive(1)', () => b.rx.receive(1), 1);
  t.expect('stats()', () => b.rx.stats(), { frames: 1, bytes: 14, errors: 1 });
});
