// Tests of startCard. The fake card writes down everything the driver does.

const ERROR = 'throws an error';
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

test('MAC and MTU', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard()), { mac: '02:00:00:00:00:02', mtu: 1500 });
});

test('Another card, another address', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard({ mac: [0x52, 0x54, 0x00, 0xab, 0x0c, 0xff] })), { mac: '52:54:00:ab:0c:ff', mtu: 1500 });
});

test('The MTU comes with the low byte first', (t, P) => {
  t.expect('startCard(card), with MTU 9000', () => (start(P, new FakeCard({ mtu: 9000 })) as CardInfo).mtu, 9000);
});

test('The status, step by step', (t, P) => {
  const card = new FakeCard();
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('each write', () => card.diary, [
    '0',
    'ACKNOWLEDGE',
    'ACKNOWLEDGE DRIVER',
    'ACKNOWLEDGE DRIVER FEATURES_OK',
    'ACKNOWLEDGE DRIVER FEATURES_OK DRIVER_OK',
  ]);
});

test('Only what the driver understands is accepted', (t, P) => {
  const card = new FakeCard();
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('accepted bits', () => card.accepted, FEATURE_MAC | FEATURE_MTU);
});

test('Only what the card offers is accepted', (t, P) => {
  const card = new FakeCard({ offers: FEATURE_MAC });
  t.do('startCard(card)', () => { start(P, card); });
  t.expect('accepted bits', () => card.accepted, FEATURE_MAC);
});

test('Without FEATURE_MTU, those bytes mean nothing', (t, P) => {
  t.expect('startCard(card)', () => start(P, new FakeCard({ offers: FEATURE_MAC, mtu: 77 })), { mac: '02:00:00:00:00:02', mtu: DEFAULT_MTU });
});

test('The card refuses', (t, P) => {
  const card = new FakeCard({ refuses: true });
  t.expect('startCard(card)', () => start(P, card), ERROR);
  t.expect('FAILED is on', () => (card.status & FAILED) !== 0, true);
  t.expect('DRIVER_OK was turned on', () => card.diary.some(line => line.includes('DRIVER_OK')), false);
});

test('A card with no address', (t, P) => {
  const card = new FakeCard({ offers: FEATURE_MTU });
  t.expect('startCard(card)', () => start(P, card), ERROR);
  t.expect('FAILED is on', () => (card.status & FAILED) !== 0, true);
});

test('The settings are read only after the agreement', (t, P) => {
  const card = new FakeCard();
  t.expect('startCard(card).mac', () => (start(P, card) as CardInfo).mac, '02:00:00:00:00:02');
  t.expect('bytes read before FEATURES_OK', () => card.early, []);
});
