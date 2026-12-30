// Capítulo 19, MVCC: a página, o snapshot, o horizonte e o círculo dos xids viram figuras.
import { drawing, exercise, svgFigure } from './marks.mjs';

export const edits = [
  // c19-1: a página parada vira a vida de uma página, com os números que o exemplo seguinte lê
  {
    find: svgFigure('Layout de uma página de heap do PostgreSQL'),
    replace: `<p>A figura faz numa página nova o que o setup deste capítulo fez em <code>hist</code>, e segue com o <code>VACUUM</code>. A cor é a da linha: siga uma cor do índice até o line pointer e dele até a versão.</p>
${drawing('heap-page-life', 'Uma página, comando a comando', 'Um <code>UPDATE</code> escreve outra versão e deixa a velha apontando para ela. Só o <code>VACUUM</code> abre espaço, e o índice nem percebe que os bytes mudaram de lugar.')}
<p>O <code>pageinspect</code> lê os bytes da página de verdade. Aqui é a de <code>hist</code>, no ponto em que o <code>DELETE</code> a deixou. Em <code>lp_flags</code>, 1 é <code>NORMAL</code> (leva a uma tupla), 2 é <code>REDIRECT</code> (encaminha para outro line pointer), 3 é <code>DEAD</code> (a tupla já saiu, mas um índice ainda aponta para cá) e 0 é <code>UNUSED</code> (livre).</p>`,
  },
  // c19-4: a mesma página com e sem um índice na coluna que muda
  {
    find: `<h3>Página cheia: fillfactor</h3>`,
    replace: `<p>A figura refaz a página da seção 1, agora olhando para os índices. Ande até o <code>VACUUM</code> com um índice só, depois ligue o segundo e ande de novo.</p>
${drawing('heap-page-hot', 'O que um índice a mais custa', 'Com HOT, o índice continua apontando para a raiz da cadeia. Um índice na coluna que muda tira esse atalho de todos os outros.')}
<h3>Página cheia: fillfactor</h3>`,
  },
  // c19-2: as regras em cima de uma régua, antes de o laboratório as mostrar no servidor
  {
    find: `<p>A regra 5 é o coração do MVCC:`,
    replace: `<p>A figura aplica as regras 2, 3 e 5 à linha 2 de <code>hist</code>, a que foi atualizada duas vezes. As regras 1 e 4 valem para quem lê o que ela mesma escreveu, e ficam para a seção do <code>cmin</code>.</p>
${drawing('version-for-snapshot', 'Qual versão este snapshot enxerga', 'Cada versão vale entre quem a criou e quem a substituiu. O snapshot escolhe o ponto da régua, e nunca encontra duas.')}
<p>Os dois laboratórios desta seção são posições dessa régua. No primeiro, a escrita veio depois do snapshot, e a versão velha continua valendo. No segundo, ela estava em andamento na hora da foto.</p>
<p>A regra 5 é o coração do MVCC:`,
  },
  // c19-4: outra tabela ff100, a do capítulo 22, aparecia no resultado
  {
    find: `WHERE relname IN ('ff100', 'ff70')
ORDER BY relname;</pre></div>

<p>Os dois atualizam 1.000 linhas (10%).`,
    replace: `WHERE schemaname = 'c19' AND relname IN ('ff100', 'ff70')
ORDER BY relname;</pre></div>

<p>Os dois atualizam 1.000 linhas (10%).`,
  },
  {
    find: `<p>O que o <code>VACUUM</code> comum <strong>não</strong> faz:`,
    replace: `<p>As figuras das seções 1 e 4 terminam num <code>VACUUM</code> de uma página só: são os passos 1 a 3, com os line pointers e as entradas dos índices à vista.</p>
<p>O que o <code>VACUUM</code> comum <strong>não</strong> faz:`,
  },
  // c19-5: por que o VERBOSE diz 1.000 e a contagem dizia 4.333
  {
    find: `As contagens de <code>pg_stat_user_tables</code> são estimativas mantidas pelo sistema de estatísticas;`,
    replace: `</p>
<p>O <code>VERBOSE</code> diz <code>1000 removed</code>, e a contagem de antes dizia 4.333 mortas. As outras 3.333 já tinham saído: o <code>DELETE</code> leu a tabela inteira e, ao passar pelas páginas cheias, podou as versões que o <code>UPDATE</code> tinha deixado. É o <em>pruning</em> da seção anterior. Delas sobrava só o line pointer, que um índice ainda apontava, e por isso a linha dos índices fala em <code>4333 dead item identifiers removed</code>.</p>
<p>As contagens de <code>pg_stat_user_tables</code> são estimativas mantidas pelo sistema de estatísticas;`,
  },
  // c19-5: o arquivo, página por página
  {
    find: `<h3>VACUUM FULL e bloat</h3>`,
    replace: `${drawing('file-after-vacuum', 'O arquivo depois de cada comando', 'O <code>VACUUM</code> só devolve ao sistema as páginas vazias do fim. As do meio ficam guardadas para as próximas linhas.')}
<h3>VACUUM FULL e bloat</h3>`,
  },
  // c19-7: o caminho do index-only scan, com o mapa no meio
  {
    find: `<div class="x-example" id="c19-x21"`,
    replace: `${drawing('index-only-visibility-map', 'Uma escrita apaga o bit da página', 'O índice não sabe se a linha ainda vale. Quem dispensa a ida à tabela é o bit da página, e uma única escrita o apaga para todas as linhas dela.')}
<div class="x-example" id="c19-x21"`,
  },
  // c19-8: a aritmética circular desenhada
  {
    find: `Isso é o <strong>wraparound</strong>.</p>`,
    replace: `Isso é o <strong>wraparound</strong>.</p>
${drawing('xid-circle', 'O círculo dos xids', 'O número dá a volta: o que está a mais de 2 bilhões de distância passa a parecer futuro. Congelar tira a linha da comparação.')}`,
  },
  // c19-9: o horizonte antes do laboratório que o grava
  {
    find: `são <em>recently dead</em>: mortas para os snapshots novos, mas mantidas. O laboratório abaixo grava`,
    replace: `são <em>recently dead</em>: mortas para os snapshots novos, mas mantidas.</p>
<p>O horizonte é um só para o banco inteiro. O servidor não sabe que tabelas uma transação aberta ainda vai ler, então guarda as versões de todas. Escolha na figura o que a sessão esquecida fez.</p>
${drawing('vacuum-horizon', 'O que uma transação esquecida segura', 'O <code>VACUUM</code> só remove o que morreu antes do horizonte, e quem o segura é a transação mais antiga do banco, mesmo que nunca tenha tocado nesta tabela.')}
<p>O laboratório abaixo grava`,
  },
  // c19-9: o horizonte calculado à mão
  {
    find: `<div class="x-quiz" id="c19-q6">`,
    replace: `${exercise({
      id: 'c19-e17', number: 17, title: 'Onde está o horizonte?', level: 2, check: 'result', attributes: 'data-names="1"',
      task: `<p>O editor já traz quatro sessões de um servidor, como o <code>pg_stat_activity</code> as mostra, e o <code>xmax</code> de cinco versões apagadas por transações que commitaram. Não há slots, réplicas nem transações preparadas.</p>
<p>Devolva uma linha com <code>pid</code> (quem segura o horizonte), <code>horizonte</code> e <code>removiveis</code> (quantas das cinco versões um <code>VACUUM</code> pode tirar agora).</p>`,
      starter: `WITH sessoes (pid, state, backend_xid, backend_xmin) AS (VALUES
  (101, 'active',              NULL::int, 846::int),
  (102, 'idle in transaction', 851,       NULL),
  (103, 'idle in transaction', NULL,      NULL),
  (104, 'idle in transaction', 870,       840)
), mortas (versao, xmax) AS (VALUES
  ('a', 836), ('b', 839), ('c', 843), ('d', 849), ('e', 860)
)
SELECT `,
      hints: [
        `O horizonte é o menor valor entre todos os <code>backend_xid</code> e todos os <code>backend_xmin</code>.`,
        `<code>least(backend_xid, backend_xmin)</code> ignora <code>NULL</code> e dá o que cada sessão segura. A sessão 103 não segura nada.`,
        `Uma versão pode sair quando o <code>xmax</code> dela é <strong>menor</strong> que o horizonte.`,
      ],
      solution: `WITH sessoes (pid, state, backend_xid, backend_xmin) AS (VALUES
  (101, 'active',              NULL::int, 846::int),
  (102, 'idle in transaction', 851,       NULL),
  (103, 'idle in transaction', NULL,      NULL),
  (104, 'idle in transaction', 870,       840)
), mortas (versao, xmax) AS (VALUES
  ('a', 836), ('b', 839), ('c', 843), ('d', 849), ('e', 860)
)
SELECT pid, least(backend_xid, backend_xmin) AS horizonte,
       (SELECT count(*) FROM mortas WHERE xmax < least(backend_xid, backend_xmin)) AS removiveis
FROM sessoes
ORDER BY horizonte NULLS LAST
LIMIT 1;`,
      explain: `<p>É a sessão 104. O xid dela, 870, é o mais novo da lista, mas o snapshot é o mais antigo: ela está em <code>REPEATABLE READ</code> e o tirou quando a 840 ainda estava em andamento. Só as versões <code>a</code> e <code>b</code> morreram antes disso.</p><p>Quem procura só o <code>backend_xid</code> mais antigo culpa a 102. Encerrar a 104 leva o horizonte até 846, o snapshot da 101, e libera mais uma versão. A 103 está ociosa numa transação e não atrapalha o <code>VACUUM</code>: só leu, em <code>READ COMMITTED</code>.</p>`,
    })}
<div class="x-quiz" id="c19-q6">`,
  },
  // c19-9: o que mais a sessão parada segura está no c21
  {
    find: `e esse xid em andamento segura o horizonte do mesmo jeito.</p>`,
    replace: `e esse xid em andamento segura o horizonte do mesmo jeito. O que mais uma sessão parada segura está em <a href="#c21-11">estados da sessão</a>.</p>`,
  },
  // c19-e9: a conta parte da estimativa, e contar as linhas dá outro número quando ela está velha
  {
    find: `precisa acumular para o autovacuum disparar um <code>VACUUM</code>. Uma coluna, <code>limite</code>.`,
    replace: `precisa acumular para o autovacuum disparar um <code>VACUUM</code>. O autovacuum não conta as linhas: parte da estimativa em <code>pg_class.reltuples</code>. Uma coluna, <code>limite</code>.`,
  },
];
