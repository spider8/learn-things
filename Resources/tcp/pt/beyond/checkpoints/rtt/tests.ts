// Testes do RTTEstimator. Tempos em milissegundos; entre ana e web, a ida e volta leva 42.

function open(t: TestContext, P: TestPieces, minRTO = 0, maxRTO = 60000): RTTEstimator {
  let e!: RTTEstimator;
  t.do(`new RTTEstimator(1000, ${minRTO}, ${maxRTO})`, () => {
    e = new P.RTTEstimator(1000, minRTO, maxRTO);
  });
  return e;
}

function sample(t: TestContext, e: RTTEstimator, ms: number, retransmitted = false): void {
  t.do(`sample(${ms}, ${retransmitted})`, () => e.sample(ms, retransmitted));
}

function timeout(t: TestContext, e: RTTEstimator): void {
  t.do('timeout()', () => e.timeout());
}

/* Milésimos bastam: quem escreve a conta de outro jeito pode diferir na última casa. */
function near(n: number | null): number | null {
  return typeof n === 'number' && Number.isFinite(n) ? Math.round(n * 1000) / 1000 : n;
}

function rto(t: TestContext, e: RTTEstimator, expected: number): void {
  t.expect('rto()', () => near(e.rto()), expected);
}

function averages(t: TestContext, e: RTTEstimator, srtt: number | null, rttvar: number): void {
  t.expect('srtt()', () => near(e.srtt()), srtt);
  t.expect('rttvar()', () => near(e.rttvar()), rttvar);
}

test('Antes da primeira medida', (t, P) => {
  const e = open(t, P);
  rto(t, e, 1000);
  averages(t, e, null, 0);
});

test('A primeira medida', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  averages(t, e, 42, 21);
  rto(t, e, 126);
});

test('Uma medida de 0 é uma medida', (t, P) => {
  // Um relógio que só conta milissegundos inteiros mede 0 numa rede local. A próxima já não é a primeira.
  const e = open(t, P);
  sample(t, e, 0);
  averages(t, e, 0, 0);
  sample(t, e, 8);
  averages(t, e, 1, 2);
  rto(t, e, 9);
});

test('Medidas iguais encolhem a folga', (t, P) => {
  const e = open(t, P);
  for (const expected of [126, 105, 89.25, 77.438, 68.578]) {
    sample(t, e, 42);
    rto(t, e, expected);
  }
});

test('A variação usa a média de antes', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  sample(t, e, 82);
  averages(t, e, 47, 25.75);
  rto(t, e, 150);
});

test('Uma medida menor também é variação', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  sample(t, e, 10);
  averages(t, e, 38, 23.75);
  rto(t, e, 133);
});

test('Um pico e a volta ao normal', (t, P) => {
  const e = open(t, P);
  for (const ms of [42, 42, 120]) sample(t, e, ms);
  rto(t, e, 177);
  sample(t, e, 42);
  rto(t, e, 154.219);
});

test('O mínimo limita o RTO, e não as médias', (t, P) => {
  const e = open(t, P, 200);
  sample(t, e, 42);
  rto(t, e, 200);
  averages(t, e, 42, 21);
  sample(t, e, 300);
  averages(t, e, 74.25, 80.25);
  rto(t, e, 395.25);
  // O limite vale depois de cada medida, e não só da primeira.
  const again = open(t, P, 200);
  sample(t, again, 42);
  sample(t, again, 42);
  rto(t, again, 200);
});

test('O máximo limita o RTO', (t, P) => {
  const e = open(t, P, 0, 2000);
  sample(t, e, 900);
  rto(t, e, 2000);
  averages(t, e, 900, 450);
  sample(t, e, 900);
  rto(t, e, 2000);
  averages(t, e, 900, 337.5);
});

test('Cada timeout dobra o RTO', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  timeout(t, e);
  rto(t, e, 252);
  timeout(t, e);
  rto(t, e, 504);
  averages(t, e, 42, 21);
});

test('A dobra para no máximo', (t, P) => {
  const e = open(t, P, 0, 3000);
  timeout(t, e);
  rto(t, e, 2000);
  timeout(t, e);
  rto(t, e, 3000);
  timeout(t, e);
  rto(t, e, 3000);
});

test('Karn: a medida de uma retransmissão não vale', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  timeout(t, e);
  sample(t, e, 8, true);
  averages(t, e, 42, 21);
  rto(t, e, 252);
});

test('Uma medida limpa desfaz a dobra', (t, P) => {
  const e = open(t, P);
  sample(t, e, 42);
  timeout(t, e);
  timeout(t, e);
  sample(t, e, 42);
  rto(t, e, 105);
});

test('A primeira medida pode vir depois de um timeout', (t, P) => {
  const e = open(t, P);
  timeout(t, e);
  sample(t, e, 1042, true);
  averages(t, e, null, 0);
  rto(t, e, 2000);
  sample(t, e, 42);
  averages(t, e, 42, 21);
  rto(t, e, 126);
});
