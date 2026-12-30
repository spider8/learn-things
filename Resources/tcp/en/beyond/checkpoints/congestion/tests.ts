// CongestionControl tests. Windows are counted in segments.

function open(t: TestContext, P: TestPieces, initialWindow: number): CongestionControl {
  let c!: CongestionControl;
  t.do(`new CongestionControl(${initialWindow})`, () => {
    c = new P.CongestionControl(initialWindow);
  });
  return c;
}

function acks(t: TestContext, c: CongestionControl, n: number): void {
  t.do(n === 1 ? 'onAck()' : `onAck(), ${n} times`, () => {
    for (let i = 0; i < n; i++) c.onAck();
  });
}

function duplicates(t: TestContext, c: CongestionControl, n: number, inFlight: number): void {
  t.do(n === 1 ? `onDuplicateAck(${inFlight})` : `onDuplicateAck(${inFlight}), ${n} times`, () => {
    for (let i = 0; i < n; i++) c.onDuplicateAck(inFlight);
  });
}

function timeout(t: TestContext, c: CongestionControl, inFlight: number): void {
  t.do(`onTimeout(${inFlight})`, () => c.onTimeout(inFlight));
}

function window(t: TestContext, c: CongestionControl, expected: number): void {
  t.expect('window()', () => c.window(), expected);
}

function threshold(t: TestContext, c: CongestionControl, expected: number): void {
  t.expect('threshold()', () => c.threshold(), expected);
}

test('Starts at the initial window, with no limit', (t, P) => {
  const c = open(t, P, 10);
  window(t, c, 10);
  threshold(t, c, Infinity);
});

test('Slow start: each ack adds 1', (t, P) => {
  const c = open(t, P, 10);
  acks(t, c, 1);
  window(t, c, 11);
  acks(t, c, 9);
  window(t, c, 20);
});

test('The window doubles every round trip', (t, P) => {
  const c = open(t, P, 1);
  for (const next of [2, 4, 8, 16, 32]) {
    acks(t, c, next / 2);
    window(t, c, next);
  }
});

test('One or two duplicates are not a loss', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  window(t, c, 20);
  threshold(t, c, Infinity);
  // Nor do they touch the acks already counted toward the next increase: 10 and 6 make the 16.
  const d = open(t, P, 32);
  duplicates(t, d, 3, 32);
  acks(t, d, 10);
  duplicates(t, d, 1, 16);
  acks(t, d, 6);
  window(t, d, 17);
});

test('The third duplicate cuts it in half', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  window(t, c, 16);
  threshold(t, c, 16);
});

test('Later duplicates belong to the same loss', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  /* Meanwhile the sender may have sent more: the number changes, the loss does not. */
  duplicates(t, c, 1, 33);
  duplicates(t, c, 5, 40);
  window(t, c, 16);
  threshold(t, c, 16);
});

test('A new ack resets the duplicate count', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  acks(t, c, 1);
  duplicates(t, c, 2, 20);
  window(t, c, 21);
  threshold(t, c, Infinity);
});

test('After the cut, 1 per window of acks', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  acks(t, c, 15);
  window(t, c, 16);
  acks(t, c, 1);
  window(t, c, 17);
  acks(t, c, 16);
  window(t, c, 17);
  acks(t, c, 1);
  window(t, c, 18);
});

test('Half of what is in flight', (t, P) => {
  /* The application had little to send: the window was 20, but only 9 segments were on the path. */
  const c = open(t, P, 20);
  duplicates(t, c, 3, 9);
  window(t, c, 4);
  threshold(t, c, 4);
});

test('Never less than 2', (t, P) => {
  const c = open(t, P, 3);
  duplicates(t, c, 3, 3);
  window(t, c, 2);
  timeout(t, c, 1);
  threshold(t, c, 2);
});

test('A timeout goes back to 1', (t, P) => {
  const c = open(t, P, 26);
  timeout(t, c, 26);
  window(t, c, 1);
  threshold(t, c, 13);
});

test('Slow start again, up to ssthresh', (t, P) => {
  const c = open(t, P, 26);
  timeout(t, c, 26);
  acks(t, c, 12);
  window(t, c, 13);
  acks(t, c, 12);
  window(t, c, 13);
  acks(t, c, 1);
  window(t, c, 14);
});

test('A loss discards the acks already counted', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  acks(t, c, 10);
  duplicates(t, c, 3, 16);
  window(t, c, 8);
  acks(t, c, 7);
  window(t, c, 8);
  acks(t, c, 1);
  window(t, c, 9);
  // So does a timeout. Slow start goes up to 4, and from there the count is of 4 new acks.
  acks(t, c, 5);
  timeout(t, c, 9);
  acks(t, c, 3);
  window(t, c, 4);
  acks(t, c, 3);
  window(t, c, 4);
  acks(t, c, 1);
  window(t, c, 5);
});

test('A timeout resets the duplicate count', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  timeout(t, c, 20);
  duplicates(t, c, 1, 1);
  window(t, c, 1);
  threshold(t, c, 10);
  /* The count starts over: only the third one after the timeout is a loss. */
  duplicates(t, c, 1, 1);
  threshold(t, c, 10);
  duplicates(t, c, 1, 1);
  threshold(t, c, 2);
});

test("The chapter's sawtooth, over 24 round trips", (t, P) => {
  /* The path holds 20 segments and the queue 10: with more than 30 in flight, one is lost. */
  const c = open(t, P, 1);
  t.expect('window() at each round trip', () => {
    const seen: number[] = [];
    for (let round = 0; round < 24; round++) {
      const w = c.window();
      seen.push(w);
      for (let i = 0; i < (w > 30 ? 3 : w); i++) {
        if (w > 30) c.onDuplicateAck(w);
        else c.onAck();
      }
    }
    return seen;
  }, [1, 2, 4, 8, 16, 32, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 15, 16]);
});
