// Testes do HTTPConnection. O destino guarda o que foi escrito e quantas vezes foi fechado; o
// handler de cada teste anota as requisições que recebeu.

const BAD_REQUEST = 'HTTP/1.1 400 Bad Request\r\ncontent-length: 11\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nBad Request';
const SERVER_ERROR = 'HTTP/1.1 500 Internal Server Error\r\ncontent-length: 21\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\nInternal Server Error';
const GET = 'GET /notes HTTP/1.1\r\nHost: web\r\n\r\n';

interface Server {
  conn: HTTPConnection;
  pushes: string[];
  closes: number;
  calls: string[];
}

/* O handler padrão responde 200 com o alvo pedido; outros testes trocam o comportamento. */
function hello(req: HTTPRequest, w: ResponseWriter, P: TestPieces): void {
  const body = 'oi de ' + req.target;
  w.writeStatusLine(200);
  w.writeHeaders(P.defaultHeaders(body.length));
  w.writeBody(body);
}

function open(t: TestContext, P: TestPieces, handler: (req: HTTPRequest, w: ResponseWriter) => void = (req, w) => hello(req, w, P), label = 'responde 200'): Server {
  const s = { pushes: [], closes: 0, calls: [] } as unknown as Server;
  t.do(`new HTTPConnection(handler que ${label}, out)`, () => {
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
  t.expect('chamadas do handler', () => s.calls, expected.calls);
  t.expect('o que saiu em out', () => s.pushes.join(''), expected.out);
  t.expect('vezes que out.close() foi chamado', () => s.closes, expected.closes);
}

const OK = (target: string) => {
  const body = 'oi de ' + target;
  return `HTTP/1.1 200 OK\r\ncontent-length: ${body.length}\r\nconnection: close\r\ncontent-type: text/plain\r\n\r\n${body}`;
};

test('Pedido inteiro, resposta e fechamento', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('Pedido byte a byte', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET.slice(0, -1), 1);
  check(t, s, { calls: [], out: '', closes: 0 });
  receive(t, s, GET.slice(-1));
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('POST com corpo', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'POST /echo HTTP/1.1\r\nContent-Length: 7\r\n\r\nana\r\nbi', 6);
  check(t, s, { calls: ['POST /echo "ana\\r\\nbi"'], out: OK('/echo'), closes: 1 });
});

test('Pedido malformado: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'get /notes HTTP/1.1\r\nHost: web\r\n\r\n');
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  // Bytes que sobram depois do pedido também são erro do parser.
  const extra = open(t, P);
  receive(t, extra, GET + 'oi');
  check(t, extra, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Cabeçalho malformado: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET / HTTP/1.1\r\nHost : web\r\n\r\n', 10);
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Handler quebra antes de escrever: 500', (t, P) => {
  const s = open(t, P, () => { throw new Error('banco fora do ar'); }, 'lança um erro');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: SERVER_ERROR, closes: 1 });
});

test('Handler que começa pelo corpo: 500', (t, P) => {
  // O writer recusa o corpo antes do status, e nada foi para out: ainda dá tempo de um 500.
  const s = open(t, P, (req, w) => w.writeBody('oi'), 'escreve o corpo primeiro');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: SERVER_ERROR, closes: 1 });
});

test('Handler que não escreve nada', (t, P) => {
  // Ele não lançou erro: não há 500, só o fechamento.
  const s = open(t, P, () => {}, 'não escreve nada');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: '', closes: 1 });
});

test('Handler quebra depois de escrever', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    throw new Error('quebrou no meio');
  }, 'escreve o status e lança');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: 'HTTP/1.1 200 OK\r\n', closes: 1 });
});

test('O handler pode mandar chunked', (t, P) => {
  const s = open(t, P, (req, w) => {
    w.writeStatusLine(200);
    const h = new P.Headers();
    h.set('Transfer-Encoding', 'chunked');
    w.writeHeaders(h);
    const body = new P.ChunkedBody(w);
    body.write('oi');
    body.end();
  }, 'responde em chunked');
  receive(t, s, GET);
  check(t, s, { calls: ['GET /notes'], out: 'HTTP/1.1 200 OK\r\ntransfer-encoding: chunked\r\n\r\n2\r\noi\r\n0\r\n\r\n', closes: 1 });
});

test('Cliente fecha no meio do pedido: 400', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET /notes HTTP/1.1\r\nHo');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
  /* Um byte só já é um pedido pela metade. */
  const one = open(t, P);
  receive(t, one, 'G');
  t.do('end()', () => one.conn.end());
  check(t, one, { calls: [], out: BAD_REQUEST, closes: 1 });
});

test('Cliente fecha sem mandar nada', (t, P) => {
  const s = open(t, P);
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: '', closes: 1 });
  /* A conexão já fechou: nem outro end() nem um pedido atrasado mudam nada. */
  t.do('end()', () => s.conn.end());
  receive(t, s, GET);
  check(t, s, { calls: [], out: '', closes: 1 });
  // Um pedaço vazio não traz bytes: ainda não chegou nada.
  const empty = open(t, P);
  t.do('receive("")', () => empty.conn.receive(''));
  t.do('end()', () => empty.conn.end());
  check(t, empty, { calls: [], out: '', closes: 1 });
});

test('Nada depois de fechar', (t, P) => {
  const s = open(t, P);
  receive(t, s, GET);
  receive(t, s, GET);
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: ['GET /notes'], out: OK('/notes'), closes: 1 });
});

test('Depois de um 400, nada mais', (t, P) => {
  const s = open(t, P);
  receive(t, s, 'GET / HTTP/1.0\r\n');
  receive(t, s, 'Host: web\r\n\r\n');
  t.do('end()', () => s.conn.end());
  check(t, s, { calls: [], out: BAD_REQUEST, closes: 1 });
});
