// Testes do RequestParser. Cada teste entrega a mesma requisição em pedaços de tamanho fixo,
// como o TCP entregaria, e confere a requisição montada.

const ERROR = 'lança um erro';

function attempt(fn: () => unknown): unknown {
  try {
    fn();
    return 'ok';
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return ERROR;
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

const GET = 'GET / HTTP/1.1\r\nHost: 192.168.7.10:80\r\nUser-Agent: curl/8.7.1\r\nAccept: */*\r\n\r\n';
const GET_VIEW = {
  method: 'GET', target: '/', version: '1.1', body: '',
  headers: [['host', '192.168.7.10:80'], ['user-agent', 'curl/8.7.1'], ['accept', '*/*']],
};

function post(body: string, length = body.length): string {
  return 'POST /echo HTTP/1.1\r\nHost: 192.168.7.10:80\r\nContent-Length: ' + length + '\r\n\r\n' + body;
}

function postView(body: string, length = body.length) {
  return {
    method: 'POST', target: '/echo', version: '1.1', body,
    headers: [['host', '192.168.7.10:80'], ['content-length', String(length)]],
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
  feed(t, p, post('ping from ana\n'), 8);
  done(t, p, true);
  view(t, p, postView('ping from ana\n'));
});

test('Um GET com Content-Length também tem corpo', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET /echo HTTP/1.1\r\nHost: web\r\nContent-Length: 2\r\n\r\n');
  done(t, p, false);
  feed(t, p, 'oi');
  done(t, p, true);
  view(t, p, { method: 'GET', target: '/echo', version: '1.1', body: 'oi', headers: [['host', 'web'], ['content-length', '2']] });
});

test('O corpo pode ter CRLF', (t, P) => {
  const body = 'name=ana\r\nnote=oi\r\n\r\nfim';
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
  feed(t, p, post('only part', 15), 6);
  done(t, p, false);
  t.expect('request().body', () => p.request().body, 'only part');
  feed(t, p, ' of it');
  done(t, p, true);
  t.expect('request().body', () => p.request().body, 'only part of it');
});

test('Corpo maior que o Content-Length', (t, P) => {
  const p = open(t, P);
  t.expect(`push(${JSON.stringify(post('ping from ana\n', 5))})`, () => attempt(() => p.push(post('ping from ana\n', 5))), ERROR);
  /* A sobra também pode chegar num pedaço depois do começo do corpo. */
  const late = open(t, P);
  feed(t, late, post('pin', 5));
  t.expect('push("g from ana\\n")', () => attempt(() => late.push('g from ana\n')), ERROR);
  // Sem Content-Length não há corpo, e qualquer byte depois da linha vazia já é demais.
  const none = open(t, P);
  t.expect(`push(${JSON.stringify(GET + 'oi')})`, () => attempt(() => none.push(GET + 'oi')), ERROR);
});

test('Content-Length 0', (t, P) => {
  const p = open(t, P);
  feed(t, p, post('', 0));
  done(t, p, true);
  view(t, p, postView('', 0));
});

test('Content-Length que não é número', (t, P) => {
  /* Só dígitos valem: parseInt leria 5 em '5abc', e Number aceitaria '-5' e '+5'. Dois campos
     diferentes viram a lista '5, 6', que também não é um tamanho. */
  for (const field of ['cinco', '5abc', '-5', '+5', '5\r\nContent-Length: 6']) {
    const data = 'POST /echo HTTP/1.1\r\nContent-Length: ' + field + '\r\n\r\nhello';
    const p = open(t, P);
    t.expect(`push(${JSON.stringify(data)})`, () => attempt(() => p.push(data)), ERROR);
    /* Nem é preciso o corpo chegar para saber. */
    const early = data.slice(0, -'hello'.length);
    const q = open(t, P);
    t.expect(`push(${JSON.stringify(early)})`, () => attempt(() => q.push(early)), ERROR);
  }
  // Number leria estes como 0, 5 e 5, e nenhum deles é feito só de dígitos.
  for (const field of ['', '0x5', '5.0']) {
    const data = 'POST /echo HTTP/1.1\r\nContent-Length: ' + field + '\r\n\r\n';
    const p = open(t, P);
    t.expect(`push(${JSON.stringify(data)})`, () => attempt(() => p.push(data)), ERROR);
  }
});

test('Linha de pedido malformada', (t, P) => {
  const p = open(t, P);
  t.expect('push("/notes HTTP/1.1\\r\\nHost: web\\r\\n\\r\\n")', () => attempt(() => p.push('/notes HTTP/1.1\r\nHost: web\r\n\r\n')), ERROR);
});

test('Cabeçalho malformado', (t, P) => {
  const p = open(t, P);
  feed(t, p, 'GET / HTTP/1.1\r\n');
  t.expect('push("Host : web\\r\\n\\r\\n")', () => attempt(() => p.push('Host : web\r\n\r\n')), ERROR);
});

test('push depois de pronta', (t, P) => {
  const p = open(t, P);
  feed(t, p, GET);
  done(t, p, true);
  t.expect('push("GET / HTTP/1.1\\r\\n")', () => attempt(() => p.push('GET / HTTP/1.1\r\n')), ERROR);
});

test('CRLF partido entre dois pedaços', (t, P) => {
  const p = open(t, P);
  for (const piece of ['GET /x HTTP/1.1\r', '\nHost: web\r', '\n\r', '\n']) feed(t, p, piece);
  done(t, p, true);
  view(t, p, { method: 'GET', target: '/x', version: '1.1', body: '', headers: [['host', 'web']] });
});
