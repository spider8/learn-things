// Testes do RequestParser. Como o leitor do curso, cada teste entrega a mesma requisição em
// pedaços de tamanho fixo, e confere a requisição montada.

const ERRO = 'lança um erro';

function attempt(fn: () => unknown): unknown {
  try {
    fn();
    return 'ok';
  } catch {
    return ERRO;
  }
}

function open(t: TestContext, P: TestPieces): RequestParser {
  let p!: RequestParser;
  t.do('new RequestParser()', () => { p = new P.RequestParser(); });
  return p;
}

/* Entrega data em pedaços de size bytes; size 0 manda tudo de uma vez. */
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

/* A requisição como dado simples, para comparar e mostrar. */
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

test('GET de uma vez', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET);
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('GET de 3 em 3 bytes', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET, 3);
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('GET byte a byte', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET.slice(0, -1), 1);
  /* Falta só o último LF da linha vazia: ainda não está pronta. */
  done(t, p, false);
  feed(t, p, GET.slice(-1));
  done(t, p, true);
  view(t, p, GET_VIEW);
});

test('Cabeçalhos sem a linha vazia', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET /a HTTP/1.1\r\nHost: web\r\n', 8);
  done(t, p, false);
  t.expect('request().target', () => p.request().target, '/a');
  t.expect('request().headers.get("host")', () => p.request().headers.get('host'), 'web');
});

test('POST com corpo', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('hello world!\n'), 8);
  done(t, p, true);
  view(t, p, postView('hello world!\n'));
});

test('O corpo pode ter CRLF', (t, P) => {
  const body = 'nome=ana\r\nrecado=oi\r\n\r\nfim';
  const p = open(t, P);
  feed(t, p, post(body), 5);
  done(t, p, true);
  view(t, p, postView(body));
});

test('Corpo binário', (t, P) => {
  /* Bytes que não são texto: o começo de um PNG, com zero, 0x89 e um CRLF no meio. */
  const body = '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\xff';
  const p = open(t, P);
  feed(t, p, post(body), 4);
  done(t, p, true);
  t.expect('request().body', () => p.request().body, body);
});

test('Corpo menor que o Content-Length', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('partial content', 20), 6);
  done(t, p, false);
  t.expect('request().body', () => p.request().body, 'partial content');
  feed(t, p, ' done');
  done(t, p, true);
  t.expect('request().body', () => p.request().body, 'partial content done');
});

test('Corpo maior que o Content-Length', (t, P) => {
  const p = open(t, P);
  t.expect(`push(${JSON.stringify(post('hello world!\n', 5))})`, () => attempt(() => p.push(post('hello world!\n', 5))), ERRO);
});

test('Content-Length 0', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('', 0));
  done(t, p, true);
  view(t, p, postView('', 0));
});

test('Content-Length que não é número', (t, P) => {
  const data = 'POST /submit HTTP/1.1\r\nContent-Length: cinco\r\n\r\nhello';
  const p = open(t, P);
  t.expect(`push(${JSON.stringify(data)})`, () => attempt(() => p.push(data)), ERRO);
});

test('Linha de pedido malformada', (t, P) => {
  const p = open(t, P);
  t.expect('push("/coffee HTTP/1.1\\r\\nHost: web\\r\\n\\r\\n")', () => attempt(() => p.push('/coffee HTTP/1.1\r\nHost: web\r\n\r\n')), ERRO);
});

test('Cabeçalho malformado', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET / HTTP/1.1\r\n');
  t.expect('push("Host : web\\r\\n\\r\\n")', () => attempt(() => p.push('Host : web\r\n\r\n')), ERRO);
});

test('push depois de pronta', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET);
  done(t, p, true);
  t.expect('push("GET / HTTP/1.1\\r\\n")', () => attempt(() => p.push('GET / HTTP/1.1\r\n')), ERRO);
});

test('CRLF partido entre dois pedaços', (t, P) => {
  const p = open(t, P);
  for (const piece of ['GET /x HTTP/1.1\r', '\nHost: web\r', '\n\r', '\n']) feed(t, p, piece);
  done(t, p, true);
  view(t, p, { method: 'GET', target: '/x', version: '1.1', body: '', headers: [['host', 'web']] });
});
