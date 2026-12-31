// Tests of the DNS. The letters of the names appear as they are.

function hex(list: unknown): string {
  return Array.isArray(list) ? list.map(b => (typeof b === 'number' ? b.toString(16).padStart(2, '0') : String(b))).join(' ') : String(list);
}

function bytes(text: string): number[] {
  return text.split(/\s+/).filter(Boolean).map(pair => parseInt(pair, 16));
}

const ID = 0x1d05;
const NAME = [3, ...textBytes('web'), 7, ...textBytes('example'), 0];
const POINTER = [0xc0, 12];

/* One record: name, type, class 1, 300 seconds, and the data. */
function record(name: number[], type: number, data: number[]): number[] {
  return [...name, 0, type, 0, 1, 0, 0, 1, 44, 0, data.length, ...data];
}

function answer(records: number[][], id = ID, questions = 1, flags = 0x81): number[] {
  const asked = Array.from({ length: questions }, () => [...NAME, 0, 1, 0, 1]).flat();
  return [id >>> 8, id & 0xff, flags, 0x80, 0, questions, 0, records.length, 0, 0, 0, 0, ...asked, ...records.flat()];
}

test('The header of the question', (t, P) => {
  t.expect("first 12 bytes of buildQuery(0x1d05, 'web.example')", () => hex(P.buildQuery(ID, 'web.example').slice(0, 12)), '1d 05 01 00 00 01 00 00 00 00 00 00');
});

test('The name, one part at a time', (t, P) => {
  t.expect('from byte 12 on', () => P.buildQuery(ID, 'web.example').slice(12), [...NAME, 0, 1, 0, 1]);
});

test('Names of one and of four parts', (t, P) => {
  t.expect("size of buildQuery(1, 'localhost')", () => P.buildQuery(1, 'localhost').length, 27);
  t.expect("sizes of the parts of 'a.bb.ccc.dddd'", () => {
    const q = P.buildQuery(1, 'a.bb.ccc.dddd');
    return [q[12], q[14], q[17], q[21], q[26]];
  }, [1, 2, 3, 4, 0]);
});

test('One address', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(POINTER, 1, [192, 168, 7, 10])]), ID), ['192.168.7.10']);
});

test('Several addresses, in order', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([
    record(POINTER, 1, [10, 0, 0, 9]), record(POINTER, 1, [10, 0, 0, 8]), record(POINTER, 1, [10, 0, 0, 7]),
  ]), ID), ['10.0.0.9', '10.0.0.8', '10.0.0.7']);
});

test('The name written in full', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(NAME, 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('A name that starts with letters and ends in a pointer', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record([3, ...textBytes('www'), 0xc0, 16], 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('An alias before the address', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([
    record(POINTER, 5, [5, ...textBytes('front'), 0xc0, 16]), record(POINTER, 1, [10, 0, 0, 9]),
  ]), ID), ['10.0.0.9']);
});

test('An IPv6 address is not of the type asked for', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(POINTER, 28, new Array(16).fill(1)), record(POINTER, 1, [10, 0, 0, 9])]), ID), ['10.0.0.9']);
});

test('The name does not exist', (t, P) => {
  t.expect('parseAnswer with no record', () => P.parseAnswer(answer([]), ID), []);
});

test('An answer to another question', (t, P) => {
  t.expect('another id', () => P.parseAnswer(answer([record(POINTER, 1, [6, 6, 6, 6])], 0x1d06), ID), null);
  t.expect('it is a question', () => P.parseAnswer(answer([], ID, 1, 0x01), ID), null);
});

test('An answer that does not repeat the question', (t, P) => {
  t.expect('parseAnswer', () => P.parseAnswer(answer([record(NAME, 1, [10, 0, 0, 9])], ID, 0), ID), ['10.0.0.9']);
});

test('Cut in the middle', (t, P) => {
  const whole = answer([record(POINTER, 1, [10, 0, 0, 9])]);
  t.expect('11 bytes', () => P.parseAnswer(whole.slice(0, 11), ID), null);
  t.expect('without the last byte of the address', () => P.parseAnswer(whole.slice(0, -1), ID), null);
  t.expect('without the size of the data', () => P.parseAnswer(whole.slice(0, -5), ID), null);
});
