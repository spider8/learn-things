// Gera a página de cada curso no repositório próprio dele (spider8/build-your-tcp e os outros),
// a partir de docs/courses/<curso>/. O texto do curso mora só aqui; o repositório do curso
// recebe uma cópia gerada, com os links relativos trocados por endereços do learn-things.
//
//   node tools/landing/landing.mjs check           confere todos os cursos
//   node tools/landing/landing.mjs build           gera build/landing/<repo>/
//   node tools/landing/landing.mjs build tcp sql   só esses
//   node tools/landing/landing.mjs shots tcp       os argumentos de cada captura, um por linha

import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, posix, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const OWNER = 'spider8';
const HOME = `https://github.com/${OWNER}/learn-things`;
const BLOB = `${HOME}/blob/main/`;
const TREE = `${HOME}/tree/main/`;
const RAW = `https://raw.githubusercontent.com/${OWNER}/learn-things/main/`;
export const COURSES = ['tcp', 'sql', 'parsers', 'rust', 'go', 'shell', 'database', 'editor', 'browser', 'projection'];
const LANGS = { en: 'README.md', pt: 'README.pt-BR.md' };

const courseDir = (id) => join(root, 'docs/courses', id);

export function loadCourse(id) {
  const meta = JSON.parse(readFileSync(join(courseDir(id), 'course.json'), 'utf8'));
  return { id, ...meta };
}

// Um link relativo que sai da pasta do curso aponta para o learn-things; os que ficam nela
// (README.md ↔ README.pt-BR.md) valem igual nos dois repositórios.
function absolutize(md, id) {
  const base = posix.join('docs/courses', id);
  return md.replace(/(!?)\[([^\]]*)\]\(([^)\s]+)\)|(<img[^>]*\ssrc=")([^"]+)(")/g, (all, bang, text, url, pre, src, post) => {
    const target = url ?? src;
    if (/^([a-z]+:|#)/i.test(target)) return all;
    const [path, hash = ''] = target.split('#');
    const resolved = posix.normalize(posix.join(base, path));
    if (!resolved.startsWith('..') && posix.dirname(resolved) === base && path in { 'README.md': 1, 'README.pt-BR.md': 1 }) return all;
    const isImage = bang || pre || /\.(png|jpe?g|gif|svg)$/i.test(path);
    const isDir = !isImage && existsSync(join(root, resolved)) && statSync(join(root, resolved)).isDirectory();
    const abs = (isImage ? RAW : isDir ? TREE : BLOB) + resolved + (hash ? `#${hash}` : '');
    return url ? `${bang}[${text}](${abs})` : `${pre}${abs}${post}`;
  });
}

function fill(template, values) {
  return template
    .replace(/\{\{#(\w+)\}\}\n?([\s\S]*?)\{\{\/\1\}\}\n?/g, (_, key, body) => (values[key] ? body : ''))
    .replace(/\{\{(\w+)\}\}/g, (_, key) => {
      if (!(key in values)) throw new Error(`template: {{${key}}} sem valor`);
      return values[key];
    });
}

function otherCourses(current, lang, courses) {
  const head = lang === 'en' ? '| Course | What you build or practice |\n|---|---|' : '| Curso | O que você constrói ou pratica |\n|---|---|';
  const rows = courses.map((c) => {
    const name = c.title[lang];
    const cell = c.id === current ? `**${name}** (${lang === 'en' ? 'this one' : 'este'})` : `[${name}](https://github.com/${OWNER}/${c.repo}${lang === 'pt' ? '/blob/main/README.pt-BR.md' : ''})`;
    return `| ${cell} | ${c.tagline[lang]} |`;
  });
  return [head, ...rows].join('\n');
}

export function render(id, lang, courses = COURSES.map(loadCourse)) {
  const course = courses.find((c) => c.id === id);
  const body = readFileSync(join(courseDir(id), LANGS[lang]), 'utf8').trimEnd();
  const footer = readFileSync(join(root, 'tools/landing', `footer.${lang}.md`), 'utf8');
  const tail = fill(footer, {
    title: course.title[lang],
    course: id,
    repo: course.repo,
    owner: OWNER,
    home: HOME,
    requirement: course.requirement?.[lang] ? ` ${course.requirement[lang]}` : '',
    others: otherCourses(id, lang, courses),
    standalone: course.standalone,
  });
  const notice = lang === 'en'
    ? `<!-- Generated from ${HOME}/tree/main/docs/courses/${id}. Edit it there; this file is overwritten. -->`
    : `<!-- Gerado a partir de ${HOME}/tree/main/docs/courses/${id}. Edite lá; este arquivo é sobrescrito. -->`;
  return `${notice}\n\n${absolutize(body, id)}\n\n${tail.trimEnd()}\n`;
}

// O que precisa estar certo antes de publicar: os dois idiomas com a mesma forma, toda imagem e
// todo link relativo apontando para um arquivo que existe, e o course.json completo.
export function check(id) {
  const problems = [];
  const dir = courseDir(id);
  let course;
  try {
    course = loadCourse(id);
  } catch (e) {
    return [`course.json: ${e.message}`];
  }
  for (const key of ['repo', 'title', 'tagline', 'description', 'topics', 'shots']) {
    if (course[key] === undefined || course[key] === '') problems.push(`course.json: falta ${key}`);
  }
  for (const key of ['title', 'tagline']) {
    for (const lang of ['en', 'pt']) if (!course[key]?.[lang]) problems.push(`course.json: falta ${key}.${lang}`);
  }
  if ((course.description ?? '').length > 350) problems.push('course.json: description passa de 350 caracteres');
  if (!Array.isArray(course.topics) || course.topics.length > 20) problems.push('course.json: topics precisa ser uma lista de até 20');
  for (const t of course.topics ?? []) if (!/^[a-z0-9][a-z0-9-]{0,49}$/.test(t)) problems.push(`course.json: tópico inválido "${t}"`);

  const shape = {};
  for (const [lang, file] of Object.entries(LANGS)) {
    const path = join(dir, file);
    if (!existsSync(path)) {
      problems.push(`${file}: não existe`);
      continue;
    }
    const md = readFileSync(path, 'utf8');
    const headings = md.match(/^#{1,3} .*/gm) ?? [];
    const images = [...md.matchAll(/!\[[^\]]*\]\(([^)\s]+)\)|<img[^>]*\ssrc="([^"]+)"/g)].map((m) => m[1] ?? m[2]);
    shape[lang] = { headings: headings.length, images: images.length, fences: (md.match(/^```/gm) ?? []).length };
    for (const m of md.matchAll(/!?\[[^\]]*\]\(([^)\s]+)\)|<img[^>]*\ssrc="([^"]+)"/g)) {
      const target = (m[1] ?? m[2]).split('#')[0];
      if (!target || /^[a-z]+:/i.test(target)) continue;
      if (!existsSync(join(dir, target))) problems.push(`${file}: link para ${target}, que não existe`);
    }
    const otherLangShots = lang === 'en' ? /screenshots\/pt-BR\// : /screenshots\/(?!pt-BR\/)[^)"]*\.png/;
    for (const img of images) if (otherLangShots.test(img)) problems.push(`${file}: captura do outro idioma: ${img}`);
  }
  if (shape.en && shape.pt) {
    for (const key of ['headings', 'images', 'fences']) {
      if (shape.en[key] !== shape.pt[key]) problems.push(`en e pt diferem em ${key}: ${shape.en[key]} × ${shape.pt[key]}`);
    }
  }
  for (const shot of course.shots ?? []) {
    if (!/^[a-z0-9-]+$/.test(shot.name ?? '')) problems.push(`shots: nome inválido "${shot.name}"`);
    if (!Array.isArray(shot.args) || shot.args[0] !== '-route' || !String(shot.args[1] ?? '').startsWith(`${id}`)) {
      problems.push(`shots.${shot.name}: args precisa começar com -route ${id}…`);
    }
  }
  return problems;
}

function build(ids) {
  const courses = COURSES.map(loadCourse);
  for (const id of ids) {
    const course = courses.find((c) => c.id === id);
    const out = join(root, 'build/landing', course.repo);
    rmSync(out, { recursive: true, force: true });
    mkdirSync(out, { recursive: true });
    for (const [lang, file] of Object.entries(LANGS)) writeFileSync(join(out, file), render(id, lang, courses));
    copyFileSync(join(root, 'LICENSE'), join(out, 'LICENSE'));
    console.log(relative(root, out));
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [cmd = 'check', ...rest] = process.argv.slice(2);
  const ids = rest.length ? rest : COURSES;
  for (const id of ids) if (!COURSES.includes(id)) throw new Error(`curso desconhecido: ${id}`);
  if (cmd === 'check') {
    let bad = 0;
    for (const id of ids) {
      const problems = check(id);
      bad += problems.length;
      console.log(problems.length ? `${id}:\n  ${problems.join('\n  ')}` : `${id}: ok`);
    }
    process.exit(bad ? 1 : 0);
  } else if (cmd === 'build') {
    build(ids);
  } else if (cmd === 'shots') {
    for (const id of ids) {
      for (const shot of loadCourse(id).shots) console.log([id, shot.name, shot.inspector ? 'YES' : 'NO', ...shot.args].join('\t'));
    }
  } else {
    console.error('usage: node tools/landing/landing.mjs check|build|shots [course…]');
    process.exit(2);
  }
}
