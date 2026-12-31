/* The driver's pieces, and the simulated card they run against. Runs after wire.ts.

   The card is a small model of virtio-net, the card a virtual machine sees: status bits, feature
   bits, a configuration area read byte by byte, and rings of slots in memory that both sides can
   see. A real one does the same through registers and DMA. */

function __useDriver(mine: Record<string, any>): void {
  if (mine.DescriptorRing) DescriptorRing = mine.DescriptorRing;
  if (mine.startCard) startCard = mine.startCard;
  if (mine.FrameTransmitter) FrameTransmitter = mine.FrameTransmitter;
  if (mine.FrameReceiver) FrameReceiver = mine.FrameReceiver;
  if (mine.ReceivePoller) ReceivePoller = mine.ReceivePoller;
}

/* One place in a ring. Whoever is not the owner must not touch the other two fields. */
interface Slot {
  buffer: number[] | null;
  length: number;
  owner: 'driver' | 'card';
}

/* A buffer the card has finished with. */
interface Completion {
  buffer: number[];
  length: number;
}

/* The registers of the card. */
interface CardRegisters {
  readStatus(): number;
  writeStatus(bits: number): void;
  readFeatures(): number;
  acceptFeatures(bits: number): void;
  /* One byte of the configuration area. */
  readConfig(at: number): number;
}

interface CardInfo {
  mac: string;
  mtu: number;
}

/* The receive interrupt, as the driver sees it. */
interface InterruptLine {
  disable(): void;
  enable(): void;
  /* Whether the card has already returned something that nobody took. */
  hasWork(): boolean;
}

/* Status bits: the driver turns them on one at a time, to say how far it got. */
const ACKNOWLEDGE = 0x01;
const DRIVER = 0x02;
const DRIVER_OK = 0x04;
const FEATURES_OK = 0x08;
const FAILED = 0x80;

/* Feature bits: what the card offers and the driver may accept. */
const FEATURE_CHECKSUM = 1 << 0;
const FEATURE_MTU = 1 << 3;
const FEATURE_MAC = 1 << 5;

/* Where each field lives in the configuration area. */
const CONFIG_MAC = 0;
const CONFIG_MTU = 10;

const DEFAULT_MTU = 1500;

/* What goes in front of every frame in a buffer: options for the card, all zero here. */
const CARD_HEADER = 12;
/* The largest frame with the default MTU: 14 bytes of Ethernet header and 1500 of payload. */
const MAX_FRAME = 1514;
/* The shortest thing the card can deliver: its header and an Ethernet header. */
const MIN_RECEIVED = CARD_HEADER + 14;

/* ---------- Checkpoint 1 ---------- */

class DescriptorRing {
  private next = 0;
  private oldest = 0;
  private posted = 0;

  constructor(private readonly slots: Slot[]) {}

  free(): number {
    return this.slots.length - this.posted;
  }

  post(buffer: number[]): boolean {
    if (this.free() === 0) return false;
    const slot = this.slots[this.next];
    slot.buffer = buffer;
    slot.length = buffer.length;
    // en: The owner changes last: from this line on, the card may already be reading the slot.
    // pt: O dono muda por último: desta linha em diante, a placa já pode estar lendo a vaga.
    slot.owner = 'card';
    this.next = (this.next + 1) % this.slots.length;
    this.posted++;
    return true;
  }

  reclaim(): Completion | null {
    // en: With nothing posted, a slot that belongs to the driver is just an empty slot.
    // pt: Sem nada entregue, uma vaga que é do driver é só uma vaga vazia.
    if (this.posted === 0) return null;
    const slot = this.slots[this.oldest];
    if (slot.owner === 'card') return null;
    const done = { buffer: slot.buffer!, length: slot.length };
    slot.buffer = null;
    this.oldest = (this.oldest + 1) % this.slots.length;
    this.posted--;
    return done;
  }
}

/* ---------- Checkpoint 2 ---------- */

function startCard(card: CardRegisters): CardInfo {
  card.writeStatus(0);
  card.writeStatus(ACKNOWLEDGE);
  card.writeStatus(ACKNOWLEDGE | DRIVER);

  // en: Accept only what this driver understands, out of what the card offers.
  // pt: Aceita só o que este driver entende, dentro do que a placa oferece.
  const features = card.readFeatures() & (FEATURE_MAC | FEATURE_MTU);
  card.acceptFeatures(features);
  card.writeStatus(ACKNOWLEDGE | DRIVER | FEATURES_OK);
  // en: The card answers by keeping the bit on, or by turning it off.
  // pt: A placa responde mantendo o bit ligado, ou desligando-o.
  if ((card.readStatus() & FEATURES_OK) === 0 || (features & FEATURE_MAC) === 0) {
    card.writeStatus(card.readStatus() | FAILED);
    throw new Error('the card refused the features');
  }

  const mac: string[] = [];
  for (let i = 0; i < 6; i++) mac.push(card.readConfig(CONFIG_MAC + i).toString(16).padStart(2, '0'));
  // en: Unlike the network, the card's configuration comes with the low byte first.
  // pt: Ao contrário da rede, a configuração da placa vem com o byte baixo primeiro.
  const mtu = (features & FEATURE_MTU) !== 0
    ? card.readConfig(CONFIG_MTU) + card.readConfig(CONFIG_MTU + 1) * 256
    : DEFAULT_MTU;

  card.writeStatus(ACKNOWLEDGE | DRIVER | FEATURES_OK | DRIVER_OK);
  return { mac: mac.join(':'), mtu };
}

/* ---------- Checkpoint 3 ---------- */

class FrameTransmitter {
  private stopped = false;
  private frames = 0;
  private bytes = 0;

  constructor(
    private readonly ring: DescriptorRing,
    private readonly notify: () => void,
    private readonly wake: () => void,
  ) {}

  send(frame: number[]): boolean {
    if (this.ring.free() === 0) return false;
    this.ring.post([...new Array(CARD_HEADER).fill(0), ...frame]);
    this.notify();
    if (this.ring.free() === 0) this.stopped = true;
    return true;
  }

  isStopped(): boolean {
    return this.stopped;
  }

  onInterrupt(): void {
    for (let done = this.ring.reclaim(); done; done = this.ring.reclaim()) {
      this.frames++;
      this.bytes += done.length - CARD_HEADER;
    }
    if (this.stopped && this.ring.free() > 0) {
      // en: Before the call: wake may send right away, and stop the queue again.
      // pt: Antes da chamada: wake pode enviar na hora, e parar a fila de novo.
      this.stopped = false;
      this.wake();
    }
  }

  stats(): { frames: number; bytes: number } {
    return { frames: this.frames, bytes: this.bytes };
  }
}

/* ---------- Checkpoint 4 ---------- */

class FrameReceiver {
  private frames = 0;
  private bytes = 0;
  private errors = 0;

  constructor(
    private readonly ring: DescriptorRing,
    private readonly bufferSize: number,
    private readonly notify: () => void,
    private readonly deliver: (frame: number[]) => void,
  ) {}

  fill(): void {
    let posted = 0;
    while (this.ring.free() > 0) {
      this.ring.post(new Array(this.bufferSize).fill(0));
      posted++;
    }
    if (posted > 0) this.notify();
  }

  receive(limit: number): number {
    let taken = 0;
    while (taken < limit) {
      const done = this.ring.reclaim();
      if (!done) break;
      taken++;
      // en: The length comes from the card: it is checked before it is trusted.
      // pt: O tamanho vem da placa: é conferido antes de valer.
      if (done.length < MIN_RECEIVED || done.length > this.bufferSize) {
        this.errors++;
        continue;
      }
      const frame = done.buffer.slice(CARD_HEADER, done.length);
      this.frames++;
      this.bytes += frame.length;
      this.deliver(frame);
    }
    this.fill();
    return taken;
  }

  stats(): { frames: number; bytes: number; errors: number } {
    return { frames: this.frames, bytes: this.bytes, errors: this.errors };
  }
}

/* ---------- Checkpoint 5 ---------- */

class ReceivePoller {
  private scheduled = false;

  constructor(
    private readonly line: InterruptLine,
    private readonly schedule: () => void,
    private readonly receive: (limit: number) => number,
  ) {}

  onInterrupt(): void {
    if (this.scheduled) return;
    this.begin();
  }

  poll(budget: number): number {
    const taken = this.receive(budget);
    // en: The whole budget went: there may be more. Someone else gets a turn first.
    // pt: O orçamento acabou: pode haver mais. Antes, a vez passa para outro.
    if (taken >= budget) {
      this.schedule();
      return taken;
    }
    this.scheduled = false;
    this.line.enable();
    // en: A frame that arrived between the last look and enable() rang no bell.
    // pt: Um quadro que chegou entre a última olhada e o enable() não tocou a campainha.
    if (this.line.hasWork()) this.begin();
    return taken;
  }

  private begin(): void {
    this.scheduled = true;
    this.line.disable();
    this.schedule();
  }
}
