/* The full path: a message from the application down to the bytes on the cable, and back up. Runs
   after net.ts, whose tools it shares.

   ana's computer runs the student's pieces, from the driver to HTTP, against a simulated card. What
   is past the cable (r1, r2, web, dns and rita) always runs the reference ones, so a header built
   wrong is refused by someone who reads it right. The clock is virtual and counts microseconds: the
   same code gives the same log. */

interface PathSlot { state: 'empty' | 'card' | 'done'; frame: number | null }

interface PathEvent {
  t: number;
  layer: 'app' | 'transport' | 'ip' | 'link' | 'driver' | 'card' | 'cable' | 'outside';
  /* Down is towards the cable. */
  way: 'down' | 'up' | null;
  title: string;
  detail: string | null;
  frame: number | null;
  bad: boolean;
  send: PathSlot[];
  receive: PathSlot[];
  interrupts: boolean;
  backlog: number;
}

/* What NetworkInterface carries here: the datagram's payload is already bytes. */
interface PathPayload { protocol: number; bytes: number[] }

/* var, and not const: Swift reads __path as a property of the global object. */
var __path = (() => {
  const REF: Record<string, any> = {
    ByteStream, Reassembler, wrap, unwrap, TCPReceiver, TCPSender, NetworkInterface, Router,
    parseRequestLine, Headers, RequestParser, defaultHeaders, ResponseWriter, ChunkedBody, HTTPConnection, PersistentConnection,
    toHex, toBits, fromHex, hasFlag, setFlag, clearFlag, toggleFlag, highNibble, lowNibble, joinNibbles, readBits,
    writeU16, readU16, writeU32, readU32, readU16LE,
    internetChecksum, checksumHolds, tcpChecksum, buildEthernet, parseEthernet, buildARP, parseARP, buildIPv4, parseIPv4,
    buildPing, answerPing, readReply, buildUDP, parseUDP, buildQuery, parseAnswer, buildTCP, parseTCP,
    DescriptorRing, startCard, FrameTransmitter, FrameReceiver, ReceivePoller,
  };
  const { t, contract } = __net;
  const seqLen = sequenceLength;
  const near = unwrap;

  const SEND_SLOTS = 4;
  const RECEIVE_SLOTS = 8;
  const BUDGET = 4;
  const MTU = 1500;

  /* Microseconds. */
  const DMA = 5;
  const INTERRUPT = 5;
  const LATE_INTERRUPT = 3000;
  const HELD = 5000;
  const TURN = 10;
  const LAN = 100;
  const WAN = 8000;
  const SECOND = 1_000_000;

  const RTO = 1000;
  const CAPACITY = 32000;
  const MAX_RETRANSMISSIONS = 6;

  const ANA = { ip: '10.0.0.2', mac: '02:00:00:00:00:02' };
  const R1 = { ip: '10.0.0.1', mac: '02:00:00:00:00:01' };
  const R2 = '172.16.0.2';
  const WEB = '192.168.7.10';
  const RITA = '192.168.7.20';
  const DNS = '192.168.7.53';
  const NAMES: Record<string, string> = { [R1.ip]: 'r1', [R2]: 'r2', [WEB]: 'web', [RITA]: 'rita', [DNS]: 'dns', [ANA.ip]: 'ana' };
  const SITE = 'web.example';

  type Fault = 'late' | 'hold' | 'short' | 'flip';

  function rebind(pieces: Record<string, any>): void {
    __useHTTP(pieces);
    __useBits(pieces);
    __useWire(pieces);
    __useDriver(pieces);
  }

  const count = (n: number) => String(n).replace(/\B(?=(\d{3})+$)/g, t(',', '.'));
  const bytesOf = (n: number) => count(n) + (n === 1 ? ' byte' : ' bytes');
  const millis = (us: number) => (us / 1000).toFixed(1).replace('.', t('.', ',')) + ' ms';
  const nameOf = (ip: string) => NAMES[ip] ?? ip;

  /* A piece that builds a header must return bytes, or the error shows up far from its cause. */
  function checked(piece: string, value: any): number[] {
    contract(
      Array.isArray(value) && value.every(b => Number.isInteger(b) && b >= 0 && b <= 255),
      piece,
      piece + t(' must return a list of bytes, numbers from 0 to 255', ' precisa devolver uma lista de bytes, números de 0 a 255'),
    );
    return value;
  }

  /* ---------- The card ---------- */

  class Card implements CardRegisters {
    readonly sending: Slot[] = slots(SEND_SLOTS);
    readonly receiving: Slot[] = slots(RECEIVE_SLOTS);
    status = 0;
    accepted = 0;
    interrupts = true;
    onSent: () => void = () => {};
    onReceived: () => void = () => {};
    private sendAt = 0;
    private receiveAt = 0;
    private reading = false;
    /* Read already, and not given back yet. */
    private readonly sent = new Set<Slot>();
    private ringing = false;
    private unseen = 0;

    constructor(private readonly world: World) {}

    readStatus(): number { return this.status; }

    writeStatus(bits: number): void {
      this.status = bits;
      const known = FEATURE_CHECKSUM | FEATURE_MAC | FEATURE_MTU;
      if ((bits & FEATURES_OK) !== 0 && (this.accepted & ~known) !== 0) this.status &= ~FEATURES_OK;
    }

    readFeatures(): number { return FEATURE_CHECKSUM | FEATURE_MAC | FEATURE_MTU; }

    acceptFeatures(bits: number): void { this.accepted = bits; }

    readConfig(at: number): number {
      const config = [...macBytes(ANA.mac), 0, 0, 0, 0, MTU & 0xff, MTU >>> 8];
      return config[at] ?? 0;
    }

    readonly line: InterruptLine = {
      disable: () => { this.interrupts = false; },
      enable: () => { this.interrupts = true; },
      hasWork: () => this.unseen > 0,
    };

    /* The doorbell: there are frames to read. */
    ring(): void {
      if (this.reading) return;
      this.reading = true;
      this.world.after(DMA, () => this.readNext());
    }

    private readNext(): void {
      const slot = this.sending[this.sendAt];
      if (slot.owner !== 'card' || !slot.buffer || this.sent.has(slot)) {
        this.reading = false;
        return;
      }
      this.sendAt = (this.sendAt + 1) % this.sending.length;
      this.sent.add(slot);
      const frame = slot.buffer.slice(CARD_HEADER, slot.length);
      const id = this.world.frameId(slot.buffer, frame);
      this.world.log('card', 'down', t('reads the frame from memory', 'lê o quadro da memória'), bytesOf(frame.length), id);
      this.world.after(LAN, () => this.world.outside.receive(frame, id));
      const giveBack = () => {
        this.sent.delete(slot);
        slot.owner = 'driver';
        this.world.log('card', null, t('returns the slot of the frame it sent', 'devolve a vaga do quadro que mandou'), null, id);
        this.interrupt(this.onSent, true);
      };
      if (this.world.faults.has('hold')) this.world.after(HELD, giveBack);
      else this.world.after(DMA, giveBack);
      this.world.after(DMA, () => this.readNext());
    }

    /* A frame came from the cable. */
    arrive(frame: number[], id: number): void {
      const slot = this.receiving[this.receiveAt];
      if (slot.owner !== 'card' || !slot.buffer || slot.buffer.length < CARD_HEADER + frame.length) {
        this.world.counters.dropped++;
        this.world.log('card', 'up', t('drops the frame: no empty buffer', 'joga o quadro fora: não há buffer vazio'), null, id, true);
        return;
      }
      this.receiveAt = (this.receiveAt + 1) % this.receiving.length;
      const length = this.world.takeFault('short', frame) ? 20 : CARD_HEADER + frame.length;
      for (let i = 0; i < CARD_HEADER; i++) slot.buffer[i] = 0;
      for (let i = 0; i < frame.length; i++) slot.buffer[CARD_HEADER + i] = frame[i];
      slot.length = length;
      this.world.name(slot.buffer, id);
      slot.owner = 'driver';
      this.unseen++;
      const lied = length !== CARD_HEADER + frame.length;
      this.world.log('card', 'up', t('writes the frame into an empty buffer', 'escreve o quadro num buffer vazio'),
        lied ? t('but says the length is 20', 'mas diz que o tamanho é 20') : bytesOf(length), id, lied);
      if (this.interrupts) this.interrupt(this.onReceived, false);
    }

    /* The driver took a buffer: what it has not seen yet goes down. */
    seen(n: number): void { this.unseen = Math.max(0, this.unseen - n); }

    private interrupt(handler: () => void, sent: boolean): void {
      if (!sent) {
        if (this.ringing) return;
        this.ringing = true;
      }
      this.world.after(this.world.faults.has('late') ? LATE_INTERRUPT : INTERRUPT, () => {
        if (!sent) {
          this.ringing = false;
          if (!this.interrupts) return;
        }
        this.world.counters.interrupts++;
        this.world.log('card', sent ? null : 'up', t('interrupts the processor', 'interrompe o processador'),
          sent ? t('there are sent frames to clean up', 'há quadros enviados para recolher') : t('there are received frames', 'há quadros recebidos'));
        this.world.asAna(handler);
      });
    }
  }

  function slots(n: number): Slot[] {
    return Array.from({ length: n }, () => ({ buffer: null, length: 0, owner: 'driver' as const }));
  }

  /* ---------- One end of a TCP connection ---------- */

  class Endpoint {
    readonly outbound: ByteStream;
    readonly inbound: ByteStream;
    private readonly receiver: TCPReceiver;
    private readonly sender: TCPSender;
    private readonly reassembler: Reassembler;
    private sentFIN = false;
    private transmitted = false;
    aborted = false;

    constructor(P: Record<string, any>, readonly port: number, readonly remotePort: number, isn: number, private readonly emit: (segment: TCPSegment) => void) {
      this.outbound = new P.ByteStream(CAPACITY);
      this.inbound = new P.ByteStream(CAPACITY);
      this.reassembler = new P.Reassembler(this.inbound);
      this.receiver = new P.TCPReceiver(this.reassembler, this.inbound);
      this.sender = new P.TCPSender(this.outbound, isn, RTO);
    }

    private transmit = (message: TCPSenderMessage): void => {
      if (message.FIN) this.sentFIN = true;
      this.transmitted = true;
      this.emit({ srcPort: this.port, dstPort: this.remotePort, sender: message, receiver: this.receiver.send() });
    };

    push(): void {
      if (!this.aborted) this.sender.push(this.transmit);
    }

    receive(segment: TCPSegment): void {
      if (this.aborted) return;
      const needsAck = seqLen(segment.sender) > 0;
      this.receiver.receive(segment.sender);
      this.sender.receive(segment.receiver);
      this.transmitted = false;
      this.sender.push(this.transmit);
      if (needsAck && !this.transmitted) this.transmit(this.sender.makeEmptyMessage());
    }

    tick(ms: number): void {
      if (this.aborted) return;
      this.sender.tick(ms, this.transmit);
      if (this.sender.consecutiveRetransmissions() > MAX_RETRANSMISSIONS) this.aborted = true;
    }

    read(): string {
      const text = this.inbound.peek();
      this.inbound.pop(text.length);
      return text;
    }

    done(): boolean {
      return this.aborted || (this.sentFIN && this.sender.sequenceNumbersInFlight() === 0 && this.inbound.isFinished());
    }
  }

  function flagsOf(segment: TCPSegment): string {
    const { sender, receiver } = segment;
    const names = [sender.SYN && 'SYN', receiver.ackno !== null && 'ACK', sender.FIN && 'FIN', (sender.RST || receiver.RST) && 'RST'].filter(Boolean);
    const size = sender.payload.length;
    return names.join(' ') + (size ? ', ' + bytesOf(size) : '');
  }

  function firstLine(text: string): string {
    return text.split(CRLF)[0].slice(0, 60);
  }

  /* ---------- ana's computer, with the student's pieces ---------- */

  class Ana {
    private readonly transmitter: FrameTransmitter;
    private readonly receiver: FrameReceiver;
    private readonly poller: ReceivePoller;
    private readonly iface: NetworkInterface;
    readonly backlog: { bytes: number[]; id: number }[] = [];
    /* Events that wait for the frame their datagram will travel in. */
    private readonly waiting = new Map<unknown, PathEvent[]>();
    onPing: (reply: PingReply, from: string) => void = () => {};
    onUDP: (datagram: UDPDatagram, from: string) => void = () => {};
    server: Endpoint | null = null;
    private http: HTTPConnection | null = null;
    private response = '';
    private responded = false;
    private closed = false;
    private pushed = 0;
    private httpEnded = false;
    private woke = false;

    constructor(private readonly world: World, private readonly P: Record<string, any>) {
      const { card } = world;
      const info: CardInfo = P.startCard(card);
      contract(!!info && typeof info.mac === 'string' && Number.isInteger(info.mtu), 'startCard',
        t('startCard must return { mac, mtu }', 'startCard precisa devolver { mac, mtu }'));
      contract((card.status & DRIVER_OK) !== 0, 'startCard',
        t('startCard returned without turning DRIVER_OK on', 'startCard voltou sem ligar DRIVER_OK'));
      world.log('driver', null, t('starts the card', 'liga a placa'), 'MAC ' + info.mac + ', MTU ' + count(info.mtu));

      const sendRing: DescriptorRing = new P.DescriptorRing(card.sending);
      const receiveRing: DescriptorRing = new P.DescriptorRing(card.receiving);
      this.transmitter = new P.FrameTransmitter(sendRing, () => card.ring(), () => {
        this.woke = true;
        world.log('driver', null, t('takes back the sent buffers', 'recolhe os buffers enviados'), t('there is room: the queue runs again', 'abriu lugar: a fila volta a andar'));
        this.flush();
      });
      this.receiver = new P.FrameReceiver(receiveRing, CARD_HEADER + 14 + info.mtu, () => {}, (frame: number[]) => this.frameIn(frame));
      this.poller = new P.ReceivePoller(card.line, () => this.schedulePoll(), (limit: number) => {
        const taken = this.receiver.receive(limit);
        card.seen(taken);
        return taken;
      });
      this.receiver.fill();
      world.log('driver', null, t('posts empty buffers to the receive ring', 'entrega buffers vazios ao anel de recepção'), null);

      card.onSent = () => {
        this.woke = false;
        this.transmitter.onInterrupt();
        if (!this.woke) world.log('driver', null, t('takes back the sent buffers', 'recolhe os buffers enviados'), null);
      };
      card.onReceived = () => {
        this.poller.onInterrupt();
        if (!card.interrupts) {
          world.log('driver', 'up', t('turns interrupts off and asks for a turn', 'desliga a interrupção e pede a vez'), null);
        }
      };
      this.iface = new P.NetworkInterface('eth0', info.mac, ANA.ip, (frame: EthernetFrame) => this.frameOut(frame));
    }

    private schedulePoll(): void {
      this.world.after(TURN, () => this.world.asAna(() => {
        this.world.counters.polls++;
        const taken = this.poller.poll(BUDGET);
        this.world.log('driver', 'up', t('took ', 'pegou ') + count(taken) + t(taken === 1 ? ' frame in this turn' : ' frames in this turn', taken === 1 ? ' quadro nesta vez' : ' quadros nesta vez'),
          this.world.card.interrupts ? t('ring empty: interrupts are back on', 'anel vazio: a interrupção volta') : t('there may be more: asks for another turn', 'pode haver mais: pede outra vez'));
      }));
    }

    /* From the interface to the driver. */
    private frameOut(frame: EthernetFrame): void {
      const { world, P } = this;
      let bytes: number[];
      let title: string;
      if (frame.type === 'arp') {
        const message = frame.payload as ARPMessage;
        const body = checked('buildARP', P.buildARP(message));
        bytes = checked('buildEthernet', P.buildEthernet({ dst: frame.dst, src: frame.src, type: ETHERTYPE_ARP, payload: body }));
        title = message.op === 'request' ? t('asks who has ', 'pergunta quem tem ') + message.targetIp : t('answers with its MAC', 'responde com o próprio MAC');
      } else {
        const datagram = frame.payload as IPv4Datagram;
        const { protocol, bytes: payload } = datagram.payload as unknown as PathPayload;
        const packet = checked('buildIPv4', P.buildIPv4({ src: datagram.src, dst: datagram.dst, ttl: datagram.ttl, protocol, payload }));
        bytes = checked('buildEthernet', P.buildEthernet({ dst: frame.dst, src: frame.src, type: ETHERTYPE_IPV4, payload: packet }));
        title = t('puts the packet in an Ethernet frame', 'põe o pacote num quadro Ethernet');
      }
      const id = world.addFrame(bytes);
      for (const event of this.waiting.get(frame.payload) ?? []) event.frame = id;
      this.waiting.delete(frame.payload);
      world.log('link', 'down', title, t('to ', 'para ') + frame.dst, id);
      this.backlog.push({ bytes, id });
      this.flush();
      if (this.backlog.some(waiting => waiting.id === id)) {
        world.log('driver', 'down', t('the send ring is full: the frame waits', 'o anel de envio está cheio: o quadro espera'), null, id);
      }
    }

    /* Hands frames over while the ring takes them. */
    private flush(): void {
      const { world } = this;
      while (this.backlog.length > 0) {
        const { bytes, id } = this.backlog[0];
        world.current = id;
        if (this.transmitter.isStopped() || !this.transmitter.send(bytes)) return;
        this.backlog.shift();
        world.log('driver', 'down', t('posts the frame and rings the doorbell', 'entrega o quadro e toca a campainha'), null, id);
      }
    }

    private discard(layer: 'link' | 'ip' | 'transport', what: string, id: number): void {
      this.world.counters.refused++;
      this.world.log(layer, 'up', what, null, id, true);
    }

    /* From the driver to the interface. */
    private frameIn(bytes: number[]): void {
      const { world, P } = this;
      const id = world.findFrame(bytes);
      const frame: RawFrame | null = P.parseEthernet(bytes);
      if (!frame) return this.discard('link', t('discards the frame: too short', 'descarta o quadro: curto demais'), id);
      if (frame.type === ETHERTYPE_ARP) {
        const message: ARPMessage | null = P.parseARP(frame.payload);
        if (!message) return this.discard('link', t('discards an ARP it cannot read', 'descarta um ARP que não entende'), id);
        world.log('link', 'up', message.op === 'reply'
          ? t('learns the MAC of ', 'aprende o MAC de ') + message.senderIp
          : message.senderIp + t(' asks who has ', ' pergunta quem tem ') + message.targetIp, message.senderMac, id);
        this.iface.recvFrame({ src: frame.src, dst: frame.dst, type: 'arp', payload: message });
        return;
      }
      if (frame.type !== ETHERTYPE_IPV4) return;
      world.log('link', 'up', t('takes the packet out of the frame', 'tira o pacote do quadro'), t('from ', 'de ') + frame.src, id);
      const packet: RawPacket | null = P.parseIPv4(frame.payload);
      if (!packet) return this.discard('ip', t('discards the packet: the header does not check', 'descarta o pacote: o cabeçalho não confere'), id);
      const payload = { protocol: packet.protocol, bytes: packet.payload } as unknown as TCPSegment;
      this.iface.recvFrame({ src: frame.src, dst: frame.dst, type: 'ipv4', payload: { src: packet.src, dst: packet.dst, ttl: packet.ttl, payload } });
      for (const datagram of this.iface.datagramsReceived().splice(0)) this.packetIn(datagram, id);
    }

    private packetIn(datagram: IPv4Datagram, id: number): void {
      const { world, P } = this;
      const { protocol, bytes } = datagram.payload as unknown as PathPayload;
      world.log('ip', 'up', t('the packet is for this computer', 'o pacote é para este computador'),
        t('from ', 'de ') + nameOf(datagram.src) + ', ' + datagram.src, id);
      const refuse = (name: string) => this.discard('transport', t('discards the ', 'descarta o ') + name + t(': the checksum does not hold', ': o checksum não confere'), id);
      if (protocol === PROTOCOL_ICMP) {
        const answer: number[] | null = P.answerPing(bytes);
        if (answer) {
          world.log('transport', 'up', t('it is a ping: answers with the same data', 'é um ping: responde com os mesmos dados'), null, id);
          this.sendPacket(datagram.src, PROTOCOL_ICMP, checked('answerPing', answer), t('ping reply', 'resposta de ping'));
          return;
        }
        const reply: PingReply | null = P.readReply(bytes);
        if (!reply) return refuse('ICMP');
        world.log('transport', 'up', reply.kind === 'reply' ? t('it is the reply to ping ', 'é a resposta do ping ') + reply.sequence
          : t('it is an ICMP error about ping ', 'é um erro ICMP sobre o ping ') + reply.sequence, null, id);
        this.onPing(reply, datagram.src);
      } else if (protocol === PROTOCOL_UDP) {
        const message: UDPDatagram | null = P.parseUDP(datagram.src, datagram.dst, bytes);
        if (!message) return refuse('UDP');
        world.log('transport', 'up', t('UDP for port ', 'UDP para a porta ') + message.dstPort, bytesOf(message.payload.length), id);
        this.onUDP(message, datagram.src);
      } else if (protocol === PROTOCOL_TCP) {
        const segment: TCPSegment | null = P.parseTCP(datagram.src, datagram.dst, bytes);
        if (!segment) return refuse('TCP');
        world.log('transport', 'up', t('TCP segment for port ', 'segmento TCP para a porta ') + segment.dstPort, flagsOf(segment), id);
        this.segmentIn(segment, datagram.src);
      }
    }

    sendPacket(dst: string, protocol: number, bytes: number[], what: string, ttl = 64): void {
      const { world } = this;
      const datagram = { src: ANA.ip, dst, ttl, payload: { protocol, bytes } as unknown as TCPSegment };
      const events = [
        world.log('transport', 'down', t('builds the ', 'monta ') + what, bytesOf(bytes.length)),
        world.log('ip', 'down', t('puts it in an IPv4 packet', 'põe num pacote IPv4'), t('to ', 'para ') + nameOf(dst) + ', ' + dst + ', TTL ' + ttl),
      ];
      this.waiting.set(datagram, events);
      this.iface.sendDatagram(datagram, R1.ip);
    }

    /* ---- The page server ---- */

    private segmentIn(segment: TCPSegment, from: string): void {
      const { world, P } = this;
      if (!this.server) {
        if (!segment.sender.SYN || segment.dstPort !== 80) return;
        this.server = new Endpoint(P, 80, segment.srcPort, 1204555300, out => {
          this.sendPacket(from, PROTOCOL_TCP, checked('buildTCP', P.buildTCP(ANA.ip, from, out)), t('TCP segment, ', 'o segmento TCP, ') + flagsOf(out));
        });
        this.http = new P.HTTPConnection((request: HTTPRequest, w: ResponseWriter) => world.site(request, w), {
          push: (data: string) => { this.response += data; },
          close: () => { this.closed = true; },
        });
        world.log('app', null, t('a connection opens on port 80', 'uma conexão se abre na porta 80'), t('from ', 'de ') + nameOf(from));
      }
      this.server.receive(segment);
      this.serve();
    }

    private serve(): void {
      const server = this.server!;
      const { world } = this;
      const text = server.read();
      if (text) {
        world.log('app', 'up', t('HTTP reads ', 'o HTTP lê ') + firstLine(text), bytesOf(text.length));
        this.http!.receive(text);
      }
      if (!this.httpEnded && server.inbound.isFinished()) {
        this.httpEnded = true;
        this.http!.end();
      }
      if (this.response && !this.responded) {
        this.responded = true;
        world.log('app', 'down', t('HTTP answers ', 'o HTTP responde ') + firstLine(this.response), bytesOf(this.response.length));
      }
      if (this.pushed < this.response.length) {
        const before = server.outbound.bytesPushed();
        server.outbound.push(this.response.slice(this.pushed));
        this.pushed += server.outbound.bytesPushed() - before;
      }
      if (this.closed && this.pushed === this.response.length) server.outbound.close();
      server.push();
    }

    tick(): void {
      this.iface.tick(1);
      if (this.server) {
        this.server.tick(1);
        if (!this.server.done()) this.serve();
      }
    }
  }

  /* ---------- Past the cable, with the reference pieces ---------- */

  class Outside {
    /* r1 only knows ana's MAC after asking, like any router. */
    private anaMac: string | null = null;
    private waiting: number[][] = [];
    private asking = false;
    client: Endpoint | null = null;
    page = '';
    answered = new Set<number>();

    constructor(private readonly world: World) {}

    receive(bytes: number[], id: number): void {
      const { world } = this;
      const refuse = (who: string, why: string) => {
        world.counters.refused++;
        world.log('outside', 'down', who + t(' refuses the frame', ' recusa o quadro'), why, id, true);
      };
      const frame = parseEthernet(bytes);
      if (!frame || bytes.length < 60) return refuse('r1', t('shorter than 60 bytes', 'mais curto que 60 bytes'));
      if (frame.dst !== R1.mac && frame.dst !== BROADCAST) return refuse('r1', t('addressed to ', 'endereçado a ') + frame.dst);
      if (frame.type === ETHERTYPE_ARP) {
        const message = parseARP(frame.payload);
        if (!message) return refuse('r1', t('the ARP does not make sense', 'o ARP não faz sentido'));
        if (message.senderIp === ANA.ip) this.learn(message.senderMac);
        if (message.op === 'request' && message.targetIp === R1.ip) {
          world.log('outside', 'down', t('r1 answers with its MAC', 'r1 responde com o próprio MAC'), R1.mac, id);
          this.arp('reply', message.senderMac);
        }
        return;
      }
      if (frame.type !== ETHERTYPE_IPV4) return refuse('r1', t('unknown type', 'tipo desconhecido'));
      const packet = parseIPv4(frame.payload);
      if (!packet) return refuse('r1', t('the IPv4 header does not check', 'o cabeçalho IPv4 não confere'));
      this.forward(packet, frame.payload, id);
    }

    /* r1, then r2, then the network where web, rita and dns live. */
    private forward(packet: RawPacket, original: number[], id: number): void {
      const { world } = this;
      const routers = [{ name: 'r1', ip: R1.ip, delay: 0 }, { name: 'r2', ip: R2, delay: WAN }];
      let ttl = packet.ttl;
      let delay = 0;
      for (const router of routers) {
        delay += router.delay;
        ttl--;
        if (ttl > 0) continue;
        const quoted = original.slice(0, 28);
        world.after(delay, () => {
          world.log('outside', 'down', router.name + t(' drops the packet: the TTL ran out', ' descarta o pacote: o TTL acabou'), t('and tells ana', 'e avisa ana'), id);
          this.toAna(router.ip, PROTOCOL_ICMP, sealICMP([11, 0, 0, 0, 0, 0, 0, 0, ...quoted]), delay);
        });
        return;
      }
      world.after(delay + LAN, () => this.deliver(packet, id));
    }

    private deliver(packet: RawPacket, id: number): void {
      const { world } = this;
      const who = nameOf(packet.dst);
      const refuse = (what: string) => {
        world.counters.refused++;
        world.log('outside', 'down', who + t(' refuses the ', ' recusa o ') + what, t('the checksum does not hold', 'o checksum não confere'), id, true);
      };
      if (packet.protocol === PROTOCOL_ICMP) {
        const reply = readReply(packet.payload);
        if (reply) {
          this.answered.add(reply.sequence);
          return void world.log('outside', 'down', who + t(' gets the reply to ping ', ' recebe a resposta do ping ') + reply.sequence, null, id);
        }
        const answer = answerPing(packet.payload);
        if (!answer) return refuse('ICMP');
        world.log('outside', 'down', who + t(' answers the ping', ' responde ao ping'), null, id);
        return this.toAna(packet.dst, PROTOCOL_ICMP, answer);
      }
      if (packet.protocol === PROTOCOL_UDP && packet.dst === DNS) {
        const query = parseUDP(packet.src, packet.dst, packet.payload);
        if (!query) return refuse('UDP');
        const asked = readQuery(query.payload);
        if (!asked) return refuse('DNS');
        world.log('outside', 'down', t('dns looks for ', 'dns procura ') + asked.name, null, id);
        const answer = asked.name.toLowerCase() === SITE ? dnsAnswer(query.payload, WEB) : dnsAnswer(query.payload, null);
        return this.toAna(DNS, PROTOCOL_UDP, buildUDP(DNS, ANA.ip, { srcPort: 53, dstPort: query.srcPort, payload: answer }));
      }
      if (packet.protocol === PROTOCOL_TCP && packet.dst === RITA && this.client) {
        const segment = parseTCP(packet.src, packet.dst, packet.payload);
        if (!segment) return refuse('TCP');
        world.log('outside', 'down', t('rita gets the segment', 'rita recebe o segmento'), flagsOf(segment), id);
        this.client.receive(segment);
        this.page += this.client.read();
        if (this.client.inbound.isFinished()) this.client.outbound.close();
        this.client.push();
      }
    }

    learn(mac: string): void {
      this.anaMac = mac;
      for (const packet of this.waiting.splice(0)) this.frame({ dst: mac, src: R1.mac, type: ETHERTYPE_IPV4, payload: packet });
    }

    private arp(op: 'request' | 'reply', target: string): void {
      const payload = buildARP({ op, senderMac: R1.mac, senderIp: R1.ip, targetMac: op === 'request' ? '00:00:00:00:00:00' : target, targetIp: ANA.ip });
      this.frame({ dst: target, src: R1.mac, type: ETHERTYPE_ARP, payload });
    }

    /* A packet for ana leaves its sender, crosses the routers and reaches the cable. */
    toAna(src: string, protocol: number, payload: number[], delay = src === R1.ip ? 0 : WAN + LAN): void {
      const ttl = src === R1.ip ? 64 : src === R2 ? 63 : 62;
      const packet = buildIPv4({ src, dst: ANA.ip, ttl, protocol, payload });
      this.world.after(delay, () => {
        if (this.anaMac) return this.frame({ dst: this.anaMac, src: R1.mac, type: ETHERTYPE_IPV4, payload: packet });
        this.waiting.push(packet);
        if (this.asking) return;
        this.asking = true;
        this.world.log('outside', 'up', t('r1 asks who has ', 'r1 pergunta quem tem ') + ANA.ip, null);
        this.arp('request', BROADCAST);
      });
    }

    private frame(raw: RawFrame): void {
      const { world } = this;
      const bytes = buildEthernet(raw);
      const id = world.addFrame(bytes);
      world.after(LAN, () => {
        if (world.takeFault('flip', bytes)) {
          bytes[bytes.length > 60 ? bytes.length - 4 : 40] ^= 0x10;
          world.log('cable', 'up', t('a bit flips on the way', 'um bit vira no caminho'), null, id, true);
        } else {
          world.log('cable', 'up', t('the frame reaches the card', 'o quadro chega à placa'), bytesOf(bytes.length), id);
        }
        world.card.arrive(bytes, id);
      });
    }

    visit(target: string): void {
      this.client = new Endpoint(REF, 51000, 80, 4294966796, segment => {
        this.toAna(RITA, PROTOCOL_TCP, buildTCP(RITA, ANA.ip, segment));
      });
      this.client.outbound.push(['GET ' + target + ' HTTP/1.1', 'Host: 10.0.0.2', 'Connection: close', '', ''].join(CRLF));
      this.world.log('outside', 'up', t('rita opens http://10.0.0.2', 'rita abre http://10.0.0.2') + target, null);
      this.client.push();
    }

    tick(): void {
      this.client?.tick(1);
    }
  }

  function readQuery(bytes: number[]): { name: string } | null {
    if (bytes.length < 17 || (bytes[2] & 0x80) !== 0 || readU16(bytes, 4) !== 1) return null;
    const labels: string[] = [];
    let at = 12;
    while (at < bytes.length && bytes[at] !== 0) {
      if (at + bytes[at] >= bytes.length) return null;
      labels.push(bytesText(bytes.slice(at + 1, at + 1 + bytes[at])));
      at += bytes[at] + 1;
    }
    return at + 5 === bytes.length && readU16(bytes, at + 1) === 1 ? { name: labels.join('.') } : null;
  }

  /* The question comes back in the answer, and the name of the record only points at it. */
  function dnsAnswer(query: number[], address: string | null): number[] {
    const header = [...query.slice(0, 2), 0x81, address ? 0x80 : 0x83, 0, 1, 0, address ? 1 : 0, 0, 0, 0, 0];
    const record = address ? [0xc0, 12, 0, 1, 0, 1, 0, 0, 1, 44, 0, 4, ...ipBytes(address)] : [];
    return [...header, ...query.slice(12), ...record];
  }

  /* ---------- What each scenario asks for ---------- */

  interface Errand {
    start(): void;
    done(): boolean;
    /* What it came to, for the end of the run. */
    outcome(): { ok: boolean; text: string };
  }

  function ping(world: World): Errand {
    const sent = new Map<number, number>();
    const times: number[] = [];
    const PINGS = 2;
    let settled = 0;
    const send = (sequence: number): void => {
      const { ana } = world;
      sent.set(sequence, world.now);
      world.log('app', 'down', t('ping web, number ', 'ping em web, número ') + sequence, null);
      ana.sendPacket(WEB, PROTOCOL_ICMP, checked('buildPing', world.P.buildPing(7, sequence, textBytes('from driver to http'))), t('ping', 'o ping'));
      world.after(SECOND, () => world.asAna(() => next(sequence)));
    };
    const next = (sequence: number): void => {
      if (sequence !== settled + 1) return;
      settled = sequence;
      if (sequence < PINGS) send(sequence + 1);
    };
    return {
      start() {
        world.ana.onPing = (reply, from) => {
          const at = sent.get(reply.sequence);
          if (reply.kind !== 'reply' || reply.id !== 7 || at === undefined || reply.sequence <= settled) return;
          times.push(world.now - at);
          world.log('app', 'up', nameOf(from) + t(' answered in ', ' respondeu em ') + millis(world.now - at), null);
          next(reply.sequence);
        };
        send(1);
      },
      done: () => settled === PINGS,
      outcome: () => ({
        ok: times.length === PINGS,
        text: times.length + t(' of ', ' de ') + PINGS + t(' replies came back', ' respostas voltaram'),
      }),
    };
  }

  function trace(world: World): Errand {
    const hops: (string | null)[] = [];
    let arrived = false;
    const send = (): void => {
      const ttl = hops.length + 1;
      world.log('app', 'down', t('traceroute to web, TTL ', 'traceroute até web, TTL ') + ttl, null);
      world.ana.sendPacket(WEB, PROTOCOL_ICMP, checked('buildPing', world.P.buildPing(9, ttl, textBytes('hop'))), t('ping', 'o ping'), ttl);
      world.after(SECOND, () => world.asAna(() => settle(ttl, null, false)));
    };
    const settle = (ttl: number, from: string | null, end: boolean): void => {
      if (arrived || hops.length !== ttl - 1) return;
      hops.push(from);
      arrived = end;
      world.log('app', 'up', t('hop ', 'salto ') + ttl + ': ' + (from ? nameOf(from) + ', ' + from : t('no answer', 'sem resposta')), null, null, !from);
      if (!arrived && hops.length < 6) send();
    };
    return {
      start() {
        world.ana.onPing = (reply, from) => {
          if (reply.id === 9) settle(reply.sequence, from, reply.kind === 'reply');
        };
        send();
      },
      done: () => arrived || hops.length === 6,
      outcome: () => ({
        ok: arrived && hops.every(Boolean),
        text: arrived
          ? t('the way to web: ', 'o caminho até web: ') + hops.map(ip => (ip ? nameOf(ip) : '?')).join(', ')
          : t('web was not reached', 'web não foi alcançado'),
      }),
    };
  }

  function lookup(world: World): Errand {
    let address: string | null = null;
    let tries = 0;
    let gaveUp = false;
    const ask = (): void => {
      if (address !== null) return;
      if (tries === 3) {
        gaveUp = true;
        return;
      }
      tries++;
      world.log('app', 'down', t('asks for the address of ', 'pergunta o endereço de ') + SITE, tries > 1 ? t('try ', 'tentativa ') + tries : null);
      const query = checked('buildQuery', world.P.buildQuery(0x1d05, SITE));
      const datagram = checked('buildUDP', world.P.buildUDP(ANA.ip, DNS, { srcPort: 53000, dstPort: 53, payload: query }));
      world.ana.sendPacket(DNS, PROTOCOL_UDP, datagram, t('UDP datagram', 'o datagrama UDP'));
      world.after(SECOND, () => world.asAna(ask));
    };
    return {
      start() {
        world.ana.onUDP = (datagram, from) => {
          if (address !== null || from !== DNS || datagram.srcPort !== 53) return;
          const found: string[] | null = world.P.parseAnswer(datagram.payload, 0x1d05);
          if (!found) return void world.log('app', 'up', t('cannot read the answer', 'não entende a resposta'), null, null, true);
          address = found[0] ?? '';
          world.log('app', 'up', SITE + t(' is at ', ' está em ') + address, null);
        };
        ask();
      },
      done: () => address !== null || gaveUp,
      outcome: () => ({
        ok: address === WEB,
        text: address ? SITE + t(' is at ', ' está em ') + address : t('no answer came', 'nenhuma resposta chegou'),
      }),
    };
  }

  function visit(target: string) {
    return (world: World): Errand => ({
      start: () => world.asOutside(() => world.outside.visit(target)),
      done: () => !!world.outside.client?.done() && (world.ana.server === null || world.ana.server.done()),
      outcome: () => {
        const { page, client } = world.outside;
        const at = page.indexOf(CRLF + CRLF);
        const ok = page.startsWith('HTTP/1.1 200 ') && at > 0 && page.slice(at + 4) === world.body(target) && !client!.aborted;
        return {
          ok,
          text: ok ? t('rita got the whole page, ', 'rita recebeu a página inteira, ') + bytesOf(page.length)
            : page ? t('rita got ', 'rita recebeu ') + firstLine(page) + t(', not the whole page', ', e não a página inteira')
              : t('nothing reached rita', 'nada chegou a rita'),
        };
      },
    });
  }

  function flood(world: World): Errand {
    const PINGS = 12;
    let over = false;
    return {
      start() {
        world.asOutside(() => {
          world.log('outside', 'up', t('web sends 12 pings in a row', 'web manda 12 pings seguidos'), null);
          world.outside.learn(ANA.mac);
          for (let i = 1; i <= PINGS; i++) {
            world.after(i * 4, () => world.asOutside(() => world.outside.toAna(WEB, PROTOCOL_ICMP, buildPing(3, i, textBytes('burst')))));
          }
        });
        world.after(SECOND, () => { over = true; });
      },
      done: () => over || world.outside.answered.size === PINGS,
      outcome: () => {
        const { size } = world.outside.answered;
        return { ok: size === PINGS, text: size + t(' of ', ' de ') + PINGS + t(' pings answered', ' pings respondidos') };
      },
    };
  }

  const ERRANDS: Record<string, (world: World) => Errand> = {
    ping, trace, dns: lookup, page: visit('/'), book: visit('/book'), burst: flood,
  };

  /* ---------- The run ---------- */

  class World {
    now = 0;
    readonly events: PathEvent[] = [];
    readonly frames: number[][] = [];
    readonly counters = { interrupts: 0, polls: 0, dropped: 0, refused: 0 };
    readonly card = new Card(this);
    readonly outside = new Outside(this);
    ana!: Ana;
    /* The frame being handed to the driver: the buffer it lands in gets this number. */
    current: number | null = null;
    private readonly names = new WeakMap<number[], number>();
    private readonly used = new Set<Fault>();
    private queue: { at: number; order: number; run: () => void }[] = [];
    private order = 0;

    constructor(readonly P: Record<string, any>, private readonly mine: Record<string, any>, readonly faults: Set<string>) {}

    after(delay: number, run: () => void): void {
      this.queue.push({ at: this.now + delay, order: this.order++, run });
    }

    /* Everything outside a call to asAna runs with the reference pieces. */
    asAna(run: () => void): void {
      rebind(this.mine);
      try {
        run();
      } finally {
        rebind(REF);
      }
    }

    asOutside(run: () => void): void {
      rebind(REF);
      try {
        run();
      } finally {
        rebind(this.mine);
      }
    }

    log(layer: PathEvent['layer'], way: PathEvent['way'], title: string, detail: string | null, frame: number | null = null, bad = false): PathEvent {
      const event: PathEvent = {
        t: this.now, layer, way, title, detail, frame, bad,
        send: this.view(this.card.sending, true),
        receive: this.view(this.card.receiving, false),
        interrupts: this.card.interrupts,
        backlog: this.ana?.backlog.length ?? 0,
      };
      this.events.push(event);
      return event;
    }

    private view(slots: Slot[], sending: boolean): PathSlot[] {
      return slots.map(slot => {
        if (!slot.buffer) return { state: 'empty' as const, frame: null };
        if (sending && !this.names.has(slot.buffer) && this.current !== null) this.names.set(slot.buffer, this.current);
        const state = slot.owner === 'card' ? 'card' as const : 'done' as const;
        return { state, frame: sending || state === 'done' ? this.names.get(slot.buffer) ?? null : null };
      });
    }

    addFrame(bytes: number[]): number {
      this.frames.push([...bytes]);
      return this.frames.length - 1;
    }

    name(buffer: number[], id: number): void { this.names.set(buffer, id); }

    /* The frame the card read. If it is not the one the driver was given, it is a new frame. */
    frameId(buffer: number[], frame: number[]): number {
      const id = this.names.get(buffer);
      if (id !== undefined && sameBytes(this.frames[id], frame)) return id;
      return this.addFrame(frame);
    }

    findFrame(bytes: number[]): number | null {
      for (let id = this.frames.length - 1; id >= 0; id--) if (sameBytes(this.frames[id], bytes)) return id;
      return this.addFrame(bytes);
    }

    /* Each of these faults hits once: the flipped bit, the first packet; the short length, the second. */
    private packets = 0;
    takeFault(fault: Fault, frame: number[]): boolean {
      if (readU16(frame, 12) !== ETHERTYPE_IPV4) return false;
      if (fault === 'flip') this.packets++;
      if (!this.faults.has(fault) || this.used.has(fault) || (fault === 'short' && this.faults.has('flip') && this.packets < 2)) return false;
      this.used.add(fault);
      return true;
    }

    body(target: string): string {
      if (target === '/book') {
        const line = t('A long page needs many segments, and many segments fill the ring. ', 'Uma página longa pede muitos segmentos, e muitos segmentos enchem o anel. ');
        let text = '';
        for (let i = 1; text.length < 6000; i++) text += String(i).padStart(3, '0') + ' ' + line + '\n';
        return text;
      }
      return t('<h1>Hello from ana</h1>\n<p>This page left HTTP and reached the cable through your pieces.</p>\n',
        '<h1>Oi, aqui é ana</h1>\n<p>Do HTTP ao cabo, tudo passou por peças suas.</p>\n').replace(/[\u0080-\uffff]/g, c => '&#' + c.charCodeAt(0) + ';');
    }

    site(request: HTTPRequest, w: ResponseWriter): void {
      const body = this.body(request.target);
      const headers = new this.P.Headers();
      headers.set('Content-Length', String(body.length));
      headers.set('Content-Type', 'text/html');
      headers.set('Connection', 'close');
      w.writeStatusLine(200);
      w.writeHeaders(headers);
      w.writeBody(body);
    }

    run(errand: Errand, limit: number) {
      let crash = null;
      try {
        this.asAna(() => {
          this.ana = new Ana(this, this.P);
          errand.start();
        });
        const tick = (): void => {
          this.outside.tick();
          this.asAna(() => this.ana.tick());
          if (!errand.done()) this.after(1000, tick);
        };
        this.after(1000, tick);
        while (this.queue.length > 0 && !(errand.done() && this.quiet())) {
          let first = 0;
          for (let i = 1; i < this.queue.length; i++) {
            const a = this.queue[i], b = this.queue[first];
            if (a.at < b.at || (a.at === b.at && a.order < b.order)) first = i;
          }
          const [next] = this.queue.splice(first, 1);
          if (next.at > limit) break;
          this.now = next.at;
          next.run();
        }
      } catch (e) {
        crash = __net.describeCrash(e);
        this.log('app', null, t('a piece stopped the run', 'uma peça parou a execução'), crash.name + ': ' + crash.message, null, true);
      }
      const { ok, text } = crash ? { ok: false, text: '' } : errand.outcome();
      return { ok, text, crash, events: this.events, frames: this.frames, counters: this.counters, logs: [...__net.logs] };
    }

    /* Nothing moving any more: only clocks are left in the queue. */
    private quiet(): boolean {
      return this.queue.every(item => item.at - this.now > HELD);
    }
  }

  function sameBytes(a: number[], b: number[]): boolean {
    return a.length === b.length && a.every((byte, i) => byte === b[i]);
  }

  function run(scenario: string, exports: Record<string, any>[], language?: string, faults?: string): string {
    const mine = __net.adopt(exports, REF, language);
    const errand = ERRANDS[scenario];
    if (!errand) throw new Error(t('Unknown scenario: ', 'Cenário desconhecido: ') + scenario);
    const world = new World({ ...REF, ...mine }, mine, new Set((faults ?? '').split(',').filter(Boolean)));
    return JSON.stringify(world.run(errand(world), 20 * SECOND));
  }

  return { run, running: __net.running, scenarios: Object.keys(ERRANDS) };
})();
