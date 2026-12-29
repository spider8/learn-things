// Capítulo 20, locks: o quadro de travas (`LockBoard`, no SQLUI) e o que ele deixa ver.
import { drawing, quiz, svgFigure } from './marks.mjs';

export const edits = [
  // c20-2: a matriz lida a partir de dois comandos
  {
    find: `<div class="x-example" id="c20-x3"`,
    replace: `<p>Ninguém decora 64 células, e não é preciso. Num incidente ou antes de um deploy a pergunta é sempre sobre dois comandos: este espera aquele? Traduza cada um no seu modo e olhe a célula em que se cruzam.</p>
${drawing('lock-conflicts', 'Este comando espera aquele?', 'Escolha dois comandos, ou toque numa célula. O que importa é a célula em que os modos deles se cruzam.')}
<div class="x-example" id="c20-x3"`,
  },
  {
    find: `<p>Rode <code>ANALYZE</code> em <code>jobs</code> e verifique com <code>pg_locks</code> qual modo de lock ele deixa na tabela.`,
    replace: `<p>Preveja antes de rodar: enquanto um <code>ANALYZE</code> de <code>jobs</code> anda, a aplicação consegue ler e escrever nela? E um <code>VACUUM</code> da mesma tabela, entra? Depois rode <code>ANALYZE</code> em <code>jobs</code> e confira com <code>pg_locks</code> qual modo de lock ele deixa na tabela.`,
  },
  {
    find: `e paga com duas varreduras da tabela e esperas por transações antigas.</p></template></div>`,
    replace: `e paga com duas varreduras da tabela e esperas por transações antigas.</p></template></div>
${quiz({
      id: 'c20-q7',
      question: 'Quatro pares de comandos na mesma tabela, o segundo chegando com o primeiro ainda rodando. Em qual deles o segundo <strong>não</strong> espera?',
      right: '<code>CREATE INDEX</code> e outro <code>CREATE INDEX</code>.',
      wrong: [
        '<code>CREATE INDEX CONCURRENTLY</code> e outro <code>CREATE INDEX CONCURRENTLY</code>.',
        '<code>VACUUM</code> e <code>CREATE INDEX</code>.',
        '<code>ADD FOREIGN KEY</code> e <code>UPDATE</code>.',
      ],
      why: '<p><code>SHARE</code> convive com <code>SHARE</code>: dois índices podem ser construídos ao mesmo tempo, com as escritas paradas. O <code>CONCURRENTLY</code> deixa a aplicação escrever, mas pega <code>SHARE UPDATE EXCLUSIVE</code>, que barra outro igual a ele e também o <code>SHARE</code> de um <code>CREATE INDEX</code> comum; por isso o <code>VACUUM</code>, que usa o mesmo modo, segura o índice. E o <code>SHARE ROW EXCLUSIVE</code> da chave estrangeira barra toda escrita.</p>',
    })}`,
  },
  // c20-4: tuple e transactionid
  {
    find: `<div class="x-example" id="c20-x11"`,
    replace: `<p>Se a trava está na tupla, onde se espera por ela? Na <strong>transação</strong> de quem travou. O segundo a chegar pega antes um lock <code>tuple</code>, que guarda o lugar dele, e espera pelo <code>transactionid</code> do dono. Do terceiro em diante, a espera é por esse <code>tuple</code>.</p>
<p>É assim que se lê um incidente: muita gente em <code>wait_event = tuple</code> quer dizer uma linha disputada por três ou mais. E a ordem de chegada não é garantida: quando essa transação termina, quem esperava pelo <code>tuple</code> segue a linha até a versão nova e espera direto pela transação que a gravou, todos juntos.</p>
${drawing('row-lock-wait', 'Quatro sessões na mesma linha', 'O dono da linha está no <code>xmax</code>. O segundo espera pela transação dele; os outros, pelo lugar do segundo.')}
<div class="x-example" id="c20-x11"`,
  },
  // c20-5: os três jeitos de pegar o próximo job
  {
    find: `<div class="x-lab" id="c20-lab3"`,
    replace: `<p>A figura põe os três jeitos na mesma fila. Compare quantos jobs saem em quantos segundos, e depois derrube o worker A.</p>
${drawing('skip-locked-workers', 'Três workers, cinco jobs', 'Sem <code>SKIP LOCKED</code>, três workers disputam o mesmo job. Com ele, cada um pula o que já tem dono.')}
<div class="x-lab" id="c20-lab3"`,
  },
  // c20-7: a vítima sai do relógio
  {
    find: `e libera as outras. Cada sessão roda o detector uma vez, <code>deadlock_timeout</code> depois de começar a esperar; a vítima`,
    replace: `e libera as outras.</p>
<p>Cada sessão roda o detector uma vez, <code>deadlock_timeout</code> depois de começar a esperar; a vítima`,
  },
  {
    find: `<div class="x-lab" id="c20-lab5"`,
    replace: `${drawing('deadlock-cycle', 'O anel que se fecha', 'A espera B, que espera A. Quem primeiro completa um segundo de espera com o anel fechado roda o detector, acha o ciclo e desiste.')}
<div class="x-lab" id="c20-lab5"`,
  },
  // c20-8: a fila, com o comando da migração, quem já estava lá e o lock_timeout à escolha do aluno
  {
    find: svgFigure('Fila de locks: um ALTER TABLE esperando bloqueia os SELECTs seguintes'),
    replace: `<p>A regra tem duas metades, e o incidente vem da segunda. Um pedido entra se não conflita com <strong>nenhum dono</strong> da trava <strong>nem com ninguém que já espera</strong> por ela. O <code>SELECT</code> do passo 3 passa na primeira metade e para na segunda. Troque o comando da migração e veja que o mesmo relatório aberto é inofensivo para uns e fatal para outros.</p>
${drawing('lock-queue', 'Uma migração numa tabela em uso', 'Quem chega respeita a fila, mesmo podendo entrar. Por isso um <code>ALTER TABLE</code> parado para o resto da aplicação. O arco cheio vai a quem tem a trava; o tracejado, a quem está na frente na fila.')}`,
  },
  // c20-8: o PostgreSQL 18 aceita NOT NULL ... NOT VALID, e a receita antiga vira um comentário
  {
    find: `-- 4. SET NOT NULL sem varredura sob lock forte: um CHECK (col IS NOT NULL) validado antes é reaproveitado.
ALTER TABLE pedidos ADD CONSTRAINT canal_nn CHECK (canal IS NOT NULL) NOT VALID;
ALTER TABLE pedidos VALIDATE CONSTRAINT canal_nn;
ALTER TABLE pedidos ALTER COLUMN canal SET NOT NULL;   -- usa o CHECK validado, não varre
ALTER TABLE pedidos DROP CONSTRAINT canal_nn;`,
    replace: `-- 4. NOT NULL: o mesmo par (PG 18+). A coluna já conta como NOT NULL para as linhas novas.
ALTER TABLE pedidos ADD CONSTRAINT canal_nn NOT NULL canal NOT VALID;
ALTER TABLE pedidos VALIDATE CONSTRAINT canal_nn;
--    Antes do 18: CHECK (canal IS NOT NULL) NOT VALID, VALIDATE, SET NOT NULL (que reaproveita o CHECK e não varre) e DROP do CHECK.`,
  },
  {
    find: `As esperas são por <code>virtualxid</code>, não por lock de tabela, e é isso que o laboratório mostra.</p>`,
    replace: `As esperas são por <code>virtualxid</code>, não por lock de tabela, e é isso que o laboratório mostra. Por que são duas passadas e três esperas, a <a href="#c28-6">figura do capítulo 29</a> conta linha por linha.</p>`,
  },
];
