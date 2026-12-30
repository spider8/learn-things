// ChunkedBody tests. Each test sets up a reference ResponseWriter that has already written the
// status and the headers, and checks only the bytes of the body.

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

interface Out { pushes: string[]; head: number }

function open(t: TestContext, P: TestPieces): { body: ChunkedBody; out: Out } {
  const out: Out = { pushes: [], head: 0 };
  const w = new P.ResponseWriter({ push: d => out.pushes.push(String(d)), close: () => {} });
  w.writeStatusLine(200);
  const h = new P.Headers();
  h.set('Transfer-Encoding', 'chunked');
  w.writeHeaders(h);
  out.head = out.pushes.join('').length;
  let body!: ChunkedBody;
  t.do('new ChunkedBody(w)', () => { body = new P.ChunkedBody(w); });
  return { body, out };
}

function written(t: TestContext, out: Out, expected: string): void {
  t.expect('body written', () => out.pushes.join('').slice(out.head), expected);
}

function write(t: TestContext, body: ChunkedBody, data: string): void {
  t.do(`write(${JSON.stringify(data)})`, () => body.write(data));
}

test('One chunk', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'hello');
  written(t, out, '5\r\nhello\r\n');
});

test('Size in hexadecimal', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'abcdefghijklmnopqrstuvwxyz');
  written(t, out, '1a\r\nabcdefghijklmnopqrstuvwxyz\r\n');
});

test('255 and 256 bytes', (t, P) => {
  const a = 'x'.repeat(255), b = 'y'.repeat(256);
  const { body, out } = open(t, P);
  t.do('write("x" × 255)', () => body.write(a));
  t.do('write("y" × 256)', () => body.write(b));
  written(t, out, 'ff\r\n' + a + '\r\n100\r\n' + b + '\r\n');
});

test('The size counts the CRLF inside', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, '{"id": 0}\r\n');
  written(t, out, 'b\r\n{"id": 0}\r\n\r\n');
});

test('An empty chunk is not written', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'hi');
  write(t, body, '');
  written(t, out, '2\r\nhi\r\n');
});

test('End without trailers', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'hello world');
  t.do('end()', () => body.end());
  written(t, out, 'b\r\nhello world\r\n0\r\n\r\n');
});

test('End with trailers', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'hello world');
  t.do('end(x-content-length: 11, x-origin: web)', () => {
    const trailers = new P.Headers();
    trailers.set('X-Content-Length', '11');
    trailers.set('X-Origin', 'web');
    body.end(trailers);
  });
  written(t, out, 'b\r\nhello world\r\n0\r\nx-content-length: 11\r\nx-origin: web\r\n\r\n');
});

test('Empty body', (t, P) => {
  const { body, out } = open(t, P);
  t.do('end()', () => body.end());
  written(t, out, '0\r\n\r\n');
  // Trailers with no field at all: still one empty line, not two.
  const none = open(t, P);
  t.do('end(new Headers())', () => none.body.end(new P.Headers()));
  written(t, none.out, '0\r\n\r\n');
});

test('Several lines, one per chunk', (t, P) => {
  const { body, out } = open(t, P);
  let expected = '';
  for (let i = 0; i < 4; i++) {
    const line = `{"id": ${i}}\n`;
    write(t, body, line);
    expected += line.length.toString(16) + '\r\n' + line + '\r\n';
  }
  t.do('end()', () => body.end());
  written(t, out, expected + '0\r\n\r\n');
});

test('Nothing after the end', (t, P) => {
  const { body, out } = open(t, P);
  write(t, body, 'a');
  t.do('end()', () => body.end());
  t.expect('write("b")', () => attempt(() => body.write('b')), ERROR);
  t.expect('end()', () => attempt(() => body.end()), ERROR);
  written(t, out, '1\r\na\r\n0\r\n\r\n');
});
