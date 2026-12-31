// Tests of the ring. The test plays the card: it reads the slots and gives them back.

function empty(n: number): Slot[] {
  return Array.from({ length: n }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
}

/* The card's side: returns the slot, with the length it wants to write there. */
function giveBack(t: TestContext, slots: Slot[], at: number, length?: number): void {
  t.do(`the card returns slot ${at}${length === undefined ? '' : `, length = ${length}`}`, () => {
    if (length !== undefined) slots[at].length = length;
    slots[at].owner = 'driver';
  });
}

function owners(slots: Slot[]): string {
  return slots.map(s => s.owner).join(' ');
}

test('A new ring is all free', (t, P) => {
  const ring = new P.DescriptorRing(empty(4));
  t.expect('free()', () => ring.free(), 4);
  t.expect('reclaim()', () => ring.reclaim(), null);
});

test('Handing a buffer over', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1, 2, 3])', () => ring.post([1, 2, 3]), true);
  t.expect('slot 0', () => slots[0], { buffer: [1, 2, 3], length: 3, owner: 'card' });
  t.expect('slot 1', () => slots[1], { buffer: null, length: 0, owner: 'driver' });
  t.expect('free()', () => ring.free(), 3);
});

test('The owner changes last', (t, P) => {
  /* A slot that photographs itself when it changes hands: it is what the card would read. */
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
  t.expect('what the card saw when it became the owner', () => seen, [{ buffer: [7, 8], length: 2 }]);
});

test('With the card, there is nothing to take back', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('reclaim()', () => ring.reclaim(), null);
  t.expect('free()', () => ring.free(), 3);
});

test('Taking back what the card returned', (t, P) => {
  const slots = empty(4);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1, 2])', () => ring.post([1, 2]), true);
  giveBack(t, slots, 0);
  t.expect('free() before reclaim', () => ring.free(), 3);
  t.expect('reclaim()', () => ring.reclaim(), { buffer: [1, 2], length: 2 });
  t.expect('the buffer left in slot 0', () => slots[0].buffer, null);
  t.expect('free()', () => ring.free(), 4);
  t.expect('reclaim() again', () => ring.reclaim(), null);
});

test('The length is the one the card wrote', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post(buffer of 8 bytes)', () => ring.post([0, 0, 0, 0, 0, 0, 0, 0]), true);
  giveBack(t, slots, 0, 5);
  t.expect('reclaim().length', () => ring.reclaim()?.length, 5);
});

test('Full: nothing goes in and nothing is overwritten', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  t.expect('post([3])', () => ring.post([3]), false);
  t.expect('the buffers in the slots', () => slots.map(s => s.buffer), [[1], [2]]);
  t.expect('free()', () => ring.free(), 0);
});

test('Returned is not free yet', (t, P) => {
  const slots = empty(2);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  giveBack(t, slots, 0);
  t.expect('post([3]), before reclaim', () => ring.post([3]), false);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [1]);
  t.expect('post([3]), after it', () => ring.post([3]), true);
});

test('Always the oldest first', (t, P) => {
  const slots = empty(3);
  const ring = new P.DescriptorRing(slots);
  t.expect('post([1])', () => ring.post([1]), true);
  t.expect('post([2])', () => ring.post([2]), true);
  giveBack(t, slots, 1);
  t.expect('reclaim(), with slot 0 still with the card', () => ring.reclaim(), null);
  giveBack(t, slots, 0);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [1]);
  t.expect('reclaim().buffer', () => ring.reclaim()?.buffer, [2]);
});

test('Going around', (t, P) => {
  const slots = empty(3);
  const ring = new P.DescriptorRing(slots);
  t.do('7 buffers, one at a time, each returned and taken back', () => {
    for (let i = 0; i < 7; i++) {
      ring.post([i]);
      slots[i % 3].owner = 'driver';
      ring.reclaim();
    }
  });
  t.expect('post([7])', () => ring.post([7]), true);
  t.expect('who owns each slot', () => owners(slots), 'driver card driver');
  t.expect('the buffer in slot 1', () => slots[1].buffer, [7]);
});

test('Two rings do not mix', (t, P) => {
  const a = new P.DescriptorRing(empty(2));
  const b = new P.DescriptorRing(empty(2));
  t.expect('a.post([1])', () => a.post([1]), true);
  t.expect('a.free()', () => a.free(), 1);
  t.expect('b.free()', () => b.free(), 2);
});
