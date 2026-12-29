// O `find` de uma edição que troca uma figura em SVG do original por um desenho do app. O trecho inteiro tem
// milhares de caracteres: aqui ele sai do `guide.html` pelo rótulo (`aria-label`) da figura.
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../sources/guide.html', import.meta.url), 'utf8');

export function svgFigure(label) {
  const at = html.indexOf(`aria-label="${label}"`);
  const start = html.lastIndexOf('<figure', at), end = html.indexOf('</figure>', at);
  if (at < 0 || start < 0 || end < 0) throw new Error(`figura não encontrada: ${label}`);
  return html.slice(start, end + '</figure>'.length);
}

export const drawing = (id, title, caption) =>
  `<figure class="x-drawing" data-drawing="${id}" data-title="${title}"><figcaption>${caption}</figcaption></figure>`;

const escape = (text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

// Um exercício novo, no formato do original. `task`, `hints` e `explain` são HTML; `solution`, `starter` e `verify`, SQL.
export function exercise({ id, number, title, level, check, attributes = '', task, starter = '', hints = [], solution, verify, explain }) {
  return `<div class="x-ex" id="${id}" data-check="${check}" data-level="${level}"${attributes && ` ${attributes}`}><div class="x-ex-head"><span class="x-ex-num">Exercício ${number}</span><span class="x-ex-title">${title}</span></div>`
    + `<div class="x-task">${task}</div><pre class="x-starter" hidden>${escape(starter)}</pre>`
    + `<template class="x-hints">${hints.map((hint) => `<div class="x-hint">${hint}</div>`).join('')}</template>`
    + `<pre class="x-solution" hidden>${escape(solution)}</pre>${verify ? `<pre class="x-verify" hidden>${escape(verify)}</pre>` : ''}`
    + `<template class="x-explain">${explain}</template></div>`;
}

// Uma pergunta rápida nova. A primeira alternativa é a certa; a letra na tela sai do id (`placeCorrectOption`).
export function quiz({ id, question, right, wrong, why }) {
  const option = (text, i) => `<button type="button" class="x-opt"${i ? '' : ' data-c="1"'}><span class="x-opt-key">${'ABCDEF'[i]}</span><span class="x-opt-text">${text}</span></button>`;
  return `<div class="x-quiz" id="${id}"><div class="x-quiz-label">Pergunta rápida</div><div class="x-q">${question}</div>`
    + `<div class="x-opts">${[right, ...wrong].map(option).join('')}</div><template class="x-why">${why}</template></div>`;
}
