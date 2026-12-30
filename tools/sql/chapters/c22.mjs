// Capítulo 22, storage: os bytes da página e da tupla, quem sai do buffer pool, e o que o WAL refaz depois de uma queda.
import { drawing, exercise, quiz, svgFigure } from './marks.mjs';

export const edits = [
  // O setup: `grande` era UNLOGGED, e uma queda do servidor a deixava vazia para sempre, também no modelo. Agora ela é
  // comum, e quem mostra o fork _init é `rascunho`.
  {
    find: String.raw`-- UNLOGGED e fillfactor 10 para o setup ser rápido; VACUUM grava hint bits e o VM.\nCREATE UNLOGGED TABLE grande (`,
    replace: String.raw`-- fillfactor 10 para o setup ser rápido; VACUUM grava hint bits e o VM.\nCREATE TABLE grande (`,
  },
  {
    find: String.raw`VACUUM grande;\n\n-- Uma faixa de WAL conhecida`,
    replace: String.raw`VACUUM grande;\n\n-- Uma tabela sem WAL, para ver o fork _init e o que o checkpoint não grava\nCREATE UNLOGGED TABLE rascunho (id int, pad text);\nINSERT INTO rascunho SELECT g, repeat('x', 100) FROM generate_series(1, 500) g;\n\n-- Uma faixa de WAL conhecida`,
  },
  // c22-1: os tamanhos dos mapas na listagem batem com a conta da seção 6
  { find: `688128 jan 10 03:12 24601_fsm `, replace: `622592 jan 10 03:12 24601_fsm ` },
  { find: ` 90112 jan 10 03:12 24601_vm `, replace: ` 81920 jan 10 03:12 24601_vm ` },
  {
    find: `(f LIKE pg_relation_filenode('c22.contas') || '%' OR f LIKE pg_relation_filenode('c22.grande') || '%')`,
    replace: `(f LIKE pg_relation_filenode('c22.contas') || '%' OR f LIKE pg_relation_filenode('c22.rascunho') || '%')`,
  },
  {
    find: `<code>grande</code> é <code>UNLOGGED</code> e tem também o <code>_init</code>.`,
    replace: `<code>rascunho</code> é <code>UNLOGGED</code> e tem também o <code>_init</code>, com zero bytes: depois de uma queda, a recuperação o copia por cima do principal, e a tabela volta vazia.`,
  },
  // c22-2: a página em escala
  {
    find: svgFigure('Layout de uma página de heap de 8 KB: cabeçalho, line pointers crescendo para a direita, espaço livre, tuplas crescendo para a esquerda e área especial'),
    replace: `<ul>
  <li>o <strong>cabeçalho</strong>, de 24 bytes: <code>pd_lsn</code> (8), <code>pd_checksum</code>, <code>pd_flags</code>, <code>pd_lower</code>, <code>pd_upper</code>, <code>pd_special</code> e o tamanho com a versão (2 cada), e <code>pd_prune_xid</code> (4);</li>
  <li>os <strong>line pointers</strong>, de 4 bytes cada: a posição da tupla (15 bits), o estado (2) e o tamanho (15). Crescem do início para o fim;</li>
  <li>as <strong>tuplas</strong>, que crescem do fim para o início, com o espaço livre entre elas e os ponteiros;</li>
  <li>a <strong>área especial</strong>, que o heap deixa vazia e os índices usam.</li>
</ul>
<p>Duas páginas de <code>contas</code>, a tabela deste capítulo, em escala: cada fileira tem 512 bytes. Insira linhas e veja para que lado cada limite anda. Quantas ainda cabem na página 12?</p>
${drawing('heap-page-header', 'Uma página de 8 KB, byte a byte', 'Os ponteiros crescem para a frente e as tuplas para trás. A página está cheia quando <code>lower</code> encosta em <code>upper</code>.')}`,
  },
  // c22-3: a figura vem depois da regra do alinhamento, que é o que ela mostra
  {
    find: `<p>Cada tupla de heap começa com <code>HeapTupleHeaderData</code>, 23 bytes de controle de MVCC e formato:</p>`,
    replace: `<p>Cada tupla de heap começa com <code>HeapTupleHeaderData</code>, 23 bytes de controle de MVCC e formato: <code>t_xmin</code> e <code>t_xmax</code> (4 bytes cada), <code>t_cid</code> (4), <code>t_ctid</code> (6), as flags de <code>t_infomask2</code> e <code>t_infomask</code> (2 cada) e <code>t_hoff</code> (1), que diz onde os dados começam. Se a linha tem algum nulo, um bitmap vem logo depois. O total é arredondado para um múltiplo de 8, e por isso os dados quase sempre começam no byte 24.</p>`,
  },
  {
    find: svgFigure('Layout de uma tupla: cabeçalho de 23 bytes, bitmap de nulos opcional, padding até t_hoff e dados das colunas'),
    replace: `<p>O cabeçalho é a mesma coisa em toda tupla. Numa tabela com poucas colunas pequenas, ele é a maior parte da linha.</p>`,
  },
  {
    find: `<div class="x-example" id="c22-x9"`,
    replace: `<p>A figura traz as oito colunas de <code>ruim</code>, uma tabela deste capítulo. Cada fileira tem 8 bytes, e uma coluna de 8 bytes só cabe numa fileira vazia. Antes de mexer, estime quantos bytes você consegue tirar da tupla só trocando a ordem.</p>
${drawing('tuple-layout', 'A mesma linha em outra ordem', 'Cada tipo só começa num endereço múltiplo do seu alinhamento. Trocar a ordem muda os buracos, não os dados.')}
<div class="x-example" id="c22-x9"`,
  },
  // c22-5: os três portões
  {
    find: `<div class="x-example" id="c22-x16"`,
    replace: `<p>A figura tem cinco dos seis documentos do setup; o primeiro é curto demais para passar por qualquer portão. Compare o 2 com o 6 e diga, antes de olhar, qual dos dois deixa a tupla menor em <code>docs</code>.</p>
${drawing('toast-path', 'Os três portões do TOAST', 'O limite é da tupla inteira. O que não cabe nem comprimido vai em pedaços para outra tabela, e aqui fica um ponteiro de 18 bytes.')}
<div class="x-example" id="c22-x16"`,
  },
  // c22-6: a árvore, a conta dos mapas, e por que 1.000 idas ao heap
  {
    find: `Uma página do VM cobre cerca de 32 mil páginas de heap, uns 255 MB de tabela.`,
    replace: `Uma página do VM cobre 32.672 páginas de heap, uns 255 MB de tabela. A tabela da listagem da seção 1, com 301.056 páginas, pede 10 páginas de VM (81.920 bytes); no FSM, em que cada folha cobre 4.069 páginas, são 74 folhas e mais os dois níveis de cima (76 páginas, 622.592 bytes). Confira a conta com <code>grande</code>: 5.200 páginas, 4 de FSM e 1 de VM.`,
  },
  {
    find: `e o mesmo index-only scan passa a visitar o heap para cada entrada desses blocos.`,
    replace: `e o mesmo index-only scan passa a visitar o heap para cada entrada desses blocos. São 1.000 visitas para 500 linhas porque o índice tem duas entradas de cada <code>id</code>, a da versão velha e a da nova, e só o heap diz qual delas vale.`,
  },
  {
    find: `O próximo <code>INSERT</code> vai preencher esses buracos antes de estender o arquivo.</p>`,
    replace: `O próximo <code>INSERT</code> vai preencher esses buracos antes de estender o arquivo.</p>
<p>Essas 13 folhas formam o ramo da figura: doze páginas com 83 (uns 2.650 bytes livres) e a última com 194. Dali até a raiz verdadeira da página do FSM são mais oito nós, todos com o mesmo 194. Escolha 7.000 bytes e veja quantos números a busca precisa ler para desistir.</p>
${drawing('free-space-tree', 'Achar espaço sem ler a tabela', 'Cada nó guarda o maior valor dos dois filhos. A busca só entra num lado se houver uma página que sirva lá dentro.')}`,
  },
  // c22-7: quem sai do pool
  {
    find: `<div class="x-example" id="c22-x24"`,
    replace: `<p>A figura reduz o pool a seis vagas, com páginas já usadas mais ou menos vezes, e lê uma tabela que não cabe nele. Antes de cada leitura, siga o ponteiro e diga quem sai.</p>
${drawing('clock-sweep', 'Quem sai para a página entrar', 'O ponteiro tira um ponto de cada página por que passa e leva a primeira que estiver em zero. No anel, a varredura só troca as próprias páginas.')}
<div class="x-example" id="c22-x24"`,
  },
  {
    find: `A tabela <code>grande</code> tem 5.200 páginas, mais que as 4.096 de um quarto do pool:</p>`,
    replace: `Volte à figura do clock sweep e ligue o anel: depois de 24 leituras, quatro das seis páginas do começo continuam no pool. Sem ele, 11 bastam para expulsar todas.</p>
<p>A tabela <code>grande</code> tem 5.200 páginas, mais que as 4.096 de um quarto do pool:</p>`,
  },
  {
    find: `com ele, o <code>I/O Timings</code> mostra o tempo real gasto em leitura.</p></template></div>`,
    replace: `com ele, o <code>I/O Timings</code> mostra o tempo real gasto em leitura.</p></template></div>
${quiz({
  id: 'c22-q8',
  question: 'Com o pool de 16.384 páginas vazio, você roda <code>SELECT count(*)</code> em <code>ruim</code> (228 páginas) e em <code>grande</code> (5.200 páginas), duas vezes cada. Qual das segundas execuções sai quase toda como <code>hit</code>?',
  right: 'Só a de <code>ruim</code>.',
  wrong: ['As duas: 5.428 páginas cabem com folga no pool.', 'Nenhuma: um seq scan sempre lê do arquivo.', 'Só a de <code>grande</code>: quanto maior a tabela, mais páginas dela ficam no pool.'],
  why: '<p>Caber no pool não basta. <code>grande</code> passa de um quarto dele (4.096 páginas), então a varredura usa o anel e deixa para trás pouco mais de cem páginas. <code>ruim</code> está abaixo do limite: a primeira leitura traz as 228, e a segunda acha todas.</p>',
})}`,
  },
  // c22-8: o registro que aparece sem ninguém pedir, e para onde vai a regra do redo
  {
    find: `O <code>HOT_UPDATE</code> toca só o heap.`,
    replace: `O <code>HOT_UPDATE</code> toca só o heap. Às vezes aparece um <code>Heap/LOCK</code> antes do <code>UPDATE</code>: quando a versão nova não cabe na página, o backend marca a tupla antiga como travada antes de soltar a página e procurar espaço em outra.`,
  },
  {
    find: `É isso que torna o redo idempotente.</p>`,
    replace: `É isso que torna o redo idempotente. A figura da próxima seção segue as duas regras numa queda de verdade.</p>`,
  },
  // c22-9: a queda
  {
    find: svgFigure('Linha do tempo do WAL com checkpoint, redo pointer, crash e replay'),
    replace: `<p>A recuperação parte do redo pointer, e não do registro de checkpoint, porque o checkpoint demora: uma mudança feita enquanto ele gravava as páginas pode não ter chegado ao arquivo.</p>
<p>A figura vem de um servidor derrubado de propósito, com <code>pg_ctl stop -m immediate</code>, que não deixa gravar mais nada. A tabela tem duas linhas, com 100 e 200. Os LSNs aparecem só com o fim: <code>AE38</code> é <code>0/3101AE38</code>. Antes de avançar, diga o que há no arquivo quando o servidor cai e o que uma consulta vai ver depois.</p>
${drawing('wal-crash-recovery', 'O que sobra de uma queda', 'Depois da queda só sobra o que está em disco: a página velha e o WAL. Juntos, eles refazem tudo o que foi confirmado.')}
<p>A regra do redo é uma comparação: o registro é aplicado se o fim dele for maior que o <code>pd_lsn</code> da página. Se a página foi gravada depois daquela mudança, o registro é pulado. Recomeçar a recuperação do zero, por exemplo depois de uma segunda queda no meio dela, dá o mesmo resultado.</p>
<p>O servidor da figura estava com <code>full_page_writes</code> desligado, para o <code>pd_lsn</code> decidir sozinho. Isso só funciona se a página do arquivo estiver inteira, o que a próxima parte põe em dúvida.</p>`,
  },
  {
    find: `Na recuperação, o redo restaura a imagem e aplica os registros seguintes sobre ela. Veja o efeito:</p>`,
    replace: `Na recuperação, o redo restaura a imagem sem nem ler a página do arquivo, e aplica os registros seguintes sobre ela.</p>
<p>Na figura, corte a energia no meio de uma gravação com a chave ligada e depois com ela desligada. As duas recuperações foram feitas num servidor de teste, estragando metade de uma página à mão.</p>
${drawing('full-page-writes', 'O que a primeira mudança leva para o WAL', 'A primeira mudança depois do checkpoint leva a página inteira para o WAL. É o remendo para uma gravação pela metade.')}
<p>No banco, o efeito aparece no volume de WAL:</p>`,
  },
  {
    find: `<pre class="x-src">BEGIN;
UPDATE contas SET saldo = saldo WHERE id &lt;= 300;
COMMIT;`,
    replace: `<pre class="x-src">BEGIN;
UPDATE contas SET saldo = saldo WHERE id &lt;= 300;
TRUNCATE rascunho;
INSERT INTO rascunho SELECT g, repeat('x', 100) FROM generate_series(1, 500) g;
COMMIT;`,
  },
  { find: `WHERE c.relname IN ('contas', 'grande')`, replace: `WHERE c.relname IN ('contas', 'rascunho')`, times: 2 },
  {
    find: `As de <code>grande</code>, se ainda estiverem no pool sujas (dos exemplos de buffer), continuam sujas: checkpoints não escrevem tabelas <code>UNLOGGED</code>, que não têm WAL para garantir consistência e serão zeradas num crash de qualquer jeito.`,
    replace: `As de <code>rascunho</code>, que acabaram de ser enchidas, continuam sujas: checkpoints não escrevem tabelas <code>UNLOGGED</code>, que não têm WAL para garantir consistência e serão zeradas num crash de qualquer jeito.`,
  },
  // c22-e20: com checksums, o FSM também leva imagem, e a segunda rodada não tem nenhuma
  {
    find: `Espere uma FPI para cada página de heap tocada pela primeira vez desde o checkpoint, mais eventuais páginas de catálogo (o FSM nunca entra no WAL, e <code>ruim</code> nem tem VM). Na segunda rodada, só as páginas novas no fim da tabela ainda não tinham imagem.`,
    replace: `Espere uma FPI para cada uma das 200 páginas antigas, e mais algumas de fora do heap. Uma é a do FSM de <code>ruim</code>, que não tem registros próprios no WAL, mas com checksums ligados leva a imagem quando muda. As outras são páginas de catálogo, como as de <code>pg_statistic</code>, que o planner leu e marcou com hint bits. Quantas são varia de uma rodada para outra; <code>pg_get_wal_block_info</code> mostra de que relação é cada imagem. As páginas novas não levam: nasceram depois do checkpoint, e o redo as inicializa do zero. Na segunda rodada, nenhuma página está sem imagem, e o total de FPIs é zero.`,
  },
  {
    find: `e <code>fillfactor</code> menor faria os updates serem HOT, tocando menos páginas.</p></template></div>`,
    replace: `e <code>fillfactor</code> menor faria os updates serem HOT, tocando menos páginas.</p></template></div>
${quiz({
  id: 'c22-q9',
  question: 'Logo depois de um <code>CHECKPOINT</code>, um <code>UPDATE</code> muda 200 linhas de <code>ruim</code>, cada uma numa página cheia diferente. As versões novas vão para três páginas novas no fim do arquivo. Quantas imagens de páginas do heap entram no WAL?',
  right: '200, uma por página antiga.',
  wrong: ['400: uma pela versão velha e outra pela nova de cada linha.', '228: o checkpoint faz a tabela inteira ir para o WAL.', '3: só as páginas novas ainda não estavam no WAL.'],
  why: '<p>A imagem é da página, não da linha, e entra na primeira mudança dela depois do checkpoint. Marcar a versão velha muda as 200 páginas antigas. As três novas não precisam: o redo as cria vazias e aplica os registros. As outras 28 páginas de <code>ruim</code> não mudaram.</p>',
})}`,
  },
  // c22-9: a regra do redo, aplicada à mão
  {
    find: `<div class="x-quiz" id="c22-q6"`,
    replace: `${exercise({
  id: 'c22-e21',
  number: 21,
  title: 'O que o redo aplica',
  level: 2,
  check: 'result',
  attributes: 'data-ordered="1"',
  task: '<p>Um servidor com <code>full_page_writes</code> desligado caiu. O arquivo tem três páginas, cada uma com o seu <code>pd_lsn</code>, e o WAL tem cinco registros depois do redo pointer. Diga quais o redo aplica: complete a coluna <code>aplica</code> com uma condição que responda <code>true</code> ou <code>false</code> para cada registro.</p><p>Antes de escrever, marque no papel os cinco. O registro 4 é o que mais engana.</p>',
  starter: `WITH paginas (pagina, pd_lsn) AS (
  VALUES (0, '0/5200'::pg_lsn), (1, '0/4F80'), (2, '0/5248')
), registros (registro, pagina, inicio, fim) AS (
  VALUES (1, 0, '0/5100'::pg_lsn, '0/5148'::pg_lsn),
         (2, 1, '0/5148', '0/5190'),
         (3, 0, '0/5190', '0/5200'),
         (4, 2, '0/5200', '0/5248'),
         (5, 0, '0/5248', '0/5290')
)
SELECT registro, pagina, false AS aplica   -- troque false pela regra
FROM registros JOIN paginas USING (pagina)
ORDER BY registro;`,
  hints: ['O <code>pd_lsn</code> é o fim do último registro que mudou a página.', 'Se o fim do registro é igual ao <code>pd_lsn</code>, a mudança dele já está na página.'],
  solution: `WITH paginas (pagina, pd_lsn) AS (
  VALUES (0, '0/5200'::pg_lsn), (1, '0/4F80'), (2, '0/5248')
), registros (registro, pagina, inicio, fim) AS (
  VALUES (1, 0, '0/5100'::pg_lsn, '0/5148'::pg_lsn),
         (2, 1, '0/5148', '0/5190'),
         (3, 0, '0/5190', '0/5200'),
         (4, 2, '0/5200', '0/5248'),
         (5, 0, '0/5248', '0/5290')
)
SELECT registro, pagina, fim > pd_lsn AS aplica
FROM registros JOIN paginas USING (pagina)
ORDER BY registro;`,
  explain: '<p>Só o 2 e o 5. A página 1 é a mais velha, e o registro 2 é a mudança que falta nela. A página 0 foi gravada depois do registro 3: o 1 e o 3 já estão lá, e o 5 veio depois. O registro 4 termina exatamente no <code>pd_lsn</code> da página 2, ou seja, foi ele que a deixou assim. Com <code>&gt;=</code>, ele seria aplicado de novo sobre a própria mudança.</p><p>Com <code>full_page_writes</code> ligado, o primeiro registro de cada página traria a imagem dela, e o redo começaria dali sem comparar nada.</p>',
})}
<div class="x-quiz" id="c22-q6"`,
  },
  {
    find: `o PostgreSQL faz um <em>HOT update</em> (heap-only tuple): a nova versão não ganha entrada nos índices, a cadeia antiga aponta para a nova pelo <code>t_ctid</code>, e o pruning pode depois limpar a versão antiga sem <code>VACUUM</code>.`,
    replace: `o PostgreSQL faz o <em>HOT update</em> do <a href="#c19-4">capítulo 19</a>, que não toca nos índices. Aqui interessa o lado do espaço: quanto deixar livre.`,
  },
  {
    find: `O VM guarda <strong>dois bits por página</strong>:`,
    replace: `O VM, que o <a href="#c19-7">capítulo 19</a> mostrou em uso, guarda <strong>dois bits por página</strong>:`,
  },
  {
    find: `o walwriter grava em até 3 × <code>wal_writer_delay</code> (600 ms). Um crash pode perder as últimas transações confirmadas, mas nunca corrompe o banco nem deixa uma transação pela metade. Pode ser definido por transação, o que é ótimo para dados que podem ser perdidos (logs, métricas, sessões).`,
    replace: `o walwriter grava em até 3 × <code>wal_writer_delay</code> (600 ms). O <a href="#c18-4">capítulo 18</a> mostra o que se perde num crash.`,
  },
  // c22-9: a compressão das FPIs é da 9.5; do 15 é o lz4
  {
    find: `wal_compression = lz4                # comprime as FPIs (PostgreSQL 15+)`,
    replace: `wal_compression = lz4                # comprime as FPIs (lz4 desde o PostgreSQL 15)`,
  },
];
