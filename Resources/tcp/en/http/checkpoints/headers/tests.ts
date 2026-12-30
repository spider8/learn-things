// Headers tests. Each test creates an empty Headers, feeds parse with what has arrived, and
// checks what it returned and what was stored.

const ERROR = 'throws an error';

function attempt(fn: () => unknown): unknown {
  try {
    return fn();
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return ERROR;
  }
}

function open(t: TestContext, P: TestPieces): Headers {
  let h!: Headers;
  t.do('new Headers()', () => { h = new P.Headers(); });
  return h;
}

function parse(t: TestContext, h: Headers, data: string, expected: unknown): void {
  t.expect(`parse(${JSON.stringify(data)})`, () => attempt(() => h.parse(data)), expected);
}

function get(t: TestContext, h: Headers, name: string, expected: unknown): void {
  t.expect(`get(${JSON.stringify(name)})`, () => h.get(name), expected);
}

test('One field and the empty line', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host: 192.168.7.10:80\r\n\r\n', { n: 23, done: false });
  get(t, h, 'host', '192.168.7.10:80');
  parse(t, h, '\r\n', { n: 2, done: true });
});

test('Spaces at both ends', (t, P) => {
  const h = open(t, P);
  parse(t, h, '       Host: 192.168.7.10:80       \r\n\r\n', { n: 37, done: false });
  get(t, h, 'host', '192.168.7.10:80');
});

test('The field has not fully arrived yet', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host: local', { n: 0, done: false });
  get(t, h, 'host', undefined);
  parse(t, h, 'Host: localhost\r', { n: 0, done: false });
  parse(t, h, 'Host: localhost\r\n', { n: 17, done: false });
  get(t, h, 'host', 'localhost');
  // An LF alone is not a CRLF: the line goes on.
  parse(t, h, 'Accept: */*\n', { n: 0, done: false });
});

test('Space before the colon', (t, P) => {
  const h = open(t, P);
  parse(t, h, '       Host : 192.168.7.10:80       \r\n\r\n', ERROR);
});

test('Line without a colon', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host localhost\r\n\r\n', ERROR);
  // Only the CRLF alone ends the section. A line of spaces is one more line without a colon.
  parse(t, open(t, P), '  \r\n\r\n', ERROR);
});

test('Invalid character in the name', (t, P) => {
  parse(t, open(t, P), 'User@Agent: ana/1.0\r\n\r\n', ERROR);
  parse(t, open(t, P), 'User Agent: curl\r\n\r\n', ERROR);
  parse(t, open(t, P), 'Host,Accept: web\r\n\r\n', ERROR);
  parse(t, open(t, P), ': no name\r\n\r\n', ERROR);
});

test('The symbols allowed in a name', (t, P) => {
  const h = open(t, P);
  parse(t, h, "X_1!#$%&'*+-.^`|~: ok\r\n", { n: 23, done: false });
  get(t, h, "x_1!#$%&'*+-.^`|~", 'ok');
  /* A non-ASCII byte and a parenthesis cannot appear in a name. */
  parse(t, open(t, P), 'Caf\xE9: a\r\n', ERROR);
  parse(t, open(t, P), 'X(1): a\r\n', ERROR);
});

test('Case-insensitive names', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Content-Type: text/html\r\n', { n: 25, done: false });
  get(t, h, 'content-type', 'text/html');
  get(t, h, 'CONTENT-TYPE', 'text/html');
  t.expect('entries()', () => h.entries(), [['content-type', 'text/html']]);
});

test('Several fields in a row', (t, P) => {
  const h = open(t, P);
  let data = 'Host: web\r\nUser-Agent: curl/8.7.1\r\nAccept: */*\r\n\r\n{"body": true}';
  /* As the RequestParser would do it: call parse until done, dropping what was consumed. */
  for (const n of [11, 24, 13]) {
    parse(t, h, data, { n, done: false });
    data = data.slice(n);
  }
  parse(t, h, data, { n: 2, done: true });
  t.expect('entries()', () => h.entries(), [['host', 'web'], ['user-agent', 'curl/8.7.1'], ['accept', '*/*']]);
});

test('A repeated field becomes a list', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Accept: text/html\r\n', { n: 19, done: false });
  parse(t, h, 'Accept: image/png\r\n', { n: 19, done: false });
  parse(t, h, 'accept: */*\r\n', { n: 13, done: false });
  get(t, h, 'Accept', 'text/html, image/png, */*');
  t.expect('entries().length', () => h.entries().length, 1);
  // An empty value is still a value: '', and not a missing field.
  parse(t, h, 'Content-Length:\r\n', { n: 17, done: false });
  parse(t, h, 'Content-Length: 5\r\n', { n: 19, done: false });
  get(t, h, 'content-length', ', 5');
});

test('Empty value and a value with a colon', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'X-Empty:\r\n', { n: 10, done: false });
  get(t, h, 'x-empty', '');
  /* The space after the colon is optional. */
  parse(t, h, 'Accept:*/*\r\n', { n: 12, done: false });
  get(t, h, 'accept', '*/*');
  parse(t, h, 'Referer: http://web:8080/a\r\n', { n: 28, done: false });
  get(t, h, 'referer', 'http://web:8080/a');
});

test('set, replace, and delete', (t, P) => {
  const h = open(t, P);
  t.do('set("Accept", "text/html")', () => h.set('Accept', 'text/html'));
  t.do('set("accept", "image/png")', () => h.set('accept', 'image/png'));
  get(t, h, 'accept', 'text/html, image/png');
  t.do('replace("ACCEPT", "*/*")', () => h.replace('ACCEPT', '*/*'));
  get(t, h, 'accept', '*/*');
  t.do('set("Host", "web")', () => h.set('Host', 'web'));
  t.do('delete("Accept")', () => h.delete('Accept'));
  get(t, h, 'accept', undefined);
  t.expect('entries()', () => h.entries(), [['host', 'web']]);
});

test('The order is that of the first appearance', (t, P) => {
  const h = open(t, P);
  t.do('set("B", "1")', () => h.set('B', '1'));
  t.do('set("A", "2")', () => h.set('A', '2'));
  t.do('set("b", "3")', () => h.set('b', '3'));
  t.expect('entries()', () => h.entries(), [['b', '1, 3'], ['a', '2']]);
});

test('replace keeps the order', (t, P) => {
  const h = open(t, P);
  t.do('set("Host", "web")', () => h.set('Host', 'web'));
  t.do('set("Accept", "text/html")', () => h.set('Accept', 'text/html'));
  t.do('replace("Host", "bia")', () => h.replace('Host', 'bia'));
  t.expect('entries()', () => h.entries(), [['host', 'bia'], ['accept', 'text/html']]);
});
