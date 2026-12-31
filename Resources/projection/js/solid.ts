/* As cenas com volume: a caixa, a visibilidade, a luz, a câmera, as duas projeções e a placa.
   Todas passam pelo mesmo caminho: peças feitas de caixas, uma lente que leva o mundo à tela e a
   ordem de pintura. O que muda de etapa para etapa é o que já foi ensinado e aparece. */

type Layers = {
  grid: boolean; axes: boolean; vertices: boolean; normals: boolean;
  faces: boolean; outlines: boolean; light: boolean; labels: boolean;
};
type VolumeState = {
  height: number; cull: boolean; reverse: boolean; pair: boolean; split: boolean;
  /* Na etapa 8, se as faces já são pintadas: ela começa só com as arestas. */
  filled: boolean;
  /* 0 arame, 1 uma cor só, 2 três tons fixos, 3 luz calculada. */
  style: number;
  lightAngle: number; ambient: number; turn: number;
};
type CameraState = {
  azimuth: number; elevation: number; target: Vec2; pan: number; zoom: number;
  perspective: boolean; fov: number; distance: number;
};
type Picked = { part: number; vertex: number; face: number };
type SolidState = {
  step: number; layers: Layers; volume: VolumeState; camera: CameraState;
  pick: Picked; time: number; panel: Size;
};

type Decal = { points: Vec3[]; color: number; width: number; closed: boolean };

/* Uma caixa da cena. A torre 0 é o chão e é pintada primeiro; as outras torres vão da mais
   distante à mais próxima e, dentro de cada uma, de baixo para cima. */
type Part = { name: string; origin: Vec3; size: Vec3; color: number; tower: number; level: number; decals: Decal[] };

/* Como o mundo chega à tela numa etapa: pela isométrica da parte 2 ou pela câmera da parte 4. */
type Lens = {
  /* Do ponto até o olho, em coordenadas do mundo. */
  toEye(point: Vec3): Vec3;
  /* Quanto maior, mais longe do olho. */
  depth(point: Vec3): number;
  point(point: Vec3): Vec2 | null;
  segment(a: Vec3, b: Vec3): Vec2[] | null;
  /* Um contorno fechado; vazio quando nada dele pode ser desenhado. */
  polygon(points: Vec3[]): Vec2[];
  explain(sketch: Sketch, point: Vec3): void;
};

const SCREEN_CENTER: Vec2 = [320, 225];
const NEAR = 10;
const LIGHT_ELEVATION = 50;
const ROUTE: Vec3[] = [[-49, -12, 0], [0, -12, 0], [0, 18, 0], [58, 18, 0]];
const SIGNAL_SPEED = 32;

function part(name: string, origin: Vec3, size: Vec3, color: number, tower: number, level = 0): Part {
  return { name, origin, size, color, tower, level, decals: [] };
}

function rectangle(x: number, y: number, width: number, depth: number): Vec3[] {
  return [[x, y, 0], [x + width, y, 0], [x + width, y + depth, 0], [x, y + depth, 0]];
}

function partsFor(sketch: Sketch, state: SolidState): Part[] {
  const c = sketch.colors;
  const name = sketch.t('Box', 'Caixa');
  // Se a caixa ainda está achatada, use uma altura de exemplo para estudar as paredes.
  // Qualquer altura que o aluno já levantou acompanha a caixa e a peça apoiada nela.
  const height = state.volume.height || 70;
  switch (state.step) {
    case 7:
      return [part(name, [-50, -50, 0], [100, 100, state.volume.height], c.solid, 1)];
    case 8:
      if (!state.volume.pair) return [part(name, [-50, -50, 0], [100, 100, height], c.solid, 1)];
      return barAndCube(sketch, state.volume.split);
    case 11:
      return [
        part(sketch.t('Near box', 'Caixa de perto'), [-15, 50, 0], [50, 50, 50], c.solid, 1),
        part(sketch.t('Far box', 'Caixa de longe'), [-35, -100, 0], [50, 50, 50], c.second, 2),
      ];
    case 13:
      return boardParts(sketch, state.time);
    default:
      return [
        part(name, [-50, -50, 0], [100, 100, height], c.solid, 1),
        part(sketch.t('Small box', 'Caixa pequena'), [-20, -20, height], [40, 40, 30], c.second, 1, 1),
      ];
  }
}

/* O contraexemplo da ordem pelo centro: um cubo na frente de uma ponta de uma barra comprida. O
   centro da barra fica mais perto do olho que o do cubo, e ela é pintada por cima dele. */
function barAndCube(sketch: Sketch, split: boolean): Part[] {
  const c = sketch.colors;
  const cube = part(sketch.t('Cube', 'Cubo'), [-92, 22, 0], [30, 30, 30], c.second, 9);
  if (!split) return [part(sketch.t('Bar', 'Barra'), [-100, -20, 0], [200, 26, 34], c.solid, 1), cube];
  const pieces = [0, 1, 2, 3].map(i =>
    part(sketch.t('Bar ', 'Barra ') + (i + 1), [-100 + 50 * i, -20, 0], [50, 26, 34], c.solid, i + 1));
  return pieces.concat([cube]);
}

/* A placa do fim do curso. Quem acende depende só do instante pedido. */
function boardParts(sketch: Sketch, time: number): Part[] {
  const c = sketch.colors;
  const { lit } = signal(ROUTE, SIGNAL_SPEED, time);
  const pcb = part(sketch.t('Board', 'Placa'), [-130, -86, -8], [260, 172, 8], c.pcb, 0);

  const line = (points: Vec3[], color: number, width: number) => pcb.decals.push({ points, color, width, closed: false });
  const patch = (points: Vec3[], color: number) => pcb.decals.push({ points, color, width: 0, closed: true });
  line([[-49, -36.8, 0], [10, -36.8, 0], [10, -45, 0], [58, -45, 0]], c.trace, 2);
  line([[-80, 19, 0], [-80, 45, 0], [58, 45, 0]], c.trace, 2);
  line(ROUTE, c.trace, 4);
  line(travelled(time), c.lit, 4);
  for (const [x, y] of [[-122, -78], [114, -78], [114, 70], [-122, 70]]) patch(rectangle(x, y, 8, 8), tint(c.pcb, 0.5));
  // Vinte contatos em volta da CPU, cinco por lado.
  for (let i = 0; i < 5; i++) {
    const along = -111 + (62 * (i + 0.5)) / 5 - 3;
    const across = -43 + (62 * (i + 0.5)) / 5 - 3;
    patch(rectangle(along, -51, 6, 8), c.pin);
    patch(rectangle(along, 19, 6, 8), c.pin);
    patch(rectangle(-119, across, 8, 6), c.pin);
    patch(rectangle(-49, across, 8, 6), c.pin);
  }

  const parts = [
    pcb,
    part('CPU', [-111, -43, 0], [62, 62, 19], c.cpu, 1),
    part(sketch.t('CPU lid', 'Tampa da CPU'), [-101, -33, 19], [42, 42, 3], lit === 0 ? c.lit : tint(c.cpu, 1.25), 1, 1),
    part('RAM', [58, -56, 0], [39, 113, 6], c.ram, 2),
  ];
  for (let i = 0; i < 4; i++) {
    parts.push(part(sketch.t('Module ', 'Módulo ') + (i + 1), [64, -50 + 27 * i, 6], [27, 21, 8], lit === 1 ? c.lit : c.module, 2, 1));
  }
  return parts;
}

/* O trecho da rota que o sinal já percorreu nesta ida ou nesta volta: só o rastro aceso, feito
   com as contas do app. A posição do sinal vem da peça do aluno. */
function travelled(time: number): Vec3[] {
  const lengths = ROUTE.slice(1).map((point, i) => V.size(V.sub(point, ROUTE[i])));
  const total = lengths.reduce((sum, value) => sum + value, 0);
  const walked = (Math.max(0, time) * SIGNAL_SPEED) % (2 * total);
  const returning = walked >= total;
  const route = returning ? ROUTE.slice().reverse() : ROUTE;
  const stretches = returning ? lengths.slice().reverse() : lengths;
  let left = returning ? walked - total : walked;
  const trail: Vec3[] = [route[0]];
  for (let i = 0; i < stretches.length && left > 0; i++) {
    trail.push(V.mix(route[i], route[i + 1], Math.min(1, left / stretches[i])));
    left -= stretches[i];
  }
  return trail;
}

/* A lente das etapas 7 a 9: a isométrica do aluno. Girar a vista é uma prévia da câmera: o app
   gira a cena em torno de Z antes de projetar. */
function isoLens(scale: number, turn: number): Lens {
  const [c, s] = V.polar(turn);
  const spin = (p: Vec3): Vec3 => [c * p[0] + s * p[1], -s * p[0] + c * p[1], p[2]];
  const toEye: Vec3 = [c - s, s + c, 1];
  const point = (p: Vec3) => isoToScreen(spin(p), [0, 0, 0], scale, SCREEN_CENTER);
  return {
    toEye: () => toEye,
    depth: p => settled(-dot(p, toEye)),
    point,
    segment: (a, b) => [point(a), point(b)],
    polygon: points => points.map(point),
    explain(sketch, world) {
      const p = spin(world);
      const [u, v] = projectIso(p);
      const rows = sketch.section(sketch.t('Isometric', 'Isométrica'));
      if (turn !== 0) rows.push({ label: sketch.t('turned by ', 'girado ') + sketch.n(turn, 0) + '°', value: sketch.v(p, 1) });
      rows.push({ label: 'u', value: `(${sketch.n(p[0], 1)} − ${sketch.after(p[1], 1)}) × √3/2 = ${sketch.n(u, 2)}` });
      rows.push({ label: 'v', value: `(${sketch.n(p[0], 1)} + ${sketch.after(p[1], 1)}) / 2 − ${sketch.after(p[2], 1)} = ${sketch.n(v, 2)}` });
      const screen = sketch.section(sketch.t('Screen', 'Tela'));
      screen.push({ label: sketch.t('center', 'centro'), value: sketch.v(SCREEN_CENTER, 0) });
      screen.push({ label: sketch.t('scale', 'escala'), value: sketch.n(scale, 2) });
      screen.push({ label: sketch.t('center + scale × (u, v)', 'centro + escala × (u, v)'), value: sketch.v(point(world), 1), focus: true });
    },
  };
}

function eyeOf(camera: CameraState, basis: CameraBasis): Vec3 {
  const target = [camera.target[0], camera.target[1], 0];
  return V.add(V.sub(target, V.scale(basis.forward, camera.distance)), V.scale(basis.right, camera.pan));
}

/* A lente da etapa 10 em diante: a câmera do aluno e uma das duas projeções. Antes da etapa do
   recorte, o que tem um canto atrás do plano próximo simplesmente não é desenhado. */
function cameraLens(camera: CameraState, clips: boolean): Lens {
  const basis = cameraBasis(camera.azimuth, camera.elevation);
  const eye = eyeOf(camera, basis);
  const scale = ISO_STRETCH * camera.zoom;
  const focal = focalLength(VIEW.height, radians(camera.fov));
  const inFront = (p: Vec3) => p[2] >= NEAR;
  const seen = (point: Vec3) => toCamera(point, eye, basis).map(settled);
  const project = (p: Vec3): Vec2 =>
    camera.perspective ? projectPerspective(p, focal, SCREEN_CENTER) : projectOrtho(p, scale, SCREEN_CENTER);

  return {
    toEye: point => (camera.perspective ? V.sub(eye, point) : V.scale(basis.forward, -1)).map(settled),
    depth: point => seen(point)[2],
    point(world) {
      const p = seen(world);
      return camera.perspective && !inFront(p) ? null : project(p);
    },
    segment(a, b) {
      const ends = [seen(a), seen(b)];
      if (!camera.perspective) return ends.map(project);
      const kept = clips ? clipSegment(ends[0], ends[1], NEAR) : ends.every(inFront) ? ends : null;
      return kept ? kept.map(project) : null;
    },
    polygon(points) {
      const corners = points.map(seen);
      if (!camera.perspective) return corners.map(project);
      const kept = clips ? clipPolygon(corners, NEAR) : corners.every(inFront) ? corners : [];
      return kept.length >= 3 ? kept.map(project) : [];
    },
    explain(sketch, world) {
      const relative = V.sub(world, eye);
      const p = seen(world);
      const inCamera = sketch.section(sketch.t('Camera', 'Câmera'));
      inCamera.push({ label: sketch.t('eye', 'olho'), value: sketch.v(eye, 1) });
      inCamera.push({ label: sketch.t('P − eye', 'P − olho'), value: sketch.v(relative, 1) });
      const names = [
        ['x', sketch.t('right', 'direita'), basis.right],
        ['y', sketch.t('up', 'cima'), basis.up],
        [sketch.t('depth', 'profundidade'), sketch.t('forward', 'frente'), basis.forward],
      ] as [string, string, Vec3][];
      names.forEach(([label, axis, vector], i) => {
        inCamera.push({ label: `${label} = (P − ${sketch.t('eye', 'olho')}) · ${axis} ${sketch.v(vector, 2)}`, value: sketch.n(p[i], 2) });
      });

      const [cx, cy] = SCREEN_CENTER;
      const projection = sketch.section(camera.perspective ? sketch.t('Perspective', 'Perspectiva') : sketch.t('Orthographic', 'Ortográfica'));
      const screen = sketch.section(sketch.t('Screen', 'Tela'));
      if (!camera.perspective) {
        projection.push({ label: sketch.t('scale', 'escala'), value: sketch.n(scale) });
        projection.push({ label: 'u', value: `${cx} + ${sketch.n(scale)} × ${sketch.after(p[0], 2)} = ${sketch.n(cx + scale * p[0], 1)}` });
        projection.push({ label: 'v', value: `${cy} − ${sketch.n(scale)} × ${sketch.after(p[1], 2)} = ${sketch.n(cy - scale * p[1], 1)}` });
        screen.push({ label: 'P', value: sketch.v(project(p), 1), focus: true });
        return;
      }
      projection.push({ label: 'f', value: `(${VIEW.height} / 2) / tan(${sketch.n(camera.fov, 1)}° / 2) = ${sketch.n(focal, 1)}` });
      if (!inFront(p)) {
        screen.push({
          label: 'P',
          value: sketch.t(`behind the near plane (depth < ${NEAR})`, `atrás do plano próximo (profundidade < ${NEAR})`),
          focus: true,
        });
        return;
      }
      projection.push({ label: 'u', value: `${cx} + ${sketch.n(focal, 1)} × ${sketch.after(p[0], 2)} / ${sketch.n(p[2], 2)} = ${sketch.n(cx + (focal * p[0]) / p[2], 1)}` });
      projection.push({ label: 'v', value: `${cy} − ${sketch.n(focal, 1)} × ${sketch.after(p[1], 2)} / ${sketch.n(p[2], 2)} = ${sketch.n(cy - (focal * p[1]) / p[2], 1)}` });
      screen.push({ label: 'P', value: sketch.v(project(p), 1), focus: true });
    },
  };
}

function centerOf(piece: Part): Vec3 {
  return V.add(piece.origin, V.scale(piece.size, 0.5));
}

/* A ordem em que as peças são pintadas: o chão, depois as torres da mais distante à mais
   próxima, cada uma de baixo para cima. A distância é a do centro da peça, pela peça do aluno. */
function paintSequence(parts: Part[], lens: Lens): number[] {
  const rank: number[] = [];
  paintOrder(parts.map(piece => lens.depth(centerOf(piece)))).forEach((index, place) => (rank[index] = place));
  const base = (tower: number) => parts.findIndex(piece => piece.tower === tower);
  const key = (i: number) => [parts[i].tower === 0 ? -1 : rank[base(parts[i].tower)], parts[i].level, rank[i]];
  return parts.map((_, i) => i).sort((i, j) => {
    const a = key(i);
    const b = key(j);
    return a[0] - b[0] || a[1] - b[1] || a[2] - b[2];
  });
}

function lightDirection(volume: VolumeState): Vec3 {
  const [ring, height] = V.polar(LIGHT_ELEVATION);
  const [x, y] = V.polar(volume.lightAngle);
  return [ring * x, ring * y, height];
}

/* O brilho fixo de cada face na pintura de três tons: base, tampo e as paredes alternadas. */
const FIXED_TONES = [0.6, 1.12, 0.9, 0.7, 0.9, 0.7];

function drawSolid(sketch: Sketch, state: SolidState): void {
  const c = sketch.colors;
  const { step, layers, volume, camera, pick } = state;
  const parts = partsFor(sketch, state);
  const lens = step >= 10 ? cameraLens(camera, step >= 12) : isoLens(camera.zoom, step === 9 ? volume.turn : 0);
  const flat = step === 8 ? volume.filled : volume.style !== 3 || !layers.light;
  const style = step < 8 || !layers.faces ? 0 : step === 8 ? (flat ? 1 : 0) : volume.style === 3 && flat ? 1 : volume.style;
  const cull = step >= 8 && volume.cull;
  const toLight = lightDirection(volume);
  const solids = parts.map(piece => box(piece.size[0], piece.size[1], piece.size[2]));
  const world = solids.map((solid, i) => solid.vertices.map(vertex => V.add(vertex, parts[i].origin)));
  const facesOf = (index: number) =>
    solids[index].faces.map((face, f) => (volume.reverse && step === 8 && index === 0 && f === 1 ? face.slice().reverse() : face));

  const floor = Math.min(...parts.map(piece => piece.origin[2]));
  if (layers.grid) drawFloor(sketch, lens, floor);
  if (step === 10 && !camera.perspective) drawIsoGhost(sketch, world, solids, camera.zoom);
  if (layers.axes) drawWorldAxes(sketch, lens, floor);

  const stroke = (a: Vec3, b: Vec3, color: number, width: number, dashed = false) => {
    const ends = lens.segment(a, b);
    if (ends) sketch.line(ends, color, width, dashed);
  };

  // As faces pintadas, na ordem em que cobrem o que veio antes, e os lugares que já têm um texto.
  const painted: { part: number; outline: Vec2[] }[] = [];
  const taken: Rect[] = [];

  for (const index of paintSequence(parts, lens)) {
    const piece = parts[index];
    const faces = facesOf(index);
    const rings = faces.map(face => face.map(i => world[index][i] ?? [0, 0, 0]));
    const normals = rings.map(ring => faceNormal(ring[0], ring[1], ring[2]));
    const facing = rings.map((ring, f) => isFacing(normals[f], lens.toEye(V.middle(ring))));

    for (const f of paintOrder(rings.map(ring => lens.depth(V.middle(ring))))) {
      if (cull && !facing[f]) continue;
      const outline = lens.polygon(rings[f]);
      if (outline.length < 3) continue;
      const chosen = pick.part === index && pick.face === f;
      let fill: number | undefined;
      if (style === 1) fill = piece.color;
      if (style === 2) fill = tint(piece.color, FIXED_TONES[f] ?? 1);
      if (style === 3) fill = tint(piece.color, shade(normals[f], toLight, volume.ambient) * 1.15);
      if (fill !== undefined && !facing[f]) fill = tint(piece.color, 0.55);
      if (chosen && fill === undefined) fill = tint(c.focus, 1);
      if (fill !== undefined) painted.push({ part: index, outline });
      const border = chosen ? c.focus : style === 0 || layers.outlines ? c.ink : fill;
      sketch.area(outline, fill, border, chosen ? 3 : 1.5).pick = { kind: 'face', part: index, index: f };

      // O que está desenhado sobre o tampo da peça aparece junto com ela.
      if (f !== 1 || !facing[f]) continue;
      for (const decal of piece.decals) {
        if (decal.closed) {
          const patch = lens.polygon(decal.points);
          if (patch.length >= 3) sketch.area(patch, decal.color, undefined);
        } else {
          for (let i = 1; i < decal.points.length; i++) stroke(decal.points[i - 1], decal.points[i], decal.color, decal.width);
        }
      }
    }

    // O contorno da face escolhida de novo, por cima das vizinhas que a pintura pôs depois dela.
    if (pick.part === index && rings[pick.face] && (!cull || facing[pick.face])) {
      const outline = lens.polygon(rings[pick.face]);
      if (outline.length >= 3) sketch.line(outline.concat([outline[0]]), c.focus, 3);
    }

    // Na luz calculada, o número de cada face da caixa grande, como `shade` o devolve.
    if (step === 9 && style === 3 && layers.labels && index === 0) {
      rings.forEach((ring, f) => {
        if (!facing[f]) return;
        // No tampo o meio fica embaixo da caixa pequena: o número vai para perto de uma aresta da frente.
        const near = ring.reduce((best, p, i) => (lens.depth(p) < lens.depth(ring[best]) ? i : best), 0);
        const edge = V.mix(ring[near], ring[(near + 1) % ring.length], 0.5);
        const at = lens.point(f === 1 ? V.mix(V.middle(ring), edge, 0.8) : V.middle(ring));
        if (!at) return;
        const value = sketch.n(shade(normals[f], toLight, volume.ambient), 2);
        // Numa parede vista quase de lado o número não cabe; as contas o mostram quando ela é escolhida.
        const [left, top, right, bottom] = textRect(at, value);
        const outline = lens.polygon(ring);
        if (f !== 1 && ![[left, top], [right, top], [right, bottom], [left, bottom]].every(corner => covers(outline, corner))) return;
        sketch.text(at, value, c.ink, 1);
        // A folga impede que um número de vértice encoste no valor e os dois pareçam um só.
        taken.push([left - 6, top - 2, right + 6, bottom + 2]);
      });
    }

    if (step >= 8 && layers.normals && (parts.length <= 2 || pick.part === index)) {
      rings.forEach((ring, f) => {
        if (cull && !facing[f]) return;
        const from = V.middle(ring);
        const ends = lens.segment(from, V.add(from, V.scale(V.unit(normals[f]), 26)));
        if (ends) sketch.arrow(ends[0], ends[1], facing[f] ? c.good : c.bad, 2);
      });
    }
  }

  // Também nos três tons fixos: gira-se a luz ali para ver que os tons não a seguem.
  if (step === 9 && style >= 2) {
    const middle = centerOf(parts[0]);
    const ends = lens.segment(V.add(middle, V.scale(toLight, 190)), V.add(middle, V.scale(toLight, 130)));
    if (ends) {
      // A luz é uma direção, sem lugar: a seta pode escorregar para caber no desenho.
      const start = within(ends[0], 30, 40, VIEW.width - 30, VIEW.height - 30);
      const tip = V.add(start, V.sub(ends[1], ends[0]));
      sketch.arrow(start, tip, c.focus, 3);
      sketch.dot(start, c.focus, 7);
      sketch.text(V.sub(start, [0, 18]), sketch.t('light', 'luz'), c.glow, 1);
    }
  }
  if (step === 13) drawSignal(sketch, lens, state.time);

  const shown = parts.map((_, index) => step < 13 || pick.part === index);
  // Um canto só de faces de costas está atrás da caixa, e o que uma peça pintada depois cobre está
  // atrás dela: desenhados, pareceriam estar sobre a frente. O canto escolhido aparece sempre.
  const visible = solids.map((solid, index) => {
    const last = painted.findLastIndex(face => face.part === index);
    const over = last < 0 ? [] : painted.slice(last + 1);
    const front = !cull && style === 0 ? solid.faces : (cull ? facesOf(index) : solid.faces).filter(face => {
      const ring = face.map(i => world[index][i] ?? [0, 0, 0]);
      return isFacing(faceNormal(ring[0], ring[1], ring[2]), lens.toEye(V.middle(ring)));
    });
    return solid.vertices.map((_, i) => {
      if (pick.part === index && pick.vertex === i) return true;
      const at = lens.point(world[index][i]);
      return front.some(face => face.includes(i)) && !(at && over.some(face => covers(face.outline, at)));
    });
  });
  const names = step === 13 && layers.labels ? nameLines(lens, parts) : [];
  if (step === 8 && volume.pair && style > 0) taken.push(...drawPaintOrder(sketch, parts, lens));
  // Os números se repetem de uma peça para a outra: com mais de uma, só a escolhida mostra os dela.
  const labeled = parts.map((_, index) => layers.labels && (parts.length === 1 || pick.part === index));
  if (layers.vertices) drawVertices(sketch, lens, world, solids, visible, shown, pick, labeled, names, taken);
  drawPartNames(sketch, names);
  if (step === 10) {
    const [above, beside] = placeViews(world.flat().map(vertex => lens.point(vertex)));
    drawTopView(sketch, parts, camera, above);
    drawElevation(sketch, parts, camera, beside);
  }
  if (step === 11) drawTriangles(sketch, parts, camera, placeTriangles(world.map(corners => corners.map(vertex => lens.point(vertex)))));

  if (step === 7) traceBox(sketch, solids[0]);
  if (step === 8 && volume.pair) tracePaintOrder(sketch, parts, lens);
  if (pick.part >= 0 && pick.part < parts.length) {
    const local = solids[pick.part].vertices[pick.vertex];
    if (local) traceVertex(sketch, lens, parts[pick.part], local, pick.vertex, state.panel);
    const face = facesOf(pick.part)[pick.face];
    if (face && step >= 8) {
      traceFace(sketch, lens, parts[pick.part], face.map(i => world[pick.part][i] ?? [0, 0, 0]), face, pick.face, style === 3 ? volume : null);
    }
  }
  if (step === 10) traceCamera(sketch, camera);
  if (step === 13) traceSignal(sketch, state.time);
}

/* O chão em quadrados de 40 unidades, por baixo de tudo. */
function drawFloor(sketch: Sketch, lens: Lens, z: number): void {
  for (let at = -160; at <= 160; at += 40) {
    for (const [a, b] of [[[at, -160, z], [at, 160, z]], [[-160, at, z], [160, at, z]]]) {
      const ends = lens.segment(a, b);
      if (ends) sketch.line(ends, sketch.colors.grid, 1);
    }
  }
}

function drawWorldAxes(sketch: Sketch, lens: Lens, z: number): void {
  const c = sketch.colors;
  const origin: Vec3 = [0, 0, z];
  for (const [name, tip, color] of [['X', [150, 0, z], c.x], ['Y', [0, 150, z], c.y], ['Z', [0, 0, z + 150], c.z]] as [string, Vec3, number][]) {
    // Um eixo que passaria da borda encurta até a ponta e o nome aparecerem.
    let ends: Vec2[] | null = null;
    for (let length = 1; length > 0.25; length -= 0.05) {
      ends = lens.segment(origin, V.mix(origin, tip, length));
      if (ends && V.size(V.sub(within(ends[1], 20, 24, VIEW.width - 20, VIEW.height - 20), ends[1])) < 1e-6) break;
    }
    if (!ends || V.size(V.sub(ends[1], ends[0])) < 6) continue;
    sketch.arrow(ends[0], ends[1], color, 2);
    sketch.text(V.add(ends[1], V.scale(V.unit(V.sub(ends[1], ends[0])), 13)), name, color, 1);
  }
}

/* O contorno que a isométrica da parte 2 daria: a câmera certa cai exatamente em cima dele. */
function drawIsoGhost(sketch: Sketch, world: Vec3[][], solids: Box[], scale: number): void {
  solids.forEach((solid, index) => {
    const place = (i: number): Vec2 => {
      const [x, y, z] = world[index][i] ?? [0, 0, 0];
      return [SCREEN_CENTER[0] + (scale * (x - y) * Math.sqrt(3)) / 2, SCREEN_CENTER[1] + scale * ((x + y) / 2 - z)];
    };
    // Cada aresta uma vez só: duas faces a dividem, e dois tracejados sobrepostos viram linha cheia.
    for (const [i, j] of edgesOf(solid)) sketch.line([place(i), place(j)], sketch.colors.soft, 1.5, true);
  });
}

/* As arestas de uma malha, sem repetir a que duas faces dividem. */
function edgesOf(solid: Box): [number, number][] {
  const seen = new Map<string, [number, number]>();
  for (const face of solid.faces) {
    face.forEach((from, i) => {
      const to = face[(i + 1) % face.length];
      seen.set(Math.min(from, to) + '-' + Math.max(from, to), [from, to]);
    });
  }
  return [...seen.values()];
}

/* O lugar de cada peça na fila da pintura: a de número maior cobre as outras. Devolve onde os selos
   ficaram. */
function drawPaintOrder(sketch: Sketch, parts: Part[], lens: Lens): Rect[] {
  const c = sketch.colors;
  const badges: Rect[] = [];
  paintSequence(parts, lens).forEach((index, place) => {
    const [x, y] = centerOf(parts[index]);
    const at = lens.point([x, y, parts[index].origin[2] + parts[index].size[2]]);
    if (!at) return;
    const badge = sketch.dot(at, c.paper, 10);
    badge.stroke = c.ink;
    badge.width = 1.5;
    sketch.text(at, String(place + 1), c.ink, 1);
    badges.push(around(at, 11, 11));
  });
  return badges;
}

/* Os vértices e seus números. Dois que caem no mesmo lugar da tela dividem o rótulo: 0/4. `taken` são
   os lugares da tela que já têm um texto. */
function drawVertices(sketch: Sketch, lens: Lens, world: Vec3[][], solids: Box[], visible: boolean[][], shown: boolean[], pick: Picked, labeled: boolean[], names: NameLine[], taken: Rect[]): void {
  const c = sketch.colors;
  const places: { part: number; at: Vec2; names: number[]; chosen: boolean }[] = [];
  world.forEach((vertices, index) => {
    if (!shown[index]) return;
    vertices.forEach((vertex, i) => {
      const at = visible[index][i] ? lens.point(vertex) : null;
      if (!at) return;
      const chosen = pick.part === index && pick.vertex === i;
      sketch.dot(at, chosen ? c.focus : c.ink, chosen ? 6 : 3.5).pick = { kind: 'vertex', part: index, index: i };
      if (chosen) sketch.ring(at, c.focus, 10);
      const same = places.find(place => place.part === index && V.size(V.sub(place.at, at)) < 1);
      if (same) {
        same.names.push(i);
        same.chosen ||= chosen;
      } else {
        places.push({ part: index, at, names: [i], chosen });
      }
    });
  });

  // Cada número vai para o maior vão entre as arestas do seu vértice que ainda está livre, e some
  // quando não há nenhum. O do vértice escolhido é o primeiro a ocupar o lugar e aparece sempre.
  const occupied = [...taken];
  for (const place of places.toSorted((a, b) => Number(b.chosen) - Number(a.chosen))) {
    if (!labeled[place.part]) continue;
    // Dois cantos de peças diferentes no mesmo lugar: o número é o da peça da frente.
    if (!place.chosen && places.some(other => other.part > place.part && labeled[other.part] && V.size(V.sub(other.at, place.at)) < 4)) continue;
    const directions: number[] = [];
    for (const [i, j] of edgesOf(solids[place.part])) {
      const other = place.names.includes(i) ? j : place.names.includes(j) ? i : -1;
      const end = other < 0 ? null : lens.point(world[place.part][other] ?? [0, 0, 0]);
      if (end && V.size(V.sub(end, place.at)) > 1) directions.push(screenAngle(place.at, end));
    }
    // A linha do nome da peça, que sobe dali, conta como mais uma aresta.
    if (names.some(({ from, to }) => Math.abs(place.at[0] - from[0]) < 14 && place.at[1] > to[1] && place.at[1] < from[1] + 14)) {
      directions.push(screenAngle(place.at, V.sub(place.at, [0, 1])));
    }
    const name = place.names.join('/');
    const gaps = gapsBetween(directions);
    const beside = (angle: number): Vec2 => {
      const [dx, dy] = V.polar(angle);
      const reach = (place.chosen ? 18 : 13) + Math.abs(dx) * (name.length - 1) * 3.6;
      return V.add(place.at, [dx * reach, dy * reach]);
    };
    const fits = (spot: Vec2) => {
      const [left, top, right, bottom] = textRect(spot, name);
      return left >= 0 && top >= 0 && right <= VIEW.width && bottom <= VIEW.height;
    };
    // Perto da borda do desenho o maior vão pode cair fora dele: o número vai para um dos lados do canto.
    const sides = fits(beside(gaps[0])) ? [] : [10, 170, -10, -170];
    const spots = [...sides, ...gaps].map(beside).filter(fits);
    const dots = places.filter(other => other !== place).map(other => around(other.at, 3, 3));
    const free = spots.find(spot => [...occupied, ...dots].every(rect => sharedArea(rect, textRect(spot, name)) === 0));
    const at = free ?? (place.chosen ? spots[0] ?? beside(gaps[0]) : null);
    if (!at) continue;
    sketch.text(at, name, c.ink, 1);
    occupied.push(textRect(at, name));
  }
}

type NameLine = { name: string; from: Vec2; to: Vec2 };

/* A linha que sobe de cada peça até o nome dela. */
function nameLines(lens: Lens, parts: Part[]): NameLine[] {
  return parts.flatMap(piece => {
    if (piece.name !== 'CPU' && piece.name !== 'RAM') return [];
    const top = centerOf(piece);
    const from = lens.point([top[0], top[1], piece.origin[2] + piece.size[2] + 12]);
    // Com a câmera muito perto a peça sai do quadro, e a linha ficaria sem o nome.
    if (!from || from[1] < 40 || from[1] > VIEW.height || from[0] < 20 || from[0] > VIEW.width - 20) return [];
    const to: Vec2 = [from[0], Math.max(24, from[1] - 50)];
    return [{ name: piece.name, from, to }];
  });
}

function drawPartNames(sketch: Sketch, names: NameLine[]): void {
  for (const { name, from, to } of names) {
    sketch.line([from, to], sketch.colors.ink, 1);
    sketch.text([to[0], to[1] - 8], name, sketch.colors.ink, 1);
  }
}

function drawSignal(sketch: Sketch, lens: Lens, time: number): void {
  const at = lens.point(signal(ROUTE, SIGNAL_SPEED, time).position);
  if (!at) return;
  sketch.ring(at, sketch.colors.lit, 10);
  sketch.dot(at, sketch.colors.lit, 5.5);
}

/* O tamanho das duas miniaturas da etapa da câmera, e os cantos em que cabem. */
const VIEW_BOX: Size = { width: 152, height: 162 };
const [LEFT, RIGHT, HIGH, LOW] = [14, 474, 14, 226];

/* O retângulo que cerca alguns pontos. */
function boundsOf(points: Vec2[]): Rect {
  const [xs, ys] = [0, 1].map(axis => points.map(point => point[axis]));
  return [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)];
}

/* Onde ficam as miniaturas: uma em cada canto de baixo e, quando a câmera leva a caixa para cima de
   uma delas, as duas do outro lado. Uma caixa grande demais para as três posições fica com a que
   cobre menos dela. */
function placeViews(points: (Vec2 | null)[]): [Vec2, Vec2] {
  // A folga é o lugar dos números dos vértices.
  const [west, north, east, south] = boundsOf(points.filter(point => point !== null));
  const box: Rect = [west - 20, north - 20, east + 20, south + 20];
  const covered = (corner: Vec2) => sharedArea(box, [corner[0], corner[1], corner[0] + VIEW_BOX.width, corner[1] + VIEW_BOX.height]);
  const options: [Vec2, Vec2][] = [
    [[LEFT, LOW], [RIGHT, LOW]],
    [[RIGHT, HIGH], [RIGHT, LOW]],
    [[LEFT, HIGH], [LEFT, LOW]],
  ];
  const costs = options.map(([above, beside]) => covered(above) + covered(beside));
  return options[Math.max(0, costs.indexOf(Math.min(...costs)))];
}

function drawViewFrame(sketch: Sketch, [left, top]: Vec2): void {
  const [right, bottom] = [left + VIEW_BOX.width, top + VIEW_BOX.height];
  sketch.area([[left, top], [right, top], [right, bottom], [left, bottom]], sketch.colors.panel, sketch.colors.grid, 1);
}

/* A miniatura vista de cima: a cena, o alvo, o olho e para onde apontam a frente e a direita. A
   distância do olho não está em escala: na ortográfica ela não muda o desenho. O que a miniatura
   mostra é de que lado ele está e o quanto a elevação o traz para cima do alvo. */
function drawTopView(sketch: Sketch, parts: Part[], camera: CameraState, corner: Vec2): void {
  const c = sketch.colors;
  const [left, top] = corner;
  const middle: Vec2 = [left + 76, top + 90];
  const scale = 0.32;
  const reach = 50;
  const basis = cameraBasis(camera.azimuth, camera.elevation);
  const flat = (v: Vec3): Vec2 => [v[0], v[1]];
  const place = (p: number[]): Vec2 => V.add(middle, V.scale(V.sub(flat(p), camera.target), scale));

  drawViewFrame(sketch, corner);
  sketch.text([left + 8, top + 15], sketch.t('From above', 'De cima'), c.note);
  const outlines = parts.map(piece => rectangle(piece.origin[0], piece.origin[1], piece.size[0], piece.size[1]).map(place));
  outlines.forEach((outline, i) => sketch.area(outline, tint(parts[i].color, 1), c.ink, 1));
  sketch.line([[middle[0] - 5, middle[1]], [middle[0] + 5, middle[1]]], c.bad, 1.5);
  sketch.line([[middle[0], middle[1] - 5], [middle[0], middle[1] + 5]], c.bad, 1.5);
  const eye = within(V.add(V.sub(middle, V.scale(flat(basis.forward), reach)), V.scale(flat(basis.right), camera.pan * scale)), left + 10, top + 30, left + 142, top + 152);
  // Olhando de cima a frente encolhe, e some quando a câmera olha direto para baixo.
  const ahead = V.add(eye, V.scale(flat(basis.forward), 30));
  const aside = V.add(eye, V.scale(flat(basis.right), 24));
  sketch.arrow(eye, ahead, c.ink, 2);
  sketch.arrow(eye, aside, c.x, 2);
  sketch.dot(eye, c.focus, 4.5);
  if (V.size(V.sub(eye, middle)) > 20) {
    const name = sketch.t('eye', 'olho');
    const taken = [around(eye, 5, 5), around(ahead, 5, 5), around(aside, 5, 5), ...outlines.map(boundsOf)];
    sketch.text(freeSpot(eye, name, taken, [[eye, ahead], [eye, aside]], [left + 2, top + 22, left + 150, top + 160]), name, c.glow, 1);
  }
}

/* A mesma câmera vista de lado, no plano que passa pelo olho e pelo alvo: aqui se vê a elevação,
   que na vista de cima só encurta a seta. */
function drawElevation(sketch: Sketch, parts: Part[], camera: CameraState, corner: Vec2): void {
  const c = sketch.colors;
  const [left, top] = corner;
  const target: Vec2 = [left + 50, top + 132];
  const scale = 0.32;
  const reach = 78;
  drawViewFrame(sketch, corner);
  sketch.text([left + 8, top + 15], sketch.t('Elevation', 'Elevação'), c.note);
  sketch.line([[left + 8, target[1]], [left + 144, target[1]]], c.soft, 1);
  for (const piece of parts) {
    const half = (piece.size[0] / 2) * scale;
    const [low, high] = [piece.origin[2], piece.origin[2] + piece.size[2]].map(z => target[1] - z * scale);
    sketch.area([[target[0] - half, high], [target[0] + half, high], [target[0] + half, low], [target[0] - half, low]], piece.color, c.ink, 1);
  }
  const toEye = V.polar(-camera.elevation);
  const eye = V.add(target, V.scale(toEye, reach));
  sketch.line([target, eye], c.soft, 1, true);
  if (camera.elevation > 3) sketch.arc(target, 40, 0, -camera.elevation, c.focus, 2);
  sketch.arrow(eye, V.sub(eye, V.scale(toEye, 26)), c.ink, 2);
  sketch.dot(eye, c.focus, 4.5);
  sketch.text([target[0] + 94, target[1] + 16], sketch.n(camera.elevation, 1) + '°', c.glow, 2);
}

/* O tamanho da vista de lado e o canto em que ela cobre menos das duas caixas: o de cima à esquerda, enquanto as
   deixa à vista. A pergunta da etapa é o tamanho da caixa de longe. */
const SIDE_BOX: Size = { width: 286, height: 138 };

function placeTriangles(boxes: (Vec2 | null)[][]): Vec2 {
  const seen = boxes.map(box => box.filter(point => point !== null)).filter(box => box.length > 0).map(boundsOf);
  const [right, low] = [VIEW.width - 14 - SIDE_BOX.width, VIEW.height - 14 - SIDE_BOX.height];
  const options: Vec2[] = [[14, 14], [right, 14], [14, low], [right, low]];
  const costs = options.map(([x, y]) => seen.reduce((sum, box) => sum + sharedArea(box, [x, y, x + SIDE_BOX.width, y + SIDE_BOX.height]), 0));
  return options[costs.indexOf(Math.min(...costs))];
}

/* Os triângulos semelhantes da perspectiva, vistos de lado: o olho, o plano de imagem e as duas
   caixas nas suas profundidades. Na ortográfica os raios andam paralelos. */
function drawTriangles(sketch: Sketch, parts: Part[], camera: CameraState, [x, y]: Vec2): void {
  const c = sketch.colors;
  const basis = cameraBasis(camera.azimuth, camera.elevation);
  const eye = eyeOf(camera, basis);
  const depths = parts.map(piece => V.dot(V.sub(centerOf(piece), eye), basis.forward));
  const farthest = Math.max(...depths, 1);
  const left = x + 24;
  const axis = y + 74;
  const scale = 236 / (farthest * 1.05);
  // As alturas são esticadas em relação às distâncias. Os triângulos continuam semelhantes, e a
  // diferença entre as duas imagens aparece.
  const tall = 34 / Math.max(...parts.map(piece => piece.size[2] / 2));
  const plane = left + 74;

  sketch.area(rectangle(x, y, SIDE_BOX.width, SIDE_BOX.height).map(([u, v]): Vec2 => [u, v]), c.panel, c.grid, 1);
  sketch.text([x + 8, y + 16], sketch.t('From the side', 'De lado'), c.note);
  sketch.line([[left, axis], [x + 278, axis]], c.grid, 1, true);
  sketch.line([[plane, axis - 42], [plane, axis + 42]], c.note, 1.5);
  sketch.text([plane, axis + 53], sketch.t('screen', 'tela'), c.note, 1);
  if (camera.perspective) {
    sketch.dot([left, axis], c.ink, 4);
    sketch.text([left, axis + 17], sketch.t('eye', 'olho'), c.ink, 1);
  }
  const apart = parts.length < 2 || Math.abs(depths[0] - depths[1]) * scale > 34;
  parts.forEach((piece, i) => {
    if (depths[i] <= 0) return;
    const at = left + depths[i] * scale;
    const half = (piece.size[2] / 2) * tall;
    const image = camera.perspective ? (half * (plane - left)) / (at - left) : half;
    sketch.line([[at, axis - half], [at, axis + half]], piece.color, 4);
    for (const side of [-1, 1]) {
      const start: Vec2 = camera.perspective ? [left, axis] : [plane, axis + side * half];
      sketch.line([start, [at, axis + side * half]], piece.color, 1);
    }
    sketch.line([[plane + (i === 0 ? -3 : 3), axis - image], [plane + (i === 0 ? -3 : 3), axis + image]], piece.color, 4);
    // Embaixo de cada caixa, a profundidade que entra na divisão.
    if (apart) sketch.text([at, axis + 53], sketch.n(depths[i], 0), c.ink, 1);
  });

  const rows = sketch.section(sketch.t('Size on screen', 'Tamanho na tela'));
  const focal = focalLength(VIEW.height, radians(camera.fov));
  parts.forEach((piece, i) => {
    const size = piece.size[2];
    rows.push({
      label: `${piece.name} · ${sketch.t('depth', 'profundidade')} ${sketch.n(depths[i], 1)}`,
      value: camera.perspective
        ? `${sketch.n(size, 0)} × ${sketch.n(focal, 1)} / ${sketch.n(depths[i], 1)} = ${sketch.n((size * focal) / depths[i], 1)}`
        : `${sketch.n(size, 0)} × ${sketch.n(ISO_STRETCH * camera.zoom)} = ${sketch.n(size * ISO_STRETCH * camera.zoom, 1)}`,
      focus: true,
    });
  });
}

function traceBox(sketch: Sketch, solid: Box): void {
  const vertices = sketch.section(sketch.t('Vertices', 'Vértices'));
  solid.vertices.forEach((vertex, i) => vertices.push({ label: String(i), value: sketch.v(vertex, 0) }));
  const faces = sketch.section(sketch.t('Faces, by corner index', 'Faces, pelos índices dos cantos'));
  const names = [sketch.t('base', 'base'), sketch.t('top', 'tampo')];
  solid.faces.forEach((face, i) => faces.push({ label: names[i] ?? sketch.t('wall ', 'parede ') + (i - 1), value: face.join(' → ') }));
}

function tracePaintOrder(sketch: Sketch, parts: Part[], lens: Lens): void {
  const rows = sketch.section(sketch.t('Paint order, by the center of each piece', 'Ordem de pintura, pelo centro de cada peça'));
  paintSequence(parts, lens).forEach((index, place) => {
    rows.push({
      label: `${place + 1}. ${parts[index].name}`,
      value: sketch.t('depth ', 'profundidade ') + sketch.n(lens.depth(centerOf(parts[index])), 1),
    });
  });
}

/* O caminho de um vértice: da caixa para o mundo, do mundo para a tela e da tela para o painel. */
function traceVertex(sketch: Sketch, lens: Lens, piece: Part, local: Vec3, index: number, panel: Size): void {
  const world = V.add(local, piece.origin);
  const inBox = sketch.section(sketch.t('Local', 'Local') + ' · ' + piece.name);
  inBox.push({ label: 'P' + index, value: sketch.v(local, 1), focus: true });
  const inWorld = sketch.section(sketch.t('World', 'Mundo'));
  inWorld.push({ label: sketch.t('position of the box', 'posição da caixa'), value: sketch.v(piece.origin, 1) });
  inWorld.push({ label: 'P', value: sketch.v(world, 1), focus: true });
  lens.explain(sketch, world);
  const screen = lens.point(world);
  if (!screen) return;
  sketch.section(sketch.t('Panel', 'Painel')).push({
    label: `toPanel · ${sketch.n(panel.width, 0)} × ${sketch.n(panel.height, 0)}`,
    value: sketch.v(toPanel(screen, VIEW, panel), 1),
    focus: true,
  });
}

function traceFace(sketch: Sketch, lens: Lens, piece: Part, ring: Vec3[], indices: number[], index: number, light: VolumeState | null): void {
  const normal = faceNormal(ring[0], ring[1], ring[2]);
  const toEye = lens.toEye(V.middle(ring));
  const facing = isFacing(normal, toEye);
  const rows = sketch.section(sketch.t('Face ', 'Face ') + index + ' · ' + piece.name);
  rows.push({ label: sketch.t('corners, in order', 'cantos, na ordem'), value: indices.join(' → ') });
  rows.push({ label: 'normal = (B − A) × (C − A)', value: sketch.v(normal, 0) });
  rows.push({ label: sketch.t('toward the eye', 'para o olho'), value: sketch.v(V.unit(toEye), 2) });
  rows.push({
    label: sketch.t('normal · eye', 'normal · olho'),
    value: sketch.n(dot(normalize(normal), normalize(toEye))) + ' → ' + (facing ? sketch.t('facing', 'de frente') : sketch.t('facing away', 'de costas')),
    focus: true,
  });
  if (light) {
    const toLight = lightDirection(light);
    const cosine = dot(normalize(normal), normalize(toLight));
    rows.push({ label: sketch.t('normal · light', 'normal · luz'), value: sketch.n(cosine) });
    rows.push({
      label: sketch.t('brightness', 'brilho'),
      value: `${sketch.n(light.ambient, 2)} + ${sketch.n(1 - light.ambient, 2)} × max(0, ${sketch.n(cosine)}) = ${sketch.n(shade(normal, toLight, light.ambient))}`,
    });
  }
  const outline = lens.polygon(ring);
  if (outline.length >= 3) {
    const points = outline.map(p => p.map(value => Number(settled(value).toFixed(1))).join(',')).join(' ');
    rows.push({ label: 'SVG', value: `<polygon points="${points}"/>` });
  }
}

function traceCamera(sketch: Sketch, camera: CameraState): void {
  const basis = cameraBasis(camera.azimuth, camera.elevation);
  const rows = sketch.section(sketch.t('Camera directions, in world coordinates', 'Direções da câmera, em coordenadas do mundo'));
  rows.push({ label: sketch.t('right', 'direita'), value: sketch.v(basis.right) });
  rows.push({ label: sketch.t('up', 'cima'), value: sketch.v(basis.up) });
  rows.push({ label: sketch.t('forward', 'frente'), value: sketch.v(basis.forward) });
  const matches = !camera.perspective && Math.abs(camera.azimuth - ISO_AZIMUTH) < 0.5 && Math.abs(camera.elevation - ISO_ELEVATION) < 0.5;
  rows.push({
    label: sketch.t('isometric view', 'vista isométrica'),
    value: sketch.t('orbit 45°, elevation ', 'órbita 45°, elevação ') + sketch.n(ISO_ELEVATION) + '°',
    focus: matches,
  });
}

function traceSignal(sketch: Sketch, time: number): void {
  const total = pathLength(ROUTE);
  const state = signal(ROUTE, SIGNAL_SPEED, time);
  const rows = sketch.section(sketch.t('Signal', 'Sinal'));
  rows.push({ label: sketch.t('time', 'tempo'), value: sketch.n(time) + ' s' });
  rows.push({ label: sketch.t('route length', 'comprimento da rota'), value: sketch.n(total, 1) });
  rows.push({ label: sketch.t('distance = speed × time', 'distância = velocidade × tempo'), value: `${SIGNAL_SPEED} × ${sketch.n(time)} = ${sketch.n(SIGNAL_SPEED * time, 1)}` });
  rows.push({ label: sketch.t('position in the world', 'posição no mundo'), value: sketch.v(state.position, 1), focus: true });
  rows.push({ label: sketch.t('lit', 'aceso'), value: state.lit === 1 ? 'RAM' : 'CPU' });
}
