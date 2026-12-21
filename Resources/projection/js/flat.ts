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
    sketch.text([VIEW.width - 8, 14], String(VIEW.width), c.soft, 2);
    sketch.text([8, VIEW.height - 12], String(VIEW.height), c.soft);
  }
  if (state.a.length !== 2) return;

  const p = state.a;
  const onPanel = toPanel(p, VIEW, panel);
  const back = toDrawing(onPanel, VIEW, panel);
  if (grid) {
    sketch.line([[0, p[1]], p], c.y, 1.5, true);
    sketch.line([[p[0], 0], p], c.x, 1.5, true);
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
    sketch.arrow(a, corner, c.x);
    sketch.text([(a[0] + corner[0]) / 2, a[1] - 12], 'Δx = ' + sketch.n(step[0], 1), c.x, 1);
    if (legs >= 2) {
      const end: Vec2 = [corner[0], corner[1] + (step[1] ?? 0)];
      sketch.arrow(corner, end, c.y);
      sketch.text([corner[0] + 10, (corner[1] + end[1]) / 2], 'Δy = ' + sketch.n(step[1], 1), c.y);
    }
  }
  if (legs >= 3) sketch.line([a, b], c.ink, moving ? 2 : 3);
  sketch.dot(a, c.ink, 6);
  sketch.text(labelAway(a, b), 'A', c.ink, 1);
  sketch.dot(b, c.ink, 6);
  sketch.text(labelAway(b, a), 'B', c.ink, 1);

  const points = sketch.section(sketch.t('Points', 'Pontos'));
  points.push({ label: 'A', value: sketch.v(a, 1) });
  points.push({ label: 'B', value: sketch.v(b, 1) });
  const vector = sketch.section(sketch.t('The step B − A', 'O passo B − A'));
  vector.push({ label: 'Δx', value: `${sketch.n(b[0], 1)} − ${sketch.n(a[0], 1)} = ${sketch.n(step[0], 1)}` });
  if (legs >= 2) vector.push({ label: 'Δy', value: `${sketch.n(b[1], 1)} − ${sketch.n(a[1], 1)} = ${sketch.n(step[1], 1)}` });
  if (legs >= 3) {
    const squared = (x: number) => x < 0 ? `(${sketch.n(x, 1)})²` : `${sketch.n(x, 1)}²`;
    vector.push({
      label: sketch.t('length', 'comprimento'),
      value: `√(${squared(step[0])} + ${squared(step[1])}) = ${sketch.n(length, 2)}`,
      focus: !moving,
    });
  }
  if (!moving) return;

  for (const mark of [0.25, 0.5, 0.75]) sketch.dot(V.mix(a, b, mark), c.soft, 2.5);
  const p = lerpPoint(a, b, state.t);
  sketch.dot(p, c.z, 7);
  sketch.text(labelBeside(p), 'P', c.z);
  const motion = sketch.section(sketch.t('P at t', 'P no instante t'));
  motion.push({ label: 't', value: sketch.n(state.t) });
  ['x', 'y'].forEach((name, i) => {
    motion.push({
      label: name,
      value: `${sketch.n(a[i], 1)} + (${sketch.n(b[i], 1)} − ${sketch.n(a[i], 1)}) × ${sketch.n(state.t)} = ${sketch.n(p[i], 1)}`,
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
  sketch.arc(origin, 46, 0, state.angle, c.soft);
  // Com o ângulo pequeno o rótulo cairia em cima do eixo X: desce para baixo dele.
  const beside = V.add(origin, V.scale(V.polar(state.angle / 2), 62));
  sketch.text([beside[0], Math.max(beside[1], origin[1] + 14)], sketch.n(state.angle, 1) + '°', c.soft, 1);
  for (const [name, angle, color] of axes) {
    const tip = V.add(origin, V.scale(direction(angle), reach));
    sketch.arrow(origin, tip, color);
    sketch.text(V.add(origin, V.scale(V.polar(angle), reach + 18)), name, color, 1);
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
  sketch.text([apex[0] - 15, apex[1] + 44], '30°', c.focus, 1);
  sketch.text([left[0] + 24, left[1] - 12], '60°', c.soft, 1);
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

  // As setas que estão à mostra, uma na ponta da outra.
  let tip = origin;
  const steps: Vec2[] = [];
  for (const [name, world, color, shown] of parcels) {
    const step = projectIso(world);
    steps.push(step);
    if (!shown) continue;
    const next = V.add(tip, V.scale(step, state.scale));
    sketch.arrow(tip, next, color);
    if (V.size(V.sub(next, tip)) > 16) sketch.text(V.add(V.mix(tip, next, 0.5), [8, -10]), name, color);
    tip = next;
  }
  sketch.dot(origin, c.ink, 4);
  sketch.text([origin[0] + 8, origin[1] - 12], 'O', c.ink);

  // O ponto pela peça completa. Uma seta escondida deixa um vão tracejado entre a soma e ele.
  const end = isoToScreen(point, center, state.scale, origin);
  if (V.size(V.sub(end, tip)) > 0.5) sketch.line([tip, end], c.soft, 1.5, true);

  if (state.blend < 1) {
    // A planta é a vista de cima; misturar posições anda em linha reta, e girar a câmera, em curva.
    const plan = V.add(origin, V.scale([relative[0], relative[1]], state.scale));
    const turning: Vec2[] = [];
    for (let i = 0; i <= 24; i++) turning.push(turnedView(relative, i / 24, state.scale, origin));
    sketch.line([plan, end], c.soft, 1.5);
    sketch.line(turning, c.focus, 1.5, true);
    sketch.dot(plan, c.soft, 4);
    sketch.ring(turnedView(relative, state.blend, state.scale, origin), c.focus, 6);
    sketch.dot(V.mix(plan, end, state.blend), c.ink, 5);
  }
  sketch.dot(end, c.z, 6);
  sketch.text(labelBeside(end), 'P', c.ink);

  const world = sketch.section(sketch.t('World', 'Mundo'));
  world.push({ label: 'P', value: sketch.v(point, 1), focus: true });
  if (state.center !== 0) {
    world.push({ label: sketch.t('center', 'centro'), value: sketch.v(center, 1) });
    world.push({ label: 'P − C', value: sketch.v(relative, 1) });
  }
  const arrows = sketch.section(sketch.t('One arrow per axis', 'Uma seta por eixo'));
  const weights = ['(√3/2, ½)', '(−√3/2, ½)', '(0, −1)'];
  parcels.forEach(([name], i) => {
    arrows.push({ label: `${name} · ${sketch.n(relative[i], 1)} × ${weights[i]}`, value: sketch.v(steps[i], 2) });
  });
  const total = projectIso(relative);
  const sum = sketch.section(sketch.t('The sum', 'A soma'));
  sum.push({ label: 'u', value: `${sketch.n(steps[0][0], 2)} + ${sketch.n(steps[1][0], 2)} + ${sketch.n(steps[2][0], 2)} = ${sketch.n(total[0], 2)}` });
  sum.push({ label: 'v', value: `${sketch.n(steps[0][1], 2)} + ${sketch.n(steps[1][1], 2)} + ${sketch.n(steps[2][1], 2)} = ${sketch.n(total[1], 2)}` });
  const screen = sketch.section(sketch.t('Screen', 'Tela'));
  screen.push({ label: sketch.t('origin', 'origem'), value: sketch.v(origin, 1) });
  screen.push({ label: sketch.t('scale', 'escala'), value: sketch.n(state.scale, 2) });
  screen.push({ label: sketch.t('origin + scale × (u, v)', 'origem + escala × (u, v)'), value: sketch.v(end, 1), focus: true });
  if (state.blend < 1) {
    const mixed = sketch.section(sketch.t('Half way', 'A meio caminho'));
    mixed.push({ label: sketch.t('blend of two positions', 'mistura de duas posições'), value: sketch.v(V.mix(V.add(origin, V.scale([relative[0], relative[1]], state.scale)), end, state.blend), 1) });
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
  const origin: Vec2 = [320, 70];
  const scale = 1.55;
  const corners = square(100);
  const order = state.swap ? [0, 2, 1, 3] : [0, 1, 2, 3];
  const shown = Math.min(state.corners, 4);
  const closed = state.corners >= 5;
  const onScreen = order.map(index => isoToScreen(corners[index] ?? [0, 0, 0], [0, 0, 0], scale, origin));

  if (closed) sketch.area(onScreen, tint(c.solid, 1), undefined);
  const edges = ringEdges(4).filter(([, to]) => closed || (to !== 0 && to < shown));
  for (const [from, to] of edges) {
    if (onScreen[from] && onScreen[to]) sketch.line([onScreen[from], onScreen[to]], c.ink, 2.5);
  }
  onScreen.slice(0, shown).forEach((point, i) => {
    sketch.dot(point, c.ink, 5);
    sketch.text(labelBeside(point), String(order[i]), c.ink);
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
  const side = (p: Vec3): Vec2 => [100 + p[2] * 55, 205 - p[1] * 95];
  sketch.area([[14, 40], [306, 40], [306, 366], [14, 366]], c.panel, c.grid, 1);
  sketch.text([24, 58], sketch.t('From the side', 'De lado'), c.soft);
  sketch.line([[side([0, 0, -1.5])[0], 205], [side([0, 0, 3.7])[0], 205]], c.grid, 1, true);
  sketch.line([[side([0, 0, near])[0], 70], [side([0, 0, near])[0], 350]], c.bad, 2);
  sketch.text([side([0, 0, near])[0], 360], sketch.t('near = 1', 'próximo = 1'), c.bad, 1);
  sketch.dot(side([0, 0, 0]), c.ink, 5);
  sketch.text([side([0, 0, 0])[0], 228], sketch.t('eye', 'olho'), c.ink, 1);
  sketch.area(triangle.map(side), undefined, c.soft, 1.5);

  const kept = state.enabled ? clipPolygon(triangle, near) : triangle;
  const edge = state.enabled ? clipSegment(a, b, near) : [a, b];
  if (kept.length >= 3) sketch.area(kept.map(side), tint(c.good, 1), c.good, 2);
  if (edge) sketch.line(edge.map(side), c.x, 4);
  for (const [name, p] of [['A', a], ['B', b], ['C', corner]] as [string, Vec3][]) {
    sketch.dot(side(p), p[2] >= near ? c.ink : c.bad, 5);
    sketch.text(V.add(side(p), [8, -10]), name, c.ink);
  }

  // À direita, a tela: só o que sobrou do recorte é dividido pela profundidade.
  sketch.area([[330, 40], [626, 40], [626, 366], [330, 366]], c.panel, c.grid, 1);
  sketch.text([340, 58], sketch.t('On screen', 'Na tela'), c.soft);
  const project = (p: Vec3): Vec2 => projectPerspective(p, focal, center);
  const inside = (p: Vec2) => p.every(Number.isFinite) && Math.abs(p[0] - center[0]) < 600 && Math.abs(p[1] - center[1]) < 600;
  const drawn = kept.map(project);
  if (drawn.length >= 3 && drawn.every(inside)) {
    sketch.area(drawn, tint(state.enabled ? c.good : c.bad, 1), state.enabled ? c.good : c.bad, 2);
  }
  if (edge) {
    const ends = edge.map(project);
    if (ends.every(inside)) sketch.line(ends, c.x, 4);
  }

  const points = sketch.section(sketch.t('Camera space: (x, y, depth)', 'Espaço da câmera: (x, y, profundidade)'));
  points.push({ label: 'A', value: sketch.v(a, 2), focus: true });
  points.push({ label: 'B', value: sketch.v(b, 2) });
  points.push({ label: 'C', value: sketch.v(corner, 2) });
  const cut = sketch.section(sketch.t('The edge A → B', 'A aresta A → B'));
  if (a[2] < near) {
    const t = (near - a[2]) / (b[2] - a[2]);
    cut.push({ label: 't', value: `(${sketch.n(near)} − ${sketch.n(a[2], 2)}) / (${sketch.n(b[2], 2)} − ${sketch.n(a[2], 2)}) = ${sketch.n(t)}` });
  }
  cut.push({ label: sketch.t('visible part', 'parte visível'), value: edge ? edge.map(p => sketch.v(p, 2)).join(' → ') : sketch.t('none', 'nenhuma'), focus: true });
  const face = sketch.section(sketch.t('The face', 'A face'));
  face.push({ label: sketch.t('corners', 'cantos'), value: `3 → ${kept.length}` });
  face.push({
    label: sketch.t('on screen', 'na tela'),
    value: drawn.every(inside) ? drawn.map(p => sketch.v(p, 0)).join(' ') : sketch.t('invalid: a corner behind the eye was divided', 'inválido: um canto atrás do olho foi dividido'),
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
