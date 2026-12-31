// Tests of the poller. The bench keeps a count of frames in the ring and writes down each call.

interface Bench {
  poller: ReceivePoller;
  calls: string[];
  /* Frames in the ring. */
  waiting: number;
  /* Frames that arrive at the instant the interrupt is turned on. */
  onEnable: number;
}

function bench(P: TestPieces, waiting: number): Bench {
  const b: Bench = { calls: [], waiting, onEnable: 0, poller: null as unknown as ReceivePoller };
  b.poller = new P.ReceivePoller({
    disable: () => { b.calls.push('disable'); },
    enable: () => {
      b.calls.push('enable');
      b.waiting += b.onEnable;
      b.onEnable = 0;
    },
    hasWork: () => b.waiting > 0,
  }, () => { b.calls.push('schedule'); }, limit => {
    const taken = Math.min(limit, b.waiting);
    b.waiting -= taken;
    b.calls.push('receive ' + limit);
    return taken;
  });
  return b;
}

function since(b: Bench): string[] {
  return b.calls.splice(0);
}

test('The first interrupt: off, and a turn', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('calls', () => since(b).sort(), ['disable', 'schedule']);
});

test('Nothing is taken inside the interrupt', (t, P) => {
  const b = bench(P, 3);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('turns asked for', () => since(b).filter(c => c === 'schedule').length, 1);
  t.expect('frames in the ring', () => b.waiting, 3);
});

test('A second interrupt before the turn', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('calls', () => since(b).length, 2);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('calls', () => since(b), []);
});

test('Everything fits in one turn', (t, P) => {
  const b = bench(P, 3);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 3);
  t.expect('calls', () => since(b), ['receive 4', 'enable']);
});

test('The whole budget: another turn, still off', (t, P) => {
  const b = bench(P, 10);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 4);
  t.expect('calls', () => since(b), ['receive 4', 'schedule']);
});

test('Exactly the budget and nothing left', (t, P) => {
  const b = bench(P, 4);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 4);
  t.expect('calls', () => since(b), ['receive 4', 'schedule']);
  t.expect('poll(4)', () => b.poller.poll(4), 0);
  t.expect('calls', () => since(b), ['receive 4', 'enable']);
});

test('A frame arrives as the interrupt is turned on', (t, P) => {
  const b = bench(P, 1);
  b.onEnable = 1;
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.expect('the first two calls', () => b.calls.slice(0, 2), ['receive 4', 'enable']);
  t.expect('the others', () => since(b).slice(2).sort(), ['disable', 'schedule']);
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.expect('calls', () => since(b), ['receive 4', 'enable']);
});

test('During that extra turn, another interrupt is ignored', (t, P) => {
  const b = bench(P, 1);
  b.onEnable = 1;
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.do('onInterrupt()', () => { since(b); b.poller.onInterrupt(); });
  t.expect('calls', () => since(b), []);
});

test('After resting, the next one counts again', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.do('onInterrupt()', () => { since(b); b.poller.onInterrupt(); });
  t.expect('calls', () => since(b).sort(), ['disable', 'schedule']);
});

test('An interrupt for nothing', (t, P) => {
  const b = bench(P, 0);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 0);
  t.expect('calls', () => since(b), ['receive 4', 'enable']);
});

test('100 frames, one interrupt', (t, P) => {
  const b = bench(P, 100);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('frames taken in each turn, with a budget of 64', () => [b.poller.poll(64), b.poller.poll(64)], [64, 36]);
  t.expect('times the interrupt was turned on', () => since(b).filter(c => c === 'enable').length, 1);
});
