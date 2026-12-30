// Testes do CongestionControl. As janelas são contadas em segmentos.

function open(t: TestContext, P: TestPieces, initialWindow: number): CongestionControl {
  let c!: CongestionControl;
  t.do(`new CongestionControl(${initialWindow})`, () => {
    c = new P.CongestionControl(initialWindow);
  });
  return c;
}

function acks(t: TestContext, c: CongestionControl, n: number): void {
  t.do(n === 1 ? 'onAck()' : `onAck(), ${n} vezes`, () => {
    for (let i = 0; i < n; i++) c.onAck();
  });
}

function duplicates(t: TestContext, c: CongestionControl, n: number, inFlight: number): void {
  t.do(n === 1 ? `onDuplicateAck(${inFlight})` : `onDuplicateAck(${inFlight}), ${n} vezes`, () => {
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

test('Começa na janela inicial, sem limite', (t, P) => {
  const c = open(t, P, 10);
  window(t, c, 10);
  threshold(t, c, Infinity);
});

test('Partida lenta: cada ack soma 1', (t, P) => {
  const c = open(t, P, 10);
  acks(t, c, 1);
  window(t, c, 11);
  acks(t, c, 9);
  window(t, c, 20);
});

test('A janela dobra a cada ida e volta', (t, P) => {
  const c = open(t, P, 1);
  for (const next of [2, 4, 8, 16, 32]) {
    acks(t, c, next / 2);
    window(t, c, next);
  }
});

test('Um ou dois repetidos não são perda', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  window(t, c, 20);
  threshold(t, c, Infinity);
  // Nem mexem nos acks já contados para o próximo aumento: 10 e 6 fazem os 16.
  const d = open(t, P, 32);
  duplicates(t, d, 3, 32);
  acks(t, d, 10);
  duplicates(t, d, 1, 16);
  acks(t, d, 6);
  window(t, d, 17);
});

test('O terceiro repetido corta pela metade', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  window(t, c, 16);
  threshold(t, c, 16);
});

test('Os repetidos seguintes são da mesma perda', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  /* Enquanto isso o emissor pode ter mandado mais: o número muda, a perda não. */
  duplicates(t, c, 1, 33);
  duplicates(t, c, 5, 40);
  window(t, c, 16);
  threshold(t, c, 16);
});

test('Um ack novo zera a contagem de repetidos', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  acks(t, c, 1);
  duplicates(t, c, 2, 20);
  window(t, c, 21);
  threshold(t, c, Infinity);
});

test('Depois do corte, 1 por janela de acks', (t, P) => {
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

test('A metade é do que está em voo', (t, P) => {
  /* A aplicação tinha pouco para mandar: a janela era 20, mas só 9 segmentos estavam no caminho. */
  const c = open(t, P, 20);
  duplicates(t, c, 3, 9);
  window(t, c, 4);
  threshold(t, c, 4);
});

test('Nunca menos que 2', (t, P) => {
  const c = open(t, P, 3);
  duplicates(t, c, 3, 3);
  window(t, c, 2);
  timeout(t, c, 1);
  threshold(t, c, 2);
});

test('Um timeout volta a 1', (t, P) => {
  const c = open(t, P, 26);
  timeout(t, c, 26);
  window(t, c, 1);
  threshold(t, c, 13);
});

test('Partida lenta de novo, até o ssthresh', (t, P) => {
  const c = open(t, P, 26);
  timeout(t, c, 26);
  acks(t, c, 12);
  window(t, c, 13);
  acks(t, c, 12);
  window(t, c, 13);
  acks(t, c, 1);
  window(t, c, 14);
});

test('Uma perda descarta os acks já contados', (t, P) => {
  const c = open(t, P, 32);
  duplicates(t, c, 3, 32);
  acks(t, c, 10);
  duplicates(t, c, 3, 16);
  window(t, c, 8);
  acks(t, c, 7);
  window(t, c, 8);
  acks(t, c, 1);
  window(t, c, 9);
  // O timeout também. A partida lenta vai até 4, e dali em diante a conta é de 4 acks novos.
  acks(t, c, 5);
  timeout(t, c, 9);
  acks(t, c, 3);
  window(t, c, 4);
  acks(t, c, 3);
  window(t, c, 4);
  acks(t, c, 1);
  window(t, c, 5);
});

test('Um timeout zera a contagem de repetidos', (t, P) => {
  const c = open(t, P, 20);
  duplicates(t, c, 2, 20);
  timeout(t, c, 20);
  duplicates(t, c, 1, 1);
  window(t, c, 1);
  threshold(t, c, 10);
  /* A conta recomeça do zero: só o terceiro depois do timeout é perda. */
  duplicates(t, c, 1, 1);
  threshold(t, c, 10);
  duplicates(t, c, 1, 1);
  threshold(t, c, 2);
});

test('A serra do capítulo, em 24 idas e voltas', (t, P) => {
  /* No caminho cabem 20 segmentos e na fila 10: com mais de 30 no ar, um se perde. */
  const c = open(t, P, 1);
  t.expect('window() em cada ida e volta', () => {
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
