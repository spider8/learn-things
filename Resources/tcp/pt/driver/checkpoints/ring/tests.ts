// Testes do anel. O teste faz o papel da placa: lê as vagas e as devolve.

function empty(n: number): Slot[] {
  return Array.from({ length: n }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
}

/* O lado da placa: devolve a vaga, com o tamanho que quer escrever nela. */
function giveBack(t: TestContext, slots: Slot[], at: number, length?: number): void {
  t.do(`a placa devolve a vaga ${at}${length === undefined ? '' : `, length = ${length}`}`, () => {
    if (length !== undefined) slots[at].length = length;
    slots[at].owner = 'driver';
  });
}

function owners(slots: Slot[]): string {
  return slots.map(s => s.owner).join(' ');
}

test('Um anel novo está todo livre', (t, P) => {
  const ring = new P.DescriptorRing(empty(4));
  t.expect('free()', () => ring.free(), 4);
  t.expect('reclaim()', () => ring.reclaim(), null);
});

test('Entregar um buffer', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1, 2, 3])', () => ring.post([1, 2, 3]), true);
  t.expect('vaga 0', () => slots[0], { buffer: [1, 2, 3], length: 3, owner: 'card' });
  t.expect('vaga 1', () => slots[1], { buffer: null, length: 0, owner: 'driver' });
  t.expect('free()', () => ring.free(), 3);
});

test('O dono muda por último', (t, P) => {
  /* Uma vaga que se fotografa quando muda de mão: é o que a placa leria. */
  let owner: Slot['owner'] = 'driver';
  const seen: unknown[] = [];
  const slot = {
    buffer: null as number[] | null,
    length: 0,
    get owner() { return owner; },
    set owner(next: Slot['owner']) {
      if (next === 'card') seen.push({ buffer: this.buffer, length: this.length });
      owner = next;
    },
  };
  const ring = new P.DescriptorRing([slot]);
  t.do('post([7, 8])', () => { ring.post([7, 8]); });
  t.expect('o que a placa viu ao virar dona', () => seen, [{ buffer: [7, 8], length: 2 }]);
});

test('Com a placa, não há o que recolher', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('reclaim()', () => ring.reclaim(), null);
  t.expect('free()', () => ring.free(), 3);
});

test('Recolher o que a placa devolveu', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1, 2])', () => ring.post([1, 2]), true);
  giveBack(t, slots, 0);
  t.expect('free() antes do reclaim', () => ring.free(), 3);
  t.expect('reclaim()', () => ring.reclaim(), { buffer: [1, 2], length: 2 });
  t.expect('o buffer que ficou na vaga 0', () => slots[0].buffer, null);
  t.expect('free()', () => ring.free(), 4);
  t.expect('reclaim() de novo', () => ring.reclaim(), null);
});

test('O tamanho é o que a placa escreveu', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post(buffer de 8 bytes)', () => ring.post([0, 0, 0, 0, 0, 0, 0, 0]), true);
  giveBack(t, slots, 0, 5);
  t.expect('reclaim().length', () => ring.reclaim()?.length, 5);
});

test('Cheio: nada entra e nada é sobrescrito', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  t.expect('post([3])', () => ring.post([3]), false);
  t.expect('os buffers nas vagas', () => slots.map(s => s.buffer), [[1], [2]]);
  t.expect('free()', () => ring.free(), 0);
});

test('Devolvida ainda não é livre', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  giveBack(t, slots, 0);
  t.expect('post([3]), antes do reclaim', () => ring.post([3]), false);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [1]);
  t.expect('post([3]), depois dele', () => ring.post([3]), true);
});

test('Sempre o mais antigo primeiro', (t, P) => {
  const slots = empty(3);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  giveBack(t, slots, 1);
  t.expect('reclaim(), com a vaga 0 ainda na placa', () => ring.reclaim(), null);
  giveBack(t, slots, 0);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [1]);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [2]);
});

test('Dar a volta', (t, P) => {
  const slots = empty(3);
  const ring = new P.DescriptorRing(slots);
  t.do('7 buffers, um por vez, cada um devolvido e recolhido', () => {
    for (let i = 0; i < 7; i++) {
      ring.post([i]);
      slots[i % 3].owner = 'driver';
      ring.reclaim();
    }
  });
  t.expect('post([7])', () => ring.post([7]), true);
  t.expect('de quem é cada vaga', () => owners(slots), 'driver card driver');
  t.expect('o buffer na vaga 1', () => slots[1].buffer, [7]);
});

test('Dois anéis não se misturam', (t, P) => {
  const a = new P.DescriptorRing(empty(2));
  const b = new P.DescriptorRing(empty(2));
  t.expect('a.post([1])', () => a.post([1]), true);
  t.expect('a.free()', () => a.free(), 1);
  t.expect('b.free()', () => b.free(), 2);
});
