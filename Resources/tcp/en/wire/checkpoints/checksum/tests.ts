// Checksum tests. Bytes are written in hexadecimal, as 16-bit words, like the drawings in the RFCs.

/* The IP header of ana's first SYN, with a zero checksum. */
const SYN_IP = '4500 0028 0000 4000 4006 0000 0A00 0002 C0A8 070A';
/* Its TCP segment: ports 50000 and 80, seq 4294966796, SYN, window 32000. */
const SYN_TCP = 'C350 0050 FFFF FE0C 0000 0000 5002 7D00 0000 0000';

function bytes(words: string): number[] {
  return (words.match(/[0-9A-F]{2}/g) ?? []).map(pair => parseInt(pair, 16));
}

function hex(n: number): string {
  return typeof n === 'number' && n >= 0 ? n.toString(16).toUpperCase().padStart(4, '0') : String(n);
}

function sums(t: TestContext, P: TestPieces, words: string, expected: string): void {
  t.expect(`internetChecksum(${words || 'no bytes'})`, () => hex(P.internetChecksum(bytes(words))), expected);
}

test('One word: the bits flipped', (t, P) => {
  sums(t, P, '4500', 'BAFF');
  sums(t, P, 'FFFF', '0000');
});

test('The first byte is the high half', (t, P) => {
  sums(t, P, '0001', 'FFFE');
  sums(t, P, '0100', 'FEFF');
});

test('The carry goes back to the bottom', (t, P) => {
  /* FFFF + 0002 = 10001; the leading 1 goes back and the sum is 0002. */
  sums(t, P, 'FFFF 0002', 'FFFD');
});

test('A carry that produces another', (t, P) => {
  /* FFFF + FFFF + 0001 = 1FFFF, which becomes FFFF + 1 = 10000, which becomes 0001. */
  sums(t, P, 'FFFF FFFF 0001', 'FFFE');
});

test("The SYN's IP header", (t, P) => {
  sums(t, P, SYN_IP, '691C');
});

test('r1 took 1 off the TTL', (t, P) => {
  sums(t, P, SYN_IP.replace('4006', '3F06'), '6A1C');
});

test('Odd length', (t, P) => {
  sums(t, P, '45', 'BAFF');
  sums(t, P, '4745 54', '64BA');
});

test('The list you received does not change', (t, P) => {
  // The zero byte exists only in the math: the segment goes to the network right after this.
  const odd = bytes('4745 54');
  t.expect('internetChecksum(4745 54)', () => hex(P.internetChecksum(odd)), '64BA');
  t.expect('the list after internetChecksum', () => odd, [0x47, 0x45, 0x54]);
  const segment = [...bytes(SYN_TCP), 0x47];
  t.expect("tcpChecksum('10.0.0.2', '192.168.7.10', SYN with 1 byte of data)", () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', segment)), '587F');
  t.expect('bytes in the segment after tcpChecksum', () => segment.length, 21);
});

test('Nothing to add', (t, P) => {
  sums(t, P, '', 'FFFF');
});

test('The receiver checks', (t, P) => {
  const header = SYN_IP.replace('4006 0000', '4006 691C');
  t.expect('checksumHolds with 691C in place', () => P.checksumHolds(bytes(header)), true);
  t.expect('checksumHolds with 691D in place', () => P.checksumHolds(bytes(header.replace('691C', '691D'))), false);
});

test('A single flipped bit is always caught', (t, P) => {
  const header = bytes(SYN_IP.replace('4006 0000', '4006 691C'));
  t.expect('checksumHolds with no damage', () => P.checksumHolds(header), true);
  t.expect('how many of the 160 bits, flipped one at a time, get through', () => {
    let missed = 0;
    for (let bit = 0; bit < 160; bit++) {
      const damaged = [...header];
      damaged[bit >> 3] ^= 128 >> (bit & 7);
      if (P.checksumHolds(damaged)) missed++;
    }
    return missed;
  }, 0);
});

test('Two swapped words get through', (t, P) => {
  /* This is not a flaw in your piece: a sum ignores order. */
  const swapped = SYN_IP.replace('4006 0000', '4006 691C').replace('0A00 0002', '0002 0A00');
  t.expect("checksumHolds with ana's address scrambled", () => P.checksumHolds(bytes(swapped)), true);
});

test('The TCP checksum covers the addresses', (t, P) => {
  t.expect("tcpChecksum('10.0.0.2', '192.168.7.10', SYN)", () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', bytes(SYN_TCP))), '9F80');
});

test('NAT has to redo the TCP one', (t, P) => {
  /* The same message past the home router: another source IP and port 61001. */
  const outside = bytes(SYN_TCP.replace('C350', 'EE49'));
  t.expect("tcpChecksum('203.0.113.5', '192.168.7.10', SYN from port 61001)", () => hex(P.tcpChecksum('203.0.113.5', '192.168.7.10', outside)), '4283');
});

test('The pseudo-header carries the segment length', (t, P) => {
  const withData = (data: string) => [...bytes(SYN_TCP), ...[...data].map(c => c.charCodeAt(0))];
  t.expect('with the 3 bytes of "GET"', () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', withData('GET'))), '0438');
  t.expect('with 1000 bytes of "a"', () => hex(P.tcpChecksum('10.0.0.2', '192.168.7.10', withData('a'.repeat(1000)))), '6966');
});
