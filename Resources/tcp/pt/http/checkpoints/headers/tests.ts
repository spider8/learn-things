// Testes do Headers. Cada teste cria um Headers vazio, alimenta parse com o que chegou e
// confere o que ele devolveu e o que ficou guardado.

const ERROR = 'lança um erro';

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

test('Um campo e a linha vazia', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host: 192.168.7.10:80\r\n\r\n', { n: 23, done: false });
  get(t, h, 'host', '192.168.7.10:80');
  parse(t, h, '\r\n', { n: 2, done: true });
});

test('Espaços nas pontas', (t, P) => {
  const h = open(t, P);
  parse(t, h, '       Host: 192.168.7.10:80       \r\n\r\n', { n: 37, done: false });
  get(t, h, 'host', '192.168.7.10:80');
});

test('O campo ainda não chegou inteiro', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host: local', { n: 0, done: false });
  get(t, h, 'host', undefined);
  parse(t, h, 'Host: localhost\r', { n: 0, done: false });
  parse(t, h, 'Host: localhost\r\n', { n: 17, done: false });
  get(t, h, 'host', 'localhost');
  // Um LF sozinho não é um CRLF: a linha continua.
  parse(t, h, 'Accept: */*\n', { n: 0, done: false });
});

test('Espaço antes dos dois-pontos', (t, P) => {
  const h = open(t, P);
  parse(t, h, '       Host : 192.168.7.10:80       \r\n\r\n', ERROR);
});

test('Linha sem dois-pontos', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Host localhost\r\n\r\n', ERROR);
  // Só o CRLF sozinho encerra a seção. Uma linha de espaços é mais uma linha sem dois-pontos.
  parse(t, open(t, P), '  \r\n\r\n', ERROR);
});

test('Caractere inválido no nome', (t, P) => {
  parse(t, open(t, P), 'User@Agent: ana/1.0\r\n\r\n', ERROR);
  parse(t, open(t, P), 'User Agent: curl\r\n\r\n', ERROR);
  parse(t, open(t, P), 'Host,Accept: web\r\n\r\n', ERROR);
  parse(t, open(t, P), ': sem nome\r\n\r\n', ERROR);
});

test('Os símbolos permitidos no nome', (t, P) => {
  const h = open(t, P);
  parse(t, h, "X_1!#$%&'*+-.^`|~: ok\r\n", { n: 23, done: false });
  get(t, h, "x_1!#$%&'*+-.^`|~", 'ok');
  /* Um byte fora do ASCII e um parêntese não entram num nome. */
  parse(t, open(t, P), 'T\xEDtulo: a\r\n', ERROR);
  parse(t, open(t, P), 'X(1): a\r\n', ERROR);
});

test('Nomes sem diferença de maiúsculas', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Content-Type: text/html\r\n', { n: 25, done: false });
  get(t, h, 'content-type', 'text/html');
  get(t, h, 'CONTENT-TYPE', 'text/html');
  t.expect('entries()', () => h.entries(), [['content-type', 'text/html']]);
});

test('Vários campos em sequência', (t, P) => {
  const h = open(t, P);
  let data = 'Host: web\r\nUser-Agent: curl/8.7.1\r\nAccept: */*\r\n\r\n{"body": true}';
  /* Como o RequestParser faria: chama parse até done, jogando fora o que foi consumido. */
  for (const n of [11, 24, 13]) {
    parse(t, h, data, { n, done: false });
    data = data.slice(n);
  }
  parse(t, h, data, { n: 2, done: true });
  t.expect('entries()', () => h.entries(), [['host', 'web'], ['user-agent', 'curl/8.7.1'], ['accept', '*/*']]);
});

test('Campo repetido vira lista', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'Accept: text/html\r\n', { n: 19, done: false });
  parse(t, h, 'Accept: image/png\r\n', { n: 19, done: false });
  parse(t, h, 'accept: */*\r\n', { n: 13, done: false });
  get(t, h, 'Accept', 'text/html, image/png, */*');
  t.expect('entries().length', () => h.entries().length, 1);
  // Um valor vazio ainda é um valor: '', e não um campo ausente.
  parse(t, h, 'Content-Length:\r\n', { n: 17, done: false });
  parse(t, h, 'Content-Length: 5\r\n', { n: 19, done: false });
  get(t, h, 'content-length', ', 5');
});

test('Valor vazio e valor com dois-pontos', (t, P) => {
  const h = open(t, P);
  parse(t, h, 'X-Vazio:\r\n', { n: 10, done: false });
  get(t, h, 'x-vazio', '');
  /* O espaço depois dos dois-pontos é opcional. */
  parse(t, h, 'Accept:*/*\r\n', { n: 12, done: false });
  get(t, h, 'accept', '*/*');
  parse(t, h, 'Referer: http://web:8080/a\r\n', { n: 28, done: false });
  get(t, h, 'referer', 'http://web:8080/a');
});

test('set, replace e delete', (t, P) => {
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

test('A ordem é a da primeira aparição', (t, P) => {
  const h = open(t, P);
  t.do('set("B", "1")', () => h.set('B', '1'));
  t.do('set("A", "2")', () => h.set('A', '2'));
  t.do('set("b", "3")', () => h.set('b', '3'));
  t.expect('entries()', () => h.entries(), [['b', '1, 3'], ['a', '2']]);
});

test('replace não muda a ordem', (t, P) => {
  const h = open(t, P);
  t.do('set("Host", "web")', () => h.set('Host', 'web'));
  t.do('set("Accept", "text/html")', () => h.set('Accept', 'text/html'));
  t.do('replace("Host", "bia")', () => h.replace('Host', 'bia'));
  t.expect('entries()', () => h.entries(), [['host', 'bia'], ['accept', 'text/html']]);
});
