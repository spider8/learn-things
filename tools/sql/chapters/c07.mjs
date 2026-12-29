import { readFileSync } from 'node:fs';
import { drawing, svgFigure } from './marks.mjs';

const html = readFileSync(new URL('../sources/guide.html', import.meta.url), 'utf8');

/// O trecho do original de `from` até antes de `to`, com as correções que o native.mjs já fez nele.
function passage(from, to, ...fixes) {
  const start = html.indexOf(from), end = html.indexOf(to, start);
  if (start < 0 || end < 0) throw new Error(`trecho não encontrado: ${from.slice(0, 80)}`);
  return fixes.reduce((text, [before, after]) => text.replace(before, after), html.slice(start, end));
}

const exercise = (id, next, ...fixes) => passage(`<div class="x-ex" id="${id}"`, next, ...fixes);

// Quatro que repetem o capítulo 5 vão para o fim, como revisão: os ids ficam, e quem já os resolveu não perde nada.
const review = {
  e8: exercise('c07-e8', '<div class="x-ex" id="c07-e9"'),
  e10: exercise('c07-e10', '<div class="x-ex" id="c07-e11"'),
  e13: exercise('c07-e13', '</section>', [
    '(Eletrônicos tem só o Kindle; Casa, Livros e Computadores não têm nenhum) somem por causa do <code>CROSS JOIN</code>, que é o pedido.',
    '(Casa, Livros e Computadores) somem por causa do <code>CROSS JOIN</code>, que é o pedido; Eletrônicos aparece com uma linha só, porque tem só o Kindle.',
  ]),
  e26: exercise('c07-e26', '<div class="x-ex" id="c07-e27"'),
};

const header = (title, level) =>
  `<div class="x-ex-head"><span class="x-ex-num"></span><span class="x-ex-title">${title}</span><span class="x-level" data-level="${level}" title="Dificuldade ${level} de 3"></span></div>`;

export const edits = [
  ...Object.values(review).map((find) => ({ find, replace: '' })),

  // c07-2: a consulta de dentro rodando de novo a cada linha de fora
  {
    find: 'Com índice, pode ser perfeitamente aceitável: cada execução vira uma busca pontual.</p>\n',
    replace: 'Com índice, pode ser perfeitamente aceitável: cada execução vira uma busca pontual.</p>\n\n'
      + '<p>A figura faz o mesmo com cinco produtos de duas categorias: quais custam mais que a média da própria categoria?</p>\n\n'
      + drawing('correlated-subquery-loop', 'Quantas vezes a consulta de dentro roda', 'A subconsulta correlacionada roda de novo para cada linha de fora, com o valor daquela linha. Sem a referência para fora, roda uma vez.') + '\n',
  },
  // c07-2: dois exercícios só daqui, no lugar dos repetidos
  {
    find: '</section>\n<section class="sec" id="c07-3">',
    replace: `<div class="x-ex" id="c07-e33" data-check="plan" data-level="2" data-expect="Hash Join" data-also-result="1">${header('Tire as escalares do SELECT', 2)}<div class="x-task"><p>A view <code>resumo_clientes</code> do código inicial relê <code>pedidos</code> duas vezes por cliente. Reescreva-a para ler <code>pedidos</code> <strong>uma vez só</strong>, com as mesmas colunas (<code>id</code>, <code>nome</code>, <code>pedidos</code>, <code>ultimo</code>) e as mesmas linhas: quem nunca comprou continua lá, com <code>0</code> e <code>NULL</code>. A verificação lê o plano de <code>SELECT * FROM resumo_clientes</code> e procura um <code>Hash Join</code>.</p></div><pre class="x-starter" hidden>CREATE VIEW resumo_clientes AS
SELECT c.id, c.nome,
       (SELECT count(*)       FROM pedidos p WHERE p.cliente_id = c.id) AS pedidos,
       (SELECT max(criado_em) FROM pedidos p WHERE p.cliente_id = c.id) AS ultimo
FROM clientes c;</pre><template class="x-hints"><div class="x-hint">Calcule a contagem e a última data de todos os clientes de uma vez, agrupando <code>pedidos</code> por <code>cliente_id</code>, e junte o resultado com <code>clientes</code>.</div><div class="x-hint">Quem não tem pedido não aparece no agrupamento. Que join mantém esse cliente, e o que fazer com a contagem que vem nula?</div></template><pre class="x-solution" hidden>CREATE VIEW resumo_clientes AS
SELECT c.id, c.nome, coalesce(t.n, 0) AS pedidos, t.ultimo
FROM clientes c
LEFT JOIN (SELECT cliente_id, count(*) AS n, max(criado_em) AS ultimo
           FROM pedidos
           GROUP BY cliente_id) t ON t.cliente_id = c.id;</pre><pre class="x-target" hidden>SELECT * FROM resumo_clientes</pre><template class="x-explain"><p>As duas subconsultas viraram duas colunas do mesmo agrupamento, e o plano ficou com uma leitura de cada tabela. O <code>coalesce</code> é a parte fácil de esquecer: a escalar com <code>count(*)</code> devolve <code>0</code> para quem não tem pedido, porque um agregado sem <code>GROUP BY</code> sempre devolve uma linha; o <code>LEFT JOIN</code> devolve <code>NULL</code>, porque não achou linha nenhuma. <code>LEFT JOIN pedidos … GROUP BY c.id</code> com <code>count(p.id)</code> também serve; com <code>count(*)</code>, quem não comprou apareceria com 1. E a versão com <code>LATERAL</code> não passa: ela junta as duas colunas numa subconsulta só, mas continua relendo <code>pedidos</code> a cada cliente.</p></template></div>

<div class="x-ex" id="c07-e34" data-check="plan" data-level="3" data-expect="eventos_usuario_id_idx" data-forbid="Seq Scan on eventos" data-also-result="1">${header('Tire o EXISTS de dentro do OR', 3)}<div class="x-task"><p>A view <code>eventos_vigiados</code> junta os eventos do usuário 42 com os de todo usuário que também é cliente do Amazonas (<code>clientes.id = eventos.usuario_id</code>, com <code>uf = 'AM'</code>). O <code>EXISTS</code> está dentro de um <code>OR</code>, e por isso cada consulta lê os 50 mil eventos para ficar com 100. Reescreva a view com as mesmas colunas e as mesmas linhas, cada evento <strong>uma vez só</strong>, de modo que o plano use o índice <code>eventos_usuario_id_idx</code> e não tenha <code>Seq Scan</code> em <code>eventos</code>.</p></div><pre class="x-starter" hidden>CREATE VIEW eventos_vigiados AS
SELECT e.id, e.usuario_id, e.tipo
FROM eventos e
WHERE e.usuario_id = 42
   OR EXISTS (SELECT 1 FROM clientes c
              WHERE c.id = e.usuario_id AND c.uf = 'AM');</pre><template class="x-hints"><div class="x-hint">Escreva uma consulta para cada lado do <code>OR</code>. Separado, cada lado tem um caminho pelo índice.</div><div class="x-hint">O usuário 42 pode, um dia, ser também cliente do Amazonas. Que operação junta as duas consultas sem repetir os eventos dele?</div></template><pre class="x-solution" hidden>CREATE VIEW eventos_vigiados AS
SELECT id, usuario_id, tipo
FROM eventos
WHERE usuario_id = 42
UNION
SELECT e.id, e.usuario_id, e.tipo
FROM eventos e
WHERE EXISTS (SELECT 1 FROM clientes c
              WHERE c.id = e.usuario_id AND c.uf = 'AM');</pre><pre class="x-target" hidden>SELECT * FROM eventos_vigiados</pre><template class="x-explain"><p>Sozinho no <code>WHERE</code>, o <code>EXISTS</code> volta a ser um semi-join, e o planner parte do único cliente do Amazonas para buscar os eventos dele no índice. O <code>UNION</code> descarta a repetição de um evento que passe pelos dois lados. Com <code>UNION ALL</code> o resultado de hoje é igual, e muda no dia em que o usuário 42 virar cliente do Amazonas. A troca é segura aqui porque <code>id</code> está entre as colunas: sem uma chave, o <code>UNION</code> juntaria eventos diferentes que têm os mesmos valores.</p></template></div>
</section>
<section class="sec" id="c07-3">`,
  },
  // c07-3: a armadilha do NOT IN está no capítulo 1, e o plano dela no 5
  {
    find: passage('<p>Agora o efeito disso num dado real.', '<h3>IN com lista e = ANY(array)</h3>', [
      'enquanto a hash cabe em <code>work_mem</code>. Se',
      'enquanto a hash cabe em <code>work_mem</code> × <code>hash_mem_multiplier</code>. Se',
    ]),
    replace: `<p>É a terceira coluna que esvazia relatórios: um <code>NOT IN (subconsulta)</code> funciona até o dia em que aparece o primeiro <code>NULL</code> na subconsulta, e a partir daí não devolve nada, sem erro. O capítulo 1 mostra o caso nos dados da loja (seção 8), e o capítulo 5 mostra que ele também não chega a um <code>Anti Join</code> (seção 6). Prefira <code>NOT EXISTS</code>. Uma lista literal sem nulos, como <code>status NOT IN ('cancelado', 'pendente')</code>, é segura.</p>

`,
  },
  // c07-4: o fan-out e o LATERAL estão no capítulo 5
  {
    find: passage('<p>O uso mais importante de tabelas derivadas em relatórios', '<div class="x-example" id="c07-x23"'),
    replace: `<p>O uso mais importante de tabelas derivadas em relatórios é evitar a multiplicação de linhas. Juntar um pedido com os seus itens <em>e</em> com os seus pagamentos repete cada pagamento uma vez por item, e a soma sai errada; o capítulo 5 mostra a conta (seção 5). A correção é uma tabela derivada para cada lado, que o reduz à granularidade do join <em>antes</em> de juntar:</p>

`,
  },
  {
    find: passage('<aside class="callout callout-warn"><div class="callout-title"><span class="callout-kind">Armadilha</span><span class="callout-name">DISTINCT não conserta fan-out</span>', '<h3>LATERAL: a tabela derivada'),
    replace: '',
  },
  {
    find: passage('<p>Uma tabela derivada comum não pode referenciar outras tabelas', '<div class="x-ex" id="c07-e12"'),
    replace: `<p>Uma tabela derivada comum não pode referenciar outras tabelas do mesmo <code>FROM</code>. Com <code>LATERAL</code>, pode: ela é avaliada para cada linha das tabelas à sua esquerda, como a subconsulta correlacionada da seção 2, só que pode devolver várias linhas e várias colunas. É a forma de pedir “os N primeiros de cada grupo”, e o capítulo 5 a acompanha linha por linha (seção 8).</p>
`,
  },
  // c07-5: quando a CTE é uma etapa à parte
  {
    find: 'Você controla isso explicitamente com <code>AS MATERIALIZED</code> e <code>AS NOT MATERIALIZED</code>.</p>\n',
    replace: 'Você controla isso explicitamente com <code>AS MATERIALIZED</code> e <code>AS NOT MATERIALIZED</code>.</p>\n\n'
      + drawing('cte-fence', 'O filtro antes ou depois da CTE', 'Uma CTE usada uma vez some dentro da consulta, e o filtro desce. Usada duas vezes, ou com <code>MATERIALIZED</code>, ela vira uma cerca: tudo é calculado antes de filtrar.') + '\n',
  },
  {
    find: 'quem consulta não vê a CTE.</p></template></div>\n',
    replace: `quem consulta não vê a CTE.</p></template></div>

<div class="x-ex" id="c07-e35" data-check="plan" data-level="2" data-expect="eventos_usuario_id_idx" data-forbid="CTE Scan" data-also-result="1">${header('Duas referências, dois filtros', 2)}<div class="x-task"><p>A view <code>comparacao</code> põe lado a lado, mês a mês, o total de eventos dos usuários 7 e 42. A CTE é usada duas vezes, então o PostgreSQL soma os 50 mil eventos de todos os usuários para depois usar 24 linhas. Mude <strong>o mínimo</strong> na view para que cada referência leve o seu filtro até o índice <code>eventos_usuario_id_idx</code>.</p></div><pre class="x-starter" hidden>CREATE VIEW comparacao AS
WITH mensal AS (
  SELECT usuario_id, date_trunc('month', criado_em) AS mes, sum(valor) AS total
  FROM eventos
  GROUP BY 1, 2
)
SELECT a.mes, a.total AS usuario_7, b.total AS usuario_42
FROM mensal a
JOIN mensal b ON b.mes = a.mes
WHERE a.usuario_id = 7 AND b.usuario_id = 42;</pre><template class="x-hints"><div class="x-hint">O filtro é por <code>usuario_id</code>, que está no <code>GROUP BY</code>: ele pode descer para antes da soma. Só falta a CTE deixar.</div><div class="x-hint">Existe uma palavra-chave que pede uma cópia da CTE por referência.</div></template><pre class="x-solution" hidden>CREATE VIEW comparacao AS
WITH mensal AS NOT MATERIALIZED (
  SELECT usuario_id, date_trunc('month', criado_em) AS mes, sum(valor) AS total
  FROM eventos
  GROUP BY 1, 2
)
SELECT a.mes, a.total AS usuario_7, b.total AS usuario_42
FROM mensal a
JOIN mensal b ON b.mes = a.mes
WHERE a.usuario_id = 7 AND b.usuario_id = 42;</pre><pre class="x-target" hidden>SELECT * FROM comparacao</pre><template class="x-explain"><p>Com <code>NOT MATERIALIZED</code>, cada referência vira uma cópia da CTE com o seu próprio <code>WHERE</code>. Como <code>usuario_id</code> é coluna de agrupamento, o filtro desce para antes da soma e chega ao índice: 80 eventos lidos no lugar de 50 mil. Aqui repetir o trabalho sai barato, porque cada cópia é pequena. Se as duas referências precisassem da tabela inteira, a versão materializada, que soma uma vez só, ganharia.</p></template></div>
`,
  },
  // c07-6: as rodadas, com os dados do capítulo
  {
    // O native.mjs já corrigiu dois textos deste SVG.
    find: svgFigure('Avaliação iterativa de uma CTE recursiva')
      .replace('não vazia: vira a nova working table', 'vira a nova working table; se vier vazia, fim')
      .replace('y="150" text-anchor="end">vazia: fim', 'y="150" text-anchor="end">acrescenta as linhas novas'),
    replace: drawing('recursive-cte-iterations', 'As rodadas de uma CTE recursiva', 'Cada rodada lê só as linhas novas da anterior. Quando nenhuma linha nova aparece, a recursão para. Com <code>UNION ALL</code> num ciclo, sempre aparece. Os pacotes são os da tabela <code>dependencias</code>, que a próxima seção usa.'),
  },
  // c07-7: dois exercícios do que só existe aqui
  {
    find: '</section>\n<section class="sec" id="c07-8">',
    replace: `<div class="x-ex" id="c07-e36" data-check="result" data-level="2" data-ordered="1">${header('As categorias em ordem de leitura', 2)}<div class="x-task"><p>Liste as categorias como o sumário de um livro: cada uma seguida de tudo o que há dentro dela, antes de passar à próxima do mesmo nível. Entre irmãs, siga a ordem de <code>nome</code>. Colunas: <code>nivel</code> (1 para as raízes) e <code>nome</code>. A ordem será verificada.</p></div><pre class="x-starter" hidden></pre><template class="x-hints"><div class="x-hint">Ordenar por <code>nivel, nome</code> junta todas as raízes no começo: é a ordem em largura. Aqui a ordem é em profundidade.</div><div class="x-hint">Carregue o <code>nivel</code> na recursão e acrescente <code>SEARCH DEPTH FIRST BY … SET …</code> depois do parêntese da CTE.</div></template><pre class="x-solution" hidden>WITH RECURSIVE arvore AS (
  SELECT id, nome, 1 AS nivel FROM categorias WHERE pai_id IS NULL
  UNION ALL
  SELECT c.id, c.nome, a.nivel + 1
  FROM categorias c JOIN arvore a ON c.pai_id = a.id
) SEARCH DEPTH FIRST BY nome SET ordem
SELECT nivel, nome FROM arvore ORDER BY ordem;</pre><template class="x-explain"><p>A coluna <code>ordem</code> guarda o caminho de nomes desde a raiz, e comparar caminhos dá a ordem de leitura: um pai é o começo do caminho dos filhos, então vem antes deles. Montar o caminho à mão, com <code>ARRAY[nome]</code> na âncora e <code>a.caminho || c.nome</code> no termo recursivo, dá o mesmo resultado. Um texto único com separador é mais frágil, porque a comparação passa pelo separador e pelos nomes que começam iguais. “Áudio” sai depois de “Computadores” por causa da collation <code>C</code> deste banco, que ordena por código e põe as letras acentuadas no fim.</p></template></div>

<div class="x-ex" id="c07-e37" data-check="result" data-level="3">${header('As dependências que fecham um ciclo', 3)}<div class="x-task"><p>Partindo de <code>app</code> e seguindo a tabela <code>dependencias</code>, liste as dependências que <strong>fecham um ciclo</strong>: as que levam a um pacote pelo qual aquele caminho já passou. Colunas: <code>de</code> e <code>para</code>, sem repetição.</p></div><pre class="x-starter" hidden></pre><template class="x-hints"><div class="x-hint">Cada linha da recursão é uma dependência, não só um pacote: carregue as duas pontas.</div><div class="x-hint">Com <code>CYCLE</code> sobre a ponta de chegada, a linha que fecha o ciclo sai marcada e não continua. Comece com uma linha que chega a <code>app</code>, para ele também contar como visitado.</div></template><pre class="x-solution" hidden>WITH RECURSIVE d(de, para) AS (
  SELECT NULL::text, 'app'
  UNION ALL
  SELECT x.pacote, x.depende_de
  FROM d JOIN dependencias x ON x.pacote = d.para
) CYCLE para SET em_ciclo USING caminho
SELECT DISTINCT de, para
FROM d
WHERE em_ciclo;</pre><template class="x-explain"><p>As linhas marcadas são as que o <code>CYCLE</code> devolve e não expande, e cada uma é a dependência que voltou a um pacote do próprio caminho. São duas porque há dois jeitos de entrar no ciclo: quem chega por <code>util</code> vai a <code>log</code> e volta; quem chega por <code>log</code> vai a <code>util</code> e volta. Juntar a tabela com ela mesma, procurando pares que dependem um do outro, acerta hoje e deixa passar qualquer ciclo com três pacotes ou mais. O <code>DISTINCT</code> é necessário porque vários caminhos chegam ao mesmo ciclo.</p></template></div>
</section>
<section class="sec" id="c07-8">`,
  },
  // c07-8: o calendário completo está no capítulo 5
  {
    find: passage('<p>O padrão mais comum com séries é o <strong>calendário</strong>', '<h3>Quando a recursão ganha'),
    replace: `<p>O uso mais comum de uma série é o <strong>calendário</strong>: gerar todos os dias do período e fazer <code>LEFT JOIN</code> dos fatos sobre eles, para que o dia sem movimento também apareça. O capítulo 5 monta esses relatórios, com o cuidado do fuso e com duas dimensões (seção 9).</p>

`,
  },
  // c07-10: a revisão
  {
    find: '<li>Joe Celko, <em>Trees and Hierarchies in SQL for Smarties</em>: lista de adjacência, nested sets, materialized path e seus trade-offs.</li>\n</ul>\n',
    replace: '<li>Joe Celko, <em>Trees and Hierarchies in SQL for Smarties</em>: lista de adjacência, nested sets, materialized path e seus trade-offs.</li>\n</ul>\n\n'
      + '<h3>Revisão: o capítulo 5 outra vez</h3>\n<p>Os quatro exercícios abaixo voltam ao anti-join, ao <code>LATERAL</code> e ao calendário. Se você resolveu os do capítulo 5 há pouco, deixe estes para daqui a algumas semanas.</p>\n\n'
      + Object.values(review).join(''),
  },
  {
    find: `CTEs que modificam dados (prévia)`,
    replace: `CTEs que modificam dados`,
  },
  {
    find: `Uma terceira forma, <code>LEFT JOIN avaliacoes a … WHERE a.id IS NULL</code>, também vira anti-join no plano.`,
    replace: `Uma terceira forma, <code>LEFT JOIN avaliacoes a ON a.cliente_id = c.id WHERE a.cliente_id IS NULL</code>, também vira anti-join, porque testa a coluna do <code>ON</code>. Com <code>WHERE a.id IS NULL</code> o resultado é o mesmo, mas o plano é um <code>Hash Right Join</code> com filtro (<a href="#c05-6">capítulo 5</a>).`,
  },
  {
    find: `e procura um nó de join (<code>Hash Join</code>; no <code>EXPLAIN</code> em texto ele aparece como <code>Hash Anti Join</code>) em vez de um SubPlan.`,
    replace: `e procura um nó <code>Anti Join</code> (<code>Hash Anti Join</code> ou <code>Hash Right Anti Join</code>) em vez de um SubPlan.`,
  },
  {
    find: `<code>LEFT JOIN pedidos p ON … WHERE p.id IS NULL</code> também passa: o planner reconhece o padrão e o converte num anti-join.`,
    replace: `<code>LEFT JOIN pedidos p ON p.cliente_id = c.id WHERE p.cliente_id IS NULL</code> também passa: o <code>ON</code> só casa linhas em que <code>p.cliente_id</code> não é nulo, então o planner sabe que o <code>WHERE</code> deixa só as linhas sem par, e converte. Com <code>WHERE p.id IS NULL</code> ele não converte: as linhas são as mesmas, e o plano é um <code>Hash Right Join</code> que forma os 240 pares e os descarta com <code>Filter: (p.id IS NULL)</code>.`,
  },
];
