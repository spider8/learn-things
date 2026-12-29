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
