// Capítulo 21, o caminho de uma query: o que passa entre as etapas, quem puxa as linhas e o que a sessão segura.
import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c21-1: a consulta que atravessa, no lugar do mapa parado
  {
    find: svgFigure('Pipeline de uma consulta no PostgreSQL: cliente, postmaster, backend com parser, analyzer, rewriter, planner e executor, catálogos e memória compartilhada'),
    replace: `<p>Escolha uma consulta e, antes de avançar, diga até onde ela vai. A mesma divisão por zero aparece em duas delas, em etapas diferentes.</p>
${drawing('query-pipeline', 'Uma consulta muda de forma cinco vezes', 'Cada etapa recebe a forma que a anterior deixou. O erro aparece na primeira que não consegue continuar.')}`,
  },
  // c21-2: quem planeja é o Bind
  {
    find: `<li><strong>Execute</strong> roda o portal. O planejamento acontece no Bind/Execute, quando os valores já são conhecidos (ou não, no caso do plano genérico, que veremos adiante).</li>`,
    replace: `<li><strong>Execute</strong> roda o portal, que já tem plano. Quem planeja é o <code>Bind</code>, a primeira mensagem em que os valores são conhecidos (o plano genérico, que veremos adiante, os ignora).</li>`,
  },
  // c21-e4, e6 e e25: prever antes de copiar
  {
    find: `<p>Tente criar uma tabela <code>agenda</code> com uma coluna chamada <code>select</code> (sem aspas), do tipo <code>text</code>. O objetivo é ver o parser recusar com <code>42601</code>.</p>`,
    replace: `<p>Uma migração cria a tabela <code>agenda</code> com uma coluna chamada <code>select</code>, do tipo <code>text</code>, sem aspas. Preveja a etapa que recusa, o SQLSTATE e a palavra que a mensagem aponta. O erro mudaria se <code>agenda</code> já existisse? Depois escreva o comando e confira.</p>`,
  },
  {
    find: `<div class="x-hint"><code>CREATE TABLE agenda (select text);</code></div>`,
    replace: `<div class="x-hint">Entre os parênteses vão o nome da coluna e o tipo. Para o parser, <code>select</code> ali não é um nome.</div>`,
  },
  {
    find: `<p>Com aspas (<code>"select" text</code>) a tabela é criada,`,
    replace: `<p>Quem recusa é o parser, e a mensagem aponta <code>select</code>. Se <code>agenda</code> já existisse, o erro seria o mesmo: ninguém chegou a procurá-la. Com aspas (<code>"select" text</code>) a tabela é criada,`,
  },
  {
    find: `<p>Chame <code>upper()</code> passando a coluna <code>estoque</code> de <code>produtos</code> (um <code>integer</code>). O analyzer deve recusar com <code>42883</code>.</p>`,
    replace: `<p>Um relatório chama <code>upper()</code> na coluna <code>estoque</code> de <code>produtos</code>, um <code>integer</code>. Preveja: o número vira texto sozinho? Se não, que etapa recusa, e o erro apareceria também com a tabela vazia? Escreva a consulta e confira se é o <code>42883</code>.</p>`,
  },
  {
    find: `<div class="x-hint"><code>SELECT upper(estoque) FROM produtos;</code></div>`,
    replace: `<div class="x-hint">O analyzer procura uma <code>upper</code> que aceite <code>integer</code>, direto ou por um cast implícito.</div>`,
  },
  {
    find: `<p>Não existe cast implícito de <code>integer</code> para <code>text</code> (só de atribuição e explícito), então nenhuma candidata serve.`,
    replace: `<p>Não existe cast implícito de <code>integer</code> para <code>text</code> (só de atribuição e explícito), então nenhuma candidata serve. O analyzer decide isso pelos tipos: com a tabela vazia, o erro seria o mesmo.`,
  },
  {
    find: `<p>Junte <code>produtos</code> e <code>categorias</code> e tente selecionar <code>nome</code> sem qualificar a tabela, provocando <code>42702</code>.</p>`,
    replace: `<p>Esta consulta funcionava quando <code>categorias</code> só tinha <code>id</code> e <code>titulo</code>: juntar <code>produtos</code> com <code>categorias</code> e pedir <code>nome</code>, sem dizer de qual tabela. Hoje as duas têm <code>nome</code>. Preveja a etapa que recusa e escreva a consulta que falha com <code>42702</code>.</p>`,
  },
  // c21-e13: a receita do 18
  {
    find: `Em tabelas grandes, a forma sem bloqueio longo é criar antes um <code>CHECK (qtd IS NOT NULL) NOT VALID</code>, validá-lo com <code>VALIDATE CONSTRAINT</code> (lock mais fraco) e aí sim fazer o <code>SET NOT NULL</code>, que aproveita a constraint validada e não relê a tabela.</p>`,
    replace: `Numa tabela grande, separe as duas coisas: <code>ADD CONSTRAINT qtd_nn NOT NULL qtd NOT VALID</code> só mexe no catálogo, e <code>VALIDATE CONSTRAINT qtd_nn</code> lê a tabela com um lock mais fraco. O <code>NOT VALID</code> num <code>NOT NULL</code> é do PostgreSQL 18; antes dele, a receita passava por um <code>CHECK (qtd IS NOT NULL)</code>, como no <a href="#c20-8">capítulo de locks</a>.</p>`,
  },
  // c21-8: os níveis da busca, e o tamanho dela
  {
    find: `<p>Três parâmetros controlam o tamanho do problema:</p>`,
    replace: `<p>São três tabelas na figura, com os custos que o servidor dá. Antes do último passo, diga qual dos dois caminhos vence e por quê.</p>
${drawing('join-order-search', 'O melhor caminho de cada conjunto', 'O planner guarda só o melhor caminho de cada conjunto de tabelas e monta os maiores a partir dele.')}
<p>Três parâmetros controlam o tamanho do problema:</p>`,
  },
  {
    find: `No PostgreSQL do app, numa máquina recente: cerca de 1,5 ms com 6 tabelas, perto de 20 ms com 9 e quase 40 ms com 10, contra uns 5 ms com GEQO para as mesmas 10. Os seus números vão ser outros; a curva, não. Cada tabela a mais nesse formato multiplica o tempo, e com 12 ou 14 o planejamento sozinho passa a custar mais que a maioria das consultas.`,
    replace: `No PostgreSQL do app, numa máquina recente e com a conexão já aquecida: 0,3 ms com 6 tabelas, 8,5 ms com 9 e 27 ms com 10, contra uns 5 ms com GEQO para as mesmas 10. Os seus números vão ser outros; a curva, não. Num grafo completo de <em>n</em> tabelas, o planner experimenta (3<sup>n</sup> − 2<sup>n+1</sup> + 1) / 2 pares de conjuntos: 301 com 6, 9.330 com 9 e 28.501 com 10. Cada tabela a mais quase triplica a conta e o tempo, e com 12 ou 14 o planejamento sozinho passa a custar mais que a maioria das consultas.`,
  },
  {
    find: `Esquemas reais (fato no centro, dimensões em volta) ficam entre os dois extremos.</p>`,
    replace: `Esquemas reais (fato no centro, dimensões em volta) ficam entre os dois extremos.</p>
<p>Compare as duas formas na figura. Com quantas tabelas o grafo completo passa de 1 ms?</p>
${drawing('join-search-size', 'O que uma tabela a mais custa', 'Quando todas se ligam a todas, os conjuntos explodem. Numa corrente, quase todos ficam de fora.')}`,
  },
  {
    find: `programação dinâmica forçada, planejamento em poucos milissegundos.`,
    replace: `programação dinâmica forçada, planejamento em menos de um milissegundo.`,
  },
  // c21-9: quem pede e quem devolve
  {
    find: `<div class="x-example" id="c21-x51"`,
    replace: `<p>A figura usa a tabela <code>produtos</code>, em que a sétima linha tem <code>estoque</code> 0. Preveja o que acontece com <code>LIMIT 6</code> e com <code>LIMIT 7</code>. Depois ordene por <code>preco</code>, que não tem índice: entra um <code>Sort</code> no meio. Baixe o limite até 1.</p>
${drawing('pull-one-row', 'O nó de cima pede uma linha por vez', 'Se o nó de cima para de pedir, ninguém embaixo lê mais nada, a menos que haja um <code>Sort</code> no meio.')}
<div class="x-example" id="c21-x51"`,
  },
  {
    find: `porque não executa nada; com <code>ANALYZE</code>, falha.</p>`,
    replace: `porque não executa nada; com <code>ANALYZE</code>, falha.</p>
<p>Troque por <code>LIMIT 5</code>: a leitura pelo índice da PK fica mais barata, o <code>Sort</code> some e a divisão não falha. O erro depende do plano, e o plano depende do <code>LIMIT</code>.</p>`,
  },
  // c21-10: um caro entre os cinco já decide
  {
    find: `muito mais barato que a média, então é fixado.`,
    replace: `muito mais barato que a média, então é fixado. Nem é preciso repetir o tipo 1: um só entre os cinco leva a média acima de 430. Com cinco tipos raros ela fica perto de 13, e o genérico não entra. A figura do <a href="#c15-10">capítulo de planos</a> deixa trocar as cinco execuções e ver a decisão virar.`,
  },
  // c21-11: o que a sessão parada segura
  {
    find: `<p>Uma transação ociosa há uma hora segura os locks que pegou`,
    replace: `<p>O estado sozinho não diz o estrago. Mande comandos à sessão da figura e veja o que fica preso em cada parada. Duas perguntas para levar: um <code>SELECT</code> prende o <code>VACUUM</code>? E uma transação abortada, ainda segura a tabela?</p>
${drawing('session-state', 'Parada, mas segurando', 'Parada, a sessão ainda segura o que pegou. O que ela pegou depende do que fez e do nível de isolamento.')}
<p>Uma transação ociosa há uma hora segura os locks que pegou`,
  },
  {
    find: `o <code>backend_xmin</code> dela fica nulo enquanto está ociosa.)`,
    replace: `o <code>backend_xmin</code> dela fica nulo enquanto está ociosa.) Já a abortada soltou tudo na hora do erro, a menos que haja um savepoint: aí o que veio antes dele continua preso.`,
  },
  {
    find: `<p>Toda transação recebe um <em>virtual xid</em> (<code>vxid</code>, “número do backend/contador local”) sem custo algum. Um <code>xid</code> real, de 32 bits, que vai parar nas tuplas e no WAL, só é atribuído na primeira escrita (ou <code>SELECT … FOR UPDATE</code>, que também grava na tupla). Transações só de leitura nunca consomem xid, o que alivia o <em>wraparound</em>.</p>`,
    replace: `<p>Toda transação tem um <em>virtual xid</em>, de graça, e só ganha um <code>xid</code> real na primeira escrita ou num <code>SELECT … FOR UPDATE</code>, como vimos em <a href="#c18-1">transações</a>. Os dois aparecem em <code>pg_locks</code>:</p>`,
  },
  {
    find: `a linha 2 foi gravada pela <em>subtransação</em> do savepoint, que ganhou um xid próprio.`,
    replace: `a linha 2 foi gravada pela <em>subtransação</em> do savepoint, que ganhou um xid próprio (os <a href="#c18-2">savepoints</a> têm a sua seção).`,
  },
  {
    find: `Como a fila de locks é justa, os <code>SELECT</code>s que chegam depois esperam atrás do <code>ALTER</code>: a tabela fica indisponível.`,
    replace: `Os <code>SELECT</code>s que chegam depois esperam atrás do <code>ALTER</code>, e a tabela fica indisponível: é a <a href="#c20-8">fila de locks</a>.`,
  },
  // c21-12: o desafio
  {
    find: `<div class="x-ex" id="c21-e24"`,
    replace: `<p>A tabela diz o típico. Agora oito consultas novas: aponte a etapa em que cada uma para, antes de soltá-la. Duas chegam ao fim.</p>
${drawing('where-it-stops', 'Onde ela para?', 'O mesmo código pode vir de etapas diferentes. Pergunte primeiro se o erro depende de alguma linha.')}
<div class="x-ex" id="c21-e24"`,
  },
  // c21-e26: a classificação vira uma tabela que o app confere
  {
    find: `<div class="x-ex" id="c21-e26" data-check="none" data-level="2">`,
    replace: `<div class="x-ex" id="c21-e26" data-check="result" data-level="2" data-ordered="1">`,
  },
  {
    find: `<p>Para cada comando, diga em que etapa ele falha (ou se não falha) e com que SQLSTATE. Depois rode cada um para conferir.</p>`,
    replace: `<p>Para cada comando, diga em que etapa ele falha e com que SQLSTATE. Troque cada <code>'?'</code> por <code>'parser'</code>, <code>'analyzer'</code>, <code>'planner'</code> ou <code>'executor'</code>, e pelo código. Se o comando não falha, use <code>'-'</code> e <code>'00000'</code>, o código de sucesso. Responda sem rodar; depois rode cada um para conferir.</p>`,
  },
  {
    find: `<li><code>SELECT nome FROM produtos WHERE estoque IS NULL AND 1000 / estoque &gt; 1;</code></li>
    </ol></div><pre class="x-starter" hidden></pre><template class="x-hints"></template><pre class="x-solution" hidden>-- Rode um de cada vez: um script para no primeiro erro.
-- 1. Parser, 42601
SELECT nome FROM produtos ORDER BY preco DESC LIMT 3;
-- 2. Analyzer, 42P01
SELECT nome FROM produto;
-- 3. Analyzer, 22P02
SELECT nome FROM produtos WHERE preco &gt; 'caro';
-- 4. Executor, 22012
SELECT nome, 1000 / estoque FROM produtos WHERE id = 7;
-- 5. Planner, 22012
SELECT nome FROM produtos WHERE id = 7 AND 1000 / 0 &gt; 1;
-- 6. Não falha
SELECT nome FROM produtos WHERE estoque IS NULL AND 1000 / estoque &gt; 1;</pre>`,
    replace: `<li><code>SELECT nome FROM produtos WHERE estoque IS NULL AND 1000 / estoque &gt; 1;</code></li>
    </ol></div><pre class="x-starter" hidden>SELECT * FROM (VALUES
  (1, '?', '?'),
  (2, '?', '?'),
  (3, '?', '?'),
  (4, '?', '?'),
  (5, '?', '?'),
  (6, '?', '?')
) AS r(comando, etapa, sqlstate)
ORDER BY comando;</pre><template class="x-hints"><div class="x-hint">Comece pelos códigos: <code>22012</code> aparece duas vezes, em etapas diferentes.</div><div class="x-hint">Três comandos dividem. Em qual deles a conta não depende de linha nenhuma?</div><div class="x-hint">No último, lembre que <code>estoque</code> é <code>NOT NULL</code>, e que o planner sabe disso.</div></template><pre class="x-solution" hidden>SELECT * FROM (VALUES
  (1, 'parser',   '42601'),
  (2, 'analyzer', '42P01'),
  (3, 'analyzer', '22P02'),
  (4, 'executor', '22012'),
  (5, 'planner',  '22012'),
  (6, '-',        '00000')
) AS r(comando, etapa, sqlstate)
ORDER BY comando;</pre>`,
  },
  {
    find: ` O pipeline é este:</p>`,
    replace: `</p>`,
  },
  {
    find: `<p>Escolha uma consulta e, antes`,
    replace: `<p>A figura mostra as etapas em ordem. Escolha uma consulta e, antes`,
  },
  {
    find: `Num servidor comum essa consulta lista <code>client backend</code>, <code>checkpointer</code>, <code>background writer</code>, <code>walwriter</code>, <code>autovacuum launcher</code> e outros. O servidor do app mostra quase todos; falta o <code>autovacuum launcher</code>, porque o autovacuum está desligado de propósito, e aparecem os <code>io worker</code> do PostgreSQL 18. O`,
    replace: `São os vizinhos da caixa acima, um tipo por linha. O`,
  },
  {
    find: `o capítulo de índices e planos aprofunda`,
    replace: `o <a href="#c15-2">capítulo 15</a> aprofunda`,
  },
];
