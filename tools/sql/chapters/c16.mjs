import { drawing, quiz, svgFigure } from './marks.mjs';

export const edits = [
  // c16-2: a conta e o tipo do parâmetro, desenhados
  {
    find: `Qualquer transformação na coluna obriga o banco a calcular a expressão linha a linha, ou seja, a ler tudo.</p>`,
    replace: `Qualquer transformação na coluna obriga o banco a calcular a expressão linha a linha, ou seja, a ler tudo. O capítulo 13 mostrou isso com <code>::date</code> e <code>lower()</code>; uma conta e o tipo de um parâmetro têm o mesmo efeito:</p>

${drawing('sargable-rewrites', 'A coluna sozinha de um lado', 'A conta na constante é feita uma vez, antes de a busca começar. A conta na coluna é feita uma vez por linha, e o índice fica de fora.')}`,
  },
  // c16-3: o e-mail do usuário 42 tem maiúsculas, e a consulta não achava ninguém
  { find: `'user42@exemplo.com'`, replace: `'user43@exemplo.com'`, times: 3 },
  {
    find: `(uma venda do usuário 42 que também tenha o cupom)`,
    replace: `(uma venda do usuário 43 que também tenha o cupom)`,
  },
  // c16-7: as pendentes estão no fim do arquivo, e o LIMIT não parava cedo
  {
    find: `<p>Para “Mais de 1.000 resultados” na UI, conte só até onde importa. Um <code>LIMIT</code> dentro da subconsulta faz o scan parar cedo:</p>`,
    replace: `<p>Para “Mais de 1.000 resultados” na UI, conte só até onde importa. Um <code>LIMIT</code> dentro da subconsulta deixa o scan parar assim que junta 1.001 linhas:</p>`,
  },
  {
    find: `SELECT count(*) FROM (SELECT 1 FROM vendas WHERE status = 'pendente' LIMIT 1001) t;`,
    replace: `SELECT count(*) FROM (SELECT 1 FROM vendas WHERE status = 'cancelada' LIMIT 1001) t;

-- o mesmo LIMIT, com as linhas procuradas no fim do arquivo
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM (SELECT 1 FROM vendas WHERE status = 'pendente' LIMIT 1001) t;`,
  },
  {
    find: `<p>Se a UI mostra <code>1000+</code> quando o resultado é 1001, nunca precisa contar mais.`,
    replace: `<p>As canceladas são uma a cada 23 vendas, espalhadas pelo ano: o scan junta as 1.001 e para, com 198 das 1.023 páginas lidas. As pendentes são todas do fim de dezembro, e a tabela está gravada em ordem de data. Para achar 1.001 delas o scan atravessa o ano inteiro e descarta 117.046 linhas (<code>Rows Removed by Filter</code>), lendo quase a tabela toda. O <code>LIMIT</code> só corta o que vem depois da última linha de que precisa. O planner não vê essa diferença: ele supõe as linhas espalhadas por igual (capítulo 15), e por isso cobra do <code>Limit</code> uma fração do scan nos dois planos. Se a contagem limitada é de um status que vive no fim da tabela, ela precisa de um índice em <code>status</code>.</p>
<p>Se a UI mostra <code>1000+</code> quando o resultado é 1001, nunca precisa contar mais.`,
  },

  // c16-1: o ciclo já está na lista acima; o desenho agora lê um plano
  {
    find: `${svgFigure('Ciclo de otimização')}\n\n`,
    replace: `<p>A etapa que mais se pula é a última: medir depois, com os mesmos parâmetros, e desfazer o que não ajudou.</p>\n\n`,
  },
  {
    find: `<p>Compare os dois planos pelo número de buffers e pelo <code>Execution Time</code>. O plano novo é um`,
    replace: `${drawing('plan-reading', 'O mesmo relatório, antes e depois do índice', 'As quatro perguntas, na ordem, e a linha do plano que responde a cada uma. Troque de plano sem sair da pergunta.')}

<p>O plano novo é um`,
  },

  // c16-2: o que os capítulos 13 e 14 já mostraram vira uma frase com o link
  {
    find: `<p>Existe índice em <code>criado_em</code>, mas o plano é <code>Seq Scan</code> com <code>Filter: ((criado_em)::date = …)</code>. Repare também na estimativa: o planner não tem estatística para a expressão <code>criado_em::date</code> e chuta uma seletividade padrão (0,5% para igualdade). Aqui o chute cai, por acaso, na mesma ordem de grandeza do real; com outra distribuição de dados ele erra por ordens de grandeza, e o erro se propaga para os nós de cima. A reescrita é um intervalo semiaberto sobre a coluna crua:</p>`,
    replace: `<p>É o caso da <a href="#c13-6">seção sobre consultas que não escalam</a>: há índice em <code>criado_em</code>, e o plano é um <code>Seq Scan</code> com <code>Filter: ((criado_em)::date = …)</code>. Há um segundo estrago, na estimativa: sem estatística para a expressão, o planner supõe 0,5% da tabela, 600 linhas. Vieram 330, e o chute ficou perto por acaso; com outros dados ele erra por muito, e o erro sobe para os nós de cima. A reescrita é um intervalo semiaberto:</p>`,
  },
  {
    find: `crie um <em>índice de expressão</em>: <code>CREATE INDEX ON usuarios (lower(email))</code>. A consulta precisa usar <em>exatamente</em> a mesma expressão. Para <code>timestamptz</code>,`,
    replace: `crie um <em>índice de expressão</em> (<a href="#c14-4">capítulo 14</a>): <code>CREATE INDEX ON usuarios (lower(email))</code>. Para <code>timestamptz</code>,`,
  },

  // c16-3: o provedor do banco é o builtin, com C.UTF-8
  {
    find: `Isso só funciona aqui porque o banco usa collation <code>C</code>. Com uma collation linguística`,
    replace: `Isso só funciona aqui porque a collation do banco (<code>C.UTF-8</code>) compara por bytes. Com uma collation linguística`,
  },
  {
    find: `usa B-tree em collation <code>C</code> ou com <code>text_pattern_ops</code>; <code>'%abc'</code> precisa`,
    replace: `usa B-tree numa collation que compara por bytes (<code>C</code>, <code>C.UTF-8</code>) ou com <code>text_pattern_ops</code>; <code>'%abc'</code> precisa`,
  },

  // c16-4: onde o tempo está
  {
    find: `<h3>Simulando o N+1 dentro do banco</h3>`,
    replace: `${drawing('n-plus-one-lanes', 'Onde estão os dois segundos', 'As mensagens de cada forma e a conta do tempo. Os tempos do banco foram medidos com estas tabelas; a rede é a que você escolher.')}

<h3>Simulando o N+1 dentro do banco</h3>`,
  },

  // c16-5: a profundidade e a virada de página
  {
    find: `<h3>Keyset (seek): continue de onde parou</h3>`,
    replace: `${drawing('page-turn', 'Uma venda chega entre a página 1 e a página 2', 'A mesma lista, da venda mais nova para a mais velha, com três formas de pedir a segunda página.')}

<h3>Keyset (seek): continue de onde parou</h3>`,
  },
  {
    find: `<h3>Medindo a profundidade</h3>`,
    replace: `<h3>Medindo a profundidade</h3>

${drawing('offset-vs-keyset', 'Quanto custa a página 5.001', 'O que cada forma lê para devolver 20 vendas, com o índice composto. Volte à página 1: lá as três custam o mesmo.')}
`,
  },

  // c16-8: o trabalho que fica fora da árvore
  {
    find: `<p>O plano do <code>DELETE</code> em si é igual nos dois casos. A diferença está na linha <code>Trigger for constraint vendas_usuario_id_fkey: time=… calls=10</code>: a checagem da FK é um trigger interno, executado uma vez por linha apagada, e sem índice cada chamada lê as 120 mil vendas. Esse tempo não aparece em nenhum nó do plano, só nessa linha, e é por isso que tanta gente não percebe. Com 10 linhas apagadas a diferença já é grande; numa purga de 100 mil usuários, é a diferença entre segundos e horas.</p>`,
    replace: `<p>O plano do <code>DELETE</code> em si é igual nos dois casos. A diferença está na linha <code>Trigger for constraint vendas_usuario_id_fkey: time=… calls=10</code>: a checagem da FK é um trigger interno, executado uma vez por linha apagada, e sem índice cada chamada lê as 120 mil vendas. Esse tempo não aparece em nenhum nó do plano, só nessa linha, e é por isso que tanta gente não percebe.</p>

${drawing('fk-check-per-row', 'Uma verificação por usuário apagado', 'O que o <code>EXPLAIN ANALYZE</code> mostra e o que cada chamada do gatilho lê. Aumente o número de usuários apagados.')}

<p>Aqui cada chamada sem índice custa uns 2,5 ms. Apagar 5.000 usuários leva treze segundos, contra 17 ms com o índice, e o preço de cada chamada cresce com a tabela filha: com cem vezes mais vendas, os mesmos 5.000 passariam de vinte minutos.</p>`,
  },

  // c16-9: a aposta do LIMIT
  {
    find: `<p><code>Rows Removed by Filter</code> na casa dos milhares, e um buffer por linha lida (cada entrada do índice aponta para uma página diferente do heap). O planner estima a raridade do filtro supondo que as colunas são independentes e que as linhas que passam estão espalhadas uniformemente pela ordem do índice. Quando as linhas que passam estão concentradas no fim da ordem, o custo explode. O índice certo começa pelas colunas de igualdade e termina na de ordenação:</p>`,
    replace: `<p>São 11.381 entradas percorridas e 11.415 páginas lidas para devolver dez linhas: cada entrada do índice aponta para uma página diferente do heap. O planner sabia que o filtro era raro. O que ele supõe, sem ter como conferir, é que as linhas que passam estão espalhadas por igual pela ordem do índice. Quando elas estão todas no fim, a conta dele fica centenas de vezes abaixo do real.</p>

${drawing('topn-walks-the-index', 'Até onde o LIMIT anda', 'O planner aposta que as dez aparecem logo. Se são raras, ou estão no fim da ordem, ele anda até achar.')}

<p>O índice certo começa pelas colunas de igualdade e termina na de ordenação:</p>`,
  },
  {
    find: `<p><code>x NOT IN (1, 2, NULL)</code> nunca é verdadeiro: <code>x &lt;&gt; NULL</code> é <code>NULL</code>, e o <code>AND</code> de tudo fica <code>NULL</code>. Com subconsulta (<code>NOT IN (SELECT col …)</code>) é pior: além da armadilha do <code>NULL</code>, o planner`,
    replace: `<p>Um <code>NULL</code> na lista faz <code>NOT IN</code> não devolver nada (<a href="#c01-8">capítulo 1</a>). Com subconsulta (<code>NOT IN (SELECT col …)</code>) há também um custo: o planner`,
  },

  // c16-11: ler três planos prontos
  {
    find: `</section>
<section class="sec" id="c16-12">`,
    replace: `
<p>Para fechar o método, três consultas lentas deste capítulo, com a parte do plano que importa em cada uma:</p>

<figure class="x-static"><figcaption>Três planos</figcaption><pre><code data-lang="text">-- 1. SELECT count(*), sum(total) FROM vendas WHERE criado_em::date = '2025-03-10'
Seq Scan on vendas  (rows=600) (actual rows=330 loops=1)
  Filter: ((criado_em)::date = '2025-03-10'::date)
  Rows Removed by Filter: 119670

-- 2. SELECT … FROM importacao c JOIN vendas v ON v.usuario_id = c.usuario_id WHERE c.lote = 'novo'
Nested Loop  (rows=3) (actual rows=320000 loops=1)
  -&gt;  Seq Scan on importacao c  (rows=1) (actual rows=40000 loops=1)
  -&gt;  Bitmap Heap Scan on vendas v  (rows=8) (actual rows=8 loops=40000)

-- 3. DELETE FROM usuarios WHERE id &gt; 19900
Delete on usuarios  (actual time=0.050 rows=0 loops=1)
  -&gt;  Index Scan using usuarios_pkey on usuarios  (actual rows=100 loops=1)
Trigger for constraint vendas_usuario_id_fkey: time=306.919 calls=100</code></pre></figure>

${quiz({
      id: 'c16-q4',
      question: 'Em qual dos três a correção é criar um índice?',
      right: 'Só no 3. O 1 pede outra forma da condição, e o 2, um <code>ANALYZE</code>.',
      wrong: [
        'No 1 e no 3: um <code>Seq Scan</code> que descarta 119.670 linhas sempre pede um índice.',
        'No 1 e no 2: são os que leem linhas demais, e o 3 leva 0,05 ms.',
        'Nos três: cada um deles repete ou desperdiça leitura.',
      ],
      why: `<p>No 3, a árvore é rápida e o tempo está no gatilho: cem chamadas de 3 ms, cada uma uma leitura de <code>vendas</code> inteira, porque falta o índice em <code>usuario_id</code>. No 1, o índice em <code>criado_em</code> já existe, e é o <code>::date</code> na coluna que o deixa de fora. No 2, o índice também existe e é usado 40 mil vezes: o planner esperava uma linha de <code>importacao</code> e vieram 40 mil, sinal de estatística velha.</p>`,
    })}
</section>
<section class="sec" id="c16-12">`,
  },
  {
    find: `<code>EXPLAIN ANALYZE DELETE …</code> apaga as linhas. <code>EXPLAIN ANALYZE</code> de um <code>UPDATE</code> dispara triggers, escreve WAL e segura locks. Em produção, meça DML dentro de <code>BEGIN; EXPLAIN ANALYZE …; ROLLBACK;</code>.`,
    replace: `<code>EXPLAIN ANALYZE DELETE …</code> apaga as linhas, como o <a href="#c15-3">capítulo 15</a> mostrou. Em produção, meça DML dentro de <code>BEGIN; EXPLAIN ANALYZE …; ROLLBACK;</code>, sabendo que os triggers disparam, o WAL é escrito e os locks ficam até o <code>ROLLBACK</code>.`,
  },
  // c16-e14: no dia 31 não houve venda
  {
    find: `Preencha <code>resumo_diario</code> com uma linha por dia de <strong>dezembro de 2025</strong> (dia no fuso da sessão), contando as vendas não canceladas (<code>vendas</code>) e somando seu <code>total</code> (<code>receita</code>).`,
    replace: `Preencha <code>resumo_diario</code> com uma linha por dia de <strong>dezembro de 2025</strong> em que houve venda não cancelada (dia no fuso da sessão), contando essas vendas (<code>vendas</code>) e somando o <code>total</code> delas (<code>receita</code>). Um dia sem vendas pode ficar de fora ou entrar com zero.`,
  },
  // c16: date_trunc com três argumentos só é IMMUTABLE desde o 16
  {
    find: `<code>date_trunc('day', criado_em, 'America/Sao_Paulo')</code> (a versão de três argumentos) e`,
    replace: `<code>date_trunc('day', criado_em, 'America/Sao_Paulo')</code> (a versão de três argumentos, imutável desde o PostgreSQL 16) e`,
  },
];
