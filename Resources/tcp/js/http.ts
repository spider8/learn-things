/* Reference HTTP/1.1 pieces, in the order of the "HTTP from scratch" part.
   Runs after stack.ts. Like stack.ts, a checkpoint's comments are shown as its solution, so
   they come in `// en:` and `// pt:` pairs.

   Bytes are string characters, as in the TCP stack: one character is one byte. */

/* Where a piece writes: a ByteStream fits, and so do the test sinks. */
interface Sink {
  push(data: string): void;
  close(): void;
}

interface RequestLine {
  method: string;
  target: string;
  version: string;
}

interface HTTPRequest extends RequestLine {
  headers: Headers;
  body: string;
}

const CRLF = '\r\n';

/* The pieces call each other by name (RequestParser uses Headers, HTTPConnection uses
   RequestParser). For the pocket network to run all of the student's pieces, and not just the
   outermost one, the engine rebinds these names before the run. Tests never call this: there,
   each piece runs against the reference ones. */
function __useHTTP(mine: Record<string, any>): void {
  if (mine.parseRequestLine) parseRequestLine = mine.parseRequestLine;
  if (mine.Headers) Headers = mine.Headers;
  if (mine.RequestParser) RequestParser = mine.RequestParser;
  if (mine.defaultHeaders) defaultHeaders = mine.defaultHeaders;
  if (mine.ResponseWriter) ResponseWriter = mine.ResponseWriter;
  if (mine.ChunkedBody) ChunkedBody = mine.ChunkedBody;
  if (mine.HTTPConnection) HTTPConnection = mine.HTTPConnection;
  if (mine.PersistentConnection) PersistentConnection = mine.PersistentConnection;
}

/* ---------- Checkpoint 1 ---------- */

function parseRequestLine(data: string): { line: RequestLine | null; consumed: number } {
  const end = data.indexOf(CRLF);
  // en: No CRLF yet: the line is still on its way. Nothing is consumed.
  // pt: Sem CRLF ainda: a linha não chegou inteira. Nada é consumido.
  if (end === -1) return { line: null, consumed: 0 };

  const parts = data.slice(0, end).split(' ');
  if (parts.length !== 3) throw new Error('request line needs three parts: ' + JSON.stringify(data.slice(0, end)));
  const [method, target, version] = parts;
  if (!/^[A-Z]+$/.test(method)) throw new Error('invalid method: ' + JSON.stringify(method));
  if (target === '') throw new Error('empty request target');
  if (version !== 'HTTP/1.1') throw new Error('unsupported version: ' + JSON.stringify(version));

  return { line: { method, target, version: '1.1' }, consumed: end + 2 };
}

/* ---------- Checkpoint 2 ---------- */

const TOKEN = /^[A-Za-z0-9!#$%&'*+\-.^_`|~]+$/;

class Headers {
  private fields = new Map<string, string>();

  parse(data: string): { n: number; done: boolean } {
    const end = data.indexOf(CRLF);
    if (end === -1) return { n: 0, done: false };
    // en: An empty line ends the header section; its CRLF is consumed too.
    // pt: Uma linha vazia fecha os cabeçalhos; o CRLF dela também é consumido.
    if (end === 0) return { n: 2, done: true };

    const line = data.slice(0, end).trim();
    const colon = line.indexOf(':');
    if (colon === -1) throw new Error('header without a colon: ' + JSON.stringify(line));
    const name = line.slice(0, colon);
    // en: No space before the colon (RFC 9112, section 5.1), and only token characters.
    // pt: Nada de espaço antes dos dois-pontos (RFC 9112, seção 5.1), e só caracteres de token.
    if (!TOKEN.test(name)) throw new Error('invalid field name: ' + JSON.stringify(name));
    this.set(name, line.slice(colon + 1).trim());
    return { n: end + 2, done: false };
  }

  get(name: string): string | undefined {
    return this.fields.get(name.toLowerCase());
  }

  // en: A repeated field becomes a list: the values joined with ", ".
  // pt: Um campo repetido vira lista: os valores juntos com ", ".
  set(name: string, value: string): void {
    const key = name.toLowerCase();
    const old = this.fields.get(key);
    this.fields.set(key, old === undefined ? value : old + ', ' + value);
  }

  replace(name: string, value: string): void {
    this.fields.set(name.toLowerCase(), value);
  }

  delete(name: string): void {
    this.fields.delete(name.toLowerCase());
  }

  entries(): [string, string][] {
    return [...this.fields.entries()];
  }
}

/* ---------- Checkpoint 3 ---------- */

class RequestParser {
  private buffer = '';
  private state: 'line' | 'headers' | 'body' | 'done' = 'line';
  private req: HTTPRequest = { method: '', target: '', version: '', headers: new Headers(), body: '' };

  push(data: string): void {
    if (this.state === 'done') throw new Error('data after the end of the request');
    this.buffer += data;
    // en: Parse as far as the buffer allows; whatever is left waits for the next push.
    // pt: Avança enquanto o buffer deixa; o que sobra espera o próximo push.
    while (this.state !== 'done') {
      const n = this.step();
      if (n === 0) break;
      this.buffer = this.buffer.slice(n);
    }
    if (this.state === 'done' && this.buffer.length > 0) throw new Error('body longer than Content-Length');
  }

  // en: One state step. Returns how many bytes it consumed; 0 means it needs more data.
  // pt: Um passo do estado. Devolve quantos bytes consumiu; 0 quer dizer que falta dado.
  private step(): number {
    switch (this.state) {
      case 'line': {
        const { line, consumed } = parseRequestLine(this.buffer);
        if (!line) return 0;
        Object.assign(this.req, line);
        this.state = 'headers';
        return consumed;
      }
      case 'headers': {
        const { n, done } = this.req.headers.parse(this.buffer);
        if (done) this.state = this.contentLength() > 0 ? 'body' : 'done';
        return n;
      }
      case 'body': {
        // en: The body is not lines: it ends after exactly Content-Length bytes, CRLF or not.
        // pt: O corpo não é linha: acaba depois de exatamente Content-Length bytes, com CRLF ou sem.
        const missing = this.contentLength() - this.req.body.length;
        const take = this.buffer.slice(0, missing);
        this.req.body += take;
        if (this.req.body.length === this.contentLength()) this.state = 'done';
        return take.length;
      }
      default:
        return 0;
    }
  }

  private contentLength(): number {
    const value = this.req.headers.get('content-length');
    if (value === undefined) return 0;
    if (!/^\d+$/.test(value)) throw new Error('invalid Content-Length: ' + JSON.stringify(value));
    return Number(value);
  }

  done(): boolean {
    return this.state === 'done';
  }

  request(): HTTPRequest {
    return this.req;
  }
}

/* ---------- Checkpoint 4 ---------- */

const REASONS: Record<number, string> = {
  200: 'OK',
  400: 'Bad Request',
  404: 'Not Found',
  500: 'Internal Server Error',
};

function defaultHeaders(contentLength: number): Headers {
  const h = new Headers();
  h.set('Content-Length', String(contentLength));
  h.set('Connection', 'close');
  h.set('Content-Type', 'text/plain');
  return h;
}

class ResponseWriter {
  private state: 'status' | 'headers' | 'body' = 'status';

  constructor(private readonly out: Sink) {}

  // en: An unknown code still goes out, with an empty reason phrase: "HTTP/1.1 418 ".
  // pt: Um código desconhecido sai mesmo assim, com a frase vazia: "HTTP/1.1 418 ".
  writeStatusLine(code: number): void {
    this.expect('status');
    this.out.push('HTTP/1.1 ' + code + ' ' + (REASONS[code] ?? '') + CRLF);
    this.state = 'headers';
  }

  writeHeaders(headers: Headers): void {
    this.expect('headers');
    let text = '';
    for (const [name, value] of headers.entries()) text += name + ': ' + value + CRLF;
    this.out.push(text + CRLF);
    this.state = 'body';
  }

  writeBody(data: string): void {
    this.expect('body');
    this.out.push(data);
  }

  private expect(state: 'status' | 'headers' | 'body'): void {
    if (this.state !== state) throw new Error('cannot write the ' + state + ' now: the writer is at ' + this.state);
  }
}

/* ---------- Checkpoint 5 ---------- */

class ChunkedBody {
  private ended = false;

  constructor(private readonly writer: ResponseWriter) {}

  // en: Size in hex, CRLF, the bytes, CRLF. An empty chunk would mean the end: skip it.
  // pt: Tamanho em hexadecimal, CRLF, os bytes, CRLF. Um pedaço vazio diria que acabou: pule.
  write(data: string): void {
    if (this.ended) throw new Error('chunked body already ended');
    if (data.length === 0) return;
    this.writer.writeBody(data.length.toString(16) + CRLF + data + CRLF);
  }

  end(trailers?: Headers): void {
    if (this.ended) throw new Error('chunked body already ended');
    this.ended = true;
    let text = '0' + CRLF;
    for (const [name, value] of trailers?.entries() ?? []) text += name + ': ' + value + CRLF;
    this.writer.writeBody(text + CRLF);
  }
}

/* ---------- Checkpoint 6 ---------- */

type Handler = (req: HTTPRequest, w: ResponseWriter) => void;

class HTTPConnection {
  private parser = new RequestParser();
  private received = 0;
  private finished = false;

  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  receive(data: string): void {
    if (this.finished || data.length === 0) return;
    this.received += data.length;
    try {
      this.parser.push(data);
    } catch {
      return this.fail(400, 'Bad Request');
    }
    if (!this.parser.done()) return;

    let wrote = false;
    const w = new ResponseWriter({
      push: bytes => {
        wrote = true;
        this.out.push(bytes);
      },
      close: () => this.out.close(),
    });
    try {
      this.handler(this.parser.request(), w);
    } catch {
      // en: The handler broke before writing anything: the client still gets a 500.
      // pt: O handler quebrou antes de escrever qualquer coisa: o cliente ainda recebe um 500.
      if (!wrote) return this.fail(500, 'Internal Server Error');
    }
    this.close();
  }

  // en: The client closed sending. A request cut in the middle is a 400; nothing at all, just close.
  // pt: O cliente fechou o envio. Requisição cortada no meio é 400; nada recebido, só fecha.
  end(): void {
    if (this.finished) return;
    if (this.received > 0) return this.fail(400, 'Bad Request');
    this.close();
  }

  private fail(code: number, message: string): void {
    const w = new ResponseWriter(this.out);
    w.writeStatusLine(code);
    w.writeHeaders(defaultHeaders(message.length));
    w.writeBody(message);
    this.close();
  }

  private close(): void {
    this.finished = true;
    this.out.close();
  }
}

/* ---------- Checkpoint 7 ---------- */

class PersistentConnection {
  private buffer = '';
  private finished = false;

  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  receive(data: string): void {
    if (this.finished) return;
    this.buffer += data;
    while (!this.finished) {
      let next: { request: HTTPRequest; consumed: number } | null;
      try {
        next = this.take();
      } catch {
        return this.fail(400, 'Bad Request');
      }
      if (!next) return;
      // en: What is left in the buffer is the start of the next request.
      // pt: O que sobra no buffer é o começo do próximo pedido.
      this.buffer = this.buffer.slice(next.consumed);
      this.answer(next.request);
    }
  }

  // en: The client closed sending: with half a request in the buffer, 400; between requests, just close.
  // pt: O cliente fechou o envio: com meio pedido no buffer, 400; entre dois pedidos, só fecha.
  end(): void {
    if (this.finished) return;
    if (this.buffer.length > 0) return this.fail(400, 'Bad Request');
    this.close();
  }

  // en: The request at the start of the buffer and how many bytes it takes, or null if some are missing.
  // pt: O pedido no começo do buffer e quantos bytes ele ocupa, ou null se ainda faltam bytes.
  private take(): { request: HTTPRequest; consumed: number } | null {
    const { line, consumed } = parseRequestLine(this.buffer);
    if (!line) return null;
    const headers = new Headers();
    let at = consumed;
    for (;;) {
      const { n, done } = headers.parse(this.buffer.slice(at));
      if (n === 0) return null;
      at += n;
      if (done) break;
    }
    // en: Judged as soon as the headers end: an ambiguous body is not worth waiting for.
    // pt: Julgado assim que os cabeçalhos acabam: não se espera um corpo de tamanho ambíguo.
    if (headers.get('host') === undefined) throw new Error('missing Host');
    if (headers.get('transfer-encoding') !== undefined) throw new Error('Transfer-Encoding is not supported');
    const length = headers.get('content-length') ?? '0';
    if (!/^\d+$/.test(length)) throw new Error('invalid Content-Length: ' + JSON.stringify(length));

    const end = at + Number(length);
    if (this.buffer.length < end) return null;
    return { request: { ...line, headers, body: this.buffer.slice(at, end) }, consumed: end };
  }

  private answer(request: HTTPRequest): void {
    let wrote = false;
    const w = new ResponseWriter({
      push: bytes => {
        wrote = true;
        this.out.push(bytes);
      },
      close: () => this.out.close(),
    });
    try {
      this.handler(request, w);
    } catch {
      // en: Half a response has no known end: nothing else fits on this connection.
      // pt: Meia resposta não tem fim conhecido: nada mais cabe nesta conexão.
      return wrote ? this.close() : this.fail(500, 'Internal Server Error');
    }
    const options = (request.headers.get('connection') ?? '').toLowerCase().split(',');
    if (options.some(option => option.trim() === 'close')) this.close();
  }

  private fail(code: number, message: string): void {
    const w = new ResponseWriter(this.out);
    w.writeStatusLine(code);
    w.writeHeaders(defaultHeaders(message.length));
    w.writeBody(message);
    this.close();
  }

  private close(): void {
    this.finished = true;
    this.out.close();
  }
}
