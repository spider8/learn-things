// RequestParser tests. Like the course's reader, each test delivers the same request in
// fixed-size pieces and checks the assembled request.

const ERROR = 'throws an error';

function attempt(fn: () => unknown): unknown {
  try {
    fn();
    return 'ok';
  } catch {
    return ERROR;
  }
}

function open(t: TestContext, P: TestPieces): RequestParser {
  let p!: RequestParser;
  t.do('new RequestParser()', () => { p = new P.RequestParser(); });
  return p;
}

/* Delivers data in pieces of size bytes; size 0 sends it all at once. */
function feed(t: TestContext, p: RequestParser, data: string, size = 0): void {
  const step = size || data.length;
  for (let i = 0; i < data.length; i += step) {
    const piece = data.slice(i, i + step);
    t.do(`push(${JSON.stringify(piece)})`, () => p.push(piece));
  }
}

function done(t: TestContext, p: RequestParser, expected: boolean): void {
  t.expect('done()', () => p.done(), expected);
}

/* The request as plain data, to compare and display. */
function view(t: TestContext, p: RequestParser, expected: unknown): void {
  t.expect('request()', () => {
    const r = p.request();
    return { method: r.method, target: r.target, version: r.version, headers: r.headers.entries(), body: r.body };
  }, expected);
}

const GET = 'GET / HTTP/1.1\r\nHost: localhost:42069\r\nUser-Agent: curl/7.81.0\r\nAccept: */*\r\n\r\n';
const GET_VIEW = {
  method: 'GET', target: '/', version: '1.1', body: '',
  headers: [['host', 'localhost:42069'], ['user-agent', 'curl/7.81.0'], ['accept', '*/*']],
};

function post(body: string, length = body.length): string {
  return 'POST /submit HTTP/1.1\r\nHost: localhost:42069\r\nContent-Length: ' + length + '\r\n\r\n' + body;
}

function postView(body: string, length = body.length) {
  return {
    method: 'POST', target: '/submit', version: '1.1', body,
    headers: [['host', 'localhost:42069'], ['content-length', String(length)]],
  };
}

test('GET all at once', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET);
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('GET 3 bytes at a time', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET, 3);
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('GET byte by byte', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET.slice(0, -1), 1);
  /* Only the last LF of the empty line is missing: not done yet. */
  done(t, p, false);
  feed(t, p, GET.slice(-1));
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('Headers without the empty line', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET /a HTTP/1.1\r\nHost: web\r\n', 8);
  done(t, p, false);
  t.expect('request().target', () => p.request().target, '/a');
  t.expect('request().headers.get("host")', () => p.request().headers.get('host'), 'web');
});

test('POST with a body', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('hello world!\n'), 8);
  done(t, p, true);
  view(t, p, postView('hello world!\n'));
});

test('The body can contain CRLF', (t, P) => {
  const body = 'name=ana\r\nnote=hi\r\n\r\nend';
  const p = open(t, P);
  feed(t, p, post(body), 5);
  done(t, p, true);
  view(t, p, postView(body));
});

test('Binary body', (t, P) => {
  /* Bytes that are not text: the start of a PNG, with zero, 0x89, and a CRLF in the middle. */
  const body = '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\xff';
  const p = open(t, P);
  feed(t, p, post(body), 4);
  done(t, p, true);
  t.expect('request().body', () => p.request().body, body);
});

test('Body shorter than Content-Length', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('partial content', 20), 6);
  done(t, p, false);
  t.expect('request().body', () => p.request().body, 'partial content');
  feed(t, p, ' done');
  done(t, p, true);
  t.expect('request().body', () => p.request().body, 'partial content done');
});

test('Body longer than Content-Length', (t, P) => {
  const p = open(t, P);
  t.expect(`push(${JSON.stringify(post('hello world!\n', 5))})`, () => attempt(() => p.push(post('hello world!\n', 5))), ERROR);
});

test('Content-Length 0', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('', 0));
  done(t, p, true);
  view(t, p, postView('', 0));
});

test('Content-Length that is not a number', (t, P) => {
  const data = 'POST /submit HTTP/1.1\r\nContent-Length: five\r\n\r\nhello';
  const p = open(t, P);
  t.expect(`push(${JSON.stringify(data)})`, () => attempt(() => p.push(data)), ERROR);
});

test('Malformed request line', (t, P) => {
  const p = open(t, P);
  t.expect('push("/coffee HTTP/1.1\\r\\nHost: web\\r\\n\\r\\n")', () => attempt(() => p.push('/coffee HTTP/1.1\r\nHost: web\r\n\r\n')), ERROR);
});

test('Malformed header', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET / HTTP/1.1\r\n');
  t.expect('push("Host : web\\r\\n\\r\\n")', () => attempt(() => p.push('Host : web\r\n\r\n')), ERROR);
});

test('push after done', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET);
  done(t, p, true);
  t.expect('push("GET / HTTP/1.1\\r\\n")', () => attempt(() => p.push('GET / HTTP/1.1\r\n')), ERROR);
});

test('CRLF split between two pieces', (t, P) => {
  const p = open(t, P);
  for (const piece of ['GET /x HTTP/1.1\r', '\nHost: web\r', '\n\r', '\n']) feed(t, p, piece);
  done(t, p, true);
  view(t, p, { method: 'GET', target: '/x', version: '1.1', body: '', headers: [['host', 'web']] });
});
