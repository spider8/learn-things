import { drawing, exercise, svgFigure } from './marks.mjs';

export const edits = [
  // c17-e1: o c33 também tem tabelas que começam por "acessos"
  {
    find: `WHERE c.relname LIKE 'acessos%' AND c.relkind IN ('r', 'p')`,
    replace: `WHERE c.relnamespace = current_schema()::regnamespace AND c.relname LIKE 'acessos%' AND c.relkind IN ('r', 'p')`,
  },

  // c17-1: as caixas paradas saem; a poda ganhou uma figura na seção 3
  {
    find: `${svgFigure('Tabela particionada por mês')}\n\n`,
    replace: '',
  },
  {
    find: `que são tabelas comuns, cada uma responsável por um pedaço do domínio da <em>chave de partição</em>.`,
    replace: `que são tabelas comuns, com heap, índices, estatísticas e autovacuum próprios, cada uma responsável por um pedaço do domínio da <em>chave de partição</em>.`,
  },

  // c17-2: criar com antecedência, sem travar
  {
    find: `crie partições futuras com antecedência (um job, ou a extensão <code>pg_partman</code>)`,
    replace: `crie partições futuras com antecedência (um job, ou a extensão <code>pg_partman</code>) e do jeito que não trava a tabela, na <a href="#c17-5">seção 5</a>`,
  },

  // c17-3: a poda como uma questão de momento, e um exercício de prever
  {
    find: `<div class="x-example" id="c17-x10"`,
    replace: `${drawing('partition-pruning', 'Quando cada partição sai do plano', 'A partição some assim que o banco sabe que ela não serve: ao planejar, ao iniciar ou no meio da execução. Com uma função na chave, ele nunca sabe. São os planos dos exemplos abaixo.')}

<div class="x-example" id="c17-x10"`,
  },
  {
    find: `<div class="x-ex" id="c17-e6"`,
    replace: `${exercise({
      id: 'c17-e20', number: 20, title: 'Em que momento cada uma poda?', level: 2, check: 'result',
      task: `<p>As cinco condições abaixo filtram <code>eventos</code>. Antes de rodar qualquer <code>EXPLAIN</code>, diga em que momento as partições que não servem saem do plano: <code>planejar</code>, <code>iniciar</code>, <code>executar</code> ou <code>nunca</code>. Devolva uma linha por condição, com as colunas <code>condicao</code> (a letra) e <code>momento</code>. Depois confira cada uma com <code>EXPLAIN (ANALYZE, COSTS OFF)</code>.</p>
<ul>
  <li><strong>a</strong>: <code>criado_em &gt;= '2025-10-01' AND criado_em &lt; '2025-11-01'</code></li>
  <li><strong>b</strong>: <code>criado_em &gt;= timestamptz '2025-06-01' + interval '5 months'</code></li>
  <li><strong>c</strong>: <code>criado_em &gt;= (SELECT max(criado_em) - interval '30 days' FROM eventos)</code></li>
  <li><strong>d</strong>: <code>criado_em + interval '1 day' &gt;= '2025-12-31'</code></li>
  <li><strong>e</strong>: <code>criado_em &gt;= '2025-12-31' AND tipo = 'view'</code></li>
</ul>`,
      starter: `SELECT * FROM (VALUES
  ('a', '?'),
  ('b', '?'),
  ('c', '?'),
  ('d', '?'),
  ('e', '?')
) AS t(condicao, momento);`,
      hints: [
        'Primeiro, a chave está sozinha de um lado? Se não está, não há poda em momento nenhum.',
        'Depois, quando o outro lado fica conhecido: já está escrito no comando, sai de uma função <code>STABLE</code> ou depende de outra parte da consulta?',
        '<code>timestamptz + interval</code> é <code>STABLE</code>: somar meses ou dias depende do fuso da sessão. Confira na coluna <code>provolatile</code> de <code>pg_proc</code>, na linha de <code>timestamptz_pl_interval</code>.',
      ],
      solution: `SELECT * FROM (VALUES
  ('a', 'planejar'),
  ('b', 'iniciar'),
  ('c', 'executar'),
  ('d', 'nunca'),
  ('e', 'planejar')
) AS t(condicao, momento);`,
      explain: `<p>Em <strong>a</strong> e <strong>e</strong> o valor está no comando, e o plano já nasce com uma partição; o filtro a mais por <code>tipo</code> não atrapalha. A <strong>b</strong> engana, porque parece uma constante: a soma depende do <code>TimeZone</code> da sessão, então o planner deixa a conta para o executor, e o plano mostra <code>Subplans Removed: 10</code>. Em <strong>c</strong>, a subconsulta precisa rodar antes, e as partições puladas aparecem como <code>never executed</code>. Repare que ela mesma lê <code>eventos</code> inteira para achar o máximo, o que um índice em <code>criado_em</code> evitaria. Em <strong>d</strong>, a conta está do lado da coluna: as 12 partições são lidas, embora a pergunta seja quase a mesma de <strong>e</strong>.</p>`,
    })}

<div class="x-ex" id="c17-e6"`,
  },

  // c17-5: a forma curta de criar uma partição trava a tabela inteira
  {
    find: `<p>Um padrão comum para cargas grandes: carregar os dados numa tabela comum, sem afetar a tabela particionada, e anexá-la como partição. O <code>ATTACH</code> precisa validar`,
    replace: `<p><code>CREATE TABLE … PARTITION OF</code> é a forma curta de criar uma partição, e pega <code>ACCESS EXCLUSIVE</code> no pai: espera as consultas em andamento terminarem e, enquanto espera, segura as novas. Com um relatório de dez minutos rodando sobre <code>eventos</code>, são dez minutos em que ninguém mais lê nem escreve na tabela. O outro caminho é criar uma tabela solta com <code>LIKE</code> e anexá-la com <code>ATTACH PARTITION</code>, que deixa o resto da tabela funcionando.</p>

<p>Isso vale para a partição vazia do mês que vem e, mais ainda, para uma carga grande: os dados entram na tabela solta, sem afetar a particionada, e ela é anexada já cheia. O <code>ATTACH</code> precisa validar`,
  },
  {
    find: `e <code>ACCESS EXCLUSIVE</code> na tabela anexada. Depois de anexar,`,
    replace: `e <code>ACCESS EXCLUSIVE</code> na tabela anexada. Se houver uma partição <code>DEFAULT</code>, ele pega <code>ACCESS EXCLUSIVE</code> nela também e a varre, à procura de linhas que agora pertencem à nova; uma <code>CHECK</code> na <code>DEFAULT</code> que exclua o intervalo dispensa essa varredura. Depois de anexar,`,
  },
  {
    find: `<p><code>DETACH</code> sem <code>DROP</code> mantém os dados`,
    replace: `${drawing('retention-drop-vs-delete', 'Jogar janeiro fora, das duas formas', 'Apagar linhas custa por linha e deixa o espaço ocupado; soltar uma partição custa o mesmo com mil linhas ou com um bilhão. O WAL das 8.165 linhas foi medido, 56 bytes por linha; os outros tamanhos repetem essa conta.')}

<p><code>DETACH</code> sem <code>DROP</code> mantém os dados`,
  },

  // c17-7: os três casos na mesma figura
  {
    find: `<div class="x-ex" id="c17-e15"`,
    replace: `${drawing('shard-balance', 'Quatro shards, dois roteamentos, três cargas', 'O hash espalha até as escritas novas, e não divide um cliente gigante. A faixa mantém as chaves vizinhas juntas, e põe tudo o que é novo no mesmo shard.')}

<div class="x-ex" id="c17-e15"`,
  },

  // c17-8: a média das médias com shards de tamanhos diferentes, e o anel
  {
    find: `aqui a diferença é pequena porque as partições são parecidas, mas com shards desbalanceados ela pode ser grande. É exatamente`,
    replace: `aqui a diferença só aparece na quarta casa, porque as partições são parecidas. Agora ponha, ao lado de três shards com 25.000 pedidos de média 459,57, um shard novo, com 100 pedidos de média 900. A conta certa dá 460,16; a média das médias, 569,68, porque o shard quase vazio pesou tanto quanto os cheios. É exatamente`,
  },
  {
    find: `Cada shard ocupa vários pontos (<em>nós virtuais</em>) para equilibrar.`,
    replace: `Cada shard ocupa vários pontos (<em>nós virtuais</em>): com um ponto só, os arcos sairiam de tamanhos muito diferentes, e um shard novo aliviaria um único vizinho.`,
  },
  {
    find: `<div class="x-example" id="c17-x34"`,
    replace: `${drawing('hash-ring', 'Entra o quinto shard', 'Com o resto da divisão, um shard a mais muda quase tudo de lugar. No anel, ele só toma os arcos logo antes dos seus pontos; com poucos pontos, os arcos saem desiguais. O desenho mostra 48 chaves; as porcentagens são de 5.000, com o mesmo <code>hashtext</code> do exemplo abaixo.')}

<div class="x-example" id="c17-x34"`,
  },
  {
    find: `Tudo o que o capítulo de otimização disse`,
    replace: `Tudo o que o <a href="#c16-2">capítulo 16</a> disse`,
  },
  {
    find: `<code>Finalize</code> da seção anterior faz`,
    replace: `<code>Finalize</code> da seção 6 faz`,
  },
];
