/* The reference pieces of the projection engine. Each snippet between two "Checkpoint N" markers is
   the solution of a checkpoint, and the app shows only that snippet. The comments inside the
   snippets come in en/pt pairs: the app keeps only the one in the learner's language. */

/* ---------- Checkpoint 1 ---------- */

// en: How many panel units one drawing unit takes. The smaller ratio wins, so the
// en: whole drawing fits, and the other direction is left with a margin.
// pt: Quantas unidades do painel uma unidade do desenho ocupa. A menor razão
// pt: vence, para o desenho caber inteiro, e a outra direção fica com margem.
function fitScale(view: Size, panel: Size): number {
  return Math.min(panel.width / view.width, panel.height / view.height);
}

function toPanel(p: Vec2, view: Size, panel: Size): Vec2 {
  const scale = fitScale(view, panel);
  const left = (panel.width - view.width * scale) / 2;
  const top = (panel.height - view.height * scale) / 2;
  return [left + p[0] * scale, top + p[1] * scale];
}

// en: The same steps undone in reverse order: remove the margin, then divide by
// en: the scale.
// pt: Os mesmos passos desfeitos na ordem inversa: tire a margem, depois divida
// pt: pela escala.
function toDrawing(q: Vec2, view: Size, panel: Size): Vec2 {
  const scale = fitScale(view, panel);
  const left = (panel.width - view.width * scale) / 2;
  const top = (panel.height - view.height * scale) / 2;
  return [(q[0] - left) / scale, (q[1] - top) / scale];
}

/* ---------- Checkpoint 2 ---------- */

// en: Component by component, for lists of any size: from part 2 on, points have
// en: three numbers.
// pt: Componente a componente, para listas de qualquer tamanho: da parte 2 em
// pt: diante os pontos têm três números.
function subtract(b: number[], a: number[]): number[] {
  return b.map((value, i) => value - a[i]);
}

function lengthOf(v: number[]): number {
  let sum = 0;
  for (const value of v) sum += value * value;
  return Math.sqrt(sum);
}

/* ---------- Checkpoint 3 ---------- */

function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

function lerpPoint(p: number[], q: number[], t: number): number[] {
  return p.map((value, i) => lerp(value, q[i], t));
}

/* ---------- Checkpoint 4 ---------- */

function radians(degrees: number): number {
  return (degrees * Math.PI) / 180;
}

// en: A step of length 1 at that angle. The screen grows downward, so a positive
// en: angle goes down.
// pt: Um passo de comprimento 1 naquele ângulo. A tela cresce para baixo, então
// pt: um ângulo positivo desce.
function direction(degrees: number): Vec2 {
  const angle = radians(degrees);
  return [Math.cos(angle), Math.sin(angle)];
}

/* ---------- Checkpoint 5 ---------- */

// en: Three arrows added: x along (√3/2, ½), y along (−√3/2, ½) and z along (0,
// en: −1).
// pt: Três setas somadas: x ao longo de (√3/2, ½), y ao longo de (−√3/2, ½) e z
// pt: ao longo de (0, −1).
function projectIso(point: Vec3): Vec2 {
  const [x, y, z] = point;
  return [((x - y) * Math.sqrt(3)) / 2, (x + y) / 2 - z];
}

// en: Move the scene center to the origin, project, scale, then move to its place
// en: on screen.
// pt: Leve o centro da cena para a origem, projete, amplie e só então leve ao
// pt: lugar na tela.
function isoToScreen(point: Vec3, center: Vec3, scale: number, origin: Vec2): Vec2 {
  const [u, v] = projectIso(subtract(point, center));
  return [origin[0] + scale * u, origin[1] + scale * v];
}

/* ---------- Checkpoint 6 ---------- */

// en: Around the border: each corner is a neighbor of the next one.
// pt: Em volta da borda: cada canto é vizinho do seguinte.
function square(side: number): Vec3[] {
  return [
    [0, 0, 0],
    [side, 0, 0],
    [side, side, 0],
    [0, side, 0],
  ];
}

// en: The remainder brings the last corner back to the first and closes the
// en: outline.
// pt: O resto da divisão leva o último canto de volta ao primeiro e fecha o
// pt: contorno.
function ringEdges(count: number): number[][] {
  const edges: number[][] = [];
  for (let i = 0; i < count; i++) edges.push([i, (i + 1) % count]);
  return edges;
}

/* ---------- Checkpoint 7 ---------- */

function box(width: number, depth: number, height: number): Box {
  const base = square(1).map(([x, y]) => [x * width, y * depth, 0]);
  const top = base.map(([x, y]) => [x, y, height]);

  // en: Seen from outside, every face lists its corners in the same turning
  // en: direction. The bottom is seen from below, so it runs backward.
  // pt: Vista de fora, toda face lista os cantos no mesmo sentido de giro. A base
  // pt: é vista por baixo, por isso anda ao contrário.
  const faces = [
    [0, 3, 2, 1],
    [4, 5, 6, 7],
  ];
  for (const [i, j] of ringEdges(4)) faces.push([i, j, j + 4, i + 4]);
  return { vertices: base.concat(top), faces };
}

/* ---------- Checkpoint 8 ---------- */

function dot(a: Vec3, b: Vec3): number {
  return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

function cross(a: Vec3, b: Vec3): Vec3 {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}

// en: Two edges leaving the first corner. Their cross product is perpendicular to
// en: the face, and the order of the corners decides which side it points to.
// pt: Duas arestas saindo do primeiro canto. O produto vetorial delas é
// pt: perpendicular à face, e a ordem dos cantos decide para que lado ele aponta.
function faceNormal(a: Vec3, b: Vec3, c: Vec3): Vec3 {
  return cross(subtract(b, a), subtract(c, a));
}

// en: A face seen edge-on gives zero and is not drawn. The tolerance absorbs
// en: rounding error.
// pt: Uma face vista de perfil dá zero e não é desenhada. A tolerância absorve o
// pt: erro de arredondamento.
function isFacing(normal: Vec3, toEye: Vec3): boolean {
  return dot(normal, toEye) > 1e-9;
}

// en: Farthest first. A tie keeps the original order, so the result never depends
// en: on the sort.
// pt: O mais distante primeiro. O empate mantém a ordem original, para o
// pt: resultado nunca depender do algoritmo de ordenação.
function paintOrder(depths: number[]): number[] {
  return depths.map((_, index) => index).sort((i, j) => depths[j] - depths[i] || i - j);
}

/* ---------- Checkpoint 9 ---------- */

// en: A vector with no direction stays as it is: dividing by zero would give NaN.
// pt: Um vetor sem direção fica como está: dividir por zero daria NaN.
function normalize(v: Vec3): Vec3 {
  const size = lengthOf(v);
  return size === 0 ? v.slice() : v.map(value => value / size);
}

// en: With both vectors at length 1 the dot product is the cosine of the angle
// en: between them. A face turned away would give a negative value: it gets only
// en: the ambient share.
// pt: Com os dois vetores de comprimento 1, o produto escalar é o cosseno do
// pt: ângulo entre eles. Uma face virada para o outro lado daria um valor
// pt: negativo: ela fica só com a parcela ambiente.
function shade(normal: Vec3, toLight: Vec3, ambient: number): number {
  const cosine = dot(normalize(normal), normalize(toLight));
  return ambient + (1 - ambient) * Math.max(0, cosine);
}

/* ---------- Checkpoint 10 ---------- */

// en: Azimuth turns around Z starting from the Y axis; elevation rises from the
// en: floor. The vectors come straight from sines and cosines, so looking
// en: straight down is not a special case.
// pt: O azimute gira em torno de Z a partir do eixo Y; a elevação sobe a partir
// pt: do chão. Os vetores saem direto de senos e cossenos, então olhar de cima
// pt: não é um caso especial.
function cameraBasis(azimuth: number, elevation: number): CameraBasis {
  const [cosA, sinA] = direction(azimuth);
  const [cosE, sinE] = direction(elevation);
  return {
    right: [cosA, -sinA, 0],
    up: [-sinA * sinE, -cosA * sinE, cosE],
    forward: [-sinA * cosE, -cosA * cosE, -sinE],
  };
}

// en: How far the point is from the eye along each of the camera's three
// en: directions.
// pt: Quanto o ponto está afastado do olho em cada uma das três direções da
// pt: câmera.
function toCamera(point: Vec3, eye: Vec3, basis: CameraBasis): Vec3 {
  const relative = subtract(point, eye);
  return [dot(relative, basis.right), dot(relative, basis.up), dot(relative, basis.forward)];
}

// en: Latitude gives the height and the radius of the parallel; longitude turns
// en: around it.
// pt: A latitude dá a altura e o raio do paralelo; a longitude gira em volta
// pt: dele.
function sphere(longitude: number, latitude: number): Vec3 {
  const ring = Math.cos(latitude);
  return [ring * Math.cos(longitude), ring * Math.sin(longitude), Math.sin(latitude)];
}

/* ---------- Checkpoint 11 ---------- */

// en: The distance from the eye to the image plane, in screen units.
// pt: A distância do olho ao plano de imagem, em unidades de tela.
function focalLength(viewportHeight: number, fovY: number): number {
  return viewportHeight / 2 / Math.tan(fovY / 2);
}

// en: Camera Y points up and screen V points down: hence the minus sign.
// pt: O Y da câmera aponta para cima e o V da tela para baixo: daí o sinal de
// pt: menos.
function projectOrtho(p: Vec3, scale: number, center: Vec2): Vec2 {
  return [center[0] + scale * p[0], center[1] - scale * p[1]];
}

function projectPerspective(p: Vec3, focal: number, center: Vec2): Vec2 {
  const depth = p[2];
  return [center[0] + (focal * p[0]) / depth, center[1] - (focal * p[1]) / depth];
}

/* ---------- Checkpoint 12 ---------- */

// en: Where the segment from a to b meets the plane depth = near.
// pt: Onde o segmento de a até b encontra o plano profundidade = near.
function crossing(a: Vec3, b: Vec3, near: number): Vec3 {
  const t = (near - a[2]) / (b[2] - a[2]);
  return [lerp(a[0], b[0], t), lerp(a[1], b[1], t), near];
}

function clipSegment(a: Vec3, b: Vec3, near: number): Vec3[] | null {
  const aInside = a[2] >= near;
  const bInside = b[2] >= near;
  if (!aInside && !bInside) return null;
  if (aInside && bInside) return [a, b];
  return aInside ? [a, crossing(a, b, near)] : [crossing(a, b, near), b];
}

// en: Walk the border edge by edge. A corner in front stays; an edge that crosses
// en: the plane leaves a new corner on it.
// pt: Percorra a borda aresta por aresta. Um canto à frente fica; uma aresta que
// pt: atravessa o plano deixa um canto novo sobre ele.
function clipPolygon(points: Vec3[], near: number): Vec3[] {
  const kept: Vec3[] = [];
  for (const [i, j] of ringEdges(points.length)) {
    const a = points[i];
    const b = points[j];
    if (a[2] >= near) kept.push(a);
    if (a[2] >= near !== b[2] >= near) kept.push(crossing(a, b, near));
  }
  return kept;
}

/* ---------- Checkpoint 13 ---------- */

function pathLength(route: Vec3[]): number {
  let total = 0;
  for (let i = 1; i < route.length; i++) total += lengthOf(subtract(route[i], route[i - 1]));
  return total;
}

// en: Spend the distance stretch by stretch. What is left inside a stretch
// en: becomes its t.
// pt: Gaste a distância trecho a trecho. O que sobra dentro de um trecho vira o t
// pt: dele.
function pointAt(route: Vec3[], distance: number): Vec3 {
  let left = Math.max(0, distance);
  for (let i = 1; i < route.length; i++) {
    const stretch = lengthOf(subtract(route[i], route[i - 1]));
    if (left <= stretch && stretch > 0) return lerpPoint(route[i - 1], route[i], left / stretch);
    left -= stretch;
  }
  return route[route.length - 1].slice();
}

// en: The trip depends only on the clock: out and back, forever. Asking for the
// en: same second always gives the same answer, whatever the camera is doing.
// pt: A viagem depende só do relógio: ida e volta, para sempre. Perguntar pelo
// pt: mesmo segundo dá sempre a mesma resposta, não importa o que a câmera esteja
// pt: fazendo.
function signal(route: Vec3[], speed: number, seconds: number): Signal {
  const total = pathLength(route);
  if (total === 0) return { position: route[0].slice(), lit: 0 };
  const travelled = (Math.max(0, seconds) * speed) % (2 * total);
  const returning = travelled >= total;
  return { position: pointAt(route, returning ? 2 * total - travelled : travelled), lit: returning ? 1 : 0 };
}
