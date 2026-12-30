// ResponseWriter and defaultHeaders tests. The destination is a list that keeps each push;
// the tests check the bytes written, with the CRLF visible.

const ERROR = 'throws an error';

function attempt(fn: () => unknown): unknown {
  try {
    fn();
    return 'ok';
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return ERROR;
  }
}

interface Out { pushes: string[] }

function open(t: TestContext, P: TestPieces): { w: ResponseWriter; out: Out } {
  const out: Out = { pushes: [] };
  let w!: ResponseWriter;
  t.do('new ResponseWriter(out)', () => {
    w = new P.ResponseWriter({ push: d => out.pushes.push(String(d)), close: () => {} });
  });
  return { w, out };
}

function written(t: TestContext, out: Out, expected: string): void {
  t.expect('what went to out', () => out.pushes.join(''), expected);
}

function headers(P: TestPieces, pairs: [string, string][]): Headers {
  const h = new P.Headers();
  for (const [name, value] of pairs) h.set(name, value);
  return h;
}

test('defaultHeaders(0)', (t, P) => {
  t.expect('defaultHeaders(0).entries()', () => P.defaultHeaders(0).entries(),
    [['content-length', '0'], ['connection', 'close'], ['content-type', 'text/plain']]);
});

test('defaultHeaders counts the body', (t, P) => {
  t.expect('defaultHeaders(1234).get("content-length")', () => P.defaultHeaders(1234).get('content-length'), '1234');
  t.expect('defaultHeaders(1234).entries().length', () => P.defaultHeaders(1234).entries().length, 3);
});

test('Each call returns a new Headers', (t, P) => {
  // A handler changes its own headers; the next response must not inherit the change.
  t.do('defaultHeaders(5).set("X-Origin", "web")', () => P.defaultHeaders(5).set('X-Origin', 'web'));
  t.expect('defaultHeaders(7).entries()', () => P.defaultHeaders(7).entries(),
    [['content-length', '7'], ['connection', 'close'], ['content-type', 'text/plain']]);
});

test('Status line 200', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  written(t, out, 'HTTP/1.1 200 OK\r\n');
});

test('The phrases for 400, 404, and 500', (t, P) => {
  for (const [code, line] of [[400, 'HTTP/1.1 400 Bad Request\r\n'], [404, 'HTTP/1.1 404 Not Found\r\n'], [500, 'HTTP/1.1 500 Internal Server Error\r\n']] as const) {
    const { w, out } = open(t, P);
    t.do(`writeStatusLine(${code})`, () => w.writeStatusLine(code));
    written(t, out, line);
  }
});

test('Code without a known phrase', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(418)', () => w.writeStatusLine(418));
  written(t, out, 'HTTP/1.1 418 \r\n');
});

test('Headers and the empty line', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  t.do('writeHeaders(defaultHeaders(0))', () => w.writeHeaders(P.defaultHeaders(0)));
  written(t, out, 'HTTP/1.1 200 OK\r\ncontent-length: 0\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\n');
});

test('Whole response', (t, P) => {
  const body = '<h1>Hello from web</h1>\n';
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  t.do('writeHeaders(content-type: text/html, content-length: 24)', () =>
    w.writeHeaders(headers(P, [['Content-Type', 'text/html'], ['Content-Length', '24']])));
  t.do(`writeBody(${JSON.stringify(body)})`, () => w.writeBody(body));
  written(t, out, 'HTTP/1.1 200 OK\r\ncontent-type: text/html\r\ncontent-length: 24\r\n\r\n' + body);
  // The body is the last part: a second status no longer fits.
  t.expect('writeStatusLine(200)', () => attempt(() => w.writeStatusLine(200)), ERROR);
  written(t, out, 'HTTP/1.1 200 OK\r\ncontent-type: text/html\r\ncontent-length: 24\r\n\r\n' + body);
});

test('Body in several calls', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  t.do('writeHeaders(content-length: 9)', () => w.writeHeaders(headers(P, [['Content-Length', '9']])));
  for (const piece of ['abc', 'def', 'ghi']) t.do(`writeBody("${piece}")`, () => w.writeBody(piece));
  written(t, out, 'HTTP/1.1 200 OK\r\ncontent-length: 9\r\n\r\nabcdefghi');
});

test('Headers with no fields', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(404)', () => w.writeStatusLine(404));
  t.do('writeHeaders(new Headers())', () => w.writeHeaders(new P.Headers()));
  written(t, out, 'HTTP/1.1 404 Not Found\r\n\r\n');
});

test('Headers before the status', (t, P) => {
  const { w, out } = open(t, P);
  t.expect('writeHeaders(defaultHeaders(0))', () => attempt(() => w.writeHeaders(P.defaultHeaders(0))), ERROR);
  written(t, out, '');
});

test('Body before the headers', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  t.expect('writeBody("hi")', () => attempt(() => w.writeBody('hi')), ERROR);
  written(t, out, 'HTTP/1.1 200 OK\r\n');
  const fresh = open(t, P);
  t.expect('writeBody("hi")', () => attempt(() => fresh.w.writeBody('hi')), ERROR);
  written(t, fresh.out, '');
});

test('Status twice', (t, P) => {
  const { w, out } = open(t, P);
  t.do('writeStatusLine(200)', () => w.writeStatusLine(200));
  t.expect('writeStatusLine(500)', () => attempt(() => w.writeStatusLine(500)), ERROR);
  t.do('writeHeaders(defaultHeaders(0))', () => w.writeHeaders(P.defaultHeaders(0)));
  t.expect('writeHeaders(defaultHeaders(0))', () => attempt(() => w.writeHeaders(P.defaultHeaders(0))), ERROR);
  written(t, out, 'HTTP/1.1 200 OK\r\ncontent-length: 0\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\n');
});
