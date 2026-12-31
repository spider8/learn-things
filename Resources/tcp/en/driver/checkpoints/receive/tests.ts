// Tests of reception, with buffers of 40 bytes. The test plays the card and fills them.

const SIZE = 40;

interface Bench { slots: Slot[]; rx: FrameReceiver; delivered: number[][]; notified: number; next: number }

function bench(P: TestPieces, size: number): Bench {
  const slots: Slot[] = Array.from({ length: size }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
  const b: Bench = { slots, delivered: [], notified: 0, next: 0, rx: null as unknown as FrameReceiver };
  b.rx = new P.FrameReceiver(new DescriptorRing(slots), SIZE, () => { b.notified++; }, frame => { b.delivered.push(frame); });
  return b;
}

/* The card writes a frame of n equal bytes in the next slot. length is what it says it wrote. */
function arrive(t: TestContext, b: Bench, byte: number, n: number, length = 12 + n): void {
  t.do(`a frame of ${n} × ${byte} arrives, length = ${length}`, () => {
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

test('Empty buffers in every slot', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('size of each buffer', () => b.slots.map(s => s.buffer?.length), [SIZE, SIZE, SIZE]);
  t.expect('who owns each slot', () => b.slots.map(s => s.owner), ['card', 'card', 'card']);
});

test('Each slot has its own buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('different buffers', () => new Set(b.slots.map(s => s.buffer).filter(Boolean)).size, 3);
});

test('One warning, and only when something was posted', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('calls to notify', () => b.notified, 1);
  t.do('fill() again, with the ring full', () => { b.rx.fill(); });
  t.expect('calls to notify', () => b.notified, 1);
});

test('Without the 12 bytes of the card and without the rest of the buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 16);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('frames delivered', () => b.delivered, [of(7, 16)]);
});

test('Nothing arrived', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  t.expect('receive(8)', () => b.rx.receive(8), 0);
  t.expect('frames delivered', () => b.delivered, []);
  t.expect('calls to notify', () => b.notified, 1);
});

test('The taken slot gets another empty buffer', (t, P) => {
  const b = bench(P, 2);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 16);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('who owns each slot', () => b.slots.map(s => s.owner), ['card', 'card']);
  t.expect('length in slot 0', () => b.slots[0].length, SIZE);
  t.expect('calls to notify', () => b.notified, 2);
});

test('In the order they arrived, more than one lap', (t, P) => {
  const b = bench(P, 2);
  t.do('fill()', () => { b.rx.fill(); });
  for (const byte of [1, 2, 3, 4, 5]) {
    arrive(t, b, byte, 14);
    t.expect('receive(8)', () => b.rx.receive(8), 1);
  }
  t.expect('first byte of each frame', () => b.delivered.map(f => f[0]), [1, 2, 3, 4, 5]);
});

test('No more than the limit', (t, P) => {
  const b = bench(P, 4);
  t.do('fill()', () => { b.rx.fill(); });
  for (const byte of [1, 2, 3]) arrive(t, b, byte, 14);
  t.expect('receive(2)', () => b.rx.receive(2), 2);
  t.expect('frames delivered', () => b.delivered.length, 2);
  t.expect('receive(2)', () => b.rx.receive(2), 1);
});

test('The delivered frame does not change later', (t, P) => {
  const b = bench(P, 1);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 1, 14);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  arrive(t, b, 9, 14);
  t.expect('the first frame, with the second already in memory', () => b.delivered[0], of(1, 14));
});

test('A length too small', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 13);
  t.expect('receive(8)', () => b.rx.receive(8), 1);
  t.expect('frames delivered', () => b.delivered, []);
  t.expect('stats()', () => b.rx.stats(), { frames: 0, bytes: 0, errors: 1 });
});

test('A length larger than the buffer', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 28, SIZE + 1);
  arrive(t, b, 8, 28);
  t.expect('receive(8)', () => b.rx.receive(8), 2);
  t.expect('frames delivered', () => b.delivered, [of(8, 28)]);
  t.expect('stats()', () => b.rx.stats(), { frames: 1, bytes: 28, errors: 1 });
});

test('A bad one takes a place in the limit', (t, P) => {
  const b = bench(P, 3);
  t.do('fill()', () => { b.rx.fill(); });
  arrive(t, b, 7, 0, 0);
  arrive(t, b, 8, 14);
  t.expect('receive(1)', () => b.rx.receive(1), 1);
  t.expect('frames delivered', () => b.delivered.length, 0);
  t.expect('receive(1)', () => b.rx.receive(1), 1);
  t.expect('stats()', () => b.rx.stats(), { frames: 1, bytes: 14, errors: 1 });
});
