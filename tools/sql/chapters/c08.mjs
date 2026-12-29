import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c08-4: a moldura anda
  {
    find: svgFigure('ROWS, RANGE e GROUPS com 1 PRECEDING AND CURRENT ROW'),
    replace: drawing('window-frame', 'A moldura de cada linha', 'A moldura é o pedaço da partição que a função enxerga. <code>ROWS</code> conta linhas, <code>RANGE</code> mede distância no valor, <code>GROUPS</code> conta grupos de empate. Troque a unidade e os limites, e avance a linha atual. Nas vendas por dia, 7 linhas e 7 dias dão médias diferentes.'),
  },
  // c08-e24: um índice que inclui `valor` dá Index Only Scan, melhor que o do gabarito
  { find: 'id="c08-e24" data-check="plan" data-level="2" data-expect="Index Scan" data-forbid="Sort"', replace: 'id="c08-e24" data-check="plan" data-level="2" data-expect="Index" data-forbid="Sort|Seq Scan"' },
  // c08-1: o resumo no lugar das linhas, ou ao lado delas
  {
    find: '<p>A cláusula <code>OVER (…)</code> é o que faz de uma função uma window function.',
    replace: drawing('window-vs-group-by', 'O resumo no lugar das linhas, ou ao lado delas', 'O <code>GROUP BY</code> troca as linhas pelo resumo; a janela põe o resumo ao lado de cada linha.')
      + '\n\n<p>A cláusula <code>OVER (…)</code> é o que faz de uma função uma window function.',
  },
  // c08-2: a definição valia só na ordem crescente
  {
    find: 'fração de linhas com valor ≤ o da linha (incluindo os empatados)',
    replace: 'fração de linhas que vêm antes desta na ordem da janela, ou empatam com ela',
  },
  {
    find: 'Nenhuma das três está errada; elas respondem perguntas diferentes.</p>\n',
    replace: 'Nenhuma das três está errada; elas respondem perguntas diferentes.</p>\n\n'
      + drawing('ranking-ties', 'O mesmo corte em três numerações', 'Sem empate, os três são iguais. Com empate, o corte decide quem entra. Arraste o corte e compare as contagens.') + '\n',
  },
  // c08-7: a diferença que fica constante, vista no calendário
  {
    find: 'Essa diferença vira a chave do <code>GROUP BY</code>:</p>\n',
    replace: 'Essa diferença vira a chave do <code>GROUP BY</code>.</p>\n\n'
      + drawing('gaps-and-islands', 'Dias seguidos caem no mesmo lugar', 'Dias seguidos, menos números seguidos, dão sempre a mesma data. Essa data vira a chave do grupo. A outra técnica, marcar e somar, vem logo abaixo no texto.')
      + '\n\n<p>Em SQL, a chave é uma subtração:</p>\n',
  },
  {
    find: `<a href="#c07-4">capítulo 7</a>) pode ser mais rápido`,
    replace: `<a href="#c05-8">capítulo 5</a>) pode ser mais rápido`,
  },
  {
    find: `pelo motivo da seção 4: dentro`,
    replace: `pelo motivo da seção 1: dentro`,
  },
];
