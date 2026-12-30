// PersistentConnection tests. The destination keeps what was written and how many times it was
// closed; each test's handler records the requests it received, in order.

const BAD_REQUEST = 'HTTP/1.1 400 Bad Request\r\ncontent-length: 11\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nBad Request';
const SERVER_ERROR = 'HTTP/1.1 500 Internal Server Error\r\ncontent-length: 21\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nInternal Server Error';

interface Server {
  conn: PersistentConnection;
  pushes: string[];
  closes: number;
  calls: string[];
}

function get(target: string, extra = ''): string {
  return 'GET ' + target + ' HTTP/1.1\r\nHost: web\r\n' + extra + '\r\n';
}

function post(target: string, body: string): string {
  return 'POST ' + target + ' HTTP/1.1\r\nHost: web\r\nContent-Length: ' + body.length + '\r\n\r\n' + body;
}

/* The handler sends only Content-Length: with no Connection: close in the response, the connection goes on. */
function hello(req: HTTPRequest, w: ResponseWriter, P: TestPieces): void {
  const body = 'hi from ' + req.target;
  const headers = new P.Headers();
  headers.set('Content-Length', String(body.length));
  w.writeStatusLine(200);
  w.writeHeaders(headers);
  w.writeBody(body);
}

const OK = (target: string) => {
  const body = 'hi from ' + target;
  return `HTTP/1.1 200 OK\r\ncontent-length: ${body.length}\r\n\r\n${body}`;
};

function serve(P: TestPieces, handler: (req: HTTPRequest, w: ResponseWriter) => void): Server {
  const s = { pushes: [], closes: 0, calls: [] } as unknown as Server;
  s.conn = new P.PersistentConnection(
    (req, w) => {
      s.calls.push(req.method + ' ' + req.target + (req.body ? ' ' + JSON.stringify(req.body) : ''));
      handler(req, w);
    },
    { push: d => s.pushes.push(String(d)), close: () => { s.closes++; } },
  );
  return s;
}

function open(t: TestContext, P: TestPieces, handler: (req: HTTPRequest, w: ResponseWriter) => void = (req, w) => hello(req, w, P), label = 'answers 200'): Server {
  let s!: Server;
  t.do(`new PersistentConnection(handler that ${label}, out)`, () => { s = serve(P, handler); });
  return s;
}

function receive(t: TestContext, s: Server, data: string, size = 0): void {
  const step = size || data.length;
  for (let i = 0; i < data.length; i += step) {
    const piece = data.slice(i, i + step);
    t.do(`receive(${JSON.stringify(piece)})`, () => s.conn.receive(piece));
  }
}

function check(t: TestContext, s: Server, expected: { calls: string[]; out: string; closes: number }): void {
  t.expect('handler calls', () => s.calls, expected.calls);
  t.expect('what went to out', () => s.pushes.join(''), expected.out);
  t.expect('times out.close() was called', () => s.closes, expected.closes);
}

test('Two requests, one after the other', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  receive(t, s, get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('Two requests in one piece', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('Two requests, one byte at a time', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + get('/b'), 1);
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('A request and a half', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'GET /b HTTP/1.1\r\nHo');
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  receive(t, s, 'st: web\r\n\r\n');
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('The body is not a request', (t, P) => {
  /* The body looks like a request, but Content-Length says it is a body. */
  const body = get('/admin');
  const s = open(t, P);
  receive(t, s, post('/echo', body) + get('/b'));
  check(t, s, { calls: ['POST /echo ' + JSON.stringify(body), 'GET /b'], out: OK('/echo') + OK('/b'), closes: 0 });
});

test('Cut anywhere, the same output', (t, P) => {
  const data = get('/a') + post('/echo', 'name=ana\r\n\r\nend') + get('/b', 'Connection: close\r\n') + get('/c');
  const expected = OK('/a') + OK('/echo') + OK('/b');
  t.expect('the first cuts that changed the output', () => {
    const wrong: number[] = [];
    for (let cut = 1; cut < data.length; cut++) {
      const s = serve(P, (req, w) => hello(req, w, P));
      s.conn.receive(data.slice(0, cut));
      s.conn.receive(data.slice(cut));
      if (s.pushes.join('') !== expected || s.closes !== 1) wrong.push(cut);
    }
    return wrong.slice(0, 5);
  }, []);
});

test('Connection: close closes after the response', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a', 'Connection: close\r\n') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
  receive(t, s, get('/c'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
});

test('keep-alive goes on, and close may be in a list', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a', 'Connection: keep-alive\r\n'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  /* The value is a list, and the options are case-insensitive (RFC 9110, section 7.6.1). */
  receive(t, s, get('/b', 'Connection: Foo, Close\r\n'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 1 });
  /* An option that only contains the word is another option, and the space after the comma is optional. */
  const other = open(t, P);
  receive(t, other, get('/a', 'Connection: x-close\r\n') + get('/b', 'Connection: Foo,Close\r\n') + get('/c'));
  check(t, other, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 1 });
});

test('No Host: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET /a HTTP/1.1\r\nAccept: */*\r\n\r\n' + get('/b'));
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // The headers have ended, and that is enough to refuse: the body need not arrive.
  const early = open(t, P);
  receive(t, early, 'POST /echo HTTP/1.1\r\nContent-Length: 5\r\n\r\n');
  check(t, early, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Content-Length with Transfer-Encoding: 400', (t, P) => {
  /* The refusal goes out at the end of the headers, without waiting for a body nobody can measure. */
  const s = open(t, P);
  receive(t, s, 'POST / HTTP/1.1\r\nHost: web\r\nContent-Length: 29\r\nTransfer-Encoding: chunked\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  receive(t, s, '0\r\n\r\nGET /admin HTTP/1.1\r\nX: ');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Malformed Content-Length: 400', (t, P) => {
  /* Only digits count, and the refusal does not wait for the body. */
  for (const length of ['5abc', '-5', '+5']) {
    const s = open(t, P);
    receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nContent-Length: ' + length + '\r\n\r\n');
    check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
  // Number would read 0, 5, and 5 from the first three, and two different fields become the list '5, 6'.
  for (const length of ['', '0x5', '5.0', '5\r\nContent-Length: 6']) {
    const s = open(t, P);
    receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nContent-Length: ' + length + '\r\n\r\n');
    check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
});

test('Transfer-Encoding alone: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // Any Transfer-Encoding, not only the word chunked, and even with an empty value.
  for (const value of ['gzip, chunked', '']) {
    const other = open(t, P);
    receive(t, other, 'POST /echo HTTP/1.1\r\nHost: web\r\nTransfer-Encoding: ' + value + '\r\n\r\n');
    check(t, other, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
});

test('The second request is malformed', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'get /b HTTP/1.1\r\nHost: web\r\n\r\n' + get('/c'));
  check(t, s, { calls: ['GET /a'], out: OK('/a') + BAD_REQUEST, closes: 1 });
});

test('Handler breaks before writing: 500', (t, P) => {
  const s = open(t, P, req => { throw new Error('database down'); }, 'throws an error');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: SERVER_ERROR, closes: 1 });
});

test('Handler that starts with the body: 500', (t, P) => {
  // The writer refuses the body before the status, and nothing went to out: there is still time for a 500.
  const s = open(t, P, (req, w) => w.writeBody('hi'), 'writes the body first');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: SERVER_ERROR, closes: 1 });
});

test('Handler that writes nothing', (t, P) => {
  // It did not throw: there is no 500, and the connection goes on.
  const s = open(t, P, () => {}, 'writes nothing');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: '', closes: 0 });
});

test('Handler breaks after writing', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    throw new Error('broke halfway');
  }, 'writes the status and throws');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: 'HTTP/1.1 200 OK\r\n', closes: 1 });
});

test('The client closes between requests', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a'));
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
  t.do('end()', () => s.conn.end());
  receive(t, s, get('/b'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
});

test('The client closes in the middle of a request', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'GET /b HTTP/1.1\r\nHo');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /a'], out: OK('/a') + BAD_REQUEST, closes: 1 });
  /* A single byte is already half a request. */
  const one = open(t, P);
  receive(t, one, 'G');
  t.do('end()', () => one.conn.end());
  check(t, one, { calls: [], out: BAD_REQUEST, closes: 1 });
});
