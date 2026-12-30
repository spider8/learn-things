// Testes do PersistentConnection. O destino guarda o que foi escrito e quantas vezes foi fechado; o
// handler de cada teste anota as requisições que recebeu, na ordem.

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

/* O handler manda só o Content-Length: sem Connection: close na resposta, a conexão continua. */
function hello(req: HTTPRequest, w: ResponseWriter, P: TestPieces): void {
  const body = 'oi de ' + req.target;
  const headers = new P.Headers();
  headers.set('Content-Length', String(body.length));
  w.writeStatusLine(200);
  w.writeHeaders(headers);
  w.writeBody(body);
}

const OK = (target: string) => {
  const body = 'oi de ' + target;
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

function open(t: TestContext, P: TestPieces, handler: (req: HTTPRequest, w: ResponseWriter) => void = (req, w) => hello(req, w, P), label = 'responde 200'): Server {
  let s!: Server;
  t.do(`new PersistentConnection(handler que ${label}, out)`, () => { s = serve(P, handler); });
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
  t.expect('chamadas do handler', () => s.calls, expected.calls);
  t.expect('o que saiu em out', () => s.pushes.join(''), expected.out);
  t.expect('vezes que out.close() foi chamado', () => s.closes, expected.closes);
}

test('Dois pedidos, um depois do outro', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  receive(t, s, get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('Dois pedidos num pedaço só', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('Dois pedidos, um byte por vez', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + get('/b'), 1);
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('Um pedido e meio', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'GET /b HTTP/1.1\r\nHo');
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  receive(t, s, 'st: web\r\n\r\n');
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 0 });
});

test('O corpo não é um pedido', (t, P) => {
  /* O corpo tem a cara de um pedido, mas o Content-Length diz que ele é corpo. */
  const body = get('/admin');
  const s = open(t, P);
  receive(t, s, post('/echo', body) + get('/b'));
  check(t, s, { calls: ['POST /echo ' + JSON.stringify(body), 'GET /b'], out: OK('/echo') + OK('/b'), closes: 0 });
});

test('Cortado em qualquer ponto, a mesma saída', (t, P) => {
  const data = get('/a') + post('/echo', 'nome=ana\r\n\r\nfim') + get('/b', 'Connection: close\r\n') + get('/c');
  const expected = OK('/a') + OK('/echo') + OK('/b');
  t.expect('os primeiros cortes que mudaram a saída', () => {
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

test('Connection: close fecha depois da resposta', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a', 'Connection: close\r\n') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
  receive(t, s, get('/c'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
});

test('keep-alive continua, e close pode vir numa lista', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a', 'Connection: keep-alive\r\n'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 0 });
  /* O valor é uma lista, e as opções não diferenciam maiúsculas (RFC 9110, seção 7.6.1). */
  receive(t, s, get('/b', 'Connection: Foo, Close\r\n'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 1 });
  /* Uma opção que só contém a palavra é outra opção, e o espaço depois da vírgula é opcional. */
  const other = open(t, P);
  receive(t, other, get('/a', 'Connection: x-close\r\n') + get('/b', 'Connection: Foo,Close\r\n') + get('/c'));
  check(t, other, { calls: ['GET /a', 'GET /b'], out: OK('/a') + OK('/b'), closes: 1 });
});

test('Sem Host: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET /a HTTP/1.1\r\nAccept: */*\r\n\r\n' + get('/b'));
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // Os cabeçalhos terminaram, e isso basta para recusar: o corpo não precisa chegar.
  const early = open(t, P);
  receive(t, early, 'POST /echo HTTP/1.1\r\nContent-Length: 5\r\n\r\n');
  check(t, early, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Content-Length com Transfer-Encoding: 400', (t, P) => {
  /* A recusa sai no fim dos cabeçalhos, sem esperar um corpo que não se sabe medir. */
  const s = open(t, P);
  receive(t, s, 'POST / HTTP/1.1\r\nHost: web\r\nContent-Length: 29\r\nTransfer-Encoding: chunked\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  receive(t, s, '0\r\n\r\nGET /admin HTTP/1.1\r\nX: ');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Content-Length malformado: 400', (t, P) => {
  /* Só dígitos valem, e a recusa não espera o corpo. */
  for (const length of ['5abc', '-5', '+5']) {
    const s = open(t, P);
    receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nContent-Length: ' + length + '\r\n\r\n');
    check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
  // Number leria 0, 5 e 5 nos três primeiros, e dois campos diferentes viram a lista '5, 6'.
  for (const length of ['', '0x5', '5.0', '5\r\nContent-Length: 6']) {
    const s = open(t, P);
    receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nContent-Length: ' + length + '\r\n\r\n');
    check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
});

test('Transfer-Encoding sozinho: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'POST /echo HTTP/1.1\r\nHost: web\r\nTransfer-Encoding: chunked\r\n\r\n2\r\noi\r\n0\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // Qualquer Transfer-Encoding, e não só a palavra chunked, e até com o valor vazio.
  for (const value of ['gzip, chunked', '']) {
    const other = open(t, P);
    receive(t, other, 'POST /echo HTTP/1.1\r\nHost: web\r\nTransfer-Encoding: ' + value + '\r\n\r\n');
    check(t, other, { calls: [], out: BAD_REQUEST, closes: 1 });
  }
});

test('O segundo pedido é malformado', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'get /b HTTP/1.1\r\nHost: web\r\n\r\n' + get('/c'));
  check(t, s, { calls: ['GET /a'], out: OK('/a') + BAD_REQUEST, closes: 1 });
});

test('Handler quebra antes de escrever: 500', (t, P) => {
  const s = open(t, P, req => { throw new Error('banco fora do ar'); }, 'lança um erro');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: SERVER_ERROR, closes: 1 });
});

test('Handler que começa pelo corpo: 500', (t, P) => {
  // O writer recusa o corpo antes do status, e nada foi para out: ainda dá tempo de um 500.
  const s = open(t, P, (req, w) => w.writeBody('oi'), 'escreve o corpo primeiro');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: SERVER_ERROR, closes: 1 });
});

test('Handler que não escreve nada', (t, P) => {
  // Ele não lançou erro: não há 500, e a conexão continua.
  const s = open(t, P, () => {}, 'não escreve nada');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a', 'GET /b'], out: '', closes: 0 });
});

test('Handler quebra depois de escrever', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    throw new Error('quebrou no meio');
  }, 'escreve o status e lança');
  receive(t, s, get('/a') + get('/b'));
  check(t, s, { calls: ['GET /a'], out: 'HTTP/1.1 200 OK\r\n', closes: 1 });
});

test('O cliente fecha entre dois pedidos', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a'));
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
  t.do('end()', () => s.conn.end());
  receive(t, s, get('/b'));
  check(t, s, { calls: ['GET /a'], out: OK('/a'), closes: 1 });
});

test('O cliente fecha no meio de um pedido', (t, P) => {
  const s = open(t, P);
  receive(t, s, get('/a') + 'GET /b HTTP/1.1\r\nHo');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /a'], out: OK('/a') + BAD_REQUEST, closes: 1 });
  /* Um byte só já é um pedido pela metade. */
  const one = open(t, P);
  receive(t, one, 'G');
  t.do('end()', () => one.conn.end());
  check(t, one, { calls: [], out: BAD_REQUEST, closes: 1 });
});
