// parseRequestLine tests. Each test calls the function with what "has arrived so far" and checks
// the line and how many bytes were consumed.

const ERROR = 'throws an error';

function parse(t: TestContext, P: TestPieces, data: string, expected: unknown): void {
  t.expect(`parseRequestLine(${JSON.stringify(data)})`, () => attempt(() => P.parseRequestLine(data)), expected);
}

function attempt(fn: () => unknown): unknown {
  try {
    return fn();
  } catch {
    return ERROR;
  }
}

function line(method: string, target: string, consumed: number) {
  return { line: { method, target, version: '1.1' }, consumed };
}

test('GET of the root', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r\n', line('GET', '/', 16));
});

test('Only the first line is consumed', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r\nHost: localhost:42069\r\nUser-Agent: curl/8.6.0\r\n\r\n', line('GET', '/', 16));
});

test('Target with path and query', (t, P) => {
  parse(t, P, 'GET /coffee?size=large&milk=oat HTTP/1.1\r\nHost: web\r\n\r\n', line('GET', '/coffee?size=large&milk=oat', 42));
});

test('POST and DELETE', (t, P) => {
  parse(t, P, 'POST /coffee HTTP/1.1\r\n', line('POST', '/coffee', 23));
  parse(t, P, 'DELETE /coffee/7 HTTP/1.1\r\n', line('DELETE', '/coffee/7', 27));
});

test('The line arrives in pieces', (t, P) => {
  /* As TCP would deliver it: a bigger piece each time, and only the last one has the whole CRLF. */
  const full = 'GET /a HTTP/1.1\r\nHost: web\r\n';
  for (const n of [0, 3, 7, 15, 16]) parse(t, P, full.slice(0, n), { line: null, consumed: 0 });
  parse(t, P, full.slice(0, 17), line('GET', '/a', 17));
});

test('CR without LF does not end the line yet', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r', { line: null, consumed: 0 });
  parse(t, P, 'GET / HTTP/1.1\r\n', line('GET', '/', 16));
});

test('Too few parts', (t, P) => {
  parse(t, P, '/coffee HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET HTTP/1.1\r\n', ERROR);
});

test('Too many parts', (t, P) => {
  parse(t, P, 'GET /a /b HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET / HTTP/1.1 extra\r\n', ERROR);
});

test('Two spaces in a row', (t, P) => {
  parse(t, P, 'GET  / HTTP/1.1\r\n', ERROR);
});

test('Lowercase method', (t, P) => {
  parse(t, P, 'get / HTTP/1.1\r\n', ERROR);
});

test('Method with a digit or symbol', (t, P) => {
  parse(t, P, 'G3T / HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET-X / HTTP/1.1\r\n', ERROR);
});

test('Other versions', (t, P) => {
  parse(t, P, 'GET / HTTP/1.0\r\n', ERROR);
  parse(t, P, 'GET / HTTP/2\r\n', ERROR);
  parse(t, P, 'GET / http/1.1\r\n', ERROR);
});

test('The version is just the number', (t, P) => {
  t.expect('parseRequestLine("OPTIONS * HTTP/1.1\\r\\n").line.version',
    () => attempt(() => (P.parseRequestLine('OPTIONS * HTTP/1.1\r\n').line as RequestLine | null)?.version), '1.1');
  parse(t, P, 'OPTIONS * HTTP/1.1\r\n', line('OPTIONS', '*', 20));
});
