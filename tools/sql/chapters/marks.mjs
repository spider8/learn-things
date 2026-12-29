// As marcas que as edições dos capítulos 23 a 33 usam: um desenho nativo, um exercício e uma pergunta, no
// formato do `guide.html`, e o trecho de uma figura em SVG do original, para trocá-la.
import { readFileSync } from 'node:fs';

const source = readFileSync(new URL('../sources/guide.html', import.meta.url), 'utf8');

// A figura inteira pelo rótulo dela (`aria-label`); `nth` escolhe entre duas com o mesmo rótulo.
export function svgFigure(label, nth = 0) {
  let at = -1;
  for (let i = 0; i <= nth; i++) at = source.indexOf(`aria-label="${label}"`, at + 1);
  if (at < 0) throw new Error(`não há figura com o rótulo “${label}”`);
  return source.slice(source.lastIndexOf('<figure', at), source.indexOf('</figure>', at) + '</figure>'.length);
}

export const drawing = (id, title, caption) =>
  `<figure class="x-drawing" data-drawing="${id}" data-title="${title}"><figcaption>${caption}</figcaption></figure>`;

const escape = (sql) => sql.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

// `task`, `hints` e `explain` são HTML; `starter`, `solution`, `verify` e `target`, SQL.
export function exercise({ id, title, level, check, attributes = '', task, starter = '', hints = [], solution, verify, target, explain }) {
  const sql = (name, text) => (text ? `<pre class="x-${name}" hidden>${escape(text)}</pre>` : '');
  return `<div class="x-ex" id="${id}" data-check="${check}" data-level="${level}" ${attributes}>`
    + `<div class="x-ex-head"><span class="x-ex-num">Exercício ${id.split('-e')[1]}</span><span class="x-ex-title">${title}</span></div>`
    + `<div class="x-task">${task}</div><pre class="x-starter" hidden>${escape(starter)}</pre>`
    + `<template class="x-hints">${hints.map((hint) => `<div class="x-hint">${hint}</div>`).join('')}</template>`
    + sql('solution', solution) + sql('verify', verify) + sql('target', target)
    + `<template class="x-explain">${explain}</template></div>`;
}

// `right` é a alternativa certa; a posição dela na tela sai do id (`placeCorrectOption`).
export function quiz({ id, question, right, wrong, why }) {
  const options = [right, ...wrong].map((text, i) =>
    `<button type="button" class="x-opt"${i === 0 ? ' data-c="1"' : ''}><span class="x-opt-key">${'ABCD'[i]}</span><span class="x-opt-text">${text}</span></button>`);
  return `<div class="x-quiz" id="${id}"><div class="x-quiz-label">Pergunta rápida</div><div class="x-q">${question}</div>`
    + `<div class="x-opts">${options.join('')}</div><template class="x-why">${why}</template></div>`;
}

export const example = ({ id, title, sql, mode = 'rollback', attributes = '' }) =>
  `<div class="x-example" id="${id}" data-mode="${mode}" ${attributes}><div class="x-title">${title}</div><pre class="x-src">${escape(sql)}</pre></div>`;
