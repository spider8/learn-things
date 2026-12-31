/* From map to globe: the experiment that step 10 opens. Four stages, each reusing the board's
   pieces: the unit direction (sphere), the dot product (dot), the camera basis (cameraBasis) and
   interpolation (lerpPoint).

   Geographic coordinates (Greenwich, east, north) are right-handed, and the board drawn in the
   course is left-handed. The bridge is swapping the first two components: with that, the learner's
   same cameraBasis(λ₀, φ₀) gives the right, up and forward of the globe view. */

type GlobeState = {
  /* 1 the rectangle and the sphere, 2 the sphere on screen, 3 the back side, 4 from map to globe. */
  stage: number;
  /* The center of the view, in degrees: λ₀ and φ₀. */
  longitude: number; latitude: number;
  zoom: number;
  hide: boolean; parallels: boolean; meridians: boolean; cloud: boolean; profile: boolean;
  t: number;
  /* The chosen place: 0 is A, 1 is B and 2 is the free point P, which lives in `place` (degrees). */
  site: number;
  place: Vec2;
};

type Sample = { longitude: number; latitude: number; p: Vec3 };
type Site = Sample & { name: string; color: number; index: number };

type GlobeView = { right: Vec3; up: Vec3; toEye: Vec3; center: Vec2; radius: number };

function sample(longitude: number, latitude: number): Sample {
  const lambda = radians(longitude);
  const phi = radians(latitude);
  return { longitude: lambda, latitude: phi, p: sphere(lambda, phi) };
}

/* The points that do not change from one frame to the next: their sines and cosines are computed
   only once, and each frame pays only for the dot products with the view basis. */
let fixedSamples: { parallels: Sample[][]; meridians: Sample[][]; patch: Sample[]; cloud: Sample[] } | undefined;

function samples() {
  if (fixedSamples) return fixedSamples;
  const parallels: Sample[][] = [];
  for (let latitude = -60; latitude <= 60; latitude += 30) {
    const ring: Sample[] = [];
    for (let longitude = -180; longitude <= 180; longitude += 6) ring.push(sample(longitude, latitude));
    parallels.push(ring);
  }
  const meridians: Sample[][] = [];
  for (let longitude = -180; longitude < 180; longitude += 30) {
    const arc: Sample[] = [];
    for (let latitude = -90; latitude <= 90; latitude += 6) arc.push(sample(longitude, latitude));
    meridians.push(arc);
  }
  const patch: Sample[] = [];
  for (let longitude = 66; longitude <= 114; longitude += 6) {
    for (let latitude = 6; latitude <= 54; latitude += 6) patch.push(sample(longitude, latitude));
  }
  const cloud: Sample[] = [];
  for (let latitude = -75; latitude <= 75; latitude += 15) {
    for (let longitude = -180; longitude < 180; longitude += 15) cloud.push(sample(longitude, latitude));
  }
  fixedSamples = { parallels, meridians, patch, cloud };
  return fixedSamples;
}

/* The view basis in geographic components: the learner's camera basis with the first two components
   swapped. */
function globeView(longitude: number, latitude: number, center: Vec2, radius: number): GlobeView {
  const swap = (v: Vec3): Vec3 => [v[1], v[0], v[2]];
  const basis = cameraBasis(longitude, latitude);
  return { right: swap(basis.right), up: swap(basis.up), toEye: V.scale(swap(basis.forward), -1), center, radius };
}

function onGlobe(view: GlobeView, p: Vec3): Vec2 {
  return [view.center[0] + view.radius * dot(p, view.right), view.center[1] - view.radius * dot(p, view.up)];
}

function onMap(center: Vec2, scale: number, place: Sample): Vec2 {
  return [center[0] + scale * place.longitude, center[1] - scale * place.latitude];
}

/* The cosine between the place and the observer, cleaned up: never outside −1 to 1, and a floating
   point residue around zero becomes zero, so that a place on the edge does not flicker. */
function horizon(cosc: number): number {
  return settled(Math.max(-1, Math.min(1, cosc)));
}

/* Where a point is at instant t of the passage from the map (t = 0) to the globe (t = 1), or null
   when it no longer shows. In front, a direct interpolation. Behind there are two rules: the one
   with a single deadline, which vanishes with the hidden hemisphere right at the start, and the one
   with a deadline per point, in which each one walks to the edge of the globe and vanishes at its
   own, 1 + cosc: those near the horizon last, the antipode before all. */
function transition(flat: Vec2, globe: Vec2, cosc: number, center: Vec2, radius: number, t: number, rim: boolean): Vec2 | null {
  if (t <= 0) return flat;
  const c = horizon(cosc);
  if (c >= 0) return lerpPoint(flat, globe, Math.min(t, 1));
  if (!rim) return t < 0.01 ? flat : null;
  const deadline = 1 + c;
  if (t >= deadline) return null;
  return lerpPoint(flat, rimPoint(flat, center, radius), t / deadline);
}

function rimPoint(flat: Vec2, center: Vec2, radius: number): Vec2 {
  const away = V.sub(flat, center);
  const size = V.size(away);
  return V.add(center, V.scale(size < 1e-9 ? [1, 0] : V.scale(away, 1 / size), radius));
}

function sitesOf(sketch: Sketch, state: GlobeState): Site[] {
  const c = sketch.colors;
  return [
    { ...sample(30, 0), name: 'A', color: c.x, index: 0 },
    { ...sample(150, 0), name: 'B', color: c.z, index: 1 },
    { ...sample(state.place[0], state.place[1]), name: 'P', color: c.y, index: 2 },
  ];
}

function drawGlobe(sketch: Sketch, state: GlobeState): void {
  const sites = sitesOf(sketch, state);
  const chosen = sites[state.site] ?? sites[0];
  if (state.stage <= 1) drawGlobeMap(sketch, sites, chosen);
  else if (state.stage <= 3) drawGlobeView(sketch, state, sites, chosen);
  else drawGlobeMorph(sketch, state, sites, chosen);
}

function degrees(sketch: Sketch, angle: number): string {
  return sketch.n((angle * 180) / Math.PI, 1) + '°';
}

function traceSite(sketch: Sketch, site: Site): void {
  const rows = sketch.section(sketch.t('Place ', 'Lugar ') + site.name);
  rows.push({ label: sketch.t('longitude λ', 'longitude λ'), value: `${degrees(sketch, site.longitude)} = ${sketch.n(site.longitude, 4)} rad` });
  rows.push({ label: sketch.t('latitude φ', 'latitude φ'), value: `${degrees(sketch, site.latitude)} = ${sketch.n(site.latitude, 4)} rad` });
}

function drawSites(sketch: Sketch, sites: Site[], chosen: Site, place: (site: Site) => Vec2 | null, hollow: (site: Site) => boolean): void {
  const labels: { at: Vec2; names: string[] }[] = [];
  for (const site of sites) {
    const at = place(site);
    if (!at) continue;
    const mark = hollow(site) ? sketch.ring(at, site.color, 5) : sketch.dot(at, site.color, 5.5);
    mark.pick = { kind: 'site', part: 0, index: site.index };
    if (site === chosen) sketch.ring(at, sketch.colors.focus, 10);
    const same = labels.find(label => V.size(V.sub(label.at, at)) < 1);
    if (same) same.names.push(site.name);
    else labels.push({ at, names: [site.name] });
  }
  for (const label of labels) sketch.text(V.add(label.at, [9, -9]), label.names.join('/'), sketch.colors.ink);
}

/* Stage 1: the rectangular map, and next to it the same place seen from the side and from above on
   the sphere. */
function drawGlobeMap(sketch: Sketch, sites: Site[], chosen: Site): void {
  const c = sketch.colors;
  const center: Vec2 = [175, 150];
  const scale = 50;
  const halfWidth = scale * Math.PI;
  const halfHeight = (scale * Math.PI) / 2;
  sketch.area(
    [[center[0] - halfWidth, center[1] - halfHeight], [center[0] + halfWidth, center[1] - halfHeight],
     [center[0] + halfWidth, center[1] + halfHeight], [center[0] - halfWidth, center[1] + halfHeight]],
    c.globe, c.soft, 1.5);
  for (let longitude = -150; longitude <= 150; longitude += 30) {
    const x = center[0] + (scale * longitude * Math.PI) / 180;
    sketch.line([[x, center[1] - halfHeight], [x, center[1] + halfHeight]], longitude === 0 ? c.soft : c.grid, 1);
  }
  for (let latitude = -60; latitude <= 60; latitude += 30) {
    const y = center[1] - (scale * latitude * Math.PI) / 180;
    sketch.line([[center[0] - halfWidth, y], [center[0] + halfWidth, y]], latitude === 0 ? c.soft : c.grid, 1);
  }
  sketch.text([center[0] - halfWidth, center[1] + halfHeight + 16], '−180°', c.note);
  sketch.text([center[0], center[1] + halfHeight + 16], '0°', c.note, 1);
  sketch.text([center[0] + halfWidth, center[1] + halfHeight + 16], '180°', c.note, 2);
  for (const [latitude, text] of [[-1, '90°'], [0, '0°'], [1, '−90°']] as [number, string][]) {
    sketch.text([center[0] + halfWidth + 6, center[1] + latitude * (halfHeight - 6)], text, c.note);
  }
  // The place's two coordinates, measured from Greenwich and from the equator.
  const flatPlace = onMap(center, scale, chosen);
  sketch.line([[center[0], flatPlace[1]], flatPlace], c.x, 2);
  sketch.line([[flatPlace[0], center[1]], flatPlace], c.z, 2);
  drawSites(sketch, sites, chosen, site => onMap(center, scale, site), () => false);
  sketch.text([24, 286], sketch.t('u = cx + scale × λ', 'u = cx + escala × λ'), c.ink);
  sketch.text([24, 310], sketch.t('v = cy − scale × φ', 'v = cy − escala × φ'), c.ink);
  sketch.text([24, 346], sketch.t('p = [cos φ cos λ, cos φ sin λ, sin φ]', 'p = [cos φ cos λ, cos φ sen λ, sen φ]'), c.ink);

  const sin = sketch.t('sin', 'sen');
  const radius = 72;
  const ring = Math.cos(chosen.latitude);
  const height = Math.sin(chosen.latitude);

  // From the side: the latitude gives the height and the radius of the parallel.
  const side: Vec2 = [490, 118];
  sketch.text([side[0] - radius, side[1] - radius - 10], sketch.t('From the side', 'De lado'), c.note);
  sketch.circle(side, radius, c.globe, c.soft);
  sketch.line([[side[0] - radius, side[1]], [side[0] + radius, side[1]]], c.grid, 1, true);
  sketch.line([[side[0], side[1] - radius], [side[0], side[1] + radius]], c.grid, 1, true);
  const high: Vec2 = [side[0] + radius * ring, side[1] - radius * height];
  sketch.line([side, [high[0], side[1]]], c.x, 3);
  sketch.line([[high[0], side[1]], high], c.z, 3);
  sketch.line([side, high], c.ink, 1.5);
  drawAngle(sketch, side, -(chosen.latitude * 180) / Math.PI, 'φ', c.z);
  sketch.text([(side[0] + high[0]) / 2, side[1] + (height < 0 ? -10 : 16)], 'cos φ', c.x, 1);
  sketch.text([high[0] + 8, (side[1] + high[1]) / 2 + 4], sin + ' φ', c.z);
  sketch.dot(high, chosen.color, 5.5);

  // From above, from the north pole: the longitude turns around the parallel.
  const above: Vec2 = [490, 300];
  sketch.text([above[0] - radius, above[1] - radius - 25], sketch.t('From above', 'De cima'), c.note);
  sketch.circle(above, radius, c.globe, c.soft);
  if (Math.abs(ring) > 0.01) sketch.circle(above, radius * Math.abs(ring), undefined, c.x);
  sketch.line([above, [above[0] + radius, above[1]]], c.grid, 1, true);
  sketch.text([above[0] + radius + 6, above[1]], '0°', c.note);
  sketch.text([above[0], above[1] - radius - 10], sketch.t('90° E', '90° L'), c.note, 1);
  const around: Vec2 = [above[0] + radius * ring * Math.cos(chosen.longitude), above[1] - radius * ring * Math.sin(chosen.longitude)];
  sketch.line([above, around], c.ink, 1.5);
  drawAngle(sketch, above, -(chosen.longitude * 180) / Math.PI, 'λ', c.x);
  sketch.dot(around, chosen.color, 5.5);

  traceSite(sketch, chosen);
  const flat = sketch.section(sketch.t('On the map', 'No mapa'));
  const [u, v] = onMap(center, scale, chosen);
  flat.push({ label: 'u', value: `${center[0]} + ${scale} × ${sketch.after(chosen.longitude, 4)} = ${sketch.n(u, 1)}` });
  flat.push({ label: 'v', value: `${center[1]} − ${scale} × ${sketch.after(chosen.latitude, 4)} = ${sketch.n(v, 1)}` });
  const lifted = sketch.section(sketch.t('From the side', 'De lado'));
  lifted.push({ label: sketch.t('height = sin φ', 'altura = sen φ'), value: sketch.n(height) });
  lifted.push({ label: sketch.t('radius of the parallel = cos φ', 'raio do paralelo = cos φ'), value: sketch.n(ring) });
  const turned = sketch.section(sketch.t('From above', 'De cima'));
  turned.push({ label: 'cos φ × cos λ', value: `${sketch.n(ring)} × ${sketch.after(Math.cos(chosen.longitude))} = ${sketch.n(ring * Math.cos(chosen.longitude))}` });
  turned.push({ label: `cos φ × ${sin} λ`, value: `${sketch.n(ring)} × ${sketch.after(Math.sin(chosen.longitude))} = ${sketch.n(ring * Math.sin(chosen.longitude))}` });
  const unit = sketch.section(sketch.t('On the sphere', 'Na esfera'));
  unit.push({ label: 'p = sphere(λ, φ)', value: sketch.v(chosen.p), focus: true });
  unit.push({ label: sketch.t('length', 'comprimento'), value: sketch.n(V.size(chosen.p)) });
}

/* A place's angle from the rightward direction, with the letter at the middle of the arc. */
function drawAngle(sketch: Sketch, center: Vec2, angle: number, name: string, color: number): void {
  if (Math.abs(angle) < 14) return;
  sketch.arc(center, 22, 0, angle, color, 2);
  sketch.text(V.add(center, V.scale(V.polar(angle / 2), 34)), name, color, 1);
}

/* A stroke over the sphere. With the back side hidden it breaks where it crosses the edge. */
function drawStrip(sketch: Sketch, view: GlobeView, strip: Sample[], hide: boolean, color: number): void {
  let run: Vec2[] = [];
  const flush = () => {
    if (run.length > 1) sketch.line(run, color, 1);
    run = [];
  };
  for (const place of strip) {
    if (hide && horizon(dot(place.p, view.toEye)) < 0) flush();
    else run.push(onGlobe(view, place.p));
  }
  flush();
}

/* Stages 2 and 3: the projected sphere, and then the back hemisphere hidden. */
function drawGlobeView(sketch: Sketch, state: GlobeState, sites: Site[], chosen: Site): void {
  const c = sketch.colors;
  const view = globeView(state.longitude, state.latitude, [320, 200], 100 * state.zoom);
  const hide = state.stage >= 3 && state.hide;
  const facing = (place: Sample) => horizon(dot(place.p, view.toEye)) >= 0;
  const fixed = samples();

  sketch.circle(view.center, view.radius, c.globe, c.soft);
  if (state.stage >= 3) {
    if (state.parallels) for (const ring of fixed.parallels) drawStrip(sketch, view, ring, hide, c.soft);
    if (state.meridians) for (const arc of fixed.meridians) drawStrip(sketch, view, arc, hide, c.soft);
    if (state.cloud) {
      for (const place of fixed.patch) if (!hide || facing(place)) sketch.dot(onGlobe(view, place.p), c.good, 2.2);
    }
  } else {
    // The two screen directions, with the length of the radius.
    sketch.arrow(view.center, V.add(view.center, [view.radius + 26, 0]), c.x, 2);
    sketch.text(V.add(view.center, [view.radius + 30, 4]), sketch.t('right', 'direita'), c.x);
    sketch.arrow(view.center, V.sub(view.center, [0, view.radius + 26]), c.z, 2);
    sketch.text(V.sub(view.center, [0, view.radius + 34]), sketch.t('up', 'cima'), c.z, 1);
  }
  drawSites(sketch, sites, chosen, site => (hide && !facing(site) ? null : onGlobe(view, site.p)), site => state.stage >= 3 && !facing(site));
  if (state.stage >= 3 && state.profile) drawProfile(sketch, view, sites);

  const [cx, cy] = view.center;
  const sin = sketch.t('sin', 'sen');
  const names = { right: sketch.t('right', 'direita'), up: sketch.t('up', 'cima'), toEye: sketch.t('to the observer', 'para o observador') };
  const lookingFrom = sketch.section(sketch.t('The view', 'A vista'));
  lookingFrom.push({ label: sketch.t('center', 'centro') + ' (λ₀, φ₀)', value: `${sketch.n(state.longitude, 1)}°, ${sketch.n(state.latitude, 1)}°` });
  lookingFrom.push({ label: names.right, value: sketch.v(view.right) });
  lookingFrom.push({ label: names.up, value: sketch.v(view.up) });
  lookingFrom.push({ label: names.toEye, value: sketch.v(view.toEye) });

  traceSite(sketch, chosen);
  const p = chosen.p;
  const cosc = dot(p, view.toEye);
  const [u, v] = onGlobe(view, p);
  const projected = sketch.section(sketch.t('On screen', 'Na tela'));
  projected.push({ label: 'p', value: sketch.v(p) });
  projected.push({ label: `u = cx + R × p · ${names.right}`, value: `${cx} + ${sketch.n(view.radius, 1)} × ${sketch.after(dot(p, view.right))} = ${sketch.n(u, 1)}` });
  projected.push({ label: `v = cy − R × p · ${names.up}`, value: `${cy} − ${sketch.n(view.radius, 1)} × ${sketch.after(dot(p, view.up))} = ${sketch.n(v, 1)}` });
  projected.push({ label: `cosc = p · ${names.toEye}`, value: sketch.n(cosc), focus: true });

  const lambda0 = (state.longitude * Math.PI) / 180;
  const phi0 = (state.latitude * Math.PI) / 180;
  const expanded = Math.sin(phi0) * Math.sin(chosen.latitude) + Math.cos(phi0) * Math.cos(chosen.latitude) * Math.cos(chosen.longitude - lambda0);
  const open = sketch.section(sketch.t('The same number, written out', 'O mesmo número, por extenso'));
  open.push({ label: `${sin} φ₀ ${sin} φ + cos φ₀ cos φ cos Δλ`, value: sketch.n(expanded), focus: Math.abs(expanded - cosc) < 1e-9 });

  const everyone = sketch.section(sketch.t('Every place', 'Todos os lugares'));
  for (const site of sites) {
    const side = facing(site) ? sketch.t('front', 'frente') : sketch.t('back', 'trás');
    everyone.push({
      label: site.name,
      value: `${sketch.v(onGlobe(view, site.p), 1)} · cosc ${sketch.n(dot(site.p, view.toEye))}` + (state.stage >= 3 ? ' · ' + side : ''),
      focus: site === chosen,
    });
  }
}

/* The profile view: the observer is on the right, and the edge of the globe becomes a vertical
   line. To the left of it, cosc is negative. */
function drawProfile(sketch: Sketch, view: GlobeView, sites: Site[]): void {
  const c = sketch.colors;
  const middle: Vec2 = [82, 304];
  const radius = 54;
  sketch.area([[14, 214], [188, 214], [188, 388], [14, 388]], c.panel, c.grid, 1);
  sketch.text([22, 230], sketch.t('In profile', 'De perfil'), c.note);
  const back: Vec2[] = [];
  for (let angle = 90; angle <= 270; angle += 6) back.push(V.add(middle, V.scale(V.polar(angle), radius)));
  sketch.area(back, c.grid, undefined);
  sketch.circle(middle, radius, undefined, c.soft);
  sketch.line([[middle[0], middle[1] - radius - 6], [middle[0], middle[1] + radius + 6]], c.bad, 1.5);
  sketch.text([middle[0], middle[1] + radius + 18], 'cosc = 0', c.bad, 1);
  sketch.arrow([middle[0] + radius + 40, middle[1]], [middle[0] + radius + 12, middle[1]], c.ink, 2);
  sketch.text([middle[0] + radius + 32, middle[1] - 13], sketch.t('eye', 'olho'), c.ink, 1);
  for (const site of sites) {
    const at: Vec2 = [middle[0] + radius * dot(site.p, view.toEye), middle[1] - radius * dot(site.p, view.up)];
    sketch.dot(at, site.color, 4.5);
    sketch.text(V.add(at, [6, -6]), site.name, c.ink);
  }
}

/* Stage 4: the map turns into a globe. Side by side, the two rules for the back hemisphere, at the
   same instant and with the same camera. */
function drawGlobeMorph(sketch: Sketch, state: GlobeState, sites: Site[], chosen: Site): void {
  const c = sketch.colors;
  const t = Math.max(0, Math.min(1, state.t));
  const radius = Math.min(130, 100 * state.zoom);
  const panels: [string, Vec2, boolean][] = [
    [sketch.t('Single deadline', 'Um prazo só'), [165, 212], false],
    [sketch.t('A deadline per point', 'Um prazo por ponto'), [475, 212], true],
  ];
  const fixed = samples();
  // The two panels share the basis. The map's scale has to fit in half a screen even with zoom.
  const mapScale = 48;
  const basis = globeView(state.longitude, state.latitude, panels[0][1], radius);
  const views = panels.map(([, center]) => ({ ...basis, center }));

  panels.forEach(([title, center, rim], i) => {
    const view = views[i];
    const where = (place: Sample) =>
      transition(onMap(center, mapScale, place), onGlobe(view, place.p), dot(place.p, view.toEye), center, radius, t, rim);
    sketch.text([center[0], 28], title, c.ink, 1);
    if (t > 0.01) sketch.circle(center, radius, undefined, c.soft);
    for (const place of fixed.cloud) {
      const at = where(place);
      if (at) sketch.dot(at, c.soft, 2.2);
    }
    const start = onMap(center, mapScale, chosen);
    const cosine = horizon(dot(chosen.p, view.toEye));
    if (cosine >= 0 || (rim && cosine > -1)) {
      const finish = cosine >= 0 ? onGlobe(view, chosen.p) : rimPoint(start, center, radius);
      sketch.line([start, finish], c.focus, 2, true);
    }
    drawSites(sketch, sites, chosen, where, () => false);
  });
  sketch.line([[320, 44], [320, 384]], c.grid, 1, true);

  const [, center] = panels[1];
  const view = views[1];
  const flat = onMap(center, mapScale, chosen);
  const globe = onGlobe(view, chosen.p);
  const cosc = horizon(dot(chosen.p, view.toEye));
  traceSite(sketch, chosen);
  const ends = sketch.section(sketch.t('The two ends of the trip', 'As duas pontas da viagem'));
  ends.push({ label: 't', value: sketch.n(t), focus: true });
  ends.push({ label: sketch.t('on the map (t = 0)', 'no mapa (t = 0)'), value: sketch.v(flat, 1) });
  ends.push({ label: sketch.t('on the globe (t = 1)', 'no globo (t = 1)'), value: sketch.v(globe, 1) });
  ends.push({ label: 'cosc', value: sketch.n(cosc) + ' → ' + (cosc >= 0 ? sketch.t('front', 'frente') : sketch.t('back', 'trás')) });

  const hidden = sketch.t('hidden', 'escondido');
  const show = (at: Vec2 | null) => (at ? sketch.v(at, 1) : hidden);
  if (cosc >= 0) {
    const front = sketch.section(sketch.t('In front: one interpolation', 'Na frente: uma interpolação'));
    front.push({ label: 'lerp(map, globe, t)', value: show(transition(flat, globe, cosc, center, radius, t, true)), focus: true });
    return;
  }
  const single = sketch.section(panels[0][0]);
  single.push({ label: sketch.t('gone once t ≥ 0.01', 'some quando t ≥ 0,01'), value: t < 0.01 ? sketch.t('still on the map', 'ainda no mapa') : hidden, focus: true });
  const each = sketch.section(panels[1][0]);
  const deadline = 1 + cosc;
  each.push({ label: 'deadline = 1 + cosc', value: sketch.n(deadline) });
  // Past the deadline the point is already gone, and there is no fraction of the way to show.
  if (t < deadline) each.push({ label: 'fraction = t / deadline', value: `${sketch.n(t)} / ${sketch.n(deadline)} = ${sketch.n(t / deadline)}` });
  each.push({ label: sketch.t('position', 'posição'), value: show(transition(flat, globe, cosc, center, radius, t, true)), focus: true });
}
