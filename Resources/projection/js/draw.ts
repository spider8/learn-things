/* O que toda cena do curso usa para desenhar: as cores, as formas que vão para o Swift, os números
   como aparecem na tela e a conta do ponto escolhido, etapa por etapa. Roda depois das peças.

   Nada aqui chama uma peça do aluno: a decoração de uma cena (pontas de seta, grade, rótulos)
   usa as contas de `V`, e só o caminho que a etapa ensina passa pelas peças. Assim uma peça
   errada estraga o que ela calcula, e não o resto do desenho. */

type Shape = {
  kind: 'line' | 'area' | 'dot' | 'text';
  points: Vec2[];
  stroke?: number;
  fill?: number;
  width?: number;
  radius?: number;
  text?: string;
  /* Onde o texto se apoia no ponto: 0 começa nele, 1 fica centrado, 2 termina nele. */
  anchor?: number;
  dashed?: boolean;
  /* O que o clique escolhe: um vértice ou uma face de uma peça, ou um lugar do globo. */
  pick?: { kind: 'vertex' | 'face' | 'site'; part: number; index: number };
};

type TraceRow = { label: string; value: string; focus?: boolean };
type TraceSection = { title: string; rows: TraceRow[] };
type Frame = { paper: number; shapes: Shape[]; trace: TraceSection[] };

type Palette = Record<
  'paper' | 'ink' | 'soft' | 'note' | 'grid' | 'x' | 'y' | 'z' | 'focus' | 'glow' | 'good' | 'bad' | 'panel' | 'globe' |
  'pcb' | 'trace' | 'cpu' | 'ram' | 'module' | 'pin' | 'lit' | 'solid' | 'second',
  number
>;

/* `soft` é cor de traço e `note`, a mesma ideia para letra: um traço claro se vê, um texto não. O
   mesmo vale para `focus` e `glow`. */
const PALETTES: { light: Palette; dark: Palette } = {
  light: {
    paper: 0xf7f9fc, ink: 0x243457, soft: 0x8a9ab8, note: 0x586a8a, grid: 0xdde4ee, x: 0x3d5bd9, y: 0x087a6c, z: 0xc23f25,
    focus: 0xe8830c, glow: 0xa35200, good: 0x087a6c, bad: 0xc23f25, panel: 0xffffff, globe: 0xe8effa,
    pcb: 0x4aa99b, trace: 0x2f8577, cpu: 0x8f96ea, ram: 0x76cee2, module: 0x354972, pin: 0xffcb6c, lit: 0xffb94b,
    solid: 0x7e97f2, second: 0xffb845,
  },
  dark: {
    paper: 0x161b26, ink: 0xe3e9f5, soft: 0x8291ad, note: 0xa3b1cb, grid: 0x2a3243, x: 0x7f97ff, y: 0x3ccfbb, z: 0xff8168,
    focus: 0xffab3d, glow: 0xffab3d, good: 0x3ccfbb, bad: 0xff8168, panel: 0x1e2533, globe: 0x202a3d,
    pcb: 0x2f7d72, trace: 0x4fb8a6, cpu: 0x7078d6, ram: 0x4fa6bd, module: 0x9fb2dd, pin: 0xe0ab46, lit: 0xffb94b,
    solid: 0x6a83e0, second: 0xe59f2e,
  },
};

/* A câmera que produz o desenho isométrico da parte 2: 45° de órbita, a elevação em que os três
   eixos encolhem por igual (cerca de 35,264°) e a ampliação que devolve às setas o tamanho 1. */
const ISO_AZIMUTH = 45;
const ISO_ELEVATION = (Math.asin(1 / Math.sqrt(3)) * 180) / Math.PI;
const ISO_STRETCH = Math.sqrt(1.5);

/* As contas da decoração e das conferências do próprio app. */
const V = {
  add: (a: number[], b: number[]) => a.map((value, i) => value + b[i]),
  sub: (a: number[], b: number[]) => a.map((value, i) => value - b[i]),
  scale: (a: number[], k: number) => a.map(value => value * k),
  dot: (a: number[], b: number[]) => a.reduce((sum, value, i) => sum + value * b[i], 0),
  size: (a: number[]) => Math.hypot(...a),
  unit: (a: number[]) => {
    const size = Math.hypot(...a);
    return size === 0 ? a.slice() : a.map(value => value / size);
  },
  mix: (a: number[], b: number[], t: number) => a.map((value, i) => value + (b[i] - value) * t),
  middle: (points: number[][]) => V.scale(points.reduce(V.add), 1 / points.length),
  polar: (degrees: number) => [Math.cos((degrees * Math.PI) / 180), Math.sin((degrees * Math.PI) / 180)],
};

/* Um valor sem o resto do arredondamento. Graus vezes π/180 e graus sobre 360 vezes 2π diferem na última
   casa, e na isométrica as três faces empatam em profundidade: aquela casa decidia a ordem de pintura, e
   uma peça certa era acusada. Toda comparação e todo número escrito passam por aqui antes. */
const settled = (value: number) => Math.round(value * 1e9) / 1e9;

/* Escurece ou clareia uma cor: cada canal vezes o brilho, até 255. */
function tint(color: number, brightness: number): number {
  const channel = (shift: number) => Math.min(255, Math.round(((color >> shift) & 255) * brightness)) << shift;
  return channel(16) + channel(8) + channel(0);
}

/* Uma cor misturada ao papel: `amount` 1 é ela inteira. Área grande em cor cheia pesa mais que as
   linhas que importam. */
function wash(color: number, paper: number, amount: number): number {
  const channel = (shift: number) => {
    const from = (paper >> shift) & 255;
    return Math.round(from + (((color >> shift) & 255) - from) * amount) << shift;
  };
  return channel(16) + channel(8) + channel(0);
}

/* O meio de cada vão entre as direções dadas, em graus da tela, do maior vão ao menor: os lados de
   um ponto em que um rótulo não cai em cima de nenhuma linha que sai dele. Um vão estreito só vale
   quando é o maior. */
function gapsBetween(directions: number[]): number[] {
  if (directions.length === 0) return [-45, 45, 135, -135];
  const sorted = directions.map(angle => ((angle % 360) + 360) % 360).sort((a, b) => a - b);
  const gaps = sorted.map((from, i) => {
    const to = i + 1 < sorted.length ? sorted[i + 1] : sorted[0] + 360;
    return { size: to - from, middle: (from + to) / 2 };
  });
  gaps.sort((a, b) => (Math.abs(a.size - b.size) < 1e-6 ? 0 : b.size - a.size));
  return gaps.filter((gap, i) => i === 0 || gap.size >= 60).map(gap => gap.middle);
}

function screenAngle(from: Vec2, to: Vec2): number {
  return (Math.atan2(to[1] - from[1], to[0] - from[0]) * 180) / Math.PI;
}

/* Um retângulo da tela: esquerda, topo, direita e base. */
type Rect = [number, number, number, number];

function around(center: Vec2, halfWidth: number, halfHeight: number): Rect {
  return [center[0] - halfWidth, center[1] - halfHeight, center[0] + halfWidth, center[1] + halfHeight];
}

/* O lugar que um texto centrado ocupa. */
function textRect(center: Vec2, text: string): Rect {
  return around(center, text.length * 3.6 + 1, 7);
}

/* A área que dois retângulos dividem. */
function sharedArea(a: Rect, b: Rect): number {
  return Math.max(0, Math.min(a[2], b[2]) - Math.max(a[0], b[0])) * Math.max(0, Math.min(a[3], b[3]) - Math.max(a[1], b[1]));
}

/* O melhor lugar para um nome perto de um ponto: o mais próximo que não cai em cima de outro nome, de um
   ponto nem de um traço. `lines` são os traços, como sequências de pontos; `frame`, onde o nome tem de caber. */
function freeSpot(at: Vec2, text: string, taken: Rect[], lines: Vec2[][], frame: Rect = [4, 4, VIEW.width - 4, VIEW.height - 4]): Vec2 {
  let best: Vec2 = at;
  let least = Infinity;
  for (const reach of [15, 22, 31, 42, 56]) {
    for (let angle = 0; angle < 360; angle += 22.5) {
      const [dx, dy] = V.polar(angle);
      const spot: Vec2 = [at[0] + dx * (reach + text.length * 3.6), at[1] + dy * reach];
      const rect = textRect(spot, text);
      if (rect[0] < frame[0] || rect[1] < frame[1] || rect[2] > frame[2] || rect[3] > frame[3]) continue;
      const over = taken.reduce((sum, other) => sum + sharedArea(rect, other), 0);
      const crossed = lines.filter(line => line.some((from, i) => i + 1 < line.length && crosses(from, line[i + 1], rect))).length;
      const cost = over * 4 + crossed * 45 + reach;
      if (cost < least - 1e-6) [best, least] = [spot, cost];
    }
  }
  return best;
}

/* Se um traço passa por dentro de um retângulo. */
function crosses(from: Vec2, to: Vec2, [left, top, right, bottom]: Rect): boolean {
  let [enter, leave] = [0, 1];
  for (const [start, end, low, high] of [[from[0], to[0], left, right], [from[1], to[1], top, bottom]]) {
    const move = end - start;
    if (Math.abs(move) < 1e-9) {
      if (start < low || start > high) return false;
      continue;
    }
    const [a, b] = [(low - start) / move, (high - start) / move];
    [enter, leave] = [Math.max(enter, Math.min(a, b)), Math.min(leave, Math.max(a, b))];
  }
  return enter < leave;
}

/* Se um ponto está dentro de um contorno convexo, a mais de 1 unidade da borda. */
function covers(outline: Vec2[], point: Vec2): boolean {
  const sides = outline.map((a, i) => {
    const [dx, dy] = V.unit(V.sub(outline[(i + 1) % outline.length], a));
    return dx * (point[1] - a[1]) - dy * (point[0] - a[0]);
  });
  return sides.every(side => side > 1) || sides.every(side => side < -1);
}

/* Um ponto trazido para dentro de uma moldura. */
function within(point: Vec2, left: number, top: number, right: number, bottom: number): Vec2 {
  return [Math.min(Math.max(point[0], left), right), Math.min(Math.max(point[1], top), bottom)];
}

/* O pedaço de um contorno que cai dentro de um retângulo da tela, para um desenho grande demais
   não invadir o painel vizinho. */
function insideFrame(points: Vec2[], left: number, top: number, right: number, bottom: number): Vec2[] {
  let kept = points;
  for (const [axis, limit, side] of [[0, left, 1], [0, right, -1], [1, top, 1], [1, bottom, -1]]) {
    const from = kept;
    kept = [];
    from.forEach((a, i) => {
      const b = from[(i + 1) % from.length];
      const [da, db] = [(a[axis] - limit) * side, (b[axis] - limit) * side];
      if (da >= 0) kept.push(a);
      if (da >= 0 !== db >= 0) kept.push(V.mix(a, b, da / (da - db)));
    });
  }
  return kept;
}

/* O desenho de um quadro e as contas que o acompanham. */
class Sketch {
  readonly shapes: Shape[] = [];
  readonly trace: TraceSection[] = [];
  readonly colors: Palette;

  constructor(readonly pt: boolean, dark: boolean) {
    this.colors = dark ? PALETTES.dark : PALETTES.light;
  }

  t(en: string, pt: string): string {
    return this.pt ? pt : en;
  }

  /* Um número com até três casas, vírgula decimal em português e o sinal de menos de verdade. */
  n(value: number, digits = 3): string {
    if (!Number.isFinite(value)) return String(value);
    const rounded = Number(settled(value).toFixed(digits));
    const text = String(Math.abs(rounded));
    return (rounded < 0 ? '−' : '') + (this.pt ? text.replace('.', ',') : text);
  }

  /* O número que vem depois de um sinal: o negativo vai entre parênteses, 23 − (−66,9). */
  after(value: number, digits = 3): string {
    const text = this.n(value, digits);
    return text.startsWith('−') ? `(${text})` : text;
  }

  /* Parcelas com o sinal no lugar do +: 34,64 − 34,64 + 0. */
  sum(values: number[], digits = 3): string {
    return values.map(value => this.n(value, digits)).join(' + ').replaceAll('+ −', '− ');
  }

  /* Um par ou uma tripla: (3; 4) em português, porque a vírgula já é a decimal. */
  v(values: number[], digits = 3): string {
    return '(' + values.map(value => this.n(value, digits)).join(this.pt ? '; ' : ', ') + ')';
  }

  line(points: Vec2[], stroke: number, width = 2, dashed = false): Shape {
    return this.push({ kind: 'line', points, stroke, width, dashed });
  }

  area(points: Vec2[], fill: number | undefined, stroke: number | undefined, width = 1.5): Shape {
    return this.push({ kind: 'area', points, fill, stroke, width });
  }

  dot(point: Vec2, fill: number, radius = 5): Shape {
    return this.push({ kind: 'dot', points: [point], fill, radius });
  }

  ring(point: Vec2, stroke: number, radius = 9): Shape {
    return this.push({ kind: 'dot', points: [point], stroke, radius, width: 2 });
  }

  text(point: Vec2, text: string, fill: number, anchor = 0): Shape {
    return this.push({ kind: 'text', points: [point], text, fill, anchor });
  }

  arrow(from: Vec2, to: Vec2, color: number, width = 3): void {
    const along = V.sub(to, from);
    if (V.size(along) < 1e-6) return;
    this.line([from, to], color, width);
    const [dx, dy] = V.unit(along);
    const back = V.sub(to, V.scale([dx, dy], 11));
    const side = V.scale([-dy, dx], 5);
    this.area([to, V.add(back, side), V.sub(back, side)], color, color, 1);
  }

  /* Um rótulo no meio de um traço, do lado oposto a `away`. */
  beside(from: Vec2, to: Vec2, away: Vec2, text: string, fill: number): void {
    const middle = V.mix(from, to, 0.5);
    const [dx, dy] = V.unit(V.sub(to, from));
    let normal = [-dy, dx];
    if (V.dot(normal, V.sub(middle, away)) < 0) normal = V.scale(normal, -1);
    // O texto é mais largo que alto: para os lados ele precisa de mais distância.
    const reach = 11 + Math.abs(normal[0]) * text.length * 3.6;
    const at = V.add(middle, V.scale(normal, reach));
    const half = text.length * 3.6;
    this.text(within(at, half + 4, 12, VIEW.width - half - 4, VIEW.height - 10), text, fill, 1);
  }

  /* A ponta de seta numa aresta, para mostrar em que sentido ela é percorrida. Fica depois do
     meio: num laço, as diagonais se cruzam bem ali. */
  chevron(from: Vec2, to: Vec2, color: number): void {
    const [dx, dy] = V.unit(V.sub(to, from));
    const tip = V.mix(from, to, 0.64);
    const back = V.sub(tip, V.scale([dx, dy], 9));
    const side = V.scale([-dy, dx], 5);
    this.area([tip, V.add(back, side), V.sub(back, side)], color, color, 1);
  }

  /* Um arco de circunferência entre dois ângulos da tela, em graus. */
  arc(center: Vec2, radius: number, from: number, to: number, color: number, width = 1.5): void {
    const steps = Math.max(2, Math.ceil(Math.abs(to - from) / 6));
    const points: Vec2[] = [];
    for (let i = 0; i <= steps; i++) points.push(V.add(center, V.scale(V.polar(from + ((to - from) * i) / steps), radius)));
    this.line(points, color, width);
  }

  circle(center: Vec2, radius: number, fill: number | undefined, stroke: number): void {
    const points: Vec2[] = [];
    for (let i = 0; i < 72; i++) points.push(V.add(center, V.scale(V.polar(i * 5), radius)));
    this.area(points, fill, stroke, 1.5);
  }

  section(title: string): TraceRow[] {
    const rows: TraceRow[] = [];
    this.trace.push({ title, rows });
    return rows;
  }

  frame(): Frame {
    return { paper: this.colors.paper, shapes: this.shapes, trace: this.trace.filter(section => section.rows.length > 0) };
  }

  private push(shape: Shape): Shape {
    this.shapes.push(shape);
    return shape;
  }
}

/* A grade auxiliar do plano: uma linha a cada 40 unidades do viewBox. */
function drawGrid(sketch: Sketch): void {
  for (let x = 0; x <= VIEW.width; x += 40) sketch.line([[x, 0], [x, VIEW.height]], sketch.colors.grid, 1);
  for (let y = 0; y <= VIEW.height; y += 40) sketch.line([[0, y], [VIEW.width, y]], sketch.colors.grid, 1);
}
