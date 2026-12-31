/* The pocket network's engine: virtual clock, links, hosts, router and the record the interface
   reads. Runs after stack.ts and http.ts; the learner's pieces arrive through __net.run. */

interface Pieces {
  ByteStream: typeof ByteStream;
  Reassembler: typeof Reassembler;
  TCPReceiver: typeof TCPReceiver;
  TCPSender: typeof TCPSender;
  NetworkInterface: typeof NetworkInterface;
  Router: typeof Router;
  /* Exists only when it is the learner's: the course's stack does no congestion control. */
  CongestionControl?: typeof CongestionControl;
}

interface Flow {
  client: string;
  server: string;
  dstIp?: string;
  port: number;
  bytes: number;
  at: number;
  /* The server reads at most readChunk bytes every readEvery ms. Without it, it reads everything
     right away. */
  readChunk?: number;
  readEvery?: number;
  capacity?: number;
  expectFailure?: boolean;
  /* An HTTP stream: the client sends these bytes and reads the response; on web, an HTTPConnection
     serves it with the app's handler. Without it, the stream is only outbound bytes. */
  request?: string;
}

interface LossContext { link: string; from: string }

interface Scenario {
  title: string;
  limit: number;
  /* The wan delivers one frame every so many ms, with room for queue frames waiting at each end.
     Without it, any number fits in it at the same time. */
  bottleneck?: { every: number; queue: number };
  flows: Flow[];
  lose?: (v: FrameView, ctx: LossContext) => boolean;
}

interface TCPView {
  srcPort: number;
  dstPort: number;
  seq: number;
  ack: number | null;
  window: number;
  flags: string[];
  kind: string;
  len: number;
  preview: string;
  relSeq: number | null;
  relAck: number | null;
  retransmit: boolean;
}

interface FrameView {
  id: number;
  src: string;
  dst: string;
  type: string;
  arp?: ARPMessage;
  ip?: { src: string; dst: string; ttl: number };
  tcp?: TCPView;
}

/* var, not const: Swift reads __net as a property of the global object. */
var __net = (() => {
  const REF: Pieces = { ByteStream, Reassembler, TCPReceiver, TCPSender, NetworkInterface, Router };
  const HTTP_REF: Record<string, unknown> = { parseRequestLine, Headers, RequestParser, defaultHeaders, ResponseWriter, ChunkedBody, HTTPConnection, PersistentConnection };
  const ownUnwrap = unwrap;
  const seqLen = sequenceLength;
  const ipNum = ipToNumber;

  let lang: 'en' | 'pt' = 'en';
  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);

  const INITIAL_RTO = 1000;
  const CAPACITY = 32000;
  const MAX_RETX = 8;
  /* The initial window of a present-day TCP, in segments (RFC 6928). */
  const INITIAL_WINDOW = 10;
  const TEXT_EN = 'Anyone who wants to learn TCP sends bytes across a real network and checks every one that arrives. ';
  const TEXT_PT = 'Quem quer aprender TCP manda bytes por uma rede de verdade e confere cada um que chega. ';

  const ISN: Record<string, number> = { ana: 4294966796, bia: 3000000000, web: 1204555300 };

  /* Who is at fault when the learner's piece returns something outside the contract. */
  class ContractError extends Error {
    constructor(readonly piece: string, message: string) {
      super(message);
      this.name = 'ContractError';
    }
  }

  function contract(ok: boolean, piece: string, message: string): void {
    if (!ok) throw new ContractError(piece, message);
  }

  /* 3000 bytes formatted for the active language: "3,000 B" (en) or "3.000 B" (pt). */
  function bytes(n: number): string {
    return String(n).replace(/\B(?=(\d{3})+$)/g, t(',', '.')) + ' B';
  }

  function clone<T>(x: T): T {
    return JSON.parse(JSON.stringify(x));
  }

  function prefixOf(ip: string, length: number): string {
    const n = length === 0 ? 0 : (ipNum(ip) >>> (32 - length)) * 2 ** (32 - length);
    return [24, 16, 8, 0].map(s => Math.floor(n / 2 ** s) % 256).join('.');
  }

  function sameSubnet(a: string, b: string, length: number): boolean {
    return prefixOf(a, length) === prefixOf(b, length);
  }

  /* The requests of each HTTP scenario, byte for byte, as a real client would send them. */
  function httpRequest(lines: string[], body = ''): string {
    return lines.join(CRLF) + CRLF + CRLF + body;
  }

  function makeScenarios(custom?: string): Record<string, Scenario> {
    const get = (target: string) =>
      httpRequest(['GET ' + target + ' HTTP/1.1', 'Host: 192.168.7.10', 'User-Agent: ana/1.0', 'Accept: */*']);
    const echo = t(
      'name=ana\r\nmessage=first line\r\nsecond line',
      'name=ana\r\nnote=primeira linha\r\nsegunda linha',
    );
    const http = (title: string, request: string, limit = 6000, lose?: Scenario['lose']): Scenario => ({
      title,
      limit,
      flows: [{ client: 'ana', server: 'web', port: 80, bytes: request.length, at: 0, request }],
      lose,
    });
    return {
      handshake: {
        title: 'Handshake',
        limit: 3000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 24, at: 0 }],
      },
      perda: {
        title: t('Mid-stream loss', 'Perda no meio'),
        limit: 8000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 3000, at: 0 }],
        lose: (v, ctx) =>
          ctx.link === 'wan' && ctx.from === 'r1' && v.tcp?.relSeq === 1001 && v.tcp.len > 0 && !v.tcp.retransmit,
      },
      janela: {
        title: t('Full window', 'Janela cheia'),
        limit: 20000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 6000, at: 0, capacity: 2000, readChunk: 500, readEvery: 250 }],
      },
      roteamento: {
        title: t('Routing', 'Roteamento'),
        limit: 6000,
        flows: [
          { client: 'bia', server: 'web', port: 80, bytes: 2000, at: 0 },
          { client: 'ana', server: t('isp', 'provedor'), dstIp: '8.8.8.8', port: 80, bytes: 100, at: 50, expectFailure: true },
        ],
      },
      gargalo: {
        title: t('Bottleneck', 'Gargalo'),
        limit: 60000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 40000, at: 0 }],
        bottleneck: { every: 4, queue: 10 },
      },

      /* Challenges: the full stack under harsher conditions than unit tests. */
      'desafio-perdas': {
        title: t('Lossy link', 'Link ruim'),
        limit: 120000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 65536, at: 0 }],
        lose: (v, ctx) => ctx.link === 'wan' && !!v.tcp && chance(v.id) < 0.2,
      },
      'desafio-leitor': {
        title: t('Slow reader', 'Leitor lento'),
        limit: 60000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 12000, at: 0, capacity: 800, readChunk: 100, readEvery: 100 }],
      },
      'desafio-rush': {
        title: t('Rush hour', 'Hora do rush'),
        limit: 60000,
        flows: [
          { client: 'ana', server: 'web', port: 80, bytes: 20000, at: 0 },
          { client: 'bia', server: 'web', port: 80, bytes: 20000, at: 0 },
        ],
        lose: (v, ctx) => ctx.link === 'wan' && !!v.tcp && chance(v.id) < 0.15,
      },
      'desafio-rajada': {
        title: t('Burst', 'Rajada'),
        limit: 60000,
        flows: [{ client: 'ana', server: 'web', port: 80, bytes: 10000, at: 0 }],
        lose: (v, ctx) =>
          ctx.link === 'wan' && ctx.from === 'r1' && !!v.tcp && v.tcp.len > 0 && !v.tcp.retransmit &&
          v.tcp.relSeq! >= 2001 && v.tcp.relSeq! < 7001,
      },

      /* HTTP over the pocket network: ana is the client, web runs the app's handler. */
      'http-get': http('GET /', get('/')),
      'http-post': http('POST /echo', httpRequest([
        'POST /echo HTTP/1.1', 'Host: 192.168.7.10', 'Content-Type: text/plain', 'Content-Length: ' + echo.length,
      ], echo)),
      'http-errors': http('GET /refuse', get('/refuse')),
      'http-chunked': http('GET /stream/5', get('/stream/5')),
      'http-binary': http('GET /globe.png', get('/globe.png')),
      'http-long': http(t('GET /book with loss', 'GET /book com perda'), get('/book'), 12000, (v, ctx) =>
        ctx.link === 'wan' && ctx.from === 'web' && v.tcp?.relSeq === 2001 && v.tcp.len > 0 && !v.tcp.retransmit),
      'http-bad': http(t('Malformed request', 'Pedido malformado'), httpRequest(['get /index.html HTTP/1.0', 'Host: 192.168.7.10'])),
      'http-custom': http(t('Your request', 'Seu pedido'), custom ?? get('/')),
    };
  }

  /* The app running on web: an error route for each side (400 and 500) and the pocket network's
     own pages. It only uses the pieces' public methods, so it runs with the student's pieces. */
  function utf8(text: string): string {
    return encodeURIComponent(text).replace(/%([0-9A-F]{2})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)));
  }

  const GLOBE_PNG =
    '89504e470d0a1a0a0000000d4948445200000010000000100803000000282d0f5300000009504c54450000001e6fd98fc1ffef0bc99b' +
    '0000000174524e530040e6d8660000003b4944415478da858fd10a00200803ddfeffa333944a66782fb283a19a7500748027bbc131b8' +
    '0299b762cc8f6088ecb0d009a9cc5be4303d5d9f2b2c809000f12a4938510000000049454e44ae426082';

  function page(title: string, text: string): string {
    return utf8('<html>\n  <head>\n    <title>' + title + '</title>\n  </head>\n  <body>\n    <h1>' + title +
      '</h1>\n    <p>' + text + '</p>\n  </body>\n</html>\n');
  }

  function webApp(req: HTTPRequest, w: ResponseWriter): void {
    const target = req.target;
    /* HEAD gets the status and headers GET would get, Content-Length included, and no body (RFC 9110, 9.3.2). */
    const head = req.method === 'HEAD';
    const respond = (code: number, type: string, body: string): void => {
      const headers = defaultHeaders(body.length);
      headers.replace('Content-Type', type);
      w.writeStatusLine(code);
      w.writeHeaders(headers);
      if (!head) w.writeBody(body);
    };
    if (target === '/refuse') {
      return respond(400, 'text/html', page('400 Bad Request', t('The server read the request, and refuses it.', 'O servidor leu o pedido e o recusa.')));
    }
    if (target === '/crash') {
      return respond(500, 'text/html', page('500 Internal Server Error', t('The handler broke while answering. The request was fine.', 'O handler quebrou ao responder. O pedido estava certo.')));
    }
    if (target === '/') {
      return respond(200, 'text/html; charset=utf-8', page(t('Hello from web', 'Olá de web'), t(
        'This page crossed your TCP stack in segments and was put back together, byte by byte, by an HTTP parser.',
        'Esta página atravessou a sua pilha TCP em segmentos e foi remontada, byte a byte, por um parser de HTTP.',
      )));
    }
    if (target === '/echo' && req.method === 'POST') {
      return respond(200, req.headers.get('content-type') ?? 'application/octet-stream', req.body);
    }
    if (target === '/globe.png') {
      let png = '';
      for (let i = 0; i < GLOBE_PNG.length; i += 2) png += String.fromCharCode(parseInt(GLOBE_PNG.slice(i, i + 2), 16));
      return respond(200, 'image/png', png);
    }
    if (target === '/book') {
      const line = t(TEXT_EN, TEXT_PT);
      let text = '';
      for (let i = 1; text.length < 6000; i++) text += String(i).padStart(3, '0') + ' ' + line + '\n';
      return respond(200, 'text/plain; charset=utf-8', utf8(text));
    }
    const stream = /^\/stream\/(\d+)$/.exec(target);
    if (stream) {
      const headers = defaultHeaders(0);
      headers.delete('Content-Length');
      headers.replace('Content-Type', 'application/x-ndjson');
      headers.set('Transfer-Encoding', 'chunked');
      headers.set('Trailer', 'X-Content-Length');
      w.writeStatusLine(200);
      w.writeHeaders(headers);
      if (head) return;
      const body = new ChunkedBody(w);
      let total = 0;
      for (let i = 0; i < Math.min(Number(stream[1]), 50); i++) {
        const piece = '{"id": ' + i + ', "url": "http://192.168.7.10' + target + '"}\n';
        body.write(piece);
        total += piece.length;
      }
      const trailers = new Headers();
      trailers.set('X-Content-Length', String(total));
      return body.end(trailers);
    }
    respond(404, 'text/html', page('404 Not Found', t('Nothing lives at ', 'Nada mora em ') + target + '.'));
  }

  /* A draw that does not change between runs: the same frame always has the same fate. */
  function chance(n: number): number {
    let x = Math.imul(n + 1, 2654435761) >>> 0;
    x = Math.imul(x ^ (x >>> 15), 2246822519) >>> 0;
    x = (x ^ (x >>> 13)) >>> 0;
    return (x % 10000) / 10000;
  }

  const logs: string[] = [];
  const console = (() => {
    const out = (prefix: () => string) => (...args: any[]) => {
      if (logs.length >= 300) return;
      const text = args.map(a => (typeof a === 'string' ? a : JSON.stringify(a))).join(' ');
      logs.push(prefix() + (text.length > 800 ? text.slice(0, 800) + '…' : text));
    };
    return {
      log: out(() => ''),
      info: out(() => ''),
      debug: out(() => ''),
      warn: out(() => t('warning: ', 'aviso: ')),
      error: out(() => t('error: ', 'erro: ')),
    };
  })();

  /* Each of the learner's files returns everything in its scope; only what it defined counts. */
  function merge(exports: Record<string, any>[], known: Record<string, unknown>): Record<string, any> {
    const out: Record<string, any> = {};
    for (const e of exports) {
      for (const [name, value] of Object.entries(e)) {
        if (typeof value === 'function' && value !== known[name]) out[name] = value;
      }
    }
    return out;
  }

  /* The learner piece that is running. An infinite loop is interrupted from outside, without an
     exception, and this is where Swift reads the name of the piece that did not return. */
  const running: { piece: string | null } = { piece: null };

  function track(mine: Record<string, any>): void {
    const tracked = (piece: string, fn: Function) => function (this: any, ...args: any[]) {
      const before = running.piece;
      running.piece = piece;
      try {
        return fn.apply(this, args);
      } finally {
        running.piece = before;
      }
    };
    for (const [piece, value] of Object.entries(mine)) {
      if (!/^class\b/.test(String(value))) {
        mine[piece] = tracked(piece, value);
        continue;
      }
      for (const [name, method] of Object.entries(Object.getOwnPropertyDescriptors(value.prototype))) {
        if (name !== 'constructor' && typeof method.value === 'function') value.prototype[name] = tracked(piece, method.value);
      }
    }
  }

  /* The pieces of a run, ready to be called: only the student's, each one tracked. `known` lists the
     reference pieces by name. path.ts starts its runs here too. */
  function adopt(exports: Record<string, any>[], known: Record<string, unknown>, language?: string): Record<string, any> {
    lang = language === 'pt' ? 'pt' : 'en';
    const mine = merge(exports, known);
    track(mine);
    return mine;
  }

  function run(scenarioName: string, exports: Record<string, any>[], language?: string, custom?: string): string {
    const mine = adopt(exports, { ...REF, ...HTTP_REF }, language);
    const scenario = makeScenarios(custom ?? undefined)[scenarioName];
    if (!scenario) throw new Error(t('Unknown scenario: ', 'Cenário desconhecido: ') + scenarioName);
    const P: Pieces = { ...REF, ...mine };
    __useHTTP(mine);
    return JSON.stringify({ ...new Simulation(scenario, P).run(), logs });
  }

  class Simulation {
    now = 0;
    log: any[] = [];
    frames: FrameView[] = [];
    states: any[] = [];
    links: Record<string, Link> = {};
    hosts: Record<string, Host> = {};
    router!: RouterNode;
    flows: FlowRun[] = [];
    private queue: { at: number; fn: () => void }[] = [];
    private lastState = '';
    private stamped = 0;
    /* To number retransmissions and relative numbers without trusting the learner's pieces. */
    isnOf = new Map<string, number>();
    highest = new Map<string, number>();
    originRetransmit = new Map<string, boolean>();

    constructor(readonly scenario: Scenario, readonly P: Pieces) {}

    /* Builds the topology. It stays out of the constructor because it already calls the learner's pieces. */
    private build(): void {
      this.links.lan = new Link('lan', 1);
      this.links.wan = new Link('wan', 20, this.scenario.bottleneck);
      this.links.isp = new Link('isp', 20);
      this.hosts.ana = new Host(this, 'ana', '10.0.0.2', '02:00:00:00:00:02', '10.0.0.1', 24, this.links.lan);
      this.hosts.bia = new Host(this, 'bia', '10.0.0.3', '02:00:00:00:00:03', '10.0.0.1', 24, this.links.lan);
      this.hosts.web = new Host(this, 'web', '192.168.7.10', '02:00:00:00:00:10', '192.168.7.1', 24, this.links.wan);
      this.router = new RouterNode(this, 'r1', [
        { name: 'eth0', mac: '02:00:00:00:00:01', ip: '10.0.0.1', link: this.links.lan },
        { name: 'eth1', mac: '02:00:00:00:00:11', ip: '192.168.7.1', link: this.links.wan },
        { name: 'eth2', mac: '02:00:00:00:00:21', ip: '172.16.0.1', link: this.links.isp },
      ], [
        /* Out of order on purpose: whoever takes the first route that matches gets the path wrong. */
        ['0.0.0.0', 0, '172.16.0.2', 2],
        ['192.168.0.0', 16, '172.16.0.2', 2],
        ['10.0.0.0', 24, null, 0],
        ['192.168.7.0', 24, null, 1],
      ]);
      this.flows = this.scenario.flows.map((f, i) => new FlowRun(this, f, i));
    }

    run() {
      let crash = null;
      let flows = [];
      try {
        this.build();
        for (this.now = 0; this.now <= this.scenario.limit; this.now++) {
          if (this.now > 0) {
            this.tick();
            this.snapshot();
          }
          this.drain();
          for (const f of this.flows) f.step();
          this.snapshot();
          if (this.queue.length === 0 && this.flows.every(f => f.settled())) break;
        }
        flows = this.flows.map(f => f.summary(f.settled()));
      } catch (e) {
        crash = describeCrash(e);
        this.log.push({ t: this.now, kind: 'crash', ...crash });
        this.stamp();
        /* After an exception, it no longer calls the learner's pieces. */
        flows = this.flows.map(f => f.summary(false));
      }
      const ok = !crash && flows.every(f => f.expectFailure || (f.intact && f.closed));
      return {
        scenario: this.scenario.title,
        status: crash ? 'crash' : ok ? 'ok' : 'incomplete',
        endedAt: Math.min(this.now, this.scenario.limit),
        events: this.log,
        frames: this.frames,
        states: this.states,
        flows,
        crash,
        topology: this.topology(),
      };
    }

    /* Nodes, interfaces and the router's table, for the screen to draw the same network that ran. */
    private topology() {
      const iface = (name: string, ip: string, mac: string, link: Link) => ({ name, ip, mac, link: link.name });
      const hosts = Object.values(this.hosts).map(h => ({ name: h.name, kind: 'host', ifaces: [iface('eth0', h.ip, h.mac, h.link)] }));
      const router = this.router
        ? [{ name: this.router.name, kind: 'router', ifaces: this.router.ifaces.map(f => iface(f.name, f.ip, f.mac, f.link)) }]
        : [];
      return {
        nodes: [...hosts, ...router],
        links: Object.values(this.links).map(l => ({ name: l.name, latency: l.latency })),
        routes: this.router?.routes ?? [],
      };
    }

    /* Keeps the queue in time order; within the same millisecond, in the order of arrival. */
    schedule(at: number, fn: () => void): void {
      let i = this.queue.length;
      while (i > 0 && this.queue[i - 1].at > at) i--;
      this.queue.splice(i, 0, { at, fn });
    }

    private drain(): void {
      while (this.queue.length && this.queue[0].at <= this.now) {
        this.queue.shift()!.fn();
        this.snapshot();
      }
    }

    private tick(): void {
      for (const h of Object.values(this.hosts)) h.tick(1);
      this.router.tick(1);
    }

    /* Puts a frame on the wire: records it, decides whether it gets lost and schedules the arrival
       at the other ends. */
    wire(node: string, iface: number, link: Link, frame: EthernetFrame, piece: string): void {
      checkFrame(frame, piece);
      checkPayload(frame, this.hosts[node] ? piece : 'Router');
      const copy = clone(frame);
      const view = this.describe(copy, node);
      this.frames.push(view);

      const leaves = link.enqueue(node, this.now);
      const send = () => this.log.push({ t: this.now, kind: 'send', node, iface, link: link.name, frame: view.id });
      if (leaves === null) {
        send();
        this.schedule(this.now + 1, () => this.log.push({ t: this.now, kind: 'drop', frame: view.id, link: link.name, reason: t('queue full', 'fila cheia') }));
        return;
      }
      /* A frame waiting in the queue only shows up on the wire when it leaves the queue. */
      if (leaves > this.now) this.schedule(leaves, send);
      else send();

      const lostAt = leaves + Math.max(1, Math.floor(link.latency / 2));
      const others = link.ends.filter(e => !(e.node === node && e.iface === iface));
      if (others.length === 0) {
        this.schedule(lostAt, () => this.log.push({ t: this.now, kind: 'drop', frame: view.id, link: link.name, reason: t('no one on the other side', 'ninguém do outro lado') }));
        return;
      }
      if (this.scenario.lose?.(view, { link: link.name, from: node })) {
        this.schedule(lostAt, () => this.log.push({ t: this.now, kind: 'drop', frame: view.id, link: link.name, reason: t('link loss', 'perda no enlace') }));
        return;
      }
      for (const end of others) {
        this.schedule(leaves + link.latency, () => end.receive(clone(copy), view.id));
      }
    }

    describe(frame: EthernetFrame, node: string): FrameView {
      const view: FrameView = { id: this.frames.length, src: frame.src, dst: frame.dst, type: frame.type };
      if (frame.type === 'arp') {
        view.arp = frame.payload as ARPMessage;
        return view;
      }
      const dgram = frame.payload as IPv4Datagram;
      view.ip = { src: dgram.src, dst: dgram.dst, ttl: dgram.ttl };
      const seg = dgram.payload;
      const s = seg.sender, r = seg.receiver;
      // Both ends go into the key: the server serves several connections on the same port.
      const near = dgram.src + ':' + seg.srcPort;
      const far = dgram.dst + ':' + seg.dstPort;
      const from = near + '>' + far;
      const to = far + '>' + near;
      const isn = this.isnOf.get(from);
      const peerIsn = this.isnOf.get(to);
      const len = seqLen(s);
      const relSeq = isn === undefined ? null : ownUnwrap(s.seqno, isn, this.highest.get(from) ?? 0);
      const relAck = r.ackno === null || peerIsn === undefined ? null : ownUnwrap(r.ackno, peerIsn, this.highest.get(to) ?? 0);

      let retransmit = false;
      if (relSeq !== null && len > 0) {
        const key = from + '#' + relSeq + '#' + len;
        if (this.hosts[node]?.ip === dgram.src) {
          const top = this.highest.get(from) ?? 0;
          retransmit = relSeq < top;
          this.highest.set(from, Math.max(top, relSeq + len));
          this.originRetransmit.set(key, retransmit);
        } else {
          retransmit = this.originRetransmit.get(key) ?? false;
        }
      }

      const flags = [s.SYN && 'SYN', r.ackno !== null && 'ACK', s.FIN && 'FIN', (s.RST || r.RST) && 'RST'].filter(Boolean) as string[];
      const kind = s.RST || r.RST ? 'rst'
        : s.SYN ? (r.ackno !== null ? 'synack' : 'syn')
        : s.payload.length ? 'data'
        : s.FIN ? 'fin'
        : 'ack';
      view.tcp = {
        srcPort: seg.srcPort, dstPort: seg.dstPort, seq: s.seqno, ack: r.ackno, window: r.windowSize,
        flags, kind, len: s.payload.length, preview: s.payload.slice(0, 32), relSeq, relAck, retransmit,
      };
      return view;
    }

    /* The state of the connections after each step, stored only when it changes. Each event points
       to the state its step left the network in. */
    private snapshot(): void {
      const conns = this.flows.flatMap(f => f.states());
      const text = JSON.stringify(conns);
      if (text !== this.lastState) {
        this.lastState = text;
        this.states.push({ t: this.now, conns });
      }
      this.stamp();
    }

    private stamp(): void {
      for (; this.stamped < this.log.length; this.stamped++) this.log[this.stamped].state = this.states.length - 1;
    }
  }

  /* Counts that go to the screen must be integers, or the record does not decode. */
  function count(value: unknown, method: string): number {
    const piece = method.split('.')[0];
    contract(
      Number.isInteger(value) && (value as number) >= 0,
      piece,
      method + '() ' + t('returned ', 'devolveu ') + String(value) + t('; expected an integer ≥ 0.', '; precisa ser um inteiro ≥ 0.'),
    );
    return value as number;
  }

  function checkFrame(frame: EthernetFrame, piece: string): void {
    contract(!!frame && typeof frame === 'object', piece, piece + t(' sent a frame that is not an object.', ' mandou um quadro que não é um objeto.'));
    contract(typeof frame.src === 'string' && typeof frame.dst === 'string', piece, piece + t(' sent a frame missing src or dst.', ' mandou um quadro sem src ou dst.'));
    contract(
      frame.type === 'ipv4' || frame.type === 'arp',
      piece,
      piece + t(" sent a frame with type '", " mandou um quadro com type '") + frame.type + t("'; use 'ipv4' or 'arp'.", "'; use 'ipv4' ou 'arp'."),
    );
    contract(!!frame.payload && typeof frame.payload === 'object', piece, piece + t(' sent a frame without payload.', ' mandou um quadro sem payload.'));
  }

  const isU32 = (n: unknown) => Number.isInteger(n) && (n as number) >= 0 && (n as number) < TWO_32;

  function checkSenderMessage(m: TCPSenderMessage, piece = 'TCPSender', who = t('TCPSender transmitted', 'TCPSender transmitiu')): void {
    contract(!!m && typeof m === 'object', piece, who + t(' something that is not a sender message.', ' algo que não é uma mensagem do emissor.'));
    contract(isU32(m.seqno), piece, who + ' seqno ' + m.seqno + t(': must be an integer from 0 to 2³² − 1.', ': precisa ser um inteiro de 0 a 2³² − 1.'));
    contract(typeof m.payload === 'string', piece, who + t(' a payload that is not a string.', ' um payload que não é texto.'));
    contract(
      m.payload.length <= MAX_PAYLOAD_SIZE,
      piece,
      who + ' ' + m.payload.length + t(' bytes in one segment; maximum is ', ' bytes num segmento; o máximo é ') + MAX_PAYLOAD_SIZE + '.',
    );
    for (const flag of ['SYN', 'FIN', 'RST'] as const) {
      contract(typeof m[flag] === 'boolean', piece, who + ' ' + flag + ' = ' + m[flag] + t('; flags must be true or false.', '; os flags são true ou false.'));
    }
  }

  function checkReceiverMessage(m: TCPReceiverMessage, piece = 'TCPReceiver', who = t('TCPReceiver.send() returned', 'TCPReceiver.send() devolveu')): void {
    contract(!!m && typeof m === 'object', piece, who + t(' something other than { ackno, windowSize, RST }.', ' algo diferente de { ackno, windowSize, RST }.'));
    contract(
      m.ackno === null || isU32(m.ackno),
      piece,
      who + ' ackno ' + m.ackno + t(': use null before SYN or an integer from 0 to 2³² − 1.', ': use null antes do SYN ou um inteiro de 0 a 2³² − 1.'),
    );
    contract(
      Number.isInteger(m.windowSize) && m.windowSize >= 0 && m.windowSize <= 65535,
      piece,
      who + ' windowSize ' + m.windowSize + t(': the field is 16 bits.', ': o campo tem 16 bits.'),
    );
    contract(typeof m.RST === 'boolean', piece, who + ' RST = ' + m.RST + t('; flags must be true or false.', '; os flags são true ou false.'));
  }

  /* What went through the learner's interface and router still has to be a valid frame. */
  function checkPayload(frame: EthernetFrame, piece: string): void {
    const who = piece + t(' sent a frame with', ' mandou um quadro com');
    if (frame.type === 'arp') {
      const a = frame.payload as ARPMessage;
      contract(
        a.op === 'request' || a.op === 'reply',
        piece,
        who + t(" ARP op '", " ARP de op '") + a.op + t("'; use 'request' or 'reply'.", "'; use 'request' ou 'reply'."),
      );
      for (const k of ['senderMac', 'senderIp', 'targetMac', 'targetIp'] as const) {
        contract(typeof a[k] === 'string', piece, who + t(' ARP missing ', ' ARP sem ') + k + '.');
      }
      return;
    }
    const d = frame.payload as IPv4Datagram;
    contract(typeof d.src === 'string' && typeof d.dst === 'string', piece, who + t(' a datagram missing src or dst.', ' um datagrama sem src ou dst.'));
    contract(Number.isInteger(d.ttl) && d.ttl >= 0 && d.ttl <= 255, piece, who + ' TTL ' + d.ttl + t('; the field is 8 bits.', '; o campo tem 8 bits.'));
    const seg = d.payload;
    contract(
      !!seg && typeof seg === 'object' && Number.isInteger(seg.srcPort) && Number.isInteger(seg.dstPort),
      piece,
      who + t(' a datagram without a TCP segment inside.', ' um datagrama sem o segmento TCP dentro.'),
    );
    checkSenderMessage(seg.sender, piece, who + t(' a segment with', ' um segmento com'));
    checkReceiverMessage(seg.receiver, piece, who + t(' a segment with', ' um segmento com'));
  }

  function describeCrash(e: any) {
    const stack = String(e?.stack ?? '');
    let at = null;
    for (const line of stack.split('\n')) {
      /* JavaScriptCore writes "fn@user/x.ts:3:9"; V8, "at fn (user/x.ts:3:9)". */
      const m = /user\/([^:)\s]+)\.ts:(\d+):(\d+)/.exec(line);
      if (m) {
        const fn = /^\s*(?:at\s+)?([\w$.<>]+)(?:@|\s+\()/.exec(line);
        at = { function: fn ? fn[1] : null, file: m[1], line: Number(m[2]), column: Number(m[3]) };
        break;
      }
    }
    return {
      name: String(e?.name ?? 'Error'),
      message: String(e?.message ?? e),
      piece: e instanceof ContractError ? e.piece : null,
      at,
    };
  }

  interface LinkEnd { node: string; iface: number; receive: (frame: EthernetFrame, id: number) => void }

  class Link {
    ends: LinkEnd[] = [];
    /* When each frame still in the queue leaves, per end. */
    private leaving: Record<string, number[]> = {};

    constructor(readonly name: string, readonly latency: number, readonly bottleneck?: Scenario['bottleneck']) {}

    /* When the frame leaves, or null if the queue is full. */
    enqueue(node: string, now: number): number | null {
      if (!this.bottleneck) return now;
      const line = this.leaving[node] ??= [];
      const last = line.at(-1) ?? -Infinity;
      const waiting = line.filter(at => at > now);
      if (waiting.length >= this.bottleneck.queue) return null;
      const leaves = Math.max(now, last + this.bottleneck.every);
      this.leaving[node] = [...waiting, leaves];
      return leaves;
    }
  }

  class Host {
    readonly nic: NetworkInterface;
    conns = new Map<string, Conn>();
    /* Several flows can wait on the same port, each one for its client. */
    listeners = new Map<number, FlowRun[]>();

    constructor(
      readonly sim: Simulation,
      readonly name: string,
      readonly ip: string,
      readonly mac: string,
      readonly gateway: string,
      readonly prefixLength: number,
      readonly link: Link,
    ) {
      this.nic = new sim.P.NetworkInterface('eth0', mac, ip, frame => sim.wire(name, 0, link, frame, 'NetworkInterface'));
      link.ends.push({ node: name, iface: 0, receive: (frame, id) => this.receive(frame, id) });
    }

    sendSegment(dst: string, seg: TCPSegment): void {
      const nextHop = sameSubnet(dst, this.ip, this.prefixLength) ? dst : this.gateway;
      this.nic.sendDatagram({ src: this.ip, dst, ttl: 64, payload: seg }, nextHop);
    }

    receive(frame: EthernetFrame, id: number): void {
      const ignored = frame.dst !== this.mac && frame.dst !== BROADCAST;
      this.sim.log.push({ t: this.sim.now, kind: 'arrive', node: this.name, iface: 0, frame: id, ignored });
      this.nic.recvFrame(frame);
      const queue = this.nic.datagramsReceived();
      contract(Array.isArray(queue), 'NetworkInterface', t('datagramsReceived() must return the queue (an array) of received datagrams.', 'datagramsReceived() precisa devolver a fila (um array) de datagramas recebidos.'));
      for (const dgram of queue.splice(0)) {
        contract(!!dgram && typeof dgram === 'object' && !!dgram.payload?.sender, 'NetworkInterface', t('datagramsReceived() contained something that is not a datagram with a TCP segment.', 'datagramsReceived() trouxe algo que não é um datagrama com um segmento TCP.'));
        if (dgram.dst !== this.ip) continue;
        const seg = dgram.payload;
        const key = dgram.src + ':' + seg.srcPort + '>' + seg.dstPort;
        let conn = this.conns.get(key);
        const listener = this.listeners.get(seg.dstPort)?.find(f => f.awaits(dgram.src, seg.srcPort));
        if (!conn && listener && seg.sender.SYN) {
          conn = listener.accept(dgram.src, seg.srcPort);
          this.conns.set(key, conn);
        }
        conn?.receive(seg);
      }
    }

    tick(ms: number): void {
      this.nic.tick(ms);
      for (const c of this.conns.values()) c.tick(ms);
    }
  }

  class RouterNode {
    readonly nics: NetworkInterface[];
    readonly router: Router;
    readonly routes: { prefix: string; length: number; nextHop: string | null; iface: number }[] = [];

    constructor(
      readonly sim: Simulation,
      readonly name: string,
      readonly ifaces: { name: string; mac: string; ip: string; link: Link }[],
      routes: [string, number, string | null, number][],
    ) {
      this.nics = ifaces.map((f, i) => {
        f.link.ends.push({ node: name, iface: i, receive: (frame, id) => this.receive(i, f.mac, frame, id) });
        return new sim.P.NetworkInterface(f.name, f.mac, f.ip, frame => sim.wire(name, i, f.link, frame, 'NetworkInterface'));
      });
      this.router = new sim.P.Router(this.nics);
      for (const [prefix, length, nextHop, iface] of routes) {
        this.router.addRoute(prefix, length, nextHop, iface);
        this.routes.push({ prefix, length, nextHop, iface });
      }
    }

    receive(iface: number, mac: string, frame: EthernetFrame, id: number): void {
      const ignored = frame.dst !== mac && frame.dst !== BROADCAST;
      const entry: any = { t: this.sim.now, kind: 'arrive', node: this.name, iface, frame: id, ignored };
      if (!ignored && frame.type === 'ipv4') entry.expectedRoute = this.expected(frame.payload as IPv4Datagram);
      this.sim.log.push(entry);
      this.nics[iface].recvFrame(frame);
      this.router.route();
    }

    /* The right route by the table, for the screen to compare with what the learner's router did. */
    private expected(dgram: IPv4Datagram) {
      let best = null;
      for (const r of this.routes) {
        if (!sameSubnet(dgram.dst, r.prefix, r.length)) continue;
        if (!best || r.length > best.length) best = r;
      }
      if (!best) return { route: null, iface: null, drop: t('no route', 'sem rota') };
      if (dgram.ttl <= 1) return { route: best.prefix + '/' + best.length, iface: null, drop: t('TTL expired', 'TTL esgotado') };
      return { route: best.prefix + '/' + best.length, iface: best.iface, nextHop: best.nextHop ?? dgram.dst, drop: null };
    }

    tick(ms: number): void {
      for (const nic of this.nics) nic.tick(ms);
    }
  }

  /* The glue between sender and receiver, like CS 144's TCPPeer. Not a learner piece. */
  class Conn {
    readonly outbound: ByteStream;
    readonly inbound: ByteStream;
    readonly reassembler: Reassembler;
    readonly receiver: TCPReceiver;
    readonly sender: TCPSender;
    sentSYN = false;
    sentFIN = false;
    synAcked = false;
    aborted = false;
    private transmitted = false;
    private readonly congestion: CongestionControl | null;
    private heard: TCPReceiverMessage | null = null;

    constructor(
      readonly sim: Simulation,
      readonly host: Host,
      readonly localPort: number,
      readonly remoteIp: string,
      readonly remotePort: number,
      readonly isn: number,
      readonly isServer: boolean,
      capacity: number,
    ) {
      const P = sim.P;
      this.outbound = new P.ByteStream(CAPACITY);
      this.inbound = new P.ByteStream(capacity);
      this.reassembler = new P.Reassembler(this.inbound);
      this.receiver = new P.TCPReceiver(this.reassembler, this.inbound);
      this.sender = new P.TCPSender(this.outbound, isn, INITIAL_RTO);
      this.congestion = P.CongestionControl ? new P.CongestionControl(INITIAL_WINDOW) : null;
      sim.isnOf.set(host.ip + ':' + localPort + '>' + remoteIp + ':' + remotePort, isn);
    }

    private transmit = (msg: TCPSenderMessage): void => {
      checkSenderMessage(msg);
      const ack = this.receiver.send();
      checkReceiverMessage(ack);
      if (msg.SYN) this.sentSYN = true;
      if (msg.FIN) this.sentFIN = true;
      this.transmitted = true;
      this.host.sendSegment(this.remoteIp, { srcPort: this.localPort, dstPort: this.remotePort, sender: msg, receiver: ack });
    };

    push(): void {
      if (!this.aborted) this.sender.push(this.transmit);
    }

    receive(seg: TCPSegment): void {
      if (this.aborted) return;
      const needsAck = seqLen(seg.sender) > 0;
      if (seg.receiver.ackno !== null && ownUnwrap(seg.receiver.ackno, this.isn, 0) >= 1) this.synAcked = true;
      this.receiver.receive(seg.sender);
      this.hear(seg.receiver, needsAck);
      this.transmitted = false;
      this.sender.push(this.transmit);
      if (needsAck && !this.transmitted) this.transmit(this.sender.makeEmptyMessage());
    }

    /* The sender only knows one window. With the learner's congestion control, it is the smaller of
       the two. */
    private hear(msg: TCPReceiverMessage, hasData: boolean): void {
      const last = this.heard?.ackno ?? null;
      this.heard = msg;
      if (this.congestion && last !== null && msg.ackno !== null) {
        const advanced = ownUnwrap(msg.ackno, last, 0);
        if (msg.ackno !== last && advanced < 2 ** 31) this.congestion.onAck();
        else if (msg.ackno === last && !hasData && this.sender.sequenceNumbersInFlight() > 0) this.congestion.onDuplicateAck(this.segmentsInFlight());
      }
      this.sender.receive({ ...msg, windowSize: this.allowed(msg.windowSize) });
    }

    private allowed(rwnd: number): number {
      if (!this.congestion) return rwnd;
      return Math.min(rwnd, count(this.congestion.window(), 'CongestionControl.window') * MAX_PAYLOAD_SIZE);
    }

    private segmentsInFlight(): number {
      return Math.ceil(this.sender.sequenceNumbersInFlight() / MAX_PAYLOAD_SIZE);
    }

    tick(ms: number): void {
      if (this.aborted) return;
      const before = this.sender.consecutiveRetransmissions();
      this.sender.tick(ms, this.transmit);
      if (this.congestion && this.heard && this.sender.consecutiveRetransmissions() > before) {
        this.congestion.onTimeout(this.segmentsInFlight());
        this.sender.receive({ ...this.heard, windowSize: this.allowed(this.heard.windowSize) });
      }
      if (this.sender.consecutiveRetransmissions() > MAX_RETX) {
        this.aborted = true;
        const n = this.sender.consecutiveRetransmissions();
        this.sim.log.push({
          t: this.sim.now,
          kind: 'app',
          node: this.host.name,
          text: t('gave up after ' + n + ' consecutive retransmissions', 'desistiu depois de ' + n + ' retransmissões seguidas'),
        });
      }
    }

    done(): boolean {
      return this.sentFIN && this.sender.sequenceNumbersInFlight() === 0 && this.inbound.isFinished();
    }

    state(): string {
      if (this.aborted) return t('ABORTED', 'ABORTADA');
      if (this.done()) return 'CLOSED';
      if (!this.sentSYN) return this.isServer ? 'LISTEN' : 'CLOSED';
      const gotSYN = this.receiver.send().ackno !== null;
      if (!gotSYN) return 'SYN_SENT';
      if (!this.synAcked) return 'SYN_RCVD';
      const gotFIN = this.inbound.isClosed();
      if (this.sentFIN && gotFIN) return 'LAST_ACK';
      if (this.sentFIN) return 'FIN_WAIT';
      if (gotFIN) return 'CLOSE_WAIT';
      return 'ESTABLISHED';
    }

    view() {
      const r = this.receiver.send();
      checkReceiverMessage(r);
      const peerIsn = this.sim.isnOf.get(this.remoteIp + ':' + this.remotePort + '>' + this.host.ip + ':' + this.localPort);
      const inspect = typeof (this.sender as any).inspect === 'function' ? (this.sender as any).inspect() : null;
      const timer = inspect && Number.isFinite(inspect.rto) && Number.isFinite(inspect.timerElapsed)
        ? { rto: inspect.rto, deadline: inspect.timerRunning ? this.sim.now - inspect.timerElapsed + inspect.rto : null }
        : null;
      return {
        node: this.host.name,
        role: this.isServer ? 'server' : 'client',
        local: this.host.ip + ':' + this.localPort,
        remote: this.remoteIp + ':' + this.remotePort,
        state: this.state(),
        sender: {
          inFlight: count(this.sender.sequenceNumbersInFlight(), 'TCPSender.sequenceNumbersInFlight'),
          retransmissions: count(this.sender.consecutiveRetransmissions(), 'TCPSender.consecutiveRetransmissions'),
          buffered: count(this.outbound.bytesBuffered(), 'ByteStream.bytesBuffered'),
          timer,
        },
        receiver: {
          ackno: r.ackno === null || peerIsn === undefined ? null : ownUnwrap(r.ackno, peerIsn, this.inbound.bytesPushed()),
          window: r.windowSize,
          pending: count(this.reassembler.bytesPending(), 'Reassembler.bytesPending'),
          pushed: count(this.inbound.bytesPushed(), 'ByteStream.bytesPushed'),
          popped: count(this.inbound.bytesPopped(), 'ByteStream.bytesPopped'),
        },
      };
    }
  }

  /* The first line of an HTTP message, for the record: "GET / HTTP/1.1". */
  function firstLine(message: string): string {
    const end = message.indexOf(CRLF);
    const line = end === -1 ? message : message.slice(0, end);
    return line.length > 60 ? line.slice(0, 60) + '…' : line;
  }

  /* A client application and the matching server one. */
  class FlowRun {
    client: Host;
    server: Host | null;
    conn: Conn | null = null;
    serverConn: Conn | null = null;
    data: string;
    written = 0;
    received = '';
    private serverClosed = false;
    private lastRead = -Infinity;
    private reported = false;
    /* Only in HTTP flows: the server, what it wrote, and what came back to the client. */
    private http: HTTPConnection | null = null;
    private httpEnded = false;
    private served = '';
    private servedPushed = 0;
    private servedClosed = false;
    private response = '';
    private clientClosed = false;

    constructor(readonly sim: Simulation, readonly flow: Flow, readonly index: number) {
      this.client = sim.hosts[flow.client];
      this.server = sim.hosts[flow.server] ?? null;
      const sample = t(TEXT_EN, TEXT_PT);
      this.data = flow.request ?? sample.repeat(Math.ceil(flow.bytes / sample.length)).slice(0, flow.bytes);
      this.server?.listeners.set(flow.port, [...(this.server.listeners.get(flow.port) ?? []), this]);
    }

    get clientPort(): number {
      return 50000 + this.index;
    }

    awaits(remoteIp: string, remotePort: number): boolean {
      return !this.serverConn && remoteIp === this.client.ip && remotePort === this.clientPort;
    }

    get dstIp(): string {
      return this.flow.dstIp ?? this.server!.ip;
    }

    accept(remoteIp: string, remotePort: number): Conn {
      const server = this.server!;
      const isn = (ISN[server.name] + this.index * 1_000_003) % TWO_32;
      this.serverConn = new Conn(this.sim, server, this.flow.port, remoteIp, remotePort, isn, true, this.flow.capacity ?? CAPACITY);
      this.app(server.name, t('accepted connection from ', 'aceitou a conexão de ') + remoteIp + ':' + remotePort);
      if (this.flow.request !== undefined) {
        this.http = new HTTPConnection(webApp, {
          push: (data: string) => {
            if (!this.servedClosed) this.served += String(data);
          },
          close: () => {
            this.servedClosed = true;
          },
        });
      }
      return this.serverConn;
    }

    step(): void {
      const now = this.sim.now;
      if (!this.conn && now >= this.flow.at) {
        const port = this.clientPort;
        const isn = (ISN[this.client.name] + this.index * 1_000_003) % TWO_32;
        this.conn = new Conn(this.sim, this.client, port, this.dstIp, this.flow.port, isn, false, CAPACITY);
        this.client.conns.set(this.dstIp + ':' + this.flow.port + '>' + port, this.conn);
        this.app(this.client.name, t('opens connection to ', 'abre conexão com ') + this.dstIp + ':' + this.flow.port);
      }
      if (this.conn) this.clientStep();
      if (this.serverConn) this.serverStep(now);
    }

    private clientStep(): void {
      const c = this.conn!;
      const isHTTP = this.flow.request !== undefined;
      if (this.written < this.data.length) {
        const before = c.outbound.bytesPushed();
        c.outbound.push(this.data.slice(this.written, this.written + c.outbound.availableCapacity()));
        this.written += c.outbound.bytesPushed() - before;
        if (this.written === this.data.length && isHTTP) {
          this.app(this.client.name, t('sent ', 'mandou ') + firstLine(this.data) + ' (' + bytes(this.written) + ')');
        } else if (this.written === this.data.length) {
          c.outbound.close();
          this.app(this.client.name, t('wrote ', 'escreveu ') + bytes(this.written) + t(' and closed sending', ' e fechou o envio'));
        }
      }
      c.push();
      if (c.inbound.bytesBuffered()) {
        if (isHTTP) this.response += c.inbound.peek();
        c.inbound.pop(c.inbound.bytesBuffered());
      }
      /* With Connection: close, the server closing is what marks the end of the response. */
      if (isHTTP && !this.clientClosed && c.inbound.isFinished()) {
        this.clientClosed = true;
        c.outbound.close();
        const what = this.response ? firstLine(this.response) : t('nothing', 'nada');
        this.app(this.client.name, t('received ', 'recebeu ') + what + ' (' + bytes(this.response.length) + t(') and closed', ') e fechou'));
      }
    }

    /* The HTTP server: hands HTTPConnection everything that arrives and puts what it writes on the wire. */
    private httpServerStep(): void {
      const s = this.serverConn!;
      const http = this.http!;
      if (s.inbound.bytesBuffered()) {
        const chunk = s.inbound.peek();
        s.inbound.pop(chunk.length);
        this.received += chunk;
        http.receive(chunk);
      }
      if (!this.httpEnded && s.inbound.isFinished()) {
        this.httpEnded = true;
        http.end();
      }
      if (this.servedPushed < this.served.length) {
        const before = s.outbound.bytesPushed();
        s.outbound.push(this.served.slice(this.servedPushed, this.servedPushed + s.outbound.availableCapacity()));
        this.servedPushed += s.outbound.bytesPushed() - before;
      }
      if (!this.serverClosed && this.servedClosed && this.servedPushed === this.served.length) {
        this.serverClosed = true;
        s.outbound.close();
        const what = this.served ? firstLine(this.served) : t('nothing', 'nada');
        this.app(this.server!.name, t('answered ', 'respondeu ') + what + ' (' + bytes(this.served.length) + t(') and closed', ') e fechou'));
      }
      s.push();
    }

    private serverStep(now: number): void {
      if (this.http) return this.httpServerStep();
      const s = this.serverConn!;
      const every = this.flow.readEvery ?? 0;
      if (s.inbound.bytesBuffered() && now - this.lastRead >= every) {
        const chunk = s.inbound.peek().slice(0, this.flow.readChunk ?? Infinity);
        s.inbound.pop(chunk.length);
        this.received += chunk;
        this.lastRead = now;
        if (this.flow.readChunk) this.app(this.server!.name, t('read ', 'leu ') + bytes(chunk.length));
      }
      if (!this.serverClosed && s.inbound.isFinished()) {
        this.serverClosed = true;
        s.outbound.close();
        const status = this.received === this.data ? t('intact', 'íntegros') : t('corrupted', 'diferentes do enviado');
        this.app(this.server!.name, t('received ', 'recebeu ') + bytes(this.received.length) + ' ' + status + t(' and closed', ' e fechou'));
      }
      s.push();
      if (!this.reported && this.settled() && !this.flow.expectFailure) {
        this.reported = true;
        this.app(this.server!.name, t('sees the connection closed', 'vê a conexão encerrada'));
      }
    }

    private app(node: string, text: string): void {
      this.sim.log.push({ t: this.sim.now, kind: 'app', node, text });
    }

    settled(): boolean {
      if (this.conn?.aborted || this.serverConn?.aborted) return true;
      return !!this.conn?.done() && !!this.serverConn?.done();
    }

    states() {
      return [this.conn, this.serverConn].filter((c): c is Conn => c !== null).map(c => c.view());
    }

    summary(settled: boolean) {
      const aborted = !!(this.conn?.aborted || this.serverConn?.aborted);
      if (this.flow.request !== undefined) {
        return {
          client: this.flow.client,
          server: this.flow.server,
          dst: this.dstIp + ':' + this.flow.port,
          bytes: this.data.length,
          delivered: this.received.length,
          intact: this.received === this.data && this.response === this.served && this.served.length > 0,
          closed: settled && !aborted,
          aborted,
          expectFailure: false,
          http: { request: this.data, response: this.response, served: this.served },
        };
      }
      return {
        client: this.flow.client,
        server: this.flow.server,
        dst: this.dstIp + ':' + this.flow.port,
        bytes: this.data.length,
        delivered: this.received.length,
        intact: this.received === this.data,
        closed: settled && !aborted,
        aborted,
        expectFailure: !!this.flow.expectFailure,
      };
    }
  }

  return {
    run,
    running,
    console,
    logs,
    adopt,
    contract,
    describeCrash,
    t,
    scenarios: () => {
      const all = makeScenarios();
      return Object.keys(all).map(id => ({ id, title: all[id].title }));
    },
  };
})();
