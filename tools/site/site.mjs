#!/usr/bin/env node
// The Learn Things site on GitHub Pages: a home page and one page per course, in English and
// Portuguese. The text comes from where it already lives (docs/courses and the README); only the
// frame is from here.
//
//   node tools/site/site.mjs     generates build/site
//
// The Markdown is converted by the GitHub API (needs gh logged in), so it comes out the same as the
// README.
import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, posix } from 'node:path';
import { fileURLToPath } from 'node:url';
import { COURSES, loadCourse } from '../landing/landing.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const out = join(root, 'build/site');
const OWNER = 'spider8';
const HOME = `https://github.com/${OWNER}/learn-things`;
const RELEASE = `${HOME}/releases/latest`;
const BASE = '/learn-things/';
const SITE = `https://${OWNER}.github.io${BASE}`;
const LANGS = ['en', 'pt'];
const prefix = (lang) => (lang === 'en' ? '' : 'pt/');

const t = {
  en: {
    other: 'Português', otherLang: 'pt-BR', download: 'Download', source: 'Source on GitHub',
    tagline: 'Ten hands-on programming courses in one native macOS app.',
    lead: 'Build a TCP stack, a database, a Vim-like editor, a browser engine and a small 3D engine piece by piece, or learn SQL, parsers, Rust, Go and shell. Each course pairs reading with a lab where your code runs and is graded by tests.',
    meta: 'macOS 26 or later · Apple silicon · free and open source (MIT)',
    courses: 'The courses', shared: 'In every course', install: 'Install',
    coursePage: 'Course page on GitHub', allCourses: 'All courses', partOf: 'One of the ten courses of Learn Things.',
    installSteps: [
      `Download the zip from the <a href="${RELEASE}">latest release</a> and open it.`,
      'Move <strong>Learn Things</strong> to Applications.',
      'Open it. The app is signed but not notarized by Apple, so the first time macOS says it could not verify it. Close that message, open <strong>System Settings › Privacy &amp; Security</strong>, and click <strong>Open Anyway</strong> under Security. macOS asks for an administrator\'s name and password once.',
    ],
    orTerminal: 'Or, in Terminal, before the first launch:',
    orBuild: `Or build it from source with Swift 6.2: <a href="${HOME}#build-and-run">instructions in the README</a>.`,
    changelog: `What changed in each version: <a href="${HOME}/blob/main/CHANGELOG.md">the changelog</a>.`,
    license: `Learn Things is free software under the <a href="${HOME}/blob/main/LICENSE">MIT license</a>.`,
  },
  pt: {
    other: 'English', otherLang: 'en', download: 'Baixar', source: 'Código no GitHub',
    tagline: 'Dez cursos práticos de programação num app nativo de macOS.',
    lead: 'Construa peça por peça uma pilha TCP, um banco de dados, um editor no estilo do Vim, um motor de navegador e um pequeno motor 3D, ou aprenda SQL, parsers, Rust, Go e shell. Cada curso junta leitura e um laboratório em que o seu código roda e é corrigido por testes.',
    meta: 'macOS 26 ou mais novo · Apple silicon · livre e de código aberto (MIT)',
    courses: 'Os cursos', shared: 'Em todos os cursos', install: 'Instalar',
    coursePage: 'Página do curso no GitHub', allCourses: 'Todos os cursos', partOf: 'Um dos dez cursos do Learn Things.',
    installSteps: [
      `Baixe o zip da <a href="${RELEASE}">release mais recente</a> e abra.`,
      'Mova o <strong>Learn Things</strong> para Aplicativos.',
      'Abra. O app é assinado, mas não é notarizado pela Apple, então na primeira vez o macOS diz que não conseguiu verificá-lo. Feche o aviso, abra <strong>Ajustes do Sistema › Privacidade e Segurança</strong> e clique em <strong>Abrir Mesmo Assim</strong>, em Segurança. O macOS pede uma vez o nome e a senha de um administrador.',
    ],
    orTerminal: 'Ou, no Terminal, antes de abrir pela primeira vez:',
    orBuild: `Ou compile o código com Swift 6.2: <a href="${HOME}/blob/main/README.pt-BR.md#compilar-e-abrir">instruções no README</a>.`,
    changelog: `O que mudou em cada versão: <a href="${HOME}/blob/main/CHANGELOG.md">o changelog</a>, em inglês.`,
    license: `O Learn Things é software livre, sob a <a href="${HOME}/blob/main/LICENSE">licença MIT</a>.`,
  },
};

// README sections that apply to all courses and go on the home page.
const SHARED = {
  en: { file: 'README.md', from: '## Review and weak spots', to: '## Inside the courses' },
  pt: { file: 'README.pt-BR.md', from: '## Revisão e pontos fracos', to: '## Dentro dos cursos' },
};

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const inline = (s) => esc(s).replace(/`([^`]+)`/g, '<code>$1</code>');

// The screenshots become AVIF (a quarter of the PNG, with the transparency of the window corners);
// the PNG stays only for og:image, which social networks don't read in AVIF.
const assets = new Map();
function asset(repoPath, { png = false } = {}) {
  const rel = repoPath.replace(/^docs\/screenshots\//, 'img/');
  const avif = rel.replace(/\.png$/, '.avif');
  if (!assets.has(repoPath)) {
    const src = join(root, repoPath);
    const buf = readFileSync(src);
    assets.set(repoPath, { src, avif, png: false, width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) });
  }
  const a = assets.get(repoPath);
  if (png) a.png = true;
  return { ...a, url: BASE + a.avif, pngUrl: SITE + rel };
}

// Links relative to the source file: a screenshot becomes a site file, the rest points to GitHub.
function rewriteLinks(md, baseDir) {
  return md.replace(/(!?)\[([^\]]*)\]\(([^)\s]+)\)/g, (all, bang, text, url) => {
    if (/^([a-z]+:|#)/i.test(url)) return all;
    const [path, hash] = url.split('#');
    const resolved = posix.normalize(posix.join(baseDir, path));
    if (bang) return `![${text}](${asset(resolved).url})`;
    const full = join(root, resolved);
    const kind = existsSync(full) && statSync(full).isDirectory() ? 'tree' : 'blob';
    return `[${text}](${HOME}/${kind}/main/${resolved}${hash ? `#${hash}` : ''})`;
  });
}

function markdown(md) {
  const html = execFileSync('gh', ['api', '-X', 'POST', 'markdown', '--input', '-'], {
    input: JSON.stringify({ text: md, mode: 'markdown' }),
    maxBuffer: 32 << 20,
  }).toString();
  let first = true;
  return html
    // GitHub prefixes the ids and resolves the # by script; here the id is the link's.
    .replace(/<div class="markdown-heading"><h(\d) class="heading-element">([\s\S]*?)<\/h\1><a id="user-content-([^"]+)"[^>]*>[\s\S]*?<\/a><\/div>/g,
      (_, n, text, id) => `<h${n} id="${id}"><a href="#${id}">${text}</a></h${n}>`)
    .replace(/id="user-content-/g, 'id="')
    .replace(/<a target="_blank" rel="[^"]*" href="[^"]*">(<img [^>]*>)<\/a>/g, '$1')
    .replace(/<img src="[^"]*" alt="([^"]*)" data-canonical-src="([^"]*)"/g, '<img src="$2" alt="$1"')
    .replace(/ style="max-width: 100%;"/g, '')
    .replace(/<img src="([^"]+)"([^>]*)>/g, (all, src, rest) => {
      const a = [...assets.values()].find((x) => BASE + x.avif === src);
      if (!a) return all;
      const lazy = first ? ' fetchpriority="high"' : ' loading="lazy" decoding="async"';
      first = false;
      return `<img src="${src}"${rest} width="${a.width}" height="${a.height}"${lazy}>`;
    })
    .replace(/<div class="highlight highlight-[^"]*">/g, '<div class="code">')
    .replace(/ class="notranslate"/g, '');
}

// The top of the course README (title, subtitle, languages, badges) becomes the page header.
function coursePage(course, lang) {
  const md = readFileSync(join(root, 'docs/courses', course.id, lang === 'en' ? 'README.md' : 'README.pt-BR.md'), 'utf8');
  const lines = md.split('\n');
  const hero = lines.findIndex((l) => l.startsWith('!['));
  const head = lines.slice(0, hero).join('\n');
  const subtitle = head.match(/<p align="center"><em>([\s\S]*?)<\/em><\/p>/)[1];
  const intro = [...head.matchAll(/<p align="center">\n([\s\S]*?)\n<\/p>/g)].map((m) => m[1]).find((p) => !p.includes('<img'));
  return {
    subtitle,
    intro: intro.replace(/<br>\n?/g, ' ').trim(),
    body: markdown(rewriteLinks(lines.slice(hero).join('\n').replace(/<!--[\s\S]*?-->/g, ''), `docs/courses/${course.id}`)),
    hero: asset(posix.normalize(posix.join(`docs/courses/${course.id}`, lines[hero].match(/\]\(([^)\s]+)\)/)[1])), { png: true }),
  };
}

function sharedSections(lang) {
  const { file, from, to } = SHARED[lang];
  const md = readFileSync(join(root, file), 'utf8');
  const start = md.indexOf(from);
  const end = md.indexOf(to);
  if (start < 0 || end < start) throw new Error(`${file}: could not find "${from}" … "${to}"`);
  return markdown(rewriteLinks(md.slice(start, end), '.'));
}

function installSection(lang, requirement) {
  const s = t[lang];
  return `<section class="install" id="install">
<h2>${s.install}</h2>
<ol>${s.installSteps.map((step) => `<li>${step}</li>`).join('')}</ol>
<p>${s.orTerminal}</p>
<pre><code>xattr -dr com.apple.quarantine "/Applications/Learn Things.app"</code></pre>
${requirement ? `<p>${inline(requirement)}</p>\n` : ''}<p>${s.orBuild}</p>
<p>${s.changelog}</p>
</section>`;
}

function page({ lang, path, title, description, image, jsonld, main }) {
  const s = t[lang];
  const otherLang = lang === 'en' ? 'pt' : 'en';
  const url = (l) => SITE + prefix(l) + path;
  return `<!doctype html>
<html lang="${lang === 'en' ? 'en' : 'pt-BR'}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
<meta name="color-scheme" content="dark light">
<link rel="canonical" href="${url(lang)}">
<link rel="alternate" hreflang="en" href="${url('en')}">
<link rel="alternate" hreflang="pt-BR" href="${url('pt')}">
<link rel="alternate" hreflang="x-default" href="${url('en')}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Learn Things">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(description)}">
<meta property="og:url" content="${url(lang)}">
<meta property="og:image" content="${image.pngUrl}">
<meta property="og:image:width" content="${image.width}">
<meta property="og:image:height" content="${image.height}">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="${BASE}icon.png">
<link rel="apple-touch-icon" href="${BASE}icon.png">
<link rel="preload" as="image" href="${image.url}" fetchpriority="high">
<link rel="stylesheet" href="${BASE}style.css">
<script type="application/ld+json">${JSON.stringify(jsonld)}</script>
</head>
<body>
<header class="top">
<a class="brand" href="${BASE}${prefix(lang)}"><img src="${BASE}icon.png" alt="" width="28" height="28">Learn Things</a>
<nav>
<a href="${url(otherLang)}" hreflang="${s.otherLang}" lang="${s.otherLang}">${s.other}</a>
<a href="${HOME}">GitHub</a>
<a class="button" href="${RELEASE}">${s.download}</a>
</nav>
</header>
<main>
${main}
</main>
<footer>
<p>${s.license} <a href="${HOME}">${s.source}</a></p>
</footer>
</body>
</html>
`;
}

function indexPage(lang, courses) {
  const s = t[lang];
  const hero = asset(lang === 'en' ? 'docs/screenshots/library.png' : 'docs/screenshots/pt-BR/library.png', { png: true });
  const shotOf = (id) => asset(lang === 'en' ? `docs/screenshots/${id}.png` : `docs/screenshots/pt-BR/${id}.png`);
  const cards = courses.map((c) => {
    const shot = shotOf(c.id);
    return `<li><a href="${BASE}${prefix(lang)}${c.repo}/">
<img src="${shot.url}" alt="" width="${shot.width}" height="${shot.height}" loading="lazy" decoding="async">
<h3>${esc(c.title[lang])}</h3>
<p>${inline(c.tagline[lang])}</p>
</a></li>`;
  }).join('\n');
  const main = `<section class="hero">
<h1>Learn Things</h1>
<p class="tagline">${s.tagline}</p>
<p class="lead">${s.lead}</p>
<p class="actions"><a class="button big" href="${RELEASE}">${s.download}</a><a class="secondary" href="${HOME}">${s.source}</a></p>
<p class="meta">${s.meta}</p>
<img class="shot" src="${hero.url}" alt="" width="${hero.width}" height="${hero.height}" fetchpriority="high">
</section>
<section class="courses">
<h2>${s.courses}</h2>
<ul class="grid">
${cards}
</ul>
</section>
<section class="prose shared">
<h2 class="section">${s.shared}</h2>
${sharedSections(lang)}
</section>
${installSection(lang)}`;
  return page({
    lang, path: '', title: `Learn Things: ${s.tagline.replace(/\.$/, '')}`, description: s.lead, image: hero, main,
    jsonld: {
      '@context': 'https://schema.org', '@type': 'SoftwareApplication', name: 'Learn Things',
      operatingSystem: 'macOS 26', applicationCategory: 'EducationalApplication', description: s.lead,
      offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' }, downloadUrl: RELEASE, url: SITE + prefix(lang),
    },
  });
}

function courseHTML(course, lang, courses) {
  const s = t[lang];
  const p = coursePage(course, lang);
  const repoUrl = `https://github.com/${OWNER}/${course.repo}${lang === 'pt' ? '/blob/main/README.pt-BR.md' : ''}`;
  const others = courses.filter((c) => c.id !== course.id)
    .map((c) => `<li><a href="${BASE}${prefix(lang)}${c.repo}/">${esc(c.title[lang])}</a> <span>${inline(c.tagline[lang])}</span></li>`).join('\n');
  const main = `<section class="course-head">
<p class="crumb"><a href="${BASE}${prefix(lang)}">Learn Things</a> · ${s.partOf}</p>
<h1>${esc(course.title[lang])}</h1>
<p class="tagline">${p.subtitle}</p>
<p class="lead">${p.intro}</p>
<p class="actions"><a class="button big" href="${RELEASE}">${s.download}</a><a class="secondary" href="${repoUrl}">${s.coursePage}</a></p>
</section>
<article class="prose">
${p.body}
</article>
${installSection(lang, course.requirement?.[lang])}
<section class="others">
<h2>${s.allCourses}</h2>
<ul>
${others}
</ul>
</section>`;
  const description = lang === 'en' ? course.description : `${course.title.pt}: ${course.tagline.pt}. ${s.partOf}`;
  return page({
    lang, path: `${course.repo}/`, title: `${course.title[lang]}: ${p.subtitle.replace(/<[^>]+>/g, '')} · Learn Things`, description, image: p.hero, main,
    jsonld: {
      '@context': 'https://schema.org', '@type': 'Course', name: course.title[lang], description,
      inLanguage: lang === 'en' ? 'en' : 'pt-BR', isAccessibleForFree: true, url: SITE + prefix(lang) + course.repo + '/',
      provider: { '@type': 'Organization', name: 'Learn Things', sameAs: HOME },
    },
  });
}

function write(rel, content) {
  const file = join(out, rel);
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, content);
}

function build() {
  rmSync(out, { recursive: true, force: true });
  const courses = COURSES.map(loadCourse);
  const urls = [];
  for (const lang of LANGS) {
    write(`${prefix(lang)}index.html`, indexPage(lang, courses));
    urls.push(SITE + prefix(lang));
    for (const course of courses) {
      write(`${prefix(lang)}${course.repo}/index.html`, courseHTML(course, lang, courses));
      urls.push(`${SITE}${prefix(lang)}${course.repo}/`);
    }
  }
  for (const a of assets.values()) {
    mkdirSync(dirname(join(out, a.avif)), { recursive: true });
    execFileSync('sips', ['-s', 'format', 'avif', '-s', 'formatOptions', '80', a.src, '--out', join(out, a.avif)], { stdio: 'ignore' });
    if (a.png) copyFileSync(a.src, join(out, a.avif.replace(/\.avif$/, '.png')));
  }
  copyFileSync(join(root, 'tools/site/style.css'), join(out, 'style.css'));
  execFileSync('sips', ['-s', 'format', 'png', '-Z', '256', join(root, 'Icon/out/AppIcon.icns'), '--out', join(out, 'icon.png')], { stdio: 'ignore' });
  write('sitemap.xml', `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.map((u) => `<url><loc>${u}</loc></url>`).join('\n')}\n</urlset>\n`);
  write('robots.txt', `User-agent: *\nAllow: /\nSitemap: ${SITE}sitemap.xml\n`);
  write('.nojekyll', '');
  console.log(`build/site: ${urls.length} pages, ${assets.size} images`);
}

build();
