// HTTPConnection tests. The destination keeps what was written and how many times it was
// closed; each test's handler records the requests it received.

const BAD_REQUEST = 'HTTP/1.1 400 Bad Request\r\ncontent-length: 11\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nBad Request';
const SERVER_ERROR = 'HTTP/1.1 500 Internal Server Error\r\ncontent-length: 21\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nInternal Server Error';
const GET = 'GET /notes HTTP/1.1\r\nHost: web\r\n\r\n';

interface Server {
  conn: HTTPConnection;
  pushes: string[];
  closes: number;
  calls: string[];
}

/* The default handler answers 200 with the requested target; other tests change the behavior. */
function hello(req: HTTPRequest, w: ResponseWriter, P: TestPieces): void {
  const body = 'hi from ' + req.target;
  w.writeStatusLine(200);
  w.writeHeaders(P.defaultHeaders(body.length));
  w.writeBody(body);
}

function open(t: TestContext, P: TestPieces, handler: (req: HTTPRequest, w: ResponseWriter) => void = (req, w) => hello(req, w, P), label = 'answers 200'): Server {
  const s = { pushes: [], closes: 0, calls: [] } as unknown as Server;
  t.do(`new HTTPConnection(handler that ${label}, out)`, () => {
    s.conn = new P.HTTPConnection(
      (req, w) => {
        s.calls.push(req.method + ' ' + req.target + (req.body ? ' ' + JSON.stringify(req.body) : ''));
        handler(req, w);
      },
      { push: d => s.pushes.push(String(d)), close: () => { s.closes++; } },
    );
  });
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

const OK = (target: string) => {
  const body = 'hi from ' + target;
  return `HTTP/1.1 200 OK\r\ncontent-length: ${body.length}\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\n${body}`;
};

test('Whole request, response, and close', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('Request byte by byte', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET.slice(0, -1), 1);
  check(t, s, { calls: [], out: '', closes: 0 });
  receive(t, s, GET.slice(-1));
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('POST with a body', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'POST /echo HTTP/1.1\r\nContent-Length: 7\r\n\r\nana\r\nbi', 6);
  check(t, s, { calls: ['POST /echo "ana\\r\\nbi"'], out: OK('/echo'), closes: 1 });
});

test('Malformed request: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'get /notes HTTP/1.1\r\nHost: web\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // Bytes left over after the request are an error of the parser too.
  const extra = open(t, P);
  receive(t, extra, GET + 'hi');
  check(t, extra, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Malformed header: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET / HTTP/1.1\r\nHost : web\r\n\r\n', 10);
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Handler breaks before writing: 500', (t, P) => {
  const s = open(t, P, () => { throw new Error('database is down'); }, 'throws an error');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: SERVER_ERROR, closes: 1 });
});

test('Handler that starts with the body: 500', (t, P) => {
  // The writer refuses the body before the status, and nothing went to out: there is still time for a 500.
  const s = open(t, P, (req, w) => w.writeBody('hi'), 'writes the body first');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: SERVER_ERROR, closes: 1 });
});

test('Handler that writes nothing', (t, P) => {
  // It did not throw: there is no 500, only the close.
  const s = open(t, P, () => {}, 'writes nothing');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: '', closes: 1 });
});

test('Handler breaks after writing', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    throw new Error('broke halfway');
  }, 'writes the status and throws');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: 'HTTP/1.1 200 OK\r\n', closes: 1 });
});

test('The handler can send chunked', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    const h = new P.Headers();
    h.set('Transfer-Encoding', 'chunked');
    w.writeHeaders(h);
    const body = new P.ChunkedBody(w);
    body.write('hi');
    body.end();
  }, 'answers in chunked');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: 'HTTP/1.1 200 OK\r\ntransfer-encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n', closes: 1 });
});

test('Client closes in the middle of the request: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET /notes HTTP/1.1\r\nHo');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  /* A single byte is already half a request. */
  const one = open(t, P);
  receive(t, one, 'G');
  t.do('end()', () => one.conn.end());
  check(t, one, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Client closes without sending anything', (t, P) => {
  const s = open(t, P);
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: '', closes: 1 });
  /* The connection is already closed: neither another end() nor a late request changes anything. */
  t.do('end()', () => s.conn.end());
  receive(t, s, GET);
  check(t, s, { calls: [], out: '', closes: 1 });
  // An empty piece brings no bytes: nothing has arrived yet.
  const empty = open(t, P);
  t.do('receive("")', () => empty.conn.receive(''));
  t.do('end()', () => empty.conn.end());
  check(t, empty, { calls: [], out: '', closes: 1 });
});

test('Nothing after closing', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET);
  receive(t, s, GET);
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('After a 400, nothing more', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET / HTTP/1.0\r\n');
  receive(t, s, 'Host: web\r\n\r\n');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});
