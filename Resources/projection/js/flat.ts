/* As cenas das partes 1 e 2 e a do recorte: o que se desenha direto no plano da tela, antes de o
   mundo ter caixas. Cada função recebe o que o aluno escolheu, chama as peças da etapa e devolve
   o desenho com as contas dos números que estão na tela. */

type PlaneState = { a: Vec2; b: Vec2; legs: number; t: number };
type TiltState = {
  angle: number;
  x: number; y: number; z: number;
  showX: boolean; showY: boolean; showZ: boolean;
  blend: number; center: number; scale: number; shift: number;
  corners: number; swap: boolean;
};

/* Etapa 1: a área de desenho vazia, a origem e um ponto. */
function drawPlane(sketch: Sketch, state: PlaneState, panel: Size, grid: boolean): void {
  const c = sketch.colors;
  if (grid) {
    drawGrid(sketch);
    sketch.arrow([10, 10], [86, 10], c.x, 2);
    sketch.text([92, 11], 'x', c.x);
    sketch.arrow([10, 10], [10, 86], c.y, 2);
    sketch.text([6, 98], 'y', c.y);
    sketch.text([VIEW.width - 8, 14], String(VIEW.width), c.note, 2);
    sketch.text([8, VIEW.height - 12], String(VIEW.height), c.note);
  }
  if (state.a.length !== 2) return;

  const p = state.a;
  const onPanel = toPanel(p, VIEW, panel);
  const back = toDrawing(onPanel, VIEW, panel);
  if (grid) {
    // Cada tracejado tem o comprimento e a cor da coordenada que ele mede.
    sketch.line([[0, p[1]], p], c.x, 1.5, true);
    sketch.line([[p[0], 0], p], c.y, 1.5, true);
    if (p[0] > 90) sketch.text([p[0] / 2, p[1] + (p[1] > VIEW.height - 24 ? -12 : 13)], 'x = ' + sketch.n(p[0], 0), c.x, 1);
    if (p[1] > 60) {
      const right = p[0] < VIEW.width - 70;
      sketch.text([p[0] + (right ? 8 : -8), p[1] / 2], 'y = ' + sketch.n(p[1], 0), c.y, right ? 0 : 2);
    }
  }
  // O anel é a ida e volta pelas duas peças: fora de P quando uma delas erra.
  sketch.ring(back, c.focus);
  sketch.dot(p, c.z, 6);
  sketch.text(labelBeside(p), 'P', c.ink);

  const scale = Math.min(panel.width / VIEW.width, panel.height / VIEW.height);
  const drawing = sketch.section(sketch.t('Drawing', 'Desenho'));
  drawing.push({ label: 'viewBox', value: `${VIEW.width} × ${VIEW.height}` });
  drawing.push({ label: 'P', value: sketch.v(p, 1), focus: true });
  const onScreen = sketch.section(sketch.t('Panel', 'Painel'));
  onScreen.push({ label: sketch.t('size', 'tamanho'), value: `${sketch.n(panel.width, 0)} × ${sketch.n(panel.height, 0)}` });
  onScreen.push({
    label: sketch.t('scale', 'escala'),
    value: `min(${sketch.n(panel.width, 0)} / ${VIEW.width}, ${sketch.n(panel.height, 0)} / ${VIEW.height}) = ${sketch.n(scale)}`,
  });
  onScreen.push({
    label: sketch.t('margins', 'margens'),
    value: sketch.v([(panel.width - VIEW.width * scale) / 2, (panel.height - VIEW.height * scale) / 2], 1),
  });
  onScreen.push({ label: 'toPanel(P)', value: sketch.v(onPanel, 1), focus: true });
  sketch.section(sketch.t('And back', 'E de volta')).push({ label: 'toDrawing(…)', value: sketch.v(back, 1), focus: true });
}

/* Etapas 2 e 3: de A até B, primeiro para o lado, depois para baixo, depois em linha reta; e um
   ponto que anda sobre o segmento. */
function drawLine(sketch: Sketch, state: PlaneState, moving: boolean, grid: boolean): void {
  const c = sketch.colors;
  if (grid) drawGrid(sketch);
  if (state.a.length !== 2) return;
  const a = state.a;
  if (state.b.length !== 2) {
    sketch.dot(a, c.ink, 6);
    sketch.text(labelBeside(a), 'A', c.ink);
    return;
  }
  const b = state.b;
  const step = subtract(b, a);
  const length = lengthOf(step);
  const corner: Vec2 = [a[0] + (step[0] ?? 0), a[1]];
  const legs = moving ? 3 : state.legs;

  if (!moving) {
    const down = (step[1] ?? 0) >= 0;
    const labelY = down ? a[1] - 12 : a[1] + 14;
    sketch.arrow(a, corner, c.x);
    sketch.text(within([(a[0] + corner[0]) / 2, labelY], 40, 12, VIEW.width - 40, VIEW.height - 10), 'Δx = ' + sketch.n(step[0], 1), c.x, 1);
    if (legs >= 2) {
      const end: Vec2 = [corner[0], corner[1] + (step[1] ?? 0)];
      // A ponta para na borda do ponto B, que é desenhado por cima.
      const reach = Math.abs(end[1] - corner[1]);
      sketch.arrow(corner, reach > 20 ? [end[0], end[1] - (down ? 6 : -6)] : end, c.y);
      let side = (step[0] ?? 0) >= 0 ? 1 : -1;
      if (corner[0] + side * 84 > VIEW.width || corner[0] + side * 84 < 0) side = -side;
      sketch.text([corner[0] + side * 10, (corner[1] + end[1]) / 2], 'Δy = ' + sketch.n(step[1], 1), c.y, side > 0 ? 0 : 2);
      // O ângulo reto é o que permite usar Pitágoras no segmento.
      if (legs >= 3 && reach > 30 && Math.abs(corner[0] - a[0]) > 30) {
        const [sx, sy] = [corner[0] > a[0] ? -11 : 11, down ? 11 : -11];
        sketch.line([[corner[0] + sx, corner[1]], [corner[0] + sx, corner[1] + sy], [corner[0], corner[1] + sy]], c.note, 1.5);
      }
    }
  }
  if (legs >= 3) {
    sketch.line([a, b], moving ? c.soft : c.ink, moving ? 2 : 3);
    if (!moving && length > 60) sketch.beside(a, b, corner, sketch.n(length, 1), c.ink);
  }
  sketch.dot(a, c.ink, 6);
  sketch.text(labelAway(a, b), 'A', c.ink, 1);
  sketch.dot(b, c.ink, 6);
  sketch.text(labelAway(b, a), 'B', c.ink, 1);

  const points = sketch.section(sketch.t('Points', 'Pontos'));
  points.push({ label: 'A', value: sketch.v(a, 1) });
  points.push({ label: 'B', value: sketch.v(b, 1) });
  const vector = sketch.section(sketch.t('The step B − A', 'O passo B − A'));
  vector.push({ label: 'Δx', value: `${sketch.n(b[0], 1)} − ${sketch.after(a[0], 1)} = ${sketch.n(step[0], 1)}` });
  if (legs >= 2) vector.push({ label: 'Δy', value: `${sketch.n(b[1], 1)} − ${sketch.after(a[1], 1)} = ${sketch.n(step[1], 1)}` });
  if (legs >= 3) {
    const squared = (x: number) => x < 0 ? `(${sketch.n(x, 1)})²` : `${sketch.n(x, 1)}²`;
    vector.push({
      label: sketch.t('length', 'comprimento'),
      value: `√(${squared(step[0])} + ${squared(step[1])}) = ${sketch.n(length, 2)}`,
      focus: !moving,
    });
  }
  if (!moving) return;

  const p = lerpPoint(a, b, state.t);
  // O trecho andado tem a cor de P: t é a fração do segmento que já ficou para trás.
  sketch.line([a, p], c.z, 4);
  sketch.dot(a, c.ink, 6);
  const [dx, dy] = V.unit(V.sub(b, a));
  const below: Vec2 = dx >= 0 ? [-dy, dx] : [dy, -dx];
  for (const mark of [0.25, 0.5, 0.75]) {
    const at = V.mix(a, b, mark);
    sketch.dot(at, state.t >= mark ? c.z : c.soft, 3.5);
    if (V.size(V.sub(b, a)) > 160) sketch.text(V.add(at, V.scale(below, 20)), sketch.n(mark), c.note, 1);
  }
  sketch.dot(p, c.z, 7);
  sketch.text(within(V.sub(p, V.scale(below, 19)), 12, 12, VIEW.width - 12, VIEW.height - 10), 'P', c.z, 1);
  const motion = sketch.section(sketch.t('P at t', 'P no instante t'));
  motion.push({ label: 't', value: sketch.n(state.t) });
  ['x', 'y'].forEach((name, i) => {
    motion.push({
      label: name,
      value: `${sketch.n(a[i], 1)} + (${sketch.n(b[i], 1)} − ${sketch.after(a[i], 1)}) × ${sketch.n(state.t)} = ${sketch.n(p[i], 1)}`,
    });
  });
  motion.push({ label: 'P', value: sketch.v(p, 1), focus: true });
}

/* Etapa 4: três eixos saindo da origem e o triângulo que explica o 30°. */
function drawAxes(sketch: Sketch, state: TiltState): void {
  const c = sketch.colors;
  const origin: Vec2 = [190, 235];
  const reach = 135;
  const axes: [string, number, number][] = [
    ['X', state.angle, c.x],
    ['Y', 180 - state.angle, c.y],
    ['Z', -90, c.z],
  ];
  sketch.line([[origin[0] - 165, origin[1]], [origin[0] + 165, origin[1]]], c.grid, 1.5, true);
  // Os três vãos entre os eixos. Quando os três medem 120°, os arcos se acendem.
  const gap = 180 - 2 * state.angle;
  const even = Math.abs(gap - 120) < 0.05;
  const gapColor = even ? c.focus : c.soft;
  for (const [from, to] of [[state.angle, 180 - state.angle], [180 - state.angle, 270], [-90, state.angle]]) {
    sketch.arc(origin, 26, from + 4, to - 4, gapColor, even ? 2.5 : 1.5);
    const middle = V.add(origin, V.scale(V.polar((from + to) / 2), from === state.angle ? 44 : 62));
    const above = from !== state.angle;
    sketch.text([middle[0], above ? Math.min(middle[1], origin[1] - 34) : middle[1]], sketch.n(to - from, 1) + '°', even ? c.glow : c.note, 1);
  }
  for (const [name, angle, color] of axes) {
    const tip = V.add(origin, V.scale(direction(angle), reach));
    sketch.arrow(origin, tip, color);
    sketch.text(V.add(origin, V.scale(V.polar(angle), reach + 18)), name, color, 1);
  }
  // O passo ao longo de X, separado no que anda para o lado e no que desce: cosseno e seno.
  if (state.angle >= 8) {
    const tip = V.add(origin, V.scale(direction(state.angle), reach));
    const foot: Vec2 = [tip[0], origin[1]];
    sketch.line([origin, foot], c.x, 1.5);
    sketch.line([foot, tip], c.x, 1.5);
    const [cosine, sine] = direction(state.angle);
    sketch.text([Math.max(origin[0] + 70, (origin[0] + tip[0]) / 2), origin[1] - 12], 'cos = ' + sketch.n(cosine), c.x, 1);
    sketch.text([tip[0] + 7, origin[1] + Math.max(12, (tip[1] - origin[1]) / 2)], sketch.t('sin', 'sen') + ' = ' + sketch.n(sine), c.x);
    sketch.arc(origin, 52, 0, state.angle, c.note);
    if (state.angle >= 20) sketch.text(V.add(origin, V.scale(V.polar(state.angle / 2), 72)), sketch.n(state.angle, 1) + '°', c.note, 1);
  }
  sketch.dot(origin, c.ink, 4);

  // Um triângulo equilátero de lado 2 cortado ao meio: o cateto menor mede 1 e o maior, √3.
  const unit = 78;
  const left: Vec2 = [432, 315];
  const right: Vec2 = [left[0] + 2 * unit, left[1]];
  const apex: Vec2 = [left[0] + unit, left[1] - Math.sqrt(3) * unit];
  const foot: Vec2 = [apex[0], left[1]];
  sketch.area([left, right, apex], undefined, c.soft, 1.5);
  sketch.area([left, foot, apex], tint(c.panel, 1), c.ink, 2);
  sketch.line([apex, foot], c.ink, 2, true);
  sketch.text([left[0] + unit / 2, left[1] + 16], '1', c.ink, 1);
  sketch.text([left[0] + unit / 2 - 26, (left[1] + apex[1]) / 2], '2', c.ink, 1);
  sketch.text([foot[0] + 8, (foot[1] + apex[1]) / 2], '√3', c.ink);
  sketch.arc(apex, 34, 90, 120, c.focus);
  sketch.text([apex[0] - 18, apex[1] + 62], '30°', c.glow, 1);
  sketch.text([left[0] + 26, left[1] - 13], '60°', c.note, 1);
  sketch.text([left[0] + unit, 96], sketch.t('sin', 'sen') + ' 30° = 1/2   cos 30° = √3/2', c.ink, 1);

  const radiansOf = radians(state.angle);
  const angle = sketch.section(sketch.t('The angle of the floor axes', 'O ângulo dos eixos do chão'));
  angle.push({ label: sketch.t('degrees', 'graus'), value: sketch.n(state.angle, 1) + '°' });
  angle.push({ label: sketch.t('radians', 'radianos'), value: `${sketch.n(state.angle, 1)} × π / 180 = ${sketch.n(radiansOf, 4)}` });
  const steps = sketch.section(sketch.t('A step of length 1', 'Um passo de comprimento 1'));
  for (const [name, degrees] of axes) {
    steps.push({ label: `${name} · ${sketch.n(degrees, 1)}°`, value: sketch.v(direction(degrees)) });
  }
  const between = 180 - 2 * state.angle;
  const gaps = sketch.section(sketch.t('Between the axes', 'Entre os eixos'));
  gaps.push({ label: 'X – Y', value: sketch.n(between, 1) + '°', focus: Math.abs(between - 120) < 0.05 });
  gaps.push({ label: 'Y – Z', value: sketch.n(90 + state.angle, 1) + '°', focus: Math.abs(between - 120) < 0.05 });
  gaps.push({ label: 'Z – X', value: sketch.n(90 + state.angle, 1) + '°', focus: Math.abs(between - 120) < 0.05 });
}

/* Etapa 5: três setas somadas, uma por eixo, e depois o centro, a escala e a origem. */
function drawIso(sketch: Sketch, state: TiltState, grid: boolean): void {
  const c = sketch.colors;
  if (grid) drawGrid(sketch);
  const origin: Vec2 = [320 + state.shift, 110];
  const center: Vec3 = [state.center, state.center, 0];
  const point: Vec3 = [state.x, state.y, state.z];
  const relative = V.sub(point, center);
  const parcels: [string, Vec3, number, boolean][] = [
    ['X', [relative[0], 0, 0], c.x, state.showX],
    ['Y', [0, relative[1], 0], c.y, state.showY],
    ['Z', [0, 0, relative[2]], c.z, state.showZ],
  ];

  // As três direções da etapa anterior, por baixo das setas.
  for (const [angle, color] of [[30, c.x], [150, c.y], [-90, c.z]]) {
    sketch.line([origin, V.add(origin, V.scale(V.polar(angle), 96))], wash(color, c.paper, 0.35), 1.5, true);
  }

  // As setas que estão à mostra, uma na ponta da outra.
  let tip = origin;
  const labels: [Vec2, Vec2, string, number][] = [];
  const steps: Vec2[] = [];
  for (const [name, world, color, shown] of parcels) {
    const step = projectIso(world);
    steps.push(step);
    if (!shown) continue;
    const next = V.add(tip, V.scale(step, state.scale));
    sketch.arrow(tip, next, color);
    if (V.size(V.sub(next, tip)) > 16) labels.push([tip, next, name, color]);
    tip = next;
  }
  const joints = [origin, ...labels.map(([, to]) => to)];
  for (const [from, to, name, color] of labels) sketch.beside(from, to, V.middle(joints), name, color);
  sketch.dot(origin, c.ink, 4);
  sketch.text([origin[0] - 14, origin[1] - 12], 'O', c.ink, 1);

  // O ponto pela peça completa. Uma seta escondida deixa um vão tracejado entre a soma e ele.
  const end = isoToScreen(point, center, state.scale, origin);
  if (V.size(V.sub(end, tip)) > 0.5) sketch.line([tip, end], c.soft, 1.5, true);

  // A planta é a vista de cima; misturar posições anda em linha reta, e girar a câmera, em curva.
  const plan = V.add(origin, V.scale([relative[0], relative[1]], state.scale));
  if (state.blend < 1) {
    const turning: Vec2[] = [];
    for (let i = 0; i <= 24; i++) turning.push(turnedView(relative, i / 24, state.scale, origin));
    sketch.line([plan, end], c.soft, 1.5);
    sketch.line(turning, c.focus, 1.5, true);
    sketch.dot(plan, c.soft, 4);
    sketch.ring(turnedView(relative, state.blend, state.scale, origin), c.focus, 6);
    const blended = V.mix(plan, end, state.blend);
    const turned = turnedView(relative, state.blend, state.scale, origin);
    sketch.dot(blended, c.ink, 5);
    // Os quatro nomes caem no meio das setas. Cada um procura o lugar livre mais perto do ponto dele.
    const taken = [...[plan, blended, turned, end, origin].map(at => around(at, 8, 8))];
    for (const shape of sketch.shapes) if (shape.kind === 'text') taken.push(textRect(shape.points[0], shape.text ?? ''));
    const arrows = labels.map(([from, to]) => [from, to]);
    const name = (at: Vec2, text: string, color: number) => {
      const spot = freeSpot(at, text, taken, [...arrows, [plan, end], turning]);
      taken.push(textRect(spot, text));
      sketch.text(spot, text, color, 1);
    };
    name(end, 'P', c.ink);
    if (V.size(V.sub(plan, end)) > 40) name(plan, sketch.t('plan', 'planta'), c.note);
    // Perto das pontas os dois caminhos se encontram, e um nome basta para o lugar: o da planta ou o P.
    if (V.size(V.sub(blended, turned)) > 18) {
      name(turned, sketch.t('turning camera', 'câmera girando'), c.glow);
      name(blended, sketch.t('blend', 'mistura'), c.ink);
    }
  }
  sketch.dot(end, c.z, 6);
  if (state.blend >= 1) sketch.text(labelBeside(end), 'P', c.ink);

  const world = sketch.section(sketch.t('World', 'Mundo'));
  world.push({ label: 'P', value: sketch.v(point, 1), focus: true });
  if (state.center !== 0) {
    world.push({ label: sketch.t('center', 'centro'), value: sketch.v(center, 1) });
    world.push({ label: 'P − C', value: sketch.v(relative, 1) });
  }
  const arrows = sketch.section(sketch.t('One arrow per axis', 'Uma seta por eixo'));
  const comma = sketch.pt ? '; ' : ', ';
  const weights = [['√3/2', '½'], ['−√3/2', '½'], ['0', '−1']].map(pair => `(${pair.join(comma)})`);
  parcels.forEach(([name], i) => {
    arrows.push({ label: `${name} · ${sketch.n(relative[i], 1)} × ${weights[i]}`, value: sketch.v(steps[i], 2) });
  });
  const total = projectIso(relative);
  const sum = sketch.section(sketch.t('The sum', 'A soma'));
  sum.push({ label: 'u', value: `${sketch.sum(steps.map(step => step[0]), 2)} = ${sketch.n(total[0], 2)}` });
  sum.push({ label: 'v', value: `${sketch.sum(steps.map(step => step[1]), 2)} = ${sketch.n(total[1], 2)}` });
  const screen = sketch.section(sketch.t('Screen', 'Tela'));
  screen.push({ label: sketch.t('origin', 'origem'), value: sketch.v(origin, 1) });
  screen.push({ label: sketch.t('scale', 'escala'), value: sketch.n(state.scale, 2) });
  screen.push({ label: sketch.t('origin + scale × (u, v)', 'origem + escala × (u, v)'), value: sketch.v(end, 1), focus: true });
  if (state.blend < 1) {
    const mixed = sketch.section(sketch.t('Half way', 'A meio caminho'));
    mixed.push({ label: sketch.t('blend of two positions', 'mistura de duas posições'), value: sketch.v(V.mix(plan, end, state.blend), 1) });
    mixed.push({ label: sketch.t('camera turned part way', 'câmera girada em parte'), value: sketch.v(turnedView(relative, state.blend, state.scale, origin), 1) });
  }
}

/* Onde o ponto cairia com a câmera a uma fração do giro entre a vista de cima e a isométrica.
   É uma prévia da parte 4, feita com as contas do app. */
function turnedView(point: Vec3, fraction: number, scale: number, origin: Vec2): Vec2 {
  const azimuth = (45 * fraction * Math.PI) / 180;
  const elevation = ((90 + (ISO_ELEVATION - 90) * fraction) * Math.PI) / 180;
  const right = [Math.cos(azimuth), -Math.sin(azimuth), 0];
  const up = [-Math.sin(azimuth) * Math.sin(elevation), -Math.cos(azimuth) * Math.sin(elevation), Math.cos(elevation)];
  const stretch = scale * (1 + (ISO_STRETCH - 1) * fraction);
  return [origin[0] + stretch * V.dot(point, right), origin[1] - stretch * V.dot(point, up)];
}

/* Etapa 6: os cantos de um quadrado, um por vez, ligados na ordem da borda. */
function drawDiamond(sketch: Sketch, state: TiltState, grid: boolean): void {
  const c = sketch.colors;
  if (grid) drawGrid(sketch);
  const origin: Vec2 = [320, 76];
  const scale = 2.3;
  const corners = square(100);
  const order = state.swap ? [0, 2, 1, 3] : [0, 1, 2, 3];
  const shown = Math.min(state.corners, 4);
  const closed = state.corners >= 5;
  const onScreen = order.map(index => isoToScreen(corners[index] ?? [0, 0, 0], [0, 0, 0], scale, origin));

  if (closed) sketch.area(onScreen, wash(c.solid, c.paper, 0.55), undefined);
  const edges = ringEdges(4).filter(([, to]) => closed || (to !== 0 && to < shown));
  for (const [from, to] of edges) {
    if (!onScreen[from] || !onScreen[to]) continue;
    sketch.line([onScreen[from], onScreen[to]], c.ink, 2.5);
    sketch.chevron(onScreen[from], onScreen[to], c.ink);
  }
  onScreen.slice(0, shown).forEach((point, i) => {
    sketch.dot(point, c.ink, 5);
    // O rótulo fica para fora do losango, com o canto no chão ao lado do número.
    const place = order[i];
    const name = place + ' · ' + sketch.v((corners[place] ?? []).slice(0, 2), 0);
    const [dx, dy, anchor] = [[0, -18, 1], [13, 0, 0], [0, 19, 1], [-13, 0, 2]][place];
    sketch.text(V.add(point, [dx, dy]), name, c.ink, anchor);
  });

  const list = sketch.section(sketch.t('Corners, in the order they are joined', 'Cantos, na ordem em que são ligados'));
  order.slice(0, shown).forEach((index, i) => {
    list.push({ label: `${index} · ${sketch.v(corners[index] ?? [], 0)}`, value: sketch.v(onScreen[i], 1), focus: i === shown - 1 });
  });
  const joined = sketch.section(sketch.t('Edges', 'Arestas'));
  for (const [from, to] of edges) joined.push({ label: `${order[from]} → ${order[to]}`, value: sketch.n(V.size(V.sub(corners[order[to]], corners[order[from]])), 1) });
  if (closed) {
    joined.push({
      label: sketch.t('outline', 'contorno'),
      value: state.swap ? sketch.t('crosses itself', 'cruza a si mesmo') : sketch.t('closed', 'fechado'),
      focus: true,
    });
  }
}

type ClipState = { depth: number; enabled: boolean };

/* Pontos do desenho por unidade de profundidade na vista de lado: de −2 a 4 o canto A cabe no quadro.
   O arrasto da etapa, em PocketView, usa o mesmo número. */
const CLIP_SCALE = 40;

/* Etapa 12: um triângulo no espaço da câmera, visto de lado e na tela. O canto A anda pela
   profundidade e atravessa o plano próximo. */
function drawClip(sketch: Sketch, state: ClipState): void {
  const c = sketch.colors;
  const near = 1;
  const focal = 110;
  const center: Vec2 = [485, 205];
  const a: Vec3 = [-0.7, -0.45, state.depth];
  const b: Vec3 = [1.1, 0.65, 3.2];
  const corner: Vec3 = [0.7, -0.75, 2.2];
  const triangle = [a, b, corner];

  // À esquerda, a vista de lado: a profundidade corre para a direita.
  const side = (p: Vec3): Vec2 => [118 + p[2] * CLIP_SCALE, 205 - p[1] * 95];
  sketch.area([[14, 40], [306, 40], [306, 366], [14, 366]], c.panel, c.grid, 1);
  sketch.area([[15, 72], [side([0, 0, near])[0], 72], [side([0, 0, near])[0], 340], [15, 340]], wash(c.bad, c.panel, 0.08), undefined);
  sketch.text([24, 56], sketch.t('From the side', 'De lado'), c.note);
  sketch.line([[side([0, 0, -2.2])[0], 205], [side([0, 0, 4.2])[0], 205]], c.grid, 1, true);
  sketch.line([[side([0, 0, near])[0], 70], [side([0, 0, near])[0], 340]], c.bad, 2);
  sketch.text([side([0, 0, near])[0], 353], 'near = 1', c.bad, 1);
  sketch.dot(side([0, 0, 0]), c.ink, 5);
  sketch.text([side([0, 0, 0])[0], 187], sketch.t('eye', 'olho'), c.ink, 1);
  sketch.area(triangle.map(side), undefined, c.soft, 1.5);

  const kept = state.enabled ? clipPolygon(triangle, near) : triangle;
  const edge = state.enabled ? clipSegment(a, b, near) : [a, b];
  if (kept.length >= 3) sketch.area(kept.map(side), wash(c.good, c.panel, 0.35), c.good, 2);
  if (edge) sketch.line(edge.map(side), c.x, 4);
  for (const [name, p] of [['A', a], ['B', b], ['C', corner]] as [string, Vec3][]) {
    sketch.dot(side(p), p[2] >= near ? c.ink : c.bad, 5);
    sketch.text(V.add(side(p), V.scale(V.unit(V.sub(side(p), V.middle(triangle.map(side)))), 16)), name, c.ink, 1);
  }
  // Os cantos que o recorte criou, sobre o plano.
  const created = kept.filter(p => !triangle.some(q => V.size(V.sub(p, q)) < 1e-9));
  for (const p of created) sketch.ring(side(p), c.focus, 5);

  // À direita, a tela: só o que sobrou do recorte é dividido pela profundidade.
  sketch.area([[330, 40], [626, 40], [626, 366], [330, 366]], c.panel, c.grid, 1);
  sketch.text([340, 56], sketch.t('On screen', 'Na tela'), c.note);
  const project = (p: Vec3): Vec2 => projectPerspective(p, focal, center);
  const inside = (p: Vec2) => p.every(Number.isFinite) && Math.abs(p[0] - center[0]) < 600 && Math.abs(p[1] - center[1]) < 600;
  const drawn = kept.map(project);
  if (drawn.length >= 3 && drawn.every(inside)) {
    // Sem recorte o desenho cresce até sair da tela: ele para na moldura, como num monitor.
    const seen = insideFrame(drawn, 331, 68, 625, 365);
    // Vermelho é o erro de dividir um canto que está atrás do plano, e não o recorte desligado.
    const color = kept.every(p => p[2] >= near - 1e-9) ? c.good : c.bad;
    if (seen.length >= 3) sketch.area(seen, wash(color, c.panel, 0.35), color, 2);
  }
  if (edge) {
    const ends = edge.map(project);
    const seen = ends.every(inside) ? insideFrame(ends, 331, 68, 625, 365) : [];
    if (seen.length >= 2) sketch.line(seen.slice(0, 2), c.x, 4);
  }
  const onScreen = (p: Vec2) => inside(p) && p[0] > 338 && p[0] < 618 && p[1] > 76 && p[1] < 358;
  if (drawn.length >= 3) {
    const heart = V.middle(drawn);
    const named: Rect[] = [];
    kept.forEach((p, i) => {
      if (!onScreen(drawn[i])) return;
      const name = ['A', 'B', 'C'][triangle.findIndex(q => V.size(V.sub(p, q)) < 1e-9)];
      if (!name) {
        sketch.ring(drawn[i], c.focus, 5);
        return;
      }
      // Dois cantos podem cair quase no mesmo lugar: o segundo nome vai para outro lado do ponto.
      const away = screenAngle(heart, drawn[i]);
      const spots = [0, 90, -90, 180].map(turn => V.add(drawn[i], V.scale(V.polar(away + turn), 16)));
      const at = spots.find(spot => named.every(rect => sharedArea(rect, textRect(spot, name)) === 0)) ?? spots[0];
      sketch.text(at, name, c.ink, 1);
      named.push(textRect(at, name));
    });
  }

  const points = sketch.section(sketch.t('Camera space: (x, y, depth)', 'Espaço da câmera: (x, y, profundidade)'));
  points.push({ label: 'A', value: sketch.v(a, 2), focus: true });
  points.push({ label: 'B', value: sketch.v(b, 2) });
  points.push({ label: 'C', value: sketch.v(corner, 2) });
  const cut = sketch.section(sketch.t('The edge A → B', 'A aresta A → B'));
  if (state.enabled && a[2] < near) {
    const t = (near - a[2]) / (b[2] - a[2]);
    cut.push({ label: 't', value: `(${sketch.n(near)} − ${sketch.after(a[2], 2)}) / (${sketch.n(b[2], 2)} − ${sketch.after(a[2], 2)}) = ${sketch.n(t)}` });
  }
  // Sem recorte a aresta vai inteira para a divisão, com o que estiver atrás do plano.
  cut.push({ label: state.enabled ? sketch.t('visible part', 'parte visível') : sketch.t('whole, with no clipping', 'inteira, sem recorte'), value: edge ? edge.map(p => sketch.v(p, 2)).join(' → ') : sketch.t('none', 'nenhuma'), focus: true });
  const face = sketch.section(sketch.t('The face', 'A face'));
  face.push({ label: sketch.t('corners', 'cantos'), value: `3 → ${kept.length}` });
  face.push({
    label: sketch.t('on screen', 'na tela'),
    value: drawn.every(inside) && kept.every(p => p[2] > 0) ? drawn.map(p => sketch.v(p, 0)).join(' ') : sketch.t('invalid: a corner behind the eye was divided', 'inválido: um canto atrás do olho foi dividido'),
  });
}

/* Um rótulo ao lado de um ponto, sem sair do desenho. */
function labelBeside(point: Vec2): Vec2 {
  return [Math.min(point[0] + 10, VIEW.width - 24), Math.max(point[1] - 13, 14)];
}

/* O rótulo de uma ponta do segmento, do lado oposto à outra ponta: fora do caminho da linha. */
function labelAway(point: Vec2, other: Vec2): Vec2 {
  const away = V.unit(V.sub(point, other));
  const side = V.size(away) === 0 ? [0, -1] : away;
  return [
    Math.min(Math.max(point[0] + side[0] * 17, 12), VIEW.width - 12),
    Math.min(Math.max(point[1] + side[1] * 17, 12), VIEW.height - 10),
  ];
}
