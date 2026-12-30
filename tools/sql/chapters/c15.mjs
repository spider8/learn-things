import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c15-1: o plano parado vira um plano que pede linhas
  {
    // O native.mjs já corrigiu a conta dentro deste SVG.
    find: svgFigure('Árvore de um plano com Nested Loop: o nó raiz pede linhas aos filhos, o filho interno é executado uma vez por linha do externo')
      .replace('total de linhas do interno = rows × loops = 2.07 × 2000 ≈ 4134', 'linhas do interno = rows × loops = 2.07 × 2000 ≈ 4140 (o exato é 4134)'),
    replace: drawing('plan-on-demand', 'Um plano pedindo linhas', 'Um plano real deste capítulo (seções 3 e 5). O <code>EXPLAIN</code> mostra os números de cada nó <strong>por execução</strong>; o campo <code>loops</code> diz quantas vezes ele executou. Dependendo da amostra do <code>ANALYZE</code>, o lado interno aparece como <code>Index Scan</code> ou como <code>Bitmap Heap Scan</code> sobre um <code>Bitmap Index Scan</code>; o raciocínio é o mesmo.'),
  },
  { find: `<p>Este é o plano da figura. Leia os pares`, replace: `<p>Este é o plano da figura da seção 1. Leia os pares` },

  // c15-4: o histograma em que se mexe, e o terceiro chute
  {
    find: `<div class="x-example" id="c15-x13" data-mode="rollback">`,
    replace: `${drawing('histogram-selectivity', 'De um histograma e de uma lista saem as linhas esperadas', 'Para <code>&lt;</code>, o planner conta baldes; para <code>=</code>, olha a lista dos mais comuns, e quem está fora dela recebe a média.')}

<div class="x-example" id="c15-x13" data-mode="rollback">`,
  },
  {
    find: `o planner usa constantes fixas: 0,5% para igualdade, 33% para desigualdade, 0,5% para <code>LIKE</code> sem prefixo.`,
    replace: `o planner usa constantes fixas: 0,5% para igualdade, 33% para desigualdade com um lado só, 0,5% para um intervalo com os dois lados (<code>BETWEEN</code>) e 0,5% para <code>LIKE</code> sem prefixo.`,
  },
  {
    find: `EXPLAIN SELECT * FROM sem_stats WHERE v &gt; 3;   -- 1/3

ANALYZE sem_stats;`,
    replace: `EXPLAIN SELECT * FROM sem_stats WHERE v &gt; 3;   -- 1/3
EXPLAIN SELECT * FROM sem_stats WHERE v BETWEEN 3 AND 5;   -- 0,5% de novo

ANALYZE sem_stats;`,
  },
  {
    find: `<p>Antes do <code>ANALYZE</code>: cerca de 250 linhas (0,5%) e 16,7 mil (1/3). Depois: perto das 5 mil e 30 mil reais.`,
    replace: `<p>Antes do <code>ANALYZE</code>: cerca de 250 linhas (0,5%) na igualdade, 16,7 mil (1/3) na desigualdade e outra vez 250 no <code>BETWEEN</code>, embora ele pegue 15 mil linhas. Depois: perto das 5 mil e 30 mil reais.`,
  },

  // c15-5: a hipótese de independência desenhada, e o que a estimativa decide
  {
    find: `<div class="x-example" id="c15-x15" data-mode="rollback">`,
    replace: `${drawing('independence-grid', 'Cidade por UF: o que o planner supõe e o que existe', 'Multiplicar as frações espalha as linhas por toda a grade. Na tabela, cada cidade mora numa UF só. Clique numa célula para comparar os dois números.')}

<div class="x-example" id="c15-x15" data-mode="rollback">`,
  },
  {
    find: `Veja de novo o plano da seção 3, e depois o que acontece quando o planner passa a saber a verdade.</p>`,
    replace: `A figura mostra as duas contas que o planner compara para o join da seção 3: cada curva é o custo de um método conforme o número de clientes que passam no filtro.</p>

${drawing('estimate-picks-the-join', 'O planner escolhe a curva mais baixa onde acredita estar', 'Com a estimativa de 189 clientes, ganha o <code>Nested Loop</code>; com a verdadeira, 2.000, o <code>Hash Join</code>. Arraste a linha laranja para dar ao planner outra estimativa.')}

<p>O plano ruim não vem de uma conta errada. Ele vem de uma conta certa feita no ponto errado: as curvas se cruzam perto de 270 clientes, o planner acredita estar antes do cruzamento e a consulta está depois. Um erro do mesmo tamanho longe do cruzamento não mudaria plano nenhum.</p>`,
  },
  {
    find: `Repare que nada no SQL mudou, nenhum índice foi criado: só o conhecimento do planner sobre os dados.</p>`,
    replace: `Repare que nada no SQL mudou, nenhum índice foi criado: só o conhecimento do planner sobre os dados.</p>

<p>Falta olhar o relógio, que o <code>TIMING OFF</code> com <code>SUMMARY OFF</code> escondeu. O próximo exemplo roda os dois métodos com as estatísticas em dia, primeiro com 2 mil clientes no lado externo e depois com 17 mil:</p>

<div class="x-example" id="c15-x35" data-mode="rollback"><div class="x-title">Os dois joins, medidos com o relógio</div><pre class="x-src">CREATE STATISTICS st_cidade_uf (dependencies, ndistinct, mcv) ON cidade, uf FROM clientes_g;
ANALYZE clientes_g;

-- 2 mil clientes: a escolha do planner e, depois, o Nested Loop à força
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
SELECT c.id, p.valor FROM clientes_g c JOIN pedidos_g p ON p.cliente_id = c.id
WHERE c.cidade = 'Cidade 07' AND c.uf = 'SC';

SET enable_hashjoin = off;
SET enable_mergejoin = off;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
SELECT c.id, p.valor FROM clientes_g c JOIN pedidos_g p ON p.cliente_id = c.id
WHERE c.cidade = 'Cidade 07' AND c.uf = 'SC';

-- 17 mil clientes: os mesmos dois planos
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
SELECT c.id, p.valor FROM clientes_g c JOIN pedidos_g p ON p.cliente_id = c.id
WHERE c.segmento = 'pme';

RESET enable_hashjoin;
RESET enable_mergejoin;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
SELECT c.id, p.valor FROM clientes_g c JOIN pedidos_g p ON p.cliente_id = c.id
WHERE c.segmento = 'pme';</pre></div>

<p>Com 2 mil clientes, o <code>Nested Loop</code> ainda termina antes: uns 7 ms contra 13 ms, lendo 10.933 páginas contra 2.497. A tabela inteira está na memória, e visitar uma página que já está em cache custa quase nada. O planner faz outra suposição: para ele, uma leitura fora de ordem vale quatro em sequência (<code>random_page_cost = 4</code>), como quando parte delas vem do disco. Com 17 mil clientes a troca já se paga até com tudo em cache: 25 ms e 83.275 páginas contra 17 ms e as mesmas 2.497.</p>
<p>O que a estimativa certa compra, então, é um plano que não desanda quando os dados crescem. O <code>Hash Join</code> lê as duas tabelas uma vez, com qualquer número de clientes. O <code>Nested Loop</code> paga por cliente, e numa tabela maior que a memória cada visita pode virar uma leitura de disco. O capítulo 16 tem um caso em que o mesmo tipo de erro já pesa aqui: 40 mil voltas onde o planner esperava uma, 400 mil páginas contra 1.245 e quatro vezes mais tempo.</p>`,
  },

  // c15-10: a regra das cinco execuções
  {
    find: `<div class="x-example" id="c15-x32" data-mode="rollback">`,
    replace: `${drawing('generic-plan-switch', 'A sexta execução decide', 'A sexta execução compara o custo do genérico com a média das cinco primeiras. Quem chegou antes decide o plano de todo mundo.')}

<div class="x-example" id="c15-x32" data-mode="rollback">`,
  },
  // c15-e20: prever a decisão, em vez de só contar
  {
    find: `<span class="x-ex-title">Contando planos</span>`,
    replace: `<span class="x-ex-title">Quem decide o plano?</span>`,
  },
  {
    find: `<p>Comece com <code>DEALLOCATE ALL</code>. Prepare <code>PREPARE q(int) AS SELECT count(*) FROM pedidos_g WHERE cliente_id = $1</code> e execute-o 7 vezes, com o valor <code>50000</code> em todas. Por fim, devolva <code>generic_plans</code> e <code>custom_plans</code> de <code>pg_prepared_statements</code> para <code>q</code>.</p>`,
    replace: `<p>Comece com <code>DEALLOCATE ALL</code>. Prepare duas vezes a consulta desta seção, <code>SELECT sum(valor) FROM pedidos_g WHERE status = $1</code>, com os nomes <code>a</code> e <code>b</code>. Nas cinco primeiras execuções, <code>a</code> recebe <code>'entregue'</code> quatro vezes e <code>'estornado'</code> uma; <code>b</code> recebe <code>'entregue'</code> três vezes e <code>'estornado'</code> duas. Depois execute cada uma mais duas vezes com <code>'estornado'</code>.</p><p>Antes de rodar, preveja em qual delas o plano genérico entra. Por fim, devolva <code>name</code>, <code>generic_plans</code> e <code>custom_plans</code> de <code>pg_prepared_statements</code>, em ordem de <code>name</code>.</p>`,
  },
  {
    find: `<div class="x-hint">Sete linhas <code>EXECUTE q(50000);</code> e depois o <code>SELECT</code> em <code>pg_prepared_statements WHERE name = 'q'</code>.</div>`,
    replace: `<div class="x-hint">O genérico custa 2.970. Um <code>'entregue'</code> custa cerca de 4.607 e um <code>'estornado'</code>, cerca de 273. Faça a média das cinco primeiras de cada uma.</div><div class="x-hint">São sete linhas <code>EXECUTE a('…');</code>, sete <code>EXECUTE b('…');</code> e o <code>SELECT</code> em <code>pg_prepared_statements</code> no fim.</div>`,
  },
  {
    find: `PREPARE q(int) AS SELECT count(*) FROM pedidos_g WHERE cliente_id = $1;
EXECUTE q(50000);
EXECUTE q(50000);
EXECUTE q(50000);
EXECUTE q(50000);
EXECUTE q(50000);
EXECUTE q(50000);
EXECUTE q(50000);
SELECT generic_plans, custom_plans FROM pg_prepared_statements WHERE name = 'q';`,
    replace: `PREPARE a(text) AS SELECT sum(valor) FROM pedidos_g WHERE status = $1;
PREPARE b(text) AS SELECT sum(valor) FROM pedidos_g WHERE status = $1;
EXECUTE a('entregue');
EXECUTE a('entregue');
EXECUTE a('entregue');
EXECUTE a('entregue');
EXECUTE a('estornado');
EXECUTE a('estornado');
EXECUTE a('estornado');
EXECUTE b('entregue');
EXECUTE b('entregue');
EXECUTE b('entregue');
EXECUTE b('estornado');
EXECUTE b('estornado');
EXECUTE b('estornado');
EXECUTE b('estornado');
SELECT name, generic_plans, custom_plans FROM pg_prepared_statements ORDER BY name;`,
  },
  {
    find: `<p>5 customizados e 2 genéricos: para <code>cliente_id = $1</code>, o plano genérico estima com a seletividade média (poucas linhas, como um cliente qualquer), parecida com a de <code>50000</code>, e o genérico não é mais caro que os customizados. Agora faça as 5 primeiras execuções com <code>q(1)</code>: os customizados são caros (o cliente 1 tem milhares de pedidos), o genérico, que estima 4 ou 5 linhas, parece barato em comparação, e entra na 6ª do mesmo jeito. Para o cliente 1, o plano genérico subestima as linhas em mil vezes. Aqui o efeito é pequeno porque o plano é um <code>Index Only Scan</code> de qualquer forma; numa consulta com joins, essa subestimativa escolheria nested loops para o cliente que mais compra. Statements`,
    replace: `<p>Em <code>a</code>, 2 genéricos e 5 customizados; em <code>b</code>, nenhum genérico e 7 customizados. A média de <code>a</code> é (4 × 4.607 + 273) ÷ 5, cerca de 3.740, acima dos 2.970 do genérico: ele parece barato e entra na 6ª execução. A de <code>b</code> é (3 × 4.607 + 2 × 273) ÷ 5, cerca de 2.873, abaixo dele. As duas consultas têm o mesmo SQL e, da 6ª em diante, recebem o mesmo <code>'estornado'</code>. Um único valor trocado nas cinco primeiras decidiu quem usaria o índice e quem não usaria. Em <code>b</code>, cada <code>'estornado'</code> novo ainda baixa a média, e o genérico fica cada vez mais longe de entrar. Statements`,
  },
  // c15-e21: o que olhar nos dois planos
  {
    find: `<p>Confirmação: reproduzir a sequência (5 execuções, depois a 6ª), comparar os dois <code>EXPLAIN ANALYZE</code> de <code>'estornado'</code> (o primeiro com o valor no plano, o segundo com <code>$1</code>) e ver <code>generic_plans</code> crescer em <code>pg_prepared_statements</code>.`,
    replace: `<p>Confirmação: reproduzir a sequência (5 execuções, depois a 6ª), comparar os dois <code>EXPLAIN ANALYZE</code> de <code>'estornado'</code> (o primeiro com o valor no plano, o segundo com <code>$1</code>) e ver <code>generic_plans</code> crescer em <code>pg_prepared_statements</code>. Aqui os dois leem quase as mesmas páginas, pouco mais de 200, e terminam em poucos milissegundos. O que denuncia o segundo é <code>Rows Removed by Filter: 18982</code>: ele anda pela chave primária de trás para frente e joga fora 18.982 linhas até juntar 20 estornados. No servidor lento da história, eram essas linhas que estavam no disco.`,
  },

  // c15-2: o custo do índice já está desenhado no capítulo 14
  {
    find: `<p>Para um <code>Index Scan</code>, a fórmula é bem mais complicada (veja <code>cost_index</code> e <code>btcostestimate</code> no código do PostgreSQL), mas a estrutura é:`,
    replace: `<p>Para um <code>Index Scan</code>, o que decide é se as linhas pedidas estão juntas no arquivo: a <a href="#c14-10">figura do capítulo 14</a> põe as curvas de uma coluna correlacionada e de uma espalhada lado a lado. A conta (<code>cost_index</code> e <code>btcostestimate</code>, no código do PostgreSQL) soma estas parcelas:`,
  },
  // c15-5: mcv veio depois dos outros dois tipos
  {
    find: `<li><code>mcv</code>: uma lista de combinações mais comuns com suas frequências.`,
    replace: `<li><code>mcv</code> (desde o PostgreSQL 12): uma lista de combinações mais comuns com suas frequências.`,
  },
];
