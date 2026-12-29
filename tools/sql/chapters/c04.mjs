import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c04-1: a ordem lógica, com a tabela de cada etapa
  {
    find: svgFigure('Pipeline lógico de uma consulta SELECT'),
    replace: drawing('logical-order', 'A ordem lógica de uma consulta', 'A mesma consulta, na ordem em que ela é avaliada. As linhas somem no <code>WHERE</code>, viram montes no <code>GROUP BY</code> e voltam a ser linhas no <code>SELECT</code>, que é onde os aliases nascem. São dez pedidos da loja, com limites menores que os do exemplo abaixo.')
      + '\n\n<p>Três etapas não estão no desenho porque a consulta não as usa. As window functions são calculadas entre o <code>HAVING</code> e o <code>SELECT</code>. O <code>DISTINCT</code> elimina as linhas de saída repetidas, logo depois do <code>SELECT</code>. <code>UNION</code>, <code>INTERSECT</code> e <code>EXCEPT</code> juntam resultados prontos, antes do <code>ORDER BY</code>.</p>',
  },
  // c04-2: o filtro no ON e no WHERE
  {
    find: '<p>A segunda consulta só devolve clientes que têm algum pedido cancelado: os clientes sem pedido cancelado foram descartados pelo <code>WHERE</code>. O PostgreSQL percebe isso',
    replace: '<p>A segunda consulta só devolve clientes que têm algum pedido cancelado: os clientes sem pedido cancelado foram descartados pelo <code>WHERE</code>. Siga as linhas nas duas versões:</p>\n\n'
      + drawing('left-join-on-vs-where', 'O filtro no ON e no WHERE', 'No <code>ON</code>, a condição decide quem casa, e quem não casou volta com <code>NULL</code>. No <code>WHERE</code> ela chega depois da volta e joga fora justamente essas linhas.')
      + '\n\n<p>O PostgreSQL percebe isso',
  },
  // c04-3: por que o alias da subconsulta vale
  {
    find: 'WHERE v.valor_em_estoque &gt; 50000\nORDER BY v.valor_em_estoque DESC;</pre></div>\n',
    replace: 'WHERE v.valor_em_estoque &gt; 50000\nORDER BY v.valor_em_estoque DESC;</pre></div>\n\n<p>A segunda forma não abre uma exceção na ordem lógica. Cada <code>SELECT</code> entre parênteses tem a sua própria sequência completa, do <code>FROM</code> ao <code>LIMIT</code>, e o resultado dele entra no <code>FROM</code> de fora como uma tabela. Quando o <code>WHERE</code> de fora roda, o <code>SELECT</code> de dentro já terminou, e <code>valor_em_estoque</code> é uma coluna de <code>t</code> como outra qualquer. Isso vale para o resultado, não para o trabalho: o planner funde as duas camadas, e no plano aparece uma única leitura de <code>produtos</code>, com a conta dentro do <code>Filter</code>.</p>\n',
  },
  // c04-5: DISTINCT e window functions
  {
    find: 'Ordenar por algo que foi descartado não teria significado (qual das linhas duplicadas define a ordem?).</p>',
    replace: 'Ordenar por algo que foi descartado não teria significado (qual das linhas duplicadas define a ordem?). O <code>DISTINCT</code> também vem depois das window functions: quando ele compara as linhas, o valor que a função calculou já faz parte de cada uma.</p>',
  },
  {
    find: '<div class="x-ex" id="c04-e9"',
    replace: `<div class="x-ex" id="c04-e16" data-check="result" data-level="2" data-ordered="1"><div class="x-ex-head"><span class="x-ex-num"></span><span class="x-ex-title">Numere as UFs</span><span class="x-level" data-level="2" title="Dificuldade 2 de 3"></span></div><div class="x-task"><p>Liste as UFs em que há clientes, <strong>cada uma uma vez</strong>, numeradas em ordem alfabética a partir de 1. Ignore clientes sem UF. Colunas: <code>n</code> e <code>uf</code>, ordenadas por <code>n</code>.</p></div><pre class="x-starter" hidden>SELECT DISTINCT row_number() OVER (ORDER BY uf) AS n, uf
FROM clientes
WHERE uf IS NOT NULL
ORDER BY n;</pre><template class="x-hints"><div class="x-hint">Rode o código inicial e conte as linhas. Em que etapa a numeração é calculada, e em que etapa o <code>DISTINCT</code> compara as linhas?</div><div class="x-hint">As repetições precisam sumir <em>antes</em> da numeração: num nível de dentro, ou no <code>GROUP BY</code>, que roda antes das window functions.</div></template><pre class="x-solution" hidden>SELECT row_number() OVER (ORDER BY uf) AS n, uf
FROM (SELECT DISTINCT uf FROM clientes WHERE uf IS NOT NULL) t
ORDER BY n;</pre><template class="x-explain"><p>No código inicial, <code>row_number()</code> dá um número diferente a cada cliente, e só depois o <code>DISTINCT</code> compara os pares (<code>n</code>, <code>uf</code>). Nenhum par se repete, então ele não elimina nada. Com o <code>DISTINCT</code> na camada de dentro, a numeração recebe uma linha por UF. O <code>GROUP BY uf</code> no mesmo nível também resolve, porque os grupos se formam antes das window functions.</p></template></div>

<div class="x-ex" id="c04-e9"`,
  },
  // c04-7: o que a definição manda e o que o executor faz
  {
    find: 'cada condição foi empurrada para a tabela a que pertence, antes do join, e a subconsulta <code>(SELECT * FROM pedidos)</code> desapareceu do plano.</p>\n',
    replace: 'cada condição foi empurrada para a tabela a que pertence, antes do join, e a subconsulta <code>(SELECT * FROM pedidos)</code> desapareceu do plano. Compare quantas linhas passam em cada ponto:</p>\n\n'
      + drawing('logical-vs-physical', 'A definição e a execução', 'A ordem lógica diz qual é o resultado; o plano escolhe um caminho mais curto até ele. Descer o filtro muda o trabalho, não a resposta.') + '\n',
  },
  {
    find: ' A exceção documentada é o <code>CASE</code> em si (com ressalvas para constantes, que podem ser dobradas em tempo de planejamento).</p>',
    replace: ' O <code>CASE</code> tem duas ressalvas documentadas: uma subexpressão constante pode ser calculada já no planejamento (<code>CASE WHEN x &gt; 0 THEN x ELSE 1/0 END</code> falha sempre), e um agregado dentro dele é calculado antes.</p>',
  },
  // c04-e14: comparar com a média exata
  {
    find: `SELECT nome, uf, pedidos, media_uf
FROM (
  SELECT c.nome, c.uf, count(*) AS pedidos,
         round(avg(count(*)) OVER (PARTITION BY c.uf), 2) AS media_uf`,
    replace: `SELECT nome, uf, pedidos, round(media, 2) AS media_uf
FROM (
  SELECT c.nome, c.uf, count(*) AS pedidos,
         avg(count(*)) OVER (PARTITION BY c.uf) AS media`,
  },
  { find: 'WHERE pedidos &gt; media_uf;</pre>', replace: 'WHERE pedidos &gt; media;</pre>' },
  {
    find: ' Repare que comparamos com a média arredondada; para rigor absoluto, compare com a média sem <code>round</code> e arredonde só na saída.</p>',
    replace: ' O <code>round</code> fica só na saída: comparar com a média já arredondada erra quando a diferença é menor que meio centésimo.</p>',
  },
  {
    find: '<li>Ordem lógica: <code>FROM/JOIN → WHERE → GROUP BY → HAVING → window functions → SELECT → DISTINCT → UNION/INTERSECT/EXCEPT → ORDER BY → OFFSET/LIMIT</code>.</li>',
    replace: '<li>A ordem lógica é a da figura da seção 1: <code>FROM</code> e <code>JOIN</code>, <code>WHERE</code>, <code>GROUP BY</code>, <code>HAVING</code>, window functions, <code>SELECT</code>, <code>DISTINCT</code>, <code>UNION</code>/<code>INTERSECT</code>/<code>EXCEPT</code>, <code>ORDER BY</code> e, por fim, <code>OFFSET</code> e <code>LIMIT</code>.</li>',
  },
  {
    find: `(veremos o porquê no capítulo de MVCC)`,
    replace: `(veremos o porquê no <a href="#c19-1">capítulo 19</a>)`,
  },
  {
    find: `No capítulo de otimização veremos`,
    replace: `No <a href="#c16-5">capítulo 16</a> veremos`,
  },
];
