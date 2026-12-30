// parseRequestLine tests. Each test calls the function with what "has arrived so far" and checks
// the line and how many bytes were consumed.

const ERROR = 'throws an error';

function parse(t: TestContext, P: TestPieces, data: string, expected: unknown): void {
  t.expect(`parseRequestLine(${JSON.stringify(data)})`, () => attempt(() => P.parseRequestLine(data)), expected);
}

function attempt(fn: () => unknown): unknown {
  try {
    return fn();
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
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
  parse(t, P, 'GET / HTTP/1.1\r\nHost: 192.168.7.10:80\r\nUser-Agent: curl/8.7.1\r\n\r\n', line('GET', '/', 16));
});

test('Target with path and query', (t, P) => {
  parse(t, P, 'GET /notes?tag=tcp&sort=new HTTP/1.1\r\nHost: web\r\n\r\n', line('GET', '/notes?tag=tcp&sort=new', 38));
});

test('POST and DELETE', (t, P) => {
  parse(t, P, 'POST /notes HTTP/1.1\r\n', line('POST', '/notes', 22));
  parse(t, P, 'DELETE /notes/7 HTTP/1.1\r\n', line('DELETE', '/notes/7', 26));
});

test('Any uppercase word is a method', (t, P) => {
  parse(t, P, 'PURGE /notes HTTP/1.1\r\n', line('PURGE', '/notes', 23));
});

test('The target need not start with a slash', (t, P) => {
  parse(t, P, 'GET http://web/notes HTTP/1.1\r\n', line('GET', 'http://web/notes', 31));
  parse(t, P, 'CONNECT web:443 HTTP/1.1\r\n', line('CONNECT', 'web:443', 26));
});

test('The line arrives in pieces', (t, P) => {
  /* As TCP would deliver it: a bigger piece each time, and only the last one has the whole CRLF. */
  const full = 'GET /a HTTP/1.1\r\nHost: web\r\n';
  for (const n of [0, 3, 7, 15, 16]) parse(t, P, full.slice(0, n), { line: null, consumed: 0 });
  parse(t, P, full.slice(0, 17), line('GET', '/a', 17));
  // Without the CRLF there is nothing to judge yet, not even a line that starts badly.
  parse(t, P, 'get /a', { line: null, consumed: 0 });
});

test('CR without LF does not end the line yet', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r', { line: null, consumed: 0 });
  parse(t, P, 'GET / HTTP/1.1\r\n', line('GET', '/', 16));
  // And an LF alone is not a CRLF.
  parse(t, P, 'GET / HTTP/1.1\n', { line: null, consumed: 0 });
});

test('Too few parts', (t, P) => {
  parse(t, P, '/notes HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET HTTP/1.1\r\n', ERROR);
});

test('Too many parts', (t, P) => {
  parse(t, P, 'GET /a /b HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET / HTTP/1.1 extra\r\n', ERROR);
});

test('Two spaces in a row', (t, P) => {
  parse(t, P, 'GET  / HTTP/1.1\r\n', ERROR);
  /* There are three parts, but the middle one, the target, is empty. */
  parse(t, P, 'GET  HTTP/1.1\r\n', ERROR);
});

test('Spaces at the ends, or a tab between the parts', (t, P) => {
  parse(t, P, ' GET / HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET / HTTP/1.1 \r\n', ERROR);
  parse(t, P, 'GET\t/ HTTP/1.1\r\n', ERROR);
});

test('Lowercase method', (t, P) => {
  parse(t, P, 'get / HTTP/1.1\r\n', ERROR);
});

test('Empty method', (t, P) => {
  /* The line starts with the space: there are three parts, and the first one is empty. */
  parse(t, P, ' / HTTP/1.1\r\n', ERROR);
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
