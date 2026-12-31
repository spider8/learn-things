// Testes do envio, com um anel de 2 ou 3 vagas. O teste faz o papel da placa.

interface Bench {
  slots: Slot[];
  tx: FrameTransmitter;
  calls: string[];
  /* O que a placa leria a cada toque da campainha. */
  onNotify: () => void;
  onWake: () => void;
}

function bench(P: TestPieces, size: number): Bench {
  const slots: Slot[] = Array.from({ length: size }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
  const b: Bench = { slots, calls: [], onNotify: () => {}, onWake: () => {}, tx: null as unknown as FrameTransmitter };
  b.tx = new P.FrameTransmitter(new DescriptorRing(slots), () => {
    b.calls.push('notify');
    b.onNotify();
  }, () => {
    b.calls.push('wake');
    b.onWake();
  });
  return b;
}

function finish(t: TestContext, b: Bench, ...at: number[]): void {
  t.do(`a placa devolve ${at.join(', ')}; onInterrupt()`, () => {
    for (const i of at) b.slots[i].owner = 'driver';
    b.tx.onInterrupt();
  });
}

const ZEROS = new Array(12).fill(0);

test('12 zeros e depois o quadro', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1, 2, 3])', () => b.tx.send([1, 2, 3]), true);
  t.expect('o buffer na vaga 0', () => b.slots[0].buffer, [...ZEROS, 1, 2, 3]);
  t.expect('o dono da vaga 0', () => b.slots[0].owner, 'card');
});

test('A campainha toca depois de o quadro estar lá', (t, P) => {
  const b = bench(P, 3);
  let owner = '';
  b.onNotify = () => { owner = b.slots[0].owner; };
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('chamadas', () => b.calls, ['notify']);
  t.expect('o dono da vaga 0 quando ela tocou', () => owner, 'card');
});

test('Um toque por quadro', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('chamadas', () => b.calls, ['notify', 'notify']);
});

test('O quadro é copiado', (t, P) => {
  const b = bench(P, 3);
  const frame = [1, 2, 3];
  t.expect('send(frame)', () => b.tx.send(frame), true);
  t.do('frame[0] = 99', () => { frame[0] = 99; });
  t.expect('o buffer na vaga 0', () => b.slots[0].buffer, [...ZEROS, 1, 2, 3]);
  t.expect('frame', () => frame, [99, 2, 3]);
});

test('A última vaga para a fila', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('isStopped()', () => b.tx.isStopped(), false);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('isStopped()', () => b.tx.isStopped(), true);
});

test('Sem vaga, nada acontece', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('send([3])', () => b.tx.send([3]), false);
  t.expect('chamadas', () => b.calls, ['notify', 'notify']);
  t.expect('o último byte de cada buffer', () => b.slots.map(s => s.buffer?.[12]), [1, 2]);
});

test('Abriu lugar: a fila anda', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  finish(t, b, 0);
  t.expect('isStopped()', () => b.tx.isStopped(), false);
  t.expect('chamadas', () => b.calls, ['notify', 'notify', 'wake']);
  t.expect('send([3])', () => b.tx.send([3]), true);
});

test('wake pode enviar na hora', (t, P) => {
  const b = bench(P, 2);
  let stoppedDuring: boolean | null = null;
  let sent: boolean | null = null;
  b.onWake = () => {
    stoppedDuring = b.tx.isStopped();
    sent = b.tx.send([3]);
  };
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  finish(t, b, 0);
  t.expect('isStopped() dentro do wake', () => stoppedDuring, false);
  t.expect('send([3]) dentro do wake', () => sent, true);
  t.expect('isStopped(): a vaga 0 foi ocupada de novo', () => b.tx.isStopped(), true);
});

test('Uma fila que andava não é acordada', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  finish(t, b, 0);
  t.expect('chamadas', () => b.calls, ['notify']);
});

test('Uma interrupção sem nada devolvido', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  finish(t, b);
  t.expect('isStopped()', () => b.tx.isStopped(), true);
  t.expect('chamadas', () => b.calls, ['notify', 'notify']);
});

test('Tudo o que voltou é recolhido de uma vez', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2, 2])', () => b.tx.send([2, 2]), true);
  t.expect('send([3, 3, 3])', () => b.tx.send([3, 3, 3]), true);
  finish(t, b, 0, 1, 2);
  t.expect('stats()', () => b.tx.stats(), { frames: 3, bytes: 6 });
  t.expect('buffers que ficaram nas vagas', () => b.slots.filter(s => s.buffer !== null).length, 0);
  t.expect('chamadas', () => b.calls, ['notify', 'notify', 'notify', 'wake']);
});

test('Só conta o que a placa terminou', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1, 1, 1, 1])', () => b.tx.send([1, 1, 1, 1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('stats()', () => b.tx.stats(), { frames: 0, bytes: 0 });
  finish(t, b, 0);
  t.expect('stats()', () => b.tx.stats(), { frames: 1, bytes: 4 });
});
