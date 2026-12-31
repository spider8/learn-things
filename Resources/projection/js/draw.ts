/* What every scene of the course uses to draw: the colors, the shapes that go to Swift, the numbers
   as they appear on screen and the computation for the chosen point, step by step. Runs after the
   pieces.

   Nothing here calls a learner piece: a scene's decoration (arrowheads, grid, labels) uses the math
   in `V`, and only the path the step teaches goes through the pieces. So a wrong piece spoils what
   it computes, not the rest of the drawing. */

type Shape = {
  kind: 'line' | 'area' | 'dot' | 'text';
  points: Vec2[];
  stroke?: number;
  fill?: number;
  width?: number;
  radius?: number;
  text?: string;
  /* Where the text rests on the point: 0 starts at it, 1 is centered, 2 ends at it. */
  anchor?: number;
  dashed?: boolean;
  /* What a click selects: a vertex or a face of a part, or a place on the globe. */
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

/* `soft` is a stroke color and `note` the same idea for lettering: a light stroke can be seen,
   light text cannot. The same goes for `focus` and `glow`. */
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

/* The camera that produces the isometric drawing of part 2: 45° of orbit, the elevation at which
   the three axes shrink equally (about 35.264°) and the zoom that gives the arrows back size 1. */
const ISO_AZIMUTH = 45;
const ISO_ELEVATION = (Math.asin(1 / Math.sqrt(3)) * 180) / Math.PI;
const ISO_STRETCH = Math.sqrt(1.5);

/* The math for the decoration and for the app's own checks. */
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

/* A value without the rounding residue. Degrees times π/180 and degrees over 360 times 2π differ in
   the last digit, and in isometric view the three faces tie in depth: that digit decided the paint
   order, and a correct piece was blamed. Every comparison and every written number goes through
   here first. */
const settled = (value: number) => Math.round(value * 1e9) / 1e9;

/* Darkens or lightens a color: each channel times the brightness, up to 255. */
function tint(color: number, brightness: number): number {
  const channel = (shift: number) => Math.min(255, Math.round(((color >> shift) & 255) * brightness)) << shift;
  return channel(16) + channel(8) + channel(0);
}

/* A color mixed into the paper: `amount` 1 is the whole color. A large area in full color weighs
   more than the lines that matter. */
function wash(color: number, paper: number, amount: number): number {
  const channel = (shift: number) => {
    const from = (paper >> shift) & 255;
    return Math.round(from + (((color >> shift) & 255) - from) * amount) << shift;
  };
  return channel(16) + channel(8) + channel(0);
}

/* The middle of each gap between the given directions, in screen degrees, from the largest gap to
   the smallest: the sides of a point where a label does not fall on any line leaving it. A narrow
   gap only counts when it is the largest. */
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

/* A screen rectangle: left, top, right and bottom. */
type Rect = [number, number, number, number];

function around(center: Vec2, halfWidth: number, halfHeight: number): Rect {
  return [center[0] - halfWidth, center[1] - halfHeight, center[0] + halfWidth, center[1] + halfHeight];
}

/* The space a centered text takes up. */
function textRect(center: Vec2, text: string): Rect {
  return around(center, text.length * 3.6 + 1, 7);
}

/* The area two rectangles share. */
function sharedArea(a: Rect, b: Rect): number {
  return Math.max(0, Math.min(a[2], b[2]) - Math.max(a[0], b[0])) * Math.max(0, Math.min(a[3], b[3]) - Math.max(a[1], b[1]));
}

/* The best place for a name near a point: the closest one that does not fall on another name, a
   point or a stroke. `lines` are the strokes, as sequences of points; `frame`, where the name has
   to fit. */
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

/* Whether a stroke passes through the inside of a rectangle. */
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

/* Whether a point is inside a convex outline, more than 1 unit from the edge. */
function covers(outline: Vec2[], point: Vec2): boolean {
  const sides = outline.map((a, i) => {
    const [dx, dy] = V.unit(V.sub(outline[(i + 1) % outline.length], a));
    return dx * (point[1] - a[1]) - dy * (point[0] - a[0]);
  });
  return sides.every(side => side > 1) || sides.every(side => side < -1);
}

/* A point brought inside a frame. */
function within(point: Vec2, left: number, top: number, right: number, bottom: number): Vec2 {
  return [Math.min(Math.max(point[0], left), right), Math.min(Math.max(point[1], top), bottom)];
}

/* The part of an outline that falls inside a screen rectangle, so that an oversized drawing does
   not invade the neighboring panel. */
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

/* A frame's drawing and the computations that go with it. */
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

  /* A number with up to three decimal places, a decimal comma in Portuguese and a true minus sign. */
  n(value: number, digits = 3): string {
    if (!Number.isFinite(value)) return String(value);
    const rounded = Number(settled(value).toFixed(digits));
    const text = String(Math.abs(rounded));
    return (rounded < 0 ? '−' : '') + (this.pt ? text.replace('.', ',') : text);
  }

  /* The number that comes after a sign: a negative one goes in parentheses, 23 − (−66.9). */
  after(value: number, digits = 3): string {
    const text = this.n(value, digits);
    return text.startsWith('−') ? `(${text})` : text;
  }

  /* Terms with the sign in place of the +: 34.64 − 34.64 + 0. */
  sum(values: number[], digits = 3): string {
    return values.map(value => this.n(value, digits)).join(' + ').replaceAll('+ −', '− ');
  }

  /* A pair or a triple: (3; 4) in Portuguese, because the comma is already the decimal mark. */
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

  /* A label at the middle of a stroke, on the side opposite `away`. */
  beside(from: Vec2, to: Vec2, away: Vec2, text: string, fill: number): void {
    const middle = V.mix(from, to, 0.5);
    const [dx, dy] = V.unit(V.sub(to, from));
    let normal = [-dy, dx];
    if (V.dot(normal, V.sub(middle, away)) < 0) normal = V.scale(normal, -1);
    // The text is wider than it is tall: sideways it needs more distance.
    const reach = 11 + Math.abs(normal[0]) * text.length * 3.6;
    const at = V.add(middle, V.scale(normal, reach));
    const half = text.length * 3.6;
    this.text(within(at, half + 4, 12, VIEW.width - half - 4, VIEW.height - 10), text, fill, 1);
  }

  /* The arrowhead on an edge, to show which way it is traversed. It sits past the middle: in a
     loop, the diagonals cross right there. */
  chevron(from: Vec2, to: Vec2, color: number): void {
    const [dx, dy] = V.unit(V.sub(to, from));
    const tip = V.mix(from, to, 0.64);
    const back = V.sub(tip, V.scale([dx, dy], 9));
    const side = V.scale([-dy, dx], 5);
    this.area([tip, V.add(back, side), V.sub(back, side)], color, color, 1);
  }

  /* A circular arc between two screen angles, in degrees. */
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

/* The plane's guide grid: a line every 40 viewBox units. */
function drawGrid(sketch: Sketch): void {
  for (let x = 0; x <= VIEW.width; x += 40) sketch.line([[x, 0], [x, VIEW.height]], sketch.colors.grid, 1);
  for (let y = 0; y <= VIEW.height; y += 40) sketch.line([[0, y], [VIEW.width, y]], sketch.colors.grid, 1);
}
