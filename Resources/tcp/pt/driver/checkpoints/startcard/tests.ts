// Testes do startCard. A placa de mentira anota tudo o que o driver faz.

const ERROR = 'lança um erro';
const BITS: [string, number][] = [['ACKNOWLEDGE', ACKNOWLEDGE], ['DRIVER', DRIVER], ['FEATURES_OK', FEATURES_OK], ['DRIVER_OK', DRIVER_OK], ['FAILED', FAILED]];

interface Options { offers?: number; refuses?: boolean; mac?: number[]; mtu?: number }

class FakeCard implements CardRegisters {
  status = 0x8f;
  accepted: number | null = null;
  readonly diary: string[] = [];
  readonly early: number[] = [];
  constructor(private readonly options: Options = {}) {}

  readStatus(): number { return this.status; }
  writeStatus(bits: number): void {
    this.status = bits;
    if (this.options.refuses) this.status &= ~FEATURES_OK;
    this.diary.push(names(bits));
  }
  readFeatures(): number { return this.options.offers ?? (FEATURE_CHECKSUM | FEATURE_MAC | FEATURE_MTU); }
  acceptFeatures(bits: number): void { this.accepted = bits; }
  readConfig(at: number): number {
    const mtu = this.options.mtu ?? 1500;
    if ((this.status & FEATURES_OK) === 0) this.early.push(at);
    return [...(this.options.mac ?? [2, 0, 0, 0, 0, 2]), 1, 0, 1, 0, mtu & 0xff, mtu >>> 8][at] ?? 0xff;
  }
}

function names(bits: number): string {
  return BITS.filter(([, bit]) => (bits & bit) !== 0).map(([name]) => name).join(' ') || '0';
}

function start(P: TestPieces, card: CardRegisters): unknown {
  try {
    return P.startCard(card);
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return ERROR;
  }
}

test('MAC e MTU', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard()), { mac: '02:00:00:00:00:02', mtu: 1500 });
});

test('Outra placa, outro endereço', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard({ mac: [0x52, 0x54, 0x00, 0xab, 0x0c, 0xff] })), { mac: '52:54:00:ab:0c:ff', mtu: 1500 });
});

test('A MTU vem com o byte baixo primeiro', (t, P) => {
  t.expect('startCard(card), com MTU 9000', () => (start(P, new FakeCard({ mtu: 9000 })) as CardInfo).mtu, 9000);
});

test('O estado, passo a passo', (t, P) => {
  const card = new FakeCard();
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('cada escrita', () => card.diary, [
    '0',
    'ACKNOWLEDGE',
    'ACKNOWLEDGE DRIVER',
    'ACKNOWLEDGE DRIVER FEATURES_OK',
    'ACKNOWLEDGE DRIVER FEATURES_OK DRIVER_OK',
  ]);
});

test('Só se aceita o que o driver entende', (t, P) => {
  const card = new FakeCard();
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('bits aceitos', () => card.accepted, FEATURE_MAC | FEATURE_MTU);
});

test('Só se aceita o que a placa oferece', (t, P) => {
  const card = new FakeCard({ offers: FEATURE_MAC });
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('bits aceitos', () => card.accepted, FEATURE_MAC);
});

test('Sem FEATURE_MTU, aqueles bytes não valem', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard({ offers: FEATURE_MAC, mtu: 77 })), { mac: '02:00:00:00:00:02', mtu: DEFAULT_MTU });
});

test('A placa recusa', (t, P) => {
  const card = new FakeCard({ refuses: true });
  t.expect('startCard(card)', () => start(P, card), ERROR);
  t.expect('FAILED está ligado', () => (card.status & FAILED) !== 0, true);
  t.expect('DRIVER_OK foi ligado', () => card.diary.some(line => line.includes('DRIVER_OK')), false);
});

test('Uma placa sem endereço', (t, P) => {
  const card = new FakeCard({ offers: FEATURE_MTU });
  t.expect('startCard(card)', () => start(P, card), ERROR);
  t.expect('FAILED está ligado', () => (card.status & FAILED) !== 0, true);
});

test('As configurações só se leem depois do acordo', (t, P) => {
  const card = new FakeCard();
  t.expect('startCard(card).mac', () => (start(P, card) as CardInfo).mac, '02:00:00:00:00:02');
  t.expect('bytes lidos antes do FEATURES_OK', () => card.early, []);
});
