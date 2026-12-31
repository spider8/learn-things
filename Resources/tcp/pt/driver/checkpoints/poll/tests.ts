// Testes do poller. A bancada guarda quantos quadros há no anel e anota cada chamada.

interface Bench {
  poller: ReceivePoller;
  calls: string[];
  /* Quadros no anel. */
  waiting: number;
  /* Quadros que chegam no instante em que a interrupção é ligada. */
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

test('A primeira interrupção: desliga, e um turno', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('chamadas', () => since(b).sort(), ['disable', 'schedule']);
});

test('Nada é recolhido dentro da interrupção', (t, P) => {
  const b = bench(P, 3);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('turnos pedidos', () => since(b).filter(c => c === 'schedule').length, 1);
  t.expect('quadros no anel', () => b.waiting, 3);
});

test('Uma segunda interrupção antes do turno', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('chamadas', () => since(b).length, 2);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('chamadas', () => since(b), []);
});

test('Tudo cabe num turno', (t, P) => {
  const b = bench(P, 3);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 3);
  t.expect('chamadas', () => since(b), ['receive 4', 'enable']);
});

test('O orçamento inteiro: outro turno, ainda desligada', (t, P) => {
  const b = bench(P, 10);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 4);
  t.expect('chamadas', () => since(b), ['receive 4', 'schedule']);
});

test('Exatamente o orçamento e nada sobrando', (t, P) => {
  const b = bench(P, 4);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 4);
  t.expect('chamadas', () => since(b), ['receive 4', 'schedule']);
  t.expect('poll(4)', () => b.poller.poll(4), 0);
  t.expect('chamadas', () => since(b), ['receive 4', 'enable']);
});

test('Um quadro chega enquanto a interrupção é ligada', (t, P) => {
  const b = bench(P, 1);
  b.onEnable = 1;
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.expect('as duas primeiras chamadas', () => b.calls.slice(0, 2), ['receive 4', 'enable']);
  t.expect('as outras', () => since(b).slice(2).sort(), ['disable', 'schedule']);
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.expect('chamadas', () => since(b), ['receive 4', 'enable']);
});

test('Durante esse turno a mais, outra interrupção é ignorada', (t, P) => {
  const b = bench(P, 1);
  b.onEnable = 1;
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.do('onInterrupt()', () => { since(b); b.poller.onInterrupt(); });
  t.expect('chamadas', () => since(b), []);
});

test('Depois de descansar, a próxima volta a valer', (t, P) => {
  const b = bench(P, 1);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('poll(4)', () => b.poller.poll(4), 1);
  t.do('onInterrupt()', () => { since(b); b.poller.onInterrupt(); });
  t.expect('chamadas', () => since(b).sort(), ['disable', 'schedule']);
});

test('Uma interrupção à toa', (t, P) => {
  const b = bench(P, 0);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); since(b); });
  t.expect('poll(4)', () => b.poller.poll(4), 0);
  t.expect('chamadas', () => since(b), ['receive 4', 'enable']);
});

test('100 quadros, uma interrupção', (t, P) => {
  const b = bench(P, 100);
  t.do('onInterrupt()', () => { b.poller.onInterrupt(); });
  t.expect('quadros recolhidos em cada turno, com orçamento de 64', () => [b.poller.poll(64), b.poller.poll(64)], [64, 36]);
  t.expect('vezes em que a interrupção foi ligada', () => since(b).filter(c => c === 'enable').length, 1);
});
