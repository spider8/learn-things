// Testes do parseRequestLine. Cada teste chama a função com o que "chegou até agora" e confere
// a linha e quantos bytes foram consumidos.

const ERROR = 'lança um erro';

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

test('GET da raiz', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r\n', line('GET', '/', 16));
});

test('Só a primeira linha é consumida', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r\nHost: 192.168.7.10:80\r\nUser-Agent: curl/8.7.1\r\n\r\n', line('GET', '/', 16));
});

test('Alvo com caminho e consulta', (t, P) => {
  parse(t, P, 'GET /notes?tag=tcp&sort=new HTTP/1.1\r\nHost: web\r\n\r\n', line('GET', '/notes?tag=tcp&sort=new', 38));
});

test('POST e DELETE', (t, P) => {
  parse(t, P, 'POST /notes HTTP/1.1\r\n', line('POST', '/notes', 22));
  parse(t, P, 'DELETE /notes/7 HTTP/1.1\r\n', line('DELETE', '/notes/7', 26));
});

test('Qualquer palavra em maiúsculas é um método', (t, P) => {
  parse(t, P, 'PURGE /notes HTTP/1.1\r\n', line('PURGE', '/notes', 23));
});

test('O alvo não precisa começar com barra', (t, P) => {
  parse(t, P, 'GET http://web/notes HTTP/1.1\r\n', line('GET', 'http://web/notes', 31));
  parse(t, P, 'CONNECT web:443 HTTP/1.1\r\n', line('CONNECT', 'web:443', 26));
});

test('A linha chega aos pedaços', (t, P) => {
  /* Como o TCP entregaria: um pedaço maior de cada vez, e só o último tem o CRLF inteiro. */
  const full = 'GET /a HTTP/1.1\r\nHost: web\r\n';
  for (const n of [0, 3, 7, 15, 16]) parse(t, P, full.slice(0, n), { line: null, consumed: 0 });
  parse(t, P, full.slice(0, 17), line('GET', '/a', 17));
  // Sem o CRLF ainda não há o que julgar, nem uma linha que começa mal.
  parse(t, P, 'get /a', { line: null, consumed: 0 });
});

test('CR sem LF ainda não fecha a linha', (t, P) => {
  parse(t, P, 'GET / HTTP/1.1\r', { line: null, consumed: 0 });
  parse(t, P, 'GET / HTTP/1.1\r\n', line('GET', '/', 16));
  // E um LF sozinho não é um CRLF.
  parse(t, P, 'GET / HTTP/1.1\n', { line: null, consumed: 0 });
});

test('Partes de menos', (t, P) => {
  parse(t, P, '/notes HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET HTTP/1.1\r\n', ERROR);
});

test('Partes de mais', (t, P) => {
  parse(t, P, 'GET /a /b HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET / HTTP/1.1 extra\r\n', ERROR);
});

test('Dois espaços seguidos', (t, P) => {
  parse(t, P, 'GET  / HTTP/1.1\r\n', ERROR);
  /* São três partes, mas a do meio, o alvo, está vazia. */
  parse(t, P, 'GET  HTTP/1.1\r\n', ERROR);
});

test('Espaço nas pontas, ou uma tabulação entre as partes', (t, P) => {
  parse(t, P, ' GET / HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET / HTTP/1.1 \r\n', ERROR);
  parse(t, P, 'GET\t/ HTTP/1.1\r\n', ERROR);
});

test('Método em minúsculas', (t, P) => {
  parse(t, P, 'get / HTTP/1.1\r\n', ERROR);
});

test('Método vazio', (t, P) => {
  /* A linha começa pelo espaço: são três partes, e a primeira não tem nada. */
  parse(t, P, ' / HTTP/1.1\r\n', ERROR);
});

test('Método com dígito ou símbolo', (t, P) => {
  parse(t, P, 'G3T / HTTP/1.1\r\n', ERROR);
  parse(t, P, 'GET-X / HTTP/1.1\r\n', ERROR);
});

test('Outras versões', (t, P) => {
  parse(t, P, 'GET / HTTP/1.0\r\n', ERROR);
  parse(t, P, 'GET / HTTP/2\r\n', ERROR);
  parse(t, P, 'GET / http/1.1\r\n', ERROR);
});

test('A versão é só o número', (t, P) => {
  t.expect('parseRequestLine("OPTIONS * HTTP/1.1\\r\\n").line.version',
    () => attempt(() => (P.parseRequestLine('OPTIONS * HTTP/1.1\r\n').line as RequestLine | null)?.version), '1.1');
  parse(t, P, 'OPTIONS * HTTP/1.1\r\n', line('OPTIONS', '*', 20));
});
