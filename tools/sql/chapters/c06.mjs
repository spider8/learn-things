import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c06-1: a exceção não é só o count(*), e as três regras saem de uma ideia
  {
    find: '<li><strong>Agregados ignoram <code>NULL</code></strong>. <code>sum(x)</code>, <code>avg(x)</code>, <code>max(x)</code> e <code>count(x)</code> só consideram as linhas em que <code>x</code> não é nulo. A exceção é <code>count(*)</code>, que conta linhas, não valores.</li>',
    replace: '<li><strong>A maioria dos agregados ignora <code>NULL</code></strong>. <code>sum</code>, <code>avg</code>, <code>min</code>, <code>max</code>, <code>string_agg</code> e <code>count(x)</code> só consideram as linhas em que <code>x</code> não é nulo. <code>count(*)</code> conta linhas, não valores, e os que montam uma coleção (<code>array_agg</code>, <code>json_agg</code>, <code>jsonb_agg</code>) guardam o <code>NULL</code>.</li>',
  },
  {
    find: 'um conjunto vazio produz zero grupos, logo zero linhas.</li>\n</ol>\n',
    replace: `um conjunto vazio produz zero grupos, logo zero linhas.</li>
</ol>

<h3>Um estado que muda a cada linha</h3>
<p>As duas primeiras regras saem de uma ideia só. Para cada grupo, o PostgreSQL mantém um <strong>estado</strong>. Cada linha que chega passa por uma <strong>função de transição</strong>, que recebe o estado e o valor e devolve o estado novo. No fim, uma <strong>função final</strong>, quando existe, transforma o estado em resultado. As linhas não ficam guardadas.</p>

<table>
<thead><tr><th>Agregado</th><th>Estado inicial</th><th>O que a transição faz</th><th>Função final</th></tr></thead>
<tbody>
<tr><td><code>count(*)</code>, <code>count(x)</code></td><td><code>0</code></td><td>Soma 1.</td><td>Não tem.</td></tr>
<tr><td><code>sum(int)</code></td><td><code>NULL</code></td><td>Soma o valor.</td><td>Não tem.</td></tr>
<tr><td><code>max(int)</code></td><td><code>NULL</code></td><td>Fica com o maior dos dois.</td><td>Não tem.</td></tr>
<tr><td><code>avg(int)</code></td><td><code>{0,0}</code></td><td>Soma 1 à contagem e o valor à soma.</td><td>Divide a soma pela contagem.</td></tr>
<tr><td><code>array_agg(x)</code></td><td><code>NULL</code></td><td>Acrescenta o valor à lista.</td><td>Monta o array.</td></tr>
</tbody>
</table>

${drawing('aggregate-state', 'O estado de cada agregado', 'Cada agregado é uma caixa que muda a cada linha. Sem linhas, o resultado é o estado inicial: 0 no <code>count</code>, <code>NULL</code> nos outros.')}

<p>Assim as regras deixam de ser uma lista para decorar. <code>sum</code> de nada é <code>NULL</code>, e <code>count</code> de nada é 0, porque esses são os estados iniciais. <code>count(x)</code>, <code>max</code> e <code>avg</code> pulam o <code>NULL</code> porque a transição deles é declarada <code>STRICT</code>: com um argumento nulo, ela nem é chamada. A de <code>array_agg</code> não é, e por isso o <code>NULL</code> entra na lista.</p>

<p>O estado explica também o custo e um erro comum. A memória de uma agregação cresce com o número de grupos, e não com o de linhas (seção 12); a exceção é <code>array_agg</code> e parentes, cujo estado aumenta a cada linha. E a média das médias de várias lojas sai errada porque o <code>avg</code> de cada loja já jogou fora a contagem. Para juntar resultados parciais, guarde <code>sum</code> e <code>count</code>, que é o que o próprio <code>avg</code> faz. O catálogo mostra essas peças:</p>

<div class="x-example" id="c06-x44" data-mode="rollback"><div class="x-title">As peças de um agregado, no catálogo</div><pre class="x-src">SELECT aggfnoid::regprocedure AS agregado, agginitval AS estado_inicial,
       aggtransfn AS transicao, p.proisstrict AS transicao_strict,
       aggfinalfn AS funcao_final
FROM pg_aggregate a
JOIN pg_proc p ON p.oid = a.aggtransfn
WHERE aggfnoid IN ('count()'::regprocedure, 'count("any")'::regprocedure,
                   'sum(int)'::regprocedure, 'max(int)'::regprocedure,
                   'avg(int)'::regprocedure, 'array_agg(anynonarray)'::regprocedure)
ORDER BY aggfnoid::regprocedure::text;</pre></div>

<p>Um <code>-</code> na última coluna quer dizer que não há função final. A transição de <code>sum(int)</code> não é <code>STRICT</code>, mas o efeito é o mesmo: ela é chamada com o <code>NULL</code> e devolve o estado como estava.</p>

<h3>As formas de count</h3>
`,
  },
  // c06-4: as margens
  {
    find: svgFigure('Os três níveis de um ROLLUP (mes, metodo)'),
    replace: drawing('rollup-margins', 'As margens que cada forma calcula', 'O <code>ROLLUP</code> calcula as margens de um lado só, na ordem em que você escreveu as colunas. O <code>CUBE</code> calcula as duas. Os valores são os da consulta abaixo, sem os centavos; toque numa célula para ver a linha que sai dela.'),
  },
  {
    find: 'que têm o mesmo <code>cupom = NULL</code> por outro motivo.</p>\n',
    replace: 'que têm o mesmo <code>cupom = NULL</code> por outro motivo.</p>\n\n<p>Os conjuntos também se combinam. <code>GROUP BY uf, ROLLUP (mes)</code> é o produto dos dois: <code>uf</code> entra em cada conjunto do <code>ROLLUP</code>, e saem <code>(uf, mes)</code> e <code>(uf)</code>, sem total geral. Quando a combinação repete um conjunto, como em <code>ROLLUP (a), ROLLUP (a)</code>, as linhas dele saem repetidas. <code>GROUP BY DISTINCT</code> (PostgreSQL 14) elimina os conjuntos iguais.</p>\n',
  },
  // c06-9: a posição de um percentil
  {
    find: 'use <code>percentile_disc</code>.</p>\n\n<div class="x-example" id="c06-x33"',
    replace: 'use <code>percentile_disc</code>. A figura usa os oito salários do departamento de Operações:</p>\n\n'
      + drawing('percentile-position', 'A posição de um percentil', 'O <code>cont</code> mede a posição e interpola; o <code>disc</code> devolve um valor que existe. A média não é a mediana: dois ou três salários altos bastam para puxá-la.')
      + '\n\n<div class="x-example" id="c06-x33"',
  },
  // c06-11: o fan-out é do capítulo 5; aqui fica o DISTINCT dentro do agregado
  {
    find: `<p>O capítulo 5 mostrou o fan-out: juntar dois filhos do mesmo pai multiplica as linhas. Na agregação, o sintoma é um número plausível e errado. O remendo mais comum é <code>count(DISTINCT …)</code>; ele conserta contagens, mas não somas, e cobra um preço. Veja as três versões de “pedidos e itens por cliente”:</p>

<div class="x-example" id="c06-x39" data-mode="rollback"><div class="x-title">Contagem dupla, remendo e correção</div><pre class="x-src">-- 1. Ingênua: pedidos contados uma vez por item
SELECT p.cliente_id, count(p.id) AS pedidos, count(*) AS itens
FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
WHERE p.cliente_id &lt;= 3
GROUP BY p.cliente_id ORDER BY 1;

-- 2. Remendo: count(DISTINCT) na entidade que foi replicada
SELECT p.cliente_id, count(DISTINCT p.id) AS pedidos, count(*) AS itens
FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
WHERE p.cliente_id &lt;= 3
GROUP BY p.cliente_id ORDER BY 1;

-- 3. Correção: agregar itens por pedido antes de subir para o cliente
SELECT p.cliente_id, count(*) AS pedidos, sum(n.itens) AS itens
FROM pedidos p
JOIN (SELECT pedido_id, count(*) AS itens FROM itens_pedido GROUP BY pedido_id) n ON n.pedido_id = p.id
WHERE p.cliente_id &lt;= 3
GROUP BY p.cliente_id ORDER BY 1;</pre></div>

<p>As versões 2 e 3 concordam. A diferença está no custo e na extensibilidade. <code>count(DISTINCT)</code> obriga o PostgreSQL a deduplicar cada grupo, o que historicamente significa ordenar a entrada (o <code>HashAggregate</code> não implementa <code>DISTINCT</code> dentro de agregados). E se amanhã alguém pedir a soma do valor dos pedidos, a versão 2 não tem conserto, enquanto a 3 só ganha mais uma coluna.</p>`,
    replace: `<p>O capítulo 5 mostrou o fan-out e a correção: agregar cada filho antes de juntar (seção 5, com figura). Aqui interessa o remendo mais comum, o <code>DISTINCT</code> dentro do agregado: o que ele conserta, o que ele estraga e quanto custa. As duas consultas juntam pedidos com itens, o que repete cada pagamento uma vez por item:</p>

<div class="x-example" id="c06-x39" data-mode="rollback"><div class="x-title">O remendo acerta por cliente e erra por método</div><pre class="x-src">-- 1. Por cliente: as duas colunas de dinheiro batem
SELECT p.cliente_id,
       count(DISTINCT p.id)   AS pedidos,
       sum(DISTINCT pg.valor) AS com_distinct,
       (SELECT sum(x.valor) FROM pagamentos x JOIN pedidos y ON y.id = x.pedido_id
        WHERE y.cliente_id = p.cliente_id) AS certo
FROM pedidos p
JOIN itens_pedido i ON i.pedido_id = p.id
JOIN pagamentos pg  ON pg.pedido_id = p.id
WHERE p.cliente_id &lt;= 3
GROUP BY p.cliente_id
ORDER BY p.cliente_id;

-- 2. Por método: o mesmo remendo perde dinheiro
SELECT pg.metodo,
       count(DISTINCT pg.pedido_id) AS pagamentos,
       sum(DISTINCT pg.valor)       AS com_distinct,
       (SELECT sum(x.valor) FROM pagamentos x WHERE x.metodo = pg.metodo) AS certo
FROM pagamentos pg
JOIN itens_pedido i ON i.pedido_id = pg.pedido_id
GROUP BY pg.metodo
ORDER BY pg.metodo;</pre></div>

<p>Nenhum cliente da loja tem dois pagamentos do mesmo valor, e por cliente o <code>sum(DISTINCT)</code> acerta. É assim que ele passa nos testes. Por método os grupos são maiores, há valores iguais dentro deles, e cada repetição some da soma: nos boletos faltam quase 58 mil reais. <code>count(DISTINCT p.id)</code> não corre esse risco porque compara chaves, e duas chaves iguais são sempre a mesma linha repetida. Dois valores iguais podem ser dois pagamentos.</p>

<p>Mesmo onde acerta, o <code>DISTINCT</code> tem um preço. Ele obriga o PostgreSQL a eliminar repetidos dentro de cada grupo, e o <code>HashAggregate</code> não faz isso: a entrada precisa chegar ordenada.</p>`,
  },
  // c06-12: as caixas abertas ao mesmo tempo
  {
    find: 'combinando várias hashes (e eventualmente uma ordenação) numa leitura.</li>\n</ul>\n',
    replace: 'combinando várias hashes (e eventualmente uma ordenação) numa leitura.</li>\n</ul>\n\n'
      + drawing('hash-vs-sorted-aggregate', 'Quantas caixas ficam abertas', 'O hash abre uma caixa por grupo; a ordenação precisa de uma só, porque o grupo termina quando a chave muda. As oito linhas são inventadas.') + '\n',
  },
  {
    find: '<li>Agregados ignoram <code>NULL</code>; <code>count(*)</code> conta linhas,',
    replace: '<li>Um agregado é um estado que muda a cada linha. <code>sum</code>, <code>avg</code>, <code>min</code>, <code>max</code> e <code>string_agg</code> ignoram <code>NULL</code>; <code>array_agg</code> e <code>json_agg</code> o guardam. <code>count(*)</code> conta linhas,',
  },
  {
    find: `Veja na última seção.`,
    replace: `Veja na seção 12.`,
  },
  {
    find: `(ou o visibility map)`,
    replace: `(ou o <a href="#c19-7">visibility map</a>, que marca as páginas onde tudo é visível)`,
  },
];
