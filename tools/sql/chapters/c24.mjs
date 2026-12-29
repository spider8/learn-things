// Capítulo 24, modelos de execução e joins: a estimativa que custa de verdade, o tamanho do vetor e o que o 19 mudou.
import { svgFigure, drawing, exercise } from './marks.mjs';

export const edits = [
  // c24-3: por que o vetor tem esse tamanho
  {
    find: `que o compilador vetoriza com SIMD:</p>`,
    replace: `que o compilador vetoriza com SIMD.</p>
<p>O tamanho do vetor é um meio-termo. Pequeno demais, a conversa entre os operadores volta a pesar: com um valor por vetor, é o Volcano outra vez. Grande demais, os vetores de uma consulta não cabem juntos no cache da CPU, e cada operador busca de novo na memória o que o anterior acabou de escrever. 2.048 valores de 8 bytes são 16 kB, e uma dúzia de colunas assim ainda cabe num cache L2 de 256 kB. O artigo do MonetDB/X100, citado no fim do capítulo, mede essa curva: o melhor tamanho fica perto de mil, qualquer um entre 128 e 8 mil serve, e dali em diante o tempo volta a subir.</p>
<p>Um filtro e uma soma sobre um lote ficam assim:</p>`,
  },
  {
    find: `É um problema clássico após atualizações de versão em que o JIT passou a vir ligado (PG 12).`,
    replace: `É um problema clássico desde que o JIT passou a vir ligado, no PG 12. O PostgreSQL 19, de novembro de 2026, voltou atrás e o traz desligado: as notas da versão dizem que decidir pelo custo estimado se mostrou pouco confiável.`,
  },
  // c24-5: uma tupla por bucket é a meta, não o que sai
  {
    find: `mirando uma tupla por bucket. <code>Batches: 1</code>`,
    replace: `mirando uma tupla por bucket. É uma média, não uma promessa: os 20 mil clientes ocupam 15.028 dos baldes, e o mais cheio guarda 5, que o probe compara um a um. <code>Batches: 1</code>`,
  },
  // c24-6: o FULL JOIN não é um caso em que o merge vence o hash
  {
    find: `
  <li><code>FULL OUTER JOIN</code> com condições que o hash não suporta bem.</li>`,
    replace: '',
  },
  {
    find: `<p>Na prática, com memória suficiente, o hash join costuma vencer o merge com Sort, e o merge vence quando a ordem é gratuita e barata de ler.</p>`,
    replace: `<p>Na prática, com memória suficiente, o hash join costuma vencer o merge com Sort, e o merge vence quando a ordem é gratuita e barata de ler.</p>
<p>O <code>FULL JOIN</code> não entra nessa conta. Por igualdade, os dois servem (<code>Hash Full Join</code> e <code>Merge Full Join</code>). Sem igualdade, nenhum: o nested loop não sabe quais linhas do lado interno ficaram sem par, e <code>ON a.id &lt; b.lo</code> é recusado com <code>FULL JOIN is only supported with merge-joinable or hash-joinable join conditions</code>.</p>`,
  },
  {
    find: `<div class="x-quiz" id="c24-q4">`,
    replace: `${exercise({
      id: 'c24-e16', title: 'Quantos pares, sem fazer o join', level: 2, check: 'result',
      task: `<p>O join <code>entregas a JOIN entregas b ON b.prazo = a.prazo</code> repete a chave dos dois lados: <code>prazo</code> só tem 15 valores, em 50 mil linhas. Devolva quantos pares ele produziria (coluna <code>pares</code>) <strong>sem executar o join</strong>, a partir de quantas vezes cada prazo aparece.</p>`,
      hints: [
        `Uma chave que aparece 3 vezes de um lado e 5 do outro dá 15 pares. E uma que aparece <code>n</code> vezes dos dois lados?`,
        `Conte as linhas de cada <code>prazo</code> numa subconsulta e some <code>n * n</code> por fora.`,
      ],
      solution: `SELECT sum(n * n) AS pares
FROM (SELECT prazo, count(*) AS n FROM entregas GROUP BY prazo) g;`,
      explain: `<p>São mais de 166 milhões de pares, saídos de 50 mil linhas. É a mesma conta para qualquer algoritmo, porque o resultado do join não depende dele. O que muda é o caminho: o merge volta ao começo do grupo a cada linha externa, o hash percorre o balde inteiro, e o nested loop refaz a busca. Quando a chave se repete dos <strong>dois</strong> lados, nenhum dos três é linear no tamanho das tabelas: o custo é, no mínimo, o do que sai.</p>`,
    })}
<div class="x-quiz" id="c24-q4">`,
  },
  // c24-7: até o 18
  {
    find: `Por isso o PostgreSQL não converte <code>NOT IN</code> em anti join: ele executa`,
    replace: `Por isso o PostgreSQL, até o 18, não converte <code>NOT IN</code> em anti join: ele executa`,
  },
  {
    find: `cai para uma subconsulta reexecutada linha a linha, que é catastrófica.</p>`,
    replace: `cai para uma subconsulta reexecutada linha a linha, que é catastrófica. O 19 faz a conversão quando consegue provar que não há <code>NULL</code> em nenhum dos lados, como em duas colunas <code>NOT NULL</code>. Com uma coluna que aceita <code>NULL</code>, nada mudou, e a regra de escrever <code>NOT EXISTS</code> continua valendo.</p>`,
  },
  {
    find: `Esse é o motivo de o planner não poder transformar <code>NOT IN</code> em anti join, e de`,
    replace: `Esse é o motivo de o planner não poder transformar este <code>NOT IN</code> em anti join, e de`,
  },
  {
    find: `<code>NOT IN</code> não vira anti join por causa do <code>NULL</code> e pode`,
    replace: `<code>NOT IN</code> não vira anti join por causa do <code>NULL</code> (no 19, vira se as colunas não o aceitam) e pode`,
  },
  // c24-8: com count(*) o Nested Loop ganhava no relógio, e o plano "errado" era o mais rápido
  {
    find: `SELECT count(*) FROM cli c JOIN ped p ON p.cli_id = c.id
WHERE c.id % 2 = 0;`,
    replace: `SELECT sum(p.valor) FROM cli c JOIN ped p ON p.cli_id = c.id
WHERE c.id % 2 = 0;`,
    times: 2,
  },
  {
    find: `<p>No <code>Seq Scan on cli</code>, compare <code>rows=100</code> (estimado) com <code>rows=10000</code> (real). Com 100 clientes, um nested loop com 100 buscas era a escolha certa; com 10 mil, são 10 mil buscas de índice, e o <code>Nested Loop</code> real devolve 100× mais linhas que o estimado. Um índice sobre a expressão faz o <code>ANALYZE</code> coletar estatísticas dela:</p>`,
    replace: `<p>No <code>Seq Scan on cli</code>, compare <code>rows=100</code> (estimado) com <code>rows=10000</code> (real). Com 100 clientes, um nested loop com 100 buscas era a escolha certa. Com 10 mil, são 10 mil descidas no índice e, em cada uma, umas dez páginas de <code>ped</code>: os <code>Buffers</code> do nó de cima somam quase 120 mil acessos, para uma tabela que tem 1.274 páginas. Um índice sobre a expressão faz o <code>ANALYZE</code> coletar estatísticas dela:</p>`,
  },
  {
    find: `<p>Agora a estimativa é 10000 e o plano é um <code>Hash Join</code>. (Desde`,
    replace: `<p>Agora a estimativa é 10000, o plano é um <code>Hash Join</code> e a mesma resposta sai de 1.432 páginas. (Desde`,
  },
  {
    find: `o primeiro nó onde a diferença explode é onde o plano começou a dar errado.</p>`,
    replace: `o primeiro nó onde a diferença explode é onde o plano começou a dar errado.</p>
<p>A estimativa certa não promete o plano mais rápido em todo caso. Troque <code>sum(p.valor)</code> por <code>count(*)</code> e o nested loop da estimativa errada vence no relógio, em cerca de metade do tempo: o índice basta, ninguém vai à tabela, e tudo já está em memória. O que ela promete é que o planner saiba o tamanho do que vai fazer. O custo que ele compara supõe páginas a buscar, e é o que protege você no dia em que elas não estiverem em memória.</p>`,
  },
  {
    find: `SELECT count(*) FROM cli c JOIN ped p ON p.cli_id = c.id WHERE c.id % 3 = 0`,
    replace: `SELECT sum(p.valor) FROM cli c JOIN ped p ON p.cli_id = c.id WHERE c.id % 3 = 0`,
    times: 2,
  },
  {
    find: `a segunda opção não custa manutenção de índice nas escritas. Esquecer`,
    replace: `a segunda opção não custa manutenção de índice nas escritas. A consulta passa de 80 mil acessos a páginas para 1.422. Esquecer`,
  },
  // c24-8: os caminhos em páginas; linha a linha é a figura do capítulo 5
  {
    find: `<p>O algoritmo mais simples: para cada linha do lado externo, percorra o lado interno procurando pares.</p>`,
    replace: `<p>O algoritmo mais simples: para cada linha do lado externo, percorra o lado interno procurando pares. Ele e os outros três caminhos andam linha a linha na <a href="#c05-10">figura do capítulo 5</a>.</p>`,
  },
  {
    find: `<p>Forçar cada algoritmo na mesma consulta mostra onde o custo vai parar.`,
    replace: `${drawing('join-pages', 'O preço de cada caminho, conforme o lado de fora cresce',
      'O índice cobra por linha de fora; o hash cobra a tabela inteira uma vez. As contas são de páginas tocadas, medidas nas tabelas deste capítulo, e a faixa em que elas se cruzam é onde uma estimativa errada sai cara.')}
<p>Forçar cada algoritmo na mesma consulta mostra onde o custo vai parar.`,
  },
  {
    find: svgFigure('Hash join com batches'),
    replace: '',
  },
  {
    find: `<h3>Tempo até a primeira linha</h3>`,
    replace: `${drawing('first-row-cost', 'Quanto se lê até a primeira linha',
  'Todas as consultas pedem uma linha só, com LIMIT 1. Um nó que acumula só a solta depois de ver a última.')}
<h3>Tempo até a primeira linha</h3>`,
  },
  {
    find: `(aparece como <code>Batches: 16 (originally 8)</code>).</p>`,
    replace: `(aparece como <code>Batches: 16 (originally 8)</code>).</p>
${drawing('hash-join-batches', 'Quem espera no disco',
  'Doze dos 20 mil clientes. Quem não é do lote da vez espera no disco, dos dois lados do join.')}`,
  },
  {
    find: `o planner sabe que só vai consumir 5 linhas das 20 mil.</p>`,
    replace: `o planner sabe que só vai consumir 5 linhas das 20 mil. O pedido descendo e a linha subindo, uma de cada vez, estão na <a href="#c21-9">figura do capítulo 21</a>: compare lá o <code>LIMIT</code> com e sem um <code>Sort</code> no meio.</p>`,
  },
  {
    find: `emite cada grupo quando a chave muda. Nenhuma tabela hash, nenhuma ordenação.</p>`,
    replace: `emite cada grupo quando a chave muda. Nenhuma tabela hash, nenhuma ordenação. Os dois algoritmos andam sobre as mesmas linhas na <a href="#c06-12">figura do capítulo 6</a>.</p>`,
  },
  {
    find: `<div class="x-example" id="c24-x23"`,
    replace: `${drawing('sort-runs', 'Ordenar o que não cabe na memória', 'Sem espaço para tudo, ordena-se em trechos e depois se juntam os trechos. Com memória para poucos de cada vez, a junção precisa de mais de uma passada.')}
<div class="x-example" id="c24-x23"`,
  },
  // ---- três planos prontos: as páginas de cada um, antes de rodar ----
  {
    find: `<div class="x-quiz" id="c24-q6">`,
    replace: `${exercise({
      id: 'c24-e17', title: 'Quantas páginas, antes de rodar', level: 2, check: 'result', attributes: 'data-ordered="1"',
      task: `<p>Três planos para a mesma consulta, que soma os pedidos de 500 clientes:</p>
    <pre>SELECT sum(p.valor) FROM cli c JOIN ped p ON p.cli_id = c.id WHERE c.id % 40 = 0

A  Hash Join
     -&gt;  Seq Scan on ped p
     -&gt;  Hash
           -&gt;  Seq Scan on cli c   (500 linhas passam no filtro)

B  Nested Loop
     -&gt;  Seq Scan on cli c         (500 linhas passam no filtro)
     -&gt;  Index Scan using ped_cli on ped p   (10 linhas, loops=500)

C  Nested Loop
     -&gt;  Seq Scan on cli c         (500 linhas passam no filtro)
     -&gt;  Seq Scan on ped p         (200000 linhas, loops=500)</pre>
    <p>Sem rodar a consulta, calcule quantas páginas cada plano toca. Conte 2 páginas por descida no índice (a raiz e a folha) e uma página de <code>ped</code> para cada linha que ele acha. Colunas <code>plano</code> (<code>'A'</code>, <code>'B'</code>, <code>'C'</code>) e <code>paginas</code>, do plano mais barato para o mais caro.</p>`,
      hints: [
        `O tamanho de cada tabela em páginas está em <code>pg_class.relpages</code>. Um <code>Seq Scan</code> lê todas, mesmo que o filtro descarte quase tudo.`,
        `<code>loops=500</code> quer dizer que o nó inteiro roda 500 vezes. No hash join, cada tabela é lida uma vez só.`,
        `Para o B: as páginas de <code>cli</code>, mais 500 × (2 + 10).`,
      ],
      solution: `WITH t AS (
  SELECT (SELECT relpages FROM pg_class WHERE oid = 'cli'::regclass) AS cli,
         (SELECT relpages FROM pg_class WHERE oid = 'ped'::regclass) AS ped
)
SELECT plano, paginas
FROM t, LATERAL (VALUES
  ('A', cli + ped),
  ('B', cli + 500 * (2 + 10)),
  ('C', cli + 500 * ped)
) AS v (plano, paginas)
ORDER BY paginas;`,
      explain: `<p>Dá 1.422, 6.148 e 637.148. Rodando de verdade, o <code>Buffers</code> do topo mostra 1.422, 6.064 e 637.148: o B sai um pouco menor porque alguns clientes têm menos de 10 pedidos.</p>
    <p>O número que decide é o <code>loops</code>. No C, a tabela inteira é relida para cada cliente, e é esse o plano que sobra quando falta o índice e o hash não serve, como numa condição com <code>&lt;</code> ou <code>OR</code>, ou quando o planner acha que virá um cliente só. O B depende de quantos clientes vêm: com 100, a conta dá 1.348 páginas e ele passa na frente do hash; com 10 mil, passa de 120 mil. O A não muda. Páginas também não são tempo: com tudo em memória, o B costuma ganhar do A nesta consulta, porque o A ainda precisa passar as 200 mil linhas de <code>ped</code> pelo hash.</p>`,
    })}
<div class="x-quiz" id="c24-q6">`,
  },
  // c24-e10: testar a chave primária não dá anti-join no 18
  {
    find: `Uma alternativa equivalente é <code>LEFT JOIN ped p ON p.cli_id = c.id WHERE p.id IS NULL</code>, que o planner também transforma em anti join.`,
    replace: `Uma alternativa equivalente é <code>LEFT JOIN ped p ON p.cli_id = c.id WHERE p.cli_id IS NULL</code>, que o planner também transforma em anti-join, porque testa a coluna do <code>ON</code>. Com <code>WHERE p.id IS NULL</code> o resultado é o mesmo, mas o plano faz o join inteiro e filtra depois.`,
  },
];
