// Draws each stage's scene outside the app, to look at: loads the scripts as the app does and
// writes one SVG per case. Usage: node tools/projection/render.mjs <pasta> [en|pt] [dark]

import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import vm from 'node:vm';
import { root, strip } from './suite.mjs';

export const SCENE_SCRIPTS = ['kernel.ts', 'pieces.ts', 'reference.ts', 'testkit.ts', 'draw.ts', 'flat.ts', 'solid.ts', 'globe.ts', 'scene.ts'];

export function engine() {
  const ctx = vm.createContext({});
  for (const name of SCENE_SCRIPTS) vm.runInContext(strip(readFileSync(join(root, 'js', name), 'utf8')), ctx, { filename: name });
  return ctx;
}

export function scene(changes = {}) {
  const base = {
    step: 13,
    panel: { width: 960, height: 600 },
    layers: { grid: true, axes: false, vertices: false, normals: false, faces: true, outlines: true, light: true, labels: true },
    plane: { a: [200, 120], b: [440, 280], legs: 3, t: 0.35 },
    tilt: { angle: 30, x: 40, y: 40, z: 15, showX: true, showY: true, showZ: true, blend: 1, center: 0, scale: 3, shift: 0, corners: 5, swap: false },
    volume: { height: 70, cull: true, reverse: false, pair: false, split: false, filled: true, style: 3, lightAngle: 20, ambient: 0.35, turn: 0 },
    camera: { azimuth: 45, elevation: 35.26438968, target: [0, 0], pan: 0, zoom: 1.4, perspective: false, fov: 40, distance: 440 },
    clip: { depth: 0.4, enabled: true },
    pick: { part: -1, vertex: -1, face: -1 },
    time: 2,
    globe: { stage: 0, longitude: 0, latitude: 0, zoom: 1, hide: true, parallels: true, meridians: true, cloud: true, profile: true, t: 0.25, site: 0, place: [-46.6, -23.5] },
  };
  for (const [key, value] of Object.entries(changes)) {
    base[key] = value && typeof value === 'object' && !Array.isArray(value) ? { ...base[key], ...value } : value;
  }
  return base;
}

export function frame(ctx, state, pt = true, dark = false) {
  ctx.__scene = JSON.stringify(state);
  return JSON.parse(vm.runInContext(`JSON.stringify(draw(JSON.parse(__scene), ${pt}, ${dark}))`, ctx, { timeout: 2000 }));
}

const hex = n => '#' + n.toString(16).padStart(6, '0');
const safe = text => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

export function svg(drawing) {
  const out = [`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 400" width="1280" height="800" font-family="-apple-system, Helvetica, sans-serif" font-size="13" stroke-linejoin="round" stroke-linecap="round">`,
    `<rect width="640" height="400" fill="${hex(drawing.paper)}"/>`];
  for (const shape of drawing.shapes) {
    const list = shape.points.map(p => p.map(v => +v.toFixed(2)).join(',')).join(' ');
    const stroke = shape.stroke === undefined ? 'none' : hex(shape.stroke);
    const fill = shape.fill === undefined ? 'none' : hex(shape.fill);
    const dash = shape.dashed ? ' stroke-dasharray="5 4"' : '';
    const [x, y] = shape.points[0];
    if (shape.kind === 'line') out.push(`<polyline points="${list}" fill="none" stroke="${stroke}" stroke-width="${shape.width}"${dash}/>`);
    if (shape.kind === 'area') out.push(`<polygon points="${list}" fill="${fill}" stroke="${stroke}" stroke-width="${shape.width}"/>`);
    if (shape.kind === 'dot') out.push(`<circle cx="${x}" cy="${y}" r="${shape.radius}" fill="${fill}" stroke="${stroke}" stroke-width="${shape.width ?? 0}"/>`);
    if (shape.kind === 'text') {
      const anchor = ['start', 'middle', 'end'][shape.anchor ?? 0];
      const at = `x="${x}" y="${y + 4.5}" text-anchor="${anchor}"`;
      out.push(`<text ${at} fill="none" stroke="${hex(drawing.paper)}" stroke-width="3">${safe(shape.text)}</text>`);
      out.push(`<text ${at} fill="${fill}">${safe(shape.text)}</text>`);
    }
  }
  return out.concat('</svg>').join('\n') + '\n';
}

const CASES = {
  '01-plane': { step: 1 },
  '02-line': { step: 2 },
  '02-line-back': { step: 2, plane: { a: [560, 330], b: [90, 60] } },
  '03-motion': { step: 3 },
  '04-axes': { step: 4 },
  '04-axes-wide': { step: 4, tilt: { angle: 52 } },
  '05-iso': { step: 5 },
  '05-iso-blend': { step: 5, tilt: { blend: 0.5, showY: false } },
  '06-diamond': { step: 6 },
  '06-diamond-swap': { step: 6, tilt: { swap: true } },
  '07-box': { step: 7, layers: { vertices: true }, pick: { part: 0, vertex: 6, face: -1 } },
  '07-box-flat': { step: 7, layers: { vertices: true }, volume: { height: 0 } },
  '08-wire': { step: 8, volume: { cull: false, filled: false } },
  '08-cull': { step: 8, layers: { normals: true, vertices: true }, pick: { part: 0, vertex: -1, face: 1 } },
  '08-pair': { step: 8, volume: { pair: true } },
  '08-pair-split': { step: 8, volume: { pair: true, split: true } },
  '09-tones': { step: 9, volume: { style: 2 } },
  '09-light': { step: 9, layers: { vertices: true }, volume: { style: 3 } },
  '09-light-turned': { step: 9, volume: { style: 3, turn: 30, lightAngle: -130 } },
  '10-camera': { step: 10, layers: { axes: true }, camera: { azimuth: 70, elevation: 25 }, pick: { part: 0, vertex: 6, face: -1 } },
  '10-iso': { step: 10, layers: { vertices: true } },
  '10-top': { step: 10, camera: { azimuth: 0, elevation: 90 } },
  '11-ortho': { step: 11 },
  '11-perspective': { step: 11, camera: { perspective: true } },
  '12-clip': { step: 12 },
  '12-clip-off': { step: 12, clip: { enabled: false, depth: 0.4 } },
  '13-board': { step: 13, pick: { part: 1, vertex: 6, face: 1 }, layers: { vertices: true } },
  '13-board-start': { step: 13, time: 0, pick: { part: 1, vertex: 6, face: -1 }, layers: { vertices: true } },
  '13-board-perspective': { step: 13, time: 5, camera: { perspective: true, azimuth: 120, elevation: 22, distance: 260 } },
  '13-board-inside': { step: 13, camera: { perspective: true, distance: 60, elevation: 12 } },
  'globe-1': { globe: { stage: 1, site: 2 } },
  'globe-2': { globe: { stage: 2 } },
  'globe-3': { globe: { stage: 3, longitude: 40, latitude: 25, site: 1 } },
  'globe-4': { globe: { stage: 4, longitude: 20, latitude: 10 } },
};

if (process.argv[1].endsWith('render.mjs')) {
  const [dir, lang = 'pt', theme = 'light'] = process.argv.slice(2);
  if (!dir) throw new Error('diga a pasta de saída');
  mkdirSync(dir, { recursive: true });
  const ctx = engine();
  for (const [name, changes] of Object.entries(CASES)) {
    const drawing = frame(ctx, scene(changes), lang === 'pt', theme === 'dark');
    const bad = drawing.shapes.find(shape => shape.points.flat().some(value => typeof value !== 'number'));
    if (bad) console.log(`${name}: coordenada inválida em`, JSON.stringify(bad).slice(0, 160));
    writeFileSync(join(dir, name + '.svg'), svg(drawing));
    writeFileSync(join(dir, name + '.txt'), drawing.trace.map(s => `## ${s.title}\n` + s.rows.map(r => `${r.focus ? '*' : ' '} ${r.label}: ${r.value}`).join('\n')).join('\n\n') + '\n');
  }
  console.log(`${Object.keys(CASES).length} cenas em ${dir}`);
}
