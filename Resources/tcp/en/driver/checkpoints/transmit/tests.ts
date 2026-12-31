// Tests of the sender, with a ring of 2 or 3 slots. The test plays the card.

interface Bench {
  slots: Slot[];
  tx: FrameTransmitter;
  calls: string[];
  /* What the card would read each time the doorbell rings. */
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
  t.do(`the card returns ${at.join(', ')}; onInterrupt()`, () => {
    for (const i of at) b.slots[i].owner = 'driver';
    b.tx.onInterrupt();
  });
}

const ZEROS = new Array(12).fill(0);

test('12 zeros and then the frame', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1, 2, 3])', () => b.tx.send([1, 2, 3]), true);
  t.expect('the buffer in slot 0', () => b.slots[0].buffer, [...ZEROS, 1, 2, 3]);
  t.expect('the owner of slot 0', () => b.slots[0].owner, 'card');
});

test('The doorbell rings after the frame is there', (t, P) => {
  const b = bench(P, 3);
  let owner = '';
  b.onNotify = () => { owner = b.slots[0].owner; };
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('calls', () => b.calls, ['notify']);
  t.expect('the owner of slot 0 when it rang', () => owner, 'card');
});

test('One doorbell per frame', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('calls', () => b.calls, ['notify', 'notify']);
});

test('The frame is copied', (t, P) => {
  const b = bench(P, 3);
  const frame = [1, 2, 3];
  t.expect('send(frame)', () => b.tx.send(frame), true);
  t.do('frame[0] = 99', () => { frame[0] = 99; });
  t.expect('the buffer in slot 0', () => b.slots[0].buffer, [...ZEROS, 1, 2, 3]);
  t.expect('frame', () => frame, [99, 2, 3]);
});

test('The last slot stops the queue', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('isStopped()', () => b.tx.isStopped(), false);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('isStopped()', () => b.tx.isStopped(), true);
});

test('With no slot, nothing happens', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('send([3])', () => b.tx.send([3]), false);
  t.expect('calls', () => b.calls, ['notify', 'notify']);
  t.expect('the last byte of each buffer', () => b.slots.map(s => s.buffer?.[12]), [1, 2]);
});

test('Room again: the queue runs', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  finish(t, b, 0);
  t.expect('isStopped()', () => b.tx.isStopped(), false);
  t.expect('calls', () => b.calls, ['notify', 'notify', 'wake']);
  t.expect('send([3])', () => b.tx.send([3]), true);
});

test('wake may send right away', (t, P) => {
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
  t.expect('isStopped() inside wake', () => stoppedDuring, false);
  t.expect('send([3]) inside wake', () => sent, true);
  t.expect('isStopped(): slot 0 was taken again', () => b.tx.isStopped(), true);
});

test('A queue that was running is not woken', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  finish(t, b, 0);
  t.expect('calls', () => b.calls, ['notify']);
});

test('An interrupt with nothing returned', (t, P) => {
  const b = bench(P, 2);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  finish(t, b);
  t.expect('isStopped()', () => b.tx.isStopped(), true);
  t.expect('calls', () => b.calls, ['notify', 'notify']);
});

test('Everything returned is taken back at once', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1])', () => b.tx.send([1]), true);
  t.expect('send([2, 2])', () => b.tx.send([2, 2]), true);
  t.expect('send([3, 3, 3])', () => b.tx.send([3, 3, 3]), true);
  finish(t, b, 0, 1, 2);
  t.expect('stats()', () => b.tx.stats(), { frames: 3, bytes: 6 });
  t.expect('buffers left in the slots', () => b.slots.filter(s => s.buffer !== null).length, 0);
  t.expect('calls', () => b.calls, ['notify', 'notify', 'notify', 'wake']);
});

test('Only what the card finished counts', (t, P) => {
  const b = bench(P, 3);
  t.expect('send([1, 1, 1, 1])', () => b.tx.send([1, 1, 1, 1]), true);
  t.expect('send([2])', () => b.tx.send([2]), true);
  t.expect('stats()', () => b.tx.stats(), { frames: 0, bytes: 0 });
  finish(t, b, 0);
  t.expect('stats()', () => b.tx.stats(), { frames: 1, bytes: 4 });
});
