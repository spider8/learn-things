import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c01-1: o problema antes da definição, e a relação que o leitor muda
  {
    find: '<p>O modelo relacional, proposto por E. F. Codd em 1970, descreve dados como <strong>relações</strong>.',
    replace: `<p>Nos bancos dos anos 1960, hierárquicos (o IMS) ou em rede (os do CODASYL), um programa chegava ao dado andando: do cliente ao primeiro pedido dele, deste ao próximo, por ponteiros gravados nos registros. O caminho ficava escrito no programa. Mudar a ordem física, tirar um índice ou trocar os ponteiros quebrava quem dependia deles. Codd deu nome às três dependências no artigo de 1970: de <em>ordenação</em>, de <em>índice</em> e de <em>caminho de acesso</em>.</p>
<p>A proposta dele foi separar o que os dados dizem de como estão guardados. É essa separação que deixa você criar um índice sem mudar nenhuma consulta. Ela tem um custo: alguém precisa achar o caminho até os dados, e esse alguém passou a ser o otimizador do banco (capítulo 15).</p>
<p>O modelo relacional descreve dados como <strong>relações</strong>.`,
  },
  {
    find: svgFigure('Anatomia de uma relação: cabeçalho, corpo, grau e cardinalidade'),
    replace: drawing('relation-anatomy', 'Anatomia de uma relação', 'DDL muda o grau; <code>INSERT</code> e <code>DELETE</code> mudam a cardinalidade. Embaralhar não muda a relação: nem linhas nem colunas têm ordem.'),
  },

  // c01-5: o terceiro desfecho do NATURAL JOIN, como ler um plano, e a divisão
  {
    find: 'nas duas tabelas. Não use <code>NATURAL JOIN</code> em código de produção.</p>',
    replace: 'nas duas tabelas. Sem nenhum nome em comum, ele vira um <code>CROSS JOIN</code>, sem aviso. Não use <code>NATURAL JOIN</code> em código de produção.</p>',
  },
  {
    find: '<div class="x-example" id="c01-x19"',
    replace: `<p>O próximo exemplo mostra um <strong>plano</strong>: as etapas que o banco escolheu para responder. Você vai ver vários antes do capítulo 15, que ensina a lê-los a fundo, e seis regras bastam até lá:</p>
<ul>
<li>A árvore se lê de dentro para fora. A etapa mais recuada trabalha primeiro e entrega linhas à de cima.</li>
<li><code>Seq Scan</code> lê a tabela inteira. <code>Index Scan</code> usa um índice, uma estrutura à parte que leva direto às linhas de um valor.</li>
<li><code>Index Cond</code> escolhe o que ler. <code>Filter</code> joga fora depois de ler.</li>
<li><code>Hash Join</code> e <code>Nested Loop</code> são dois jeitos de achar os pares de um join.</li>
<li><code>HashAggregate</code> e <code>Sort</code> seguido de <code>Unique</code> são dois jeitos de juntar linhas iguais.</li>
<li><code>EXPLAIN</code> mostra o plano sem executar. <code>EXPLAIN ANALYZE</code> executa e conta as linhas.</li>
</ul>
${drawing('first-plan', 'Um plano, de dentro para fora', 'O plano do exemplo abaixo, com as linhas que passam por cada etapa. O recuo diz quem entrega a quem.')}
<div class="x-example" id="c01-x19"`,
  },
  {
    find: '<aside class="callout callout-deep"><div class="callout-title"><span class="callout-kind">Mergulho</span><span class="callout-name">Divisão por conjunto vazio</span></div>',
    replace: `${drawing('relational-division', 'Falta algum?', 'Dividir é perguntar se falta algum. Desmarque os livros exigidos: sem nenhum, a dupla negação aceita todos os clientes, e a contagem, nenhum.')}
<aside class="callout callout-deep"><div class="callout-title"><span class="callout-kind">Mergulho</span><span class="callout-name">Divisão por conjunto vazio</span></div>`,
  },

  // c01-6: nem todo UNION espera a última linha
  {
    find: 'em cima do <code>Append</code>: o banco precisa ver todas as linhas antes de devolver a primeira.</p>',
    replace: 'em cima do <code>Append</code>. Nesses dois planos o banco precisa ver todas as linhas antes de devolver a primeira. Há uma exceção: se os dois lados já chegam ordenados por um índice, ele os intercala e devolve aos poucos (capítulo 9).</p>',
  },

  // c01-8: os mundos possíveis, os agregados e o NOT IN
  {
    find: '<p>Leia as linhas em que <code>a</code> ou <code>b</code> é NULL. Elas são a fonte de quase todo bug de NULL: uma condição composta só é TRUE quando o NULL não importa para o resultado.</p>',
    replace: `<p>Leia as linhas em que <code>a</code> ou <code>b</code> é NULL. Elas são a fonte de quase todo bug de NULL: uma condição composta só é TRUE quando o NULL não importa para o resultado. Não é preciso decorar as células: troque cada NULL pelos dois valores que ele poderia ter e veja se faz diferença.</p>
${drawing('three-valued-logic', 'AND, OR e NOT com NULL', 'Troque cada NULL pelos dois valores que ele poderia ter. Se todos os mundos dão o mesmo resultado, é esse; se discordam, o resultado é NULL. O <code>WHERE</code> só deixa passar TRUE; o <code>CHECK</code> só barra FALSE.')}
<p>A regra vale para um operador de cada vez, não para a expressão inteira. <code>x &lt; 10 OR x &gt;= 10</code> seria TRUE para qualquer número, e mesmo assim dá NULL quando <code>x</code> é NULL: cada comparação já virou NULL antes de o <code>OR</code> olhar para elas.</p>`,
  },
  {
    find: '<p>As funções de agregação ignoram NULL, com uma exceção: <code>count(*)</code> conta linhas, não valores. Isso dá a <code>count(coluna)</code> o significado “quantos valores conhecidos”, a <code>avg</code> o significado “média dos conhecidos” e cria a pegadinha do conjunto vazio: <code>sum</code> de zero linhas é NULL, não 0.</p>',
    replace: `<p><code>sum</code>, <code>avg</code>, <code>min</code>, <code>max</code>, <code>string_agg</code>, <code>bool_and</code> e <code>count(coluna)</code> ignoram NULL. Isso dá a <code>count(coluna)</code> o significado “quantos valores conhecidos”, a <code>avg</code> o significado “média dos conhecidos” e cria a pegadinha do conjunto vazio: <code>sum</code> de zero linhas é NULL, não 0.</p>
<p>Duas famílias não ignoram. <code>count(*)</code> conta linhas, não valores. E as que montam uma coleção (<code>array_agg</code>, <code>json_agg</code>, <code>jsonb_agg</code>) guardam o NULL como elemento; tire-o com <code>FILTER (WHERE x IS NOT NULL)</code>. O capítulo 6 volta a isso.</p>`,
  },
  {
    find: '<div class="x-example" id="c01-x37"',
    replace: `<div class="x-example" id="c01-x50" data-mode="rollback"><div class="x-title">Uma coleção guarda o NULL</div><pre class="x-src">SELECT count(*)                       AS linhas,
       count(cidade)                  AS com_cidade,
       string_agg(cidade, ', ' ORDER BY id) AS texto,
       array_agg(cidade ORDER BY id)  AS lista,
       array_agg(cidade ORDER BY id) FILTER (WHERE cidade IS NOT NULL) AS sem_null
FROM clientes
WHERE id IN (20, 21, 22);</pre></div>

<div class="x-example" id="c01-x37"`,
  },
  {
    find: '<li>Agregados ignoram NULL, <code>count(*)</code> não; <code>sum</code> de zero linhas é NULL.',
    replace: '<li><code>sum</code>, <code>avg</code>, <code>min</code>, <code>max</code> e <code>count(coluna)</code> ignoram NULL; <code>count(*)</code> conta linhas, e <code>array_agg</code> guarda o NULL. <code>sum</code> de zero linhas é NULL.',
  },
  {
    find: '<aside class="callout callout-warn"><div class="callout-title"><span class="callout-kind">Armadilha</span><span class="callout-name">NOT IN também é pior para o planner</span></div>',
    replace: `${drawing('not-in-with-null', 'Quem nunca indicou ninguém', '<code>NOT IN</code> é uma fila de comparações ligadas por <code>AND</code>, e um NULL na lista impede que ela chegue a TRUE. <code>NOT EXISTS</code> pergunta se alguma linha casou, e NULL não casa. São os cinco primeiros clientes da loja.')}
<aside class="callout callout-warn"><div class="callout-title"><span class="callout-kind">Armadilha</span><span class="callout-name">NOT IN também é pior para o planner</span></div>`,
  },
  {
    find: `Ele é tratado no capítulo de DDL.`,
    replace: `Ele é tratado no <a href="#c02-10">capítulo 2</a>.`,
  },
  {
    find: `assunto do capítulo de DDL; o padrão`,
    replace: `assunto do <a href="#c02-8">capítulo 2</a>; o padrão`,
  },
  {
    find: `(o capítulo de MVCC explica por quê)`,
    replace: `(o <a href="#c19-1">capítulo 19</a> explica por quê)`,
  },
  {
    find: `o capítulo de modelagem trata delas`,
    replace: `o <a href="#c11-1">capítulo 11</a> trata delas`,
  },
  {
    find: `que precisa caber em <code>work_mem</code> × <code>hash_mem_multiplier</code>; se não couber`,
    replace: `que precisa caber na memória que uma operação pode usar (<code>work_mem</code> × <code>hash_mem_multiplier</code>, 8 MB por padrão); se não couber`,
  },
  {
    find: `o lock <code>FOR KEY SHARE</code> no pai é o que impede`,
    replace: `o lock <code>FOR KEY SHARE</code> no pai (o mais fraco dos locks de linha, <a href="#c20-4">capítulo 20</a>) é o que impede`,
  },
  {
    find: `atualizada por <code>ANALYZE</code> e <code>VACUUM</code>: é`,
    replace: `atualizada por <code>ANALYZE</code> e <code>VACUUM</code>, os dois comandos de manutenção de uma tabela: é`,
  },
  {
    find: `Repare que o produto 22, que nunca foi vendido, pode ser apagado sem problema (troque o id e rode: o exemplo roda numa transação revertida).`,
    replace: `Troque o id por 22, um produto que nunca foi vendido, e rode de novo: ele também não sai. Agora quem o segura é <code>eav_produto</code>, uma tabela do capítulo 12 deste curso que aponta para os produtos da loja. O <code>DELETE</code> só passa quando nenhuma FK, de nenhuma tabela e em nenhum schema, aponta para a linha.`,
  },
  {
    find: `O erro reporta a primeira violação encontrada. Para apagar`,
    replace: `O erro reporta a primeira violação encontrada. (Fora da loja há mais uma: <code>lista_desejos</code>, do capítulo 12, também aponta para clientes, e é ela que segura o cliente 30, que não tem pedidos.) Para apagar`,
  },
];
