import { readFileSync } from 'node:fs';
import { drawing, svgFigure } from './marks.mjs';

const html = readFileSync(new URL('../sources/guide.html', import.meta.url), 'utf8');
const name = html.indexOf('NOT IN com subconsulta que pode ter NULL', html.indexOf('id="c09-5"'));
const trap = html.slice(html.lastIndexOf('<aside', name), html.indexOf('</aside>', name) + '</aside>\n\n'.length);

// Reescritas do capítulo 9 que mudam a teoria e as figuras. As correções de fatos continuam em native.mjs.
export const edits = [
  {
    find: svgFigure('Multiplicidades nas operações de conjunto'),
    replace: drawing('multiset-copies', 'Cópias que se cancelam', 'Com <code>ALL</code>, as cópias se cancelam uma a uma. Sem <code>ALL</code>, uma cópia em B apaga todas as de A.'),
  },
  // c09-5: a armadilha do NOT IN já é do capítulo 1; aqui fica só o que ela muda na escolha
  {
    find: '<div class="x-example" id="c09-x28" data-mode="rollback">',
    replace: drawing('five-ways-to-exclude', 'Cinco formas, a mesma entrada', 'Cinco jeitos de dizer “está em A e não em B”: três respostas diferentes e uma vazia. O que muda é o que fazem com repetição e com <code>NULL</code>.')
      + '\n\n<div class="x-example" id="c09-x28" data-mode="rollback">',
  },
  {
    find: ' E <code>NOT IN</code> devolve nada (o <code>array_agg</code> de zero linhas é <code>NULL</code>): para cada valor de A, <code>x NOT IN (2, NULL)</code> vale <code>x &lt;&gt; 2 AND x &lt;&gt; NULL</code>, que nunca é verdadeiro.</p>',
    replace: ' E <code>NOT IN</code> devolve nada (o <code>array_agg</code> de zero linhas é <code>NULL</code>), pela armadilha do capítulo 1: basta um <code>NULL</code> na subconsulta. Prefira <code>NOT EXISTS</code> para anti-join e <code>EXCEPT</code> quando a semântica de conjunto for a desejada.</p>',
  },
  { find: trap, replace: '' },
  // c09-6: o que cada método enxerga
  {
    find: '<p>Repare nos ids 14 (removido) e 36 (inserido): os dois se chamam “Fone com fio”.',
    replace: drawing('table-diff', 'O que cada método enxerga', 'O <code>EXCEPT</code> compara linhas inteiras; o <code>FULL JOIN</code> compara pela chave e sabe dizer o que mudou.')
      + '\n\n<p>Repare nos ids 14 (removido) e 36 (inserido): os dois se chamam “Fone com fio”.',
  },
  {
    find: `(voltaremos a ele na última seção)`,
    replace: `(voltaremos a ele na seção 7)`,
  },
];
