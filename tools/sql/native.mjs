// O guia de origem foi escrito para rodar no PGlite (PostgreSQL em WebAssembly, um backend só,
// dentro da aba do navegador). O app sobe um PostgreSQL 18 de verdade, e nesses trechos o texto
// original afirmava coisas que aqui são falsas: backend_type, fsync, lz4, timeouts, extensões,
// processos de fundo. Cada par troca o trecho original pelo que vale no app; os fatos foram
// conferidos no servidor do app (18.7 do Homebrew). O HTML de origem fica como é.
//
// `find` precisa aparecer exatamente `times` vezes (1 se omitido): se o HTML de origem mudar, o
// extrator para em vez de deixar uma adaptação para trás.

import { readdirSync } from 'node:fs';

export const adaptations = [
  // ---- "<setup>" era o nome do elemento do artefato; aqui é só o setup do capítulo ----
  { find: '<code>&lt;setup&gt;</code>', replace: 'setup', times: 9 },

  // ---- c03: COPY ----
  {
    find: 'Este banco roda no navegador e não tem acesso a arquivos, por isso os exemplos abaixo não são executáveis.',
    replace: 'Os exemplos abaixo ficam só para leitura: dependem de um arquivo no disco ou de um cliente, como o <code>psql</code>, que mande as linhas por <code>STDIN</code>.',
  },

  // ---- c07 e c12: recursão sem fim ----
  {
    find: '(o <code>statement_timeout</code> do seu servidor de produção é a última linha de defesa; aqui no navegador não há nenhuma, e a aba travaria)',
    replace: '(o <code>statement_timeout</code> do seu servidor de produção é a última linha de defesa; os exemplos daqui rodam sem ele, e você teria de parar a consulta com Interromper, ⌘.)',
  },
  {
    find: 'E não experimente aqui sem ela: o PGlite roda dentro da aba, não tem <code>statement_timeout</code> efetivo, e a página travaria.',
    replace: 'Se experimentar aqui sem ela, a consulta só para quando você a interromper (⌘.): os exemplos rodam sem <code>statement_timeout</code>.',
  },
  {
    find: '(no PGlite não há <code>statement_timeout</code> efetivo; num servidor, ela consumiria memória até alguém cancelar)',
    replace: '(sem um <code>statement_timeout</code>, ela consome memória e disco até alguém cancelar)',
  },

  // ---- c12: money e lc_monetary ----
  {
    find: '(neste banco, <code>C</code>, que mostra <code>$</code>)',
    replace: '(neste banco, <code>C</code>, que mostra <code>$</code> e separa os milhares com vírgula)',
  },

  // ---- c14: bloom e estatísticas cumulativas ----
  { find: '(do contrib, não disponível neste PGlite)', replace: '(do contrib; vem com o PostgreSQL, mas não está criada no banco loja)' },
  {
    find: '<code>pg_stat_xact_user_tables</code> mostra os contadores ainda não consolidados nas estatísticas cumulativas, o que inclui a transação atual. Num servidor normal eles são consolidados ao fim de cada transação (no máximo uma vez por segundo); no PGlite essa consolidação é preguiçosa e os números podem carregar resíduos de exemplos anteriores, por isso o exemplo mede a <em>diferença</em> antes e depois de cada <code>UPDATE</code>.',
    replace: '<code>pg_stat_xact_user_tables</code> mostra os contadores da transação atual, que ainda não foram consolidados nas estatísticas cumulativas (isso acontece ao fim de cada transação, no máximo uma vez por segundo). O exemplo mede a <em>diferença</em> antes e depois de cada <code>UPDATE</code>.',
  },
  {
    find: ' Neste PGlite, as estatísticas cumulativas são atualizadas de forma preguiçosa; os números acima podem variar conforme você roda os exemplos.',
    replace: ' Aqui os contadores vêm desde a criação do banco loja, e cada exemplo que você roda soma neles: os números acima variam.',
  },

  // ---- c15: EXPLAIN (SETTINGS), amostragem, limitações do ambiente ----
  {
    find: 'ela mostra <code>max_parallel_workers = \'0\'</code> e <code>max_parallel_workers_per_gather = \'0\'</code>: o PGlite desliga paralelismo (veja a seção 9)',
    replace: 'ela mostra <code>jit = \'off\'</code>, <code>max_parallel_workers = \'0\'</code> e <code>max_parallel_workers_per_gather = \'0\'</code>: o app sobe o servidor sem JIT e sem paralelismo, para os planos saírem como os do texto (veja a seção 9)',
  },
  { find: 'e os números que você vê neste capítulo variam um pouco de navegador para navegador', replace: 'e os números que você vê neste capítulo variam um pouco de uma instalação para outra' },
  { find: '(e no PGlite dependem do seu navegador)', replace: '(e dependem da sua máquina)' },
  { find: 'Limitações do PGlite (e o que muda num servidor de verdade)', replace: 'O que o app desliga (e o que muda num servidor de produção)' },
  {
    find: '<li><strong>Sem JIT.</strong> O parâmetro <code>jit</code> existe, mas não há provedor LLVM.',
    replace: '<li><strong>Sem JIT.</strong> O app sobe o servidor com <code>jit = off</code> (e o PostgreSQL do Homebrew nem traz o provedor LLVM).',
  },
  {
    find: '<li><strong>I/O em memória.</strong> O “disco” do PGlite é memória do navegador. <code>shared read</code> ainda significa “não estava no <code>shared_buffers</code>”, mas o tempo de uma leitura é minúsculo; num servidor, a diferença entre <code>hit</code> e <code>read</code> é a diferença entre nanossegundos e milissegundos.',
    replace: '<li><strong>Tudo cabe no cache.</strong> O banco loja tem poucos megabytes. <code>shared read</code> ainda significa “não estava no <code>shared_buffers</code>”, mas a página quase sempre vem do cache do sistema operacional, em microssegundos; num servidor com mais dados que memória, a diferença entre <code>hit</code> e <code>read</code> é a diferença entre nanossegundos e milissegundos.',
  },
  {
    find: '<li><strong>Uma conexão, sem autovacuum ativo e estatísticas cumulativas preguiçosas.</strong>',
    replace: '<li><strong>Uma pessoa só, e sem autovacuum.</strong> O app sobe o servidor com <code>autovacuum = off</code>, para as estatísticas só mudarem quando um exemplo pede.',
  },

  // ---- c16: keyset e pg_stat_statements ----
  { find: 'O relógio do navegador tem resolução de milissegundos e os números variam com a máquina; a forma da curva, não.', replace: 'Os números variam com a máquina; a forma da curva, não.' },
  { find: '<span class="callout-name">Não existe no PGlite</span>', replace: '<span class="callout-name">Não está carregada aqui</span>' },
  {
    find: 'no início do servidor, e o PGlite não permite isso. Os exemplos abaixo são para o seu PostgreSQL de produção.',
    replace: 'no início do servidor, e o app sobe o dele sem ela. Os exemplos abaixo são para o seu PostgreSQL de produção.',
  },

  // ---- c17: DETACH CONCURRENTLY e Citus ----
  { find: '(o PGlite recusa com <code>25001</code> aqui, pelo mesmo motivo)', replace: '(o servidor recusa com <code>25001</code>)' },
  { find: 'Não roda no PGlite; os comandos abaixo são para um cluster de verdade.', replace: 'Não está instalado aqui; os comandos abaixo são para um cluster de verdade.' },

  // ---- c18: a tag do COMMIT abortado e a durabilidade ----
  {
    find: 'o servidor responde com a tag <code>ROLLBACK</code> (o painel desta página rotula cada resultado pelo comando enviado, por isso mostra <code>COMMIT</code>; num servidor real, o <code>psql</code> e os drivers recebem <code>ROLLBACK</code>)',
    replace: 'o servidor responde com a tag <code>ROLLBACK</code>, que é o que o resultado mostra (e o que o <code>psql</code> e os drivers recebem)',
  },
  { find: '<span class="callout-name">Este banco não é durável</span>', replace: '<span class="callout-name">fsync = off não é uma opção</span>' },
  {
    find: 'O PostgreSQL desta página roda no navegador e vem com <code>fsync = off</code>: não há disco de verdade para proteger. Num servidor, <code>fsync = off</code> é uma das poucas configurações',
    replace: 'O servidor do app roda com <code>fsync = on</code>, o padrão. <code>fsync = off</code> é uma das poucas configurações',
  },

  // ---- c19: autovacuum ----
  {
    find: 'O PostgreSQL desta página roda como um único processo (<code>backend_type = \'standalone backend\'</code> em <code>pg_stat_activity</code>): não há launcher nem workers, então o autovacuum nunca roda, mesmo com <code>autovacuum = on</code>. Todo <code>VACUUM</code> que você vê neste capítulo foi pedido explicitamente. Num servidor, a coluna <code>last_autovacuum</code> mostraria quando ele passou por cada tabela.',
    replace: 'O app sobe o servidor com <code>autovacuum = off</code>: o launcher não existe, e tuplas mortas, estatísticas e visibility map só mudam quando um exemplo pede. Todo <code>VACUUM</code> que você vê neste capítulo foi pedido explicitamente. Num servidor com o padrão (<code>on</code>), a coluna <code>last_autovacuum</code> mostraria quando ele passou por cada tabela.',
  },

  // ---- c21: processos, protocolo, GEQO, JIT, pg_stat_activity ----
  { find: '<span class="callout-name">O PGlite é um backend sozinho</span>', replace: '<span class="callout-name">Um processo para a sua conexão</span>' },
  {
    find: 'Repare no <code>backend_type</code>: <code>standalone backend</code>. O PGlite compila o PostgreSQL em WebAssembly e roda no <em>modo single-user</em>, o mesmo do <code>postgres --single</code> usado para recuperação de emergência. Não há postmaster, nem checkpointer, nem autovacuum, nem walwriter: o seu processo é o banco inteiro. Todo o pipeline de parser a executor é idêntico ao de um servidor; o que muda é que tarefas de fundo só acontecem quando você pede (um <code>CHECKPOINT</code>, um <code>VACUUM</code>).',
    replace: 'Repare no <code>backend_type</code>: <code>client backend</code>. O postmaster do servidor que o app sobe criou esse processo só para a conexão dos exemplos. Tire o <code>WHERE</code> e veja os vizinhos: checkpointer, background writer, walwriter, os io workers (novos no PostgreSQL 18) e o logical replication launcher. Falta o autovacuum launcher, porque o app sobe o servidor com <code>autovacuum = off</code>. Existe ainda um <em>modo single-user</em> (<code>postgres --single</code>), sem postmaster nem processos de fundo, usado para recuperação de emergência; nele o <code>backend_type</code> seria <code>standalone backend</code>.',
  },
  {
    find: 'O PGlite executa os exemplos desta página pelo protocolo simples, então <code>$1</code> solto não significa nada para ele:',
    replace: 'O app manda os exemplos pelo protocolo simples, então <code>$1</code> solto não significa nada para o servidor:',
  },
  {
    find: "Na máquina em que este capítulo foi escrito: cerca de 3 ms com 6 tabelas, perto de 200 ms com 9 e quase 300 ms com 10, contra uns 30 ms com GEQO para as mesmas 10.",
    replace: "No PostgreSQL do app, numa máquina recente: cerca de 1,5 ms com 6 tabelas, perto de 20 ms com 9 e quase 40 ms com 10, contra uns 5 ms com GEQO para as mesmas 10.",
  },
  { find: "Com 12 tabelas nesse formato e GEQO desligado, passou de 3 segundos só para planejar, e com 14 o PGlite ficou sem memória.", replace: "Cada tabela a mais nesse formato multiplica o tempo, e com 12 ou 14 o planejamento sozinho passa a custar mais que a maioria das consultas." },
  { find: '(num servidor com JIT, um backend LLVM pode compilar isso para código nativo; o PGlite não tem JIT)', replace: '(num servidor com JIT, um backend LLVM pode compilar isso para código nativo; o app roda com <code>jit = off</code>)' },
  {
    find: 'Com uma conexão só, a sua sessão aparece sempre como <code>active</code> (você está consultando).',
    replace: 'Vista por ela mesma, a sua sessão aparece sempre como <code>active</code> (é ela que está consultando).',
  },

  // ---- c22: arquivos, lz4, I/O, WAL ----
  {
    find: 'O PGlite guarda os arquivos num sistema de arquivos virtual, mas o layout é idêntico, e as funções de administração conseguem listá-lo:',
    replace: 'O diretório de dados do curso fica em <code>~/Library/Application Support/LearnThings/sql/pgdata</code> (confira com <code>SHOW data_directory</code>), e as funções de administração conseguem listá-lo:',
  },
  {
    find: '<div class="x-example" id="c22-x20" data-mode="rollback" data-expect-error="0A000"><div class="x-title">Este PGlite só tem pglz</div><pre class="x-src">ALTER TABLE docs ALTER COLUMN corpo SET COMPRESSION lz4;</pre></div>',
    replace: '<div class="x-example" id="c22-x20" data-mode="rollback"><div class="x-title">Trocar a compressão da coluna para lz4</div><pre class="x-src">ALTER TABLE docs ALTER COLUMN corpo SET COMPRESSION lz4;\nINSERT INTO docs VALUES (8, \'repetitivo 10 KB, lz4\', repeat(\'abcdefghij\', 1000));\nSELECT id, octet_length(corpo), pg_column_size(corpo), pg_column_compression(corpo)\nFROM docs WHERE id IN (3, 8);</pre></div>',
  },
  {
    find: 'O <code>lz4</code> depende de o servidor ter sido compilado com <code>--with-lz4</code>, o que os pacotes das distribuições fazem, mas este build do PGlite não. Em servidores, <code>lz4</code> costuma',
    replace: 'O <code>lz4</code> depende de o servidor ter sido compilado com <code>--with-lz4</code>, o que os pacotes das distribuições fazem (o do Homebrew, que o app usa, também); sem ele, o comando falha com <code>0A000</code>. Como no <code>STORAGE</code>, a troca só vale para valores gravados depois: a linha 3 continua em <code>pglz</code>. O <code>lz4</code> costuma',
  },
  { find: ' No PGlite, o “disco” é um sistema de arquivos em memória.', replace: '' },
  {
    find: '(<code>bytes_em_risco</code> maior que zero; o PGlite não tem walwriter, então ele só vai para o disco no próximo flush)',
    replace: '(<code>bytes_em_risco</code> maior que zero; o walwriter grava esse resto em até três vezes o <code>wal_writer_delay</code>, 200 ms por padrão)',
  },
  {
    find: 'E repare em <code>fsync = off</code>: o PGlite desliga o <code>fsync</code> porque roda em memória. Num servidor, <code>fsync = off</code> transforma qualquer queda de energia em corrupção potencial; nunca use em produção.',
    replace: 'E repare em <code>fsync = on</code>: com <code>off</code>, qualquer queda de energia vira corrupção potencial; nunca use em produção. <code>data_checksums</code> aparece ligado porque, desde o PostgreSQL 18, o <code>initdb</code> cria o cluster com checksums por padrão.',
  },

  // ---- c23 ----
  {
    find: 'No PGlite tudo está em memória e o tempo engana; num servidor real, cada página fora do cache é uma leitura de disco',
    replace: 'Com tabelas deste tamanho tudo cabe no cache e o tempo engana; num banco maior que a memória, cada página fora do cache é uma leitura de disco',
  },
  { find: 'O PGlite não tem <code>pgstattuple</code>, mas você acabou de ver a alternativa', replace: 'O banco loja não tem a extensão <code>pgstattuple</code> criada, mas você acabou de ver a alternativa' },

  // ---- c24: JIT ----
  {
    find: 'O parâmetro <code>jit</code> está ligado, mas o PGlite não tem o provedor LLVM compilado: <code>pg_jit_available()</code> devolve falso e nenhum plano daqui mostra JIT.',
    replace: 'O app sobe o servidor com <code>jit = off</code>, e o PostgreSQL do Homebrew não traz o provedor LLVM: <code>pg_jit_available()</code> devolve falso e nenhum plano daqui mostra JIT.',
  },
  { find: 'acima de <code>jit_above_cost</code>; o PGlite não tem LLVM.', replace: 'acima de <code>jit_above_cost</code>; o app roda com <code>jit = off</code>.' },

  // ---- c33: catálogo ----
  { find: 'Inteiro little-endian (este PGlite roda em WebAssembly, que é little-endian, como x86 e ARM).', replace: 'Inteiro little-endian (x86 e ARM, onde o app roda, são little-endian).' },
  { find: '# O mesmo, de verdade (fora do PGlite). -s: só o esquema; -t: só esta tabela.', replace: '# O mesmo com o pg_dump de verdade. -s: só o esquema; -t: só esta tabela.' },
  {
    find: '(desligado por padrão; neste PGlite ele está ligado, confira com <code>SHOW allow_system_table_mods</code>)',
    replace: '(desligado por padrão, e aqui também: confira com <code>SHOW allow_system_table_mods</code>)',
  },

  // ---- c25: funções e triggers ----
  { find: 'O editor desta página divide os comandos por <code>;</code>, então o exemplo abaixo fica estático:', replace: 'O exemplo abaixo fica só para leitura:' },
  {
    find: 'Num PostgreSQL normal, a recursão infinita termina com <code>54001</code> (<em>stack depth limit exceeded</em>); <strong>não rode isso nesta página</strong>, porque no PGlite o estouro de pilha derruba o banco do navegador:',
    replace: 'A recursão infinita termina com <code>54001</code> (<em>stack depth limit exceeded</em>):',
  },
  { find: '<figcaption>PostgreSQL (não rode aqui)</figcaption><pre><code data-lang="postgresql (não rode aqui)">', replace: '<figcaption>PostgreSQL</figcaption><pre><code data-lang="postgresql">' },
  { find: 'Este PGlite os executa; o exemplo cria um dentro da transação revertida:', replace: 'O exemplo cria um dentro da transação revertida:' },

  // ---- c26, c27, c30: extensões ----
  { find: '-- pg_cron roda no servidor; não existe neste PGlite', replace: '-- pg_cron é uma extensão à parte; não está instalada aqui' },
  { find: '<span class="callout-name">SET ROLE nesta página</span>', replace: '<span class="callout-name">SET ROLE nos exemplos</span>' },
  {
    find: ' Não use <code>SET SESSION AUTHORIZATION</code> aqui: no PGlite ele não é desfeito pelo <code>ROLLBACK</code> e prende a sessão numa role sem privilégios (se acontecer, reinicie o banco da página).',
    replace: ' <code>SET SESSION AUTHORIZATION</code> também é desfeito pelo <code>ROLLBACK</code>, mas troca a role de sessão, e é contra ela que o <code>SET ROLE</code> seguinte é conferido.',
  },
  { find: 'uma fração de segundo numa CPU de navegador, rodando WebAssembly.', replace: 'uma fração de segundo numa CPU comum.' },
  { find: 'a extensão <code>pgcrypto</code> oferece bcrypt; ela não existe neste PGlite:', replace: 'a extensão <code>pgcrypto</code> oferece bcrypt; ela vem com o PostgreSQL, mas não está criada no banco loja:' },
  { find: '-- pg_stat_statements (extensão; não disponível no PGlite)', replace: '-- pg_stat_statements (extensão; precisa de shared_preload_libraries)' },

  // ---- c28: locks e timeouts ----
  {
    find: 'O PGlite tem uma conexão só, então a fila de locks não pode acontecer aqui. O laboratório abaixo foi gravado num PostgreSQL 18 real com três sessões.',
    replace: 'Um exemplo roda numa conexão só, então a fila de locks não aparece nele. O laboratório abaixo foi gravado num PostgreSQL 18 com três sessões.',
  },
  {
    find: 'No PGlite deste guia os timeouts aceitam <code>SET</code> mas não disparam (não há outra sessão nem relógio de interrupção). Os labs, gravados num servidor real, mostram o comportamento de verdade.',
    replace: 'Num exemplo, sozinho na sua conexão, o <code>lock_timeout</code> não tem por quem esperar. Os labs, gravados com várias sessões, mostram os timeouts disparando.',
  },
  {
    find: 'Esta consulta roda aqui (devolve uma linha só, a sua própria sessão, que no PGlite aparece como <code>standalone backend</code>), mas é a mesma que você usaria em produção,',
    replace: 'Esta consulta roda aqui (devolve só as poucas conexões do próprio app) e é a mesma que você usaria em produção,',
  },

  // ---- c29: réplicas ----
  { find: 'No PGlite não há outra instância, então fica em <code>&lt;sql-static&gt;</code>:', replace: 'Aqui não há outra instância, então os comandos ficam só para leitura:' },
  { find: 'O PGlite roda com <code>wal_level = replica</code>, então não decodifica nada', replace: 'O servidor do app roda com <code>wal_level = replica</code> (o padrão), então não decodifica nada' },

  // ---- c30: timeouts por role ----
  {
    find: 'No PGlite deste guia os timeouts não disparam; num servidor real, a query que passa de 5 s falha com',
    replace: 'Numa conexão como <code>app_web</code>, a query que passa de 5 s falha com',
  },
];

// Erros de conteúdo do original, achados na leitura dos capítulos (dezembro de 2026). Cada fato
// foi conferido no servidor do app, no sqlite3 ou na documentação antes de entrar aqui.
export const corrections = [
  // ---- c04-e3: a reescrita com OR col IS NULL não é equivalente ----
  {
    find: "costuma ser reescrita como <code>col = $1</code> (mais <code>OR col IS NULL</code> quando o parâmetro pode ser nulo)",
    replace: "costuma ser reescrita como <code>col = $1</code> (ou <code>col = $1 OR (col IS NULL AND $1 IS NULL)</code> quando o parâmetro pode ser nulo)",
  },
  // ---- c05: o limite do hashed SubPlan inclui hash_mem_multiplier; FULL JOIN aceita mais que igualdade pura ----
  {
    find: "que só é usado se a tabela hash couber em <code>work_mem</code>; caso contrário",
    replace: "que só é usado se a tabela hash couber em <code>work_mem</code> × <code>hash_mem_multiplier</code>; caso contrário",
  },
  {
    find: "(vira SubPlan, quadrático se não couber em <code>work_mem</code>)",
    replace: "(vira SubPlan, quadrático se a tabela hash não couber na memória)",
  },
  {
    find: "<code>FULL JOIN</code> só aceita condições de igualdade (<code>0A000</code>).",
    replace: "<code>FULL JOIN</code> precisa de ao menos uma igualdade na condição; só com desigualdade, dá <code>0A000</code>.",
  },
  // ---- c06: conjunto vazio, regr_count e a ordenação dos percentis ----
  {
    find: "<strong>Sobre um conjunto vazio, todo agregado devolve <code>NULL</code>, exceto <code>count</code></strong>, que devolve 0.",
    replace: "<strong>Sobre um conjunto vazio, os agregados comuns devolvem <code>NULL</code>, exceto <code>count</code></strong>, que devolve 0 (<code>regr_count</code> também; os agregados hipotéticos da seção 9 têm regra própria).",
  },
  {
    find: "Sobre conjunto vazio, todo agregado devolve <code>NULL</code>, exceto <code>count</code> (0).",
    replace: "Sobre conjunto vazio, os agregados comuns devolvem <code>NULL</code>, exceto <code>count</code> (0).",
  },
  {
    find: "Os agregados <code>corr</code> e <code>regr_*</code> recebem e devolvem <code>double precision</code>;",
    replace: "Os agregados <code>corr</code> e <code>regr_*</code> recebem e devolvem <code>double precision</code> (menos <code>regr_count</code>, que devolve <code>bigint</code>);",
  },
  {
    find: "Passar um array de frações devolve um array de percentis, com uma única ordenação. Isso é bem mais barato do que cinco agregados separados, cada um ordenando os dados de novo.",
    replace: "Passar um array de frações devolve um array de percentis, com uma única ordenação e um agregado só. Cinco <code>percentile_disc</code> separados com o mesmo <code>ORDER BY</code> também dividem a ordenação (desde o PostgreSQL 11) e custam só um pouco mais; os dados são ordenados de novo quando a expressão de ordenação muda de um agregado para o outro.",
  },
  // ---- c25: PARALLEL UNSAFE e RESTRICTED são categorias diferentes ----
  {
    find: "as que escrevem, usam sequences, cursores ou estado de sessão ficam <code>UNSAFE</code>.",
    replace: "as que escrevem, mexem na transação ou usam sequences ficam <code>UNSAFE</code>; as que usam cursores, tabelas temporárias ou outro estado da sessão ficam <code>RESTRICTED</code>: a consulta ainda pode ser paralela, mas a função só roda no processo líder.",
  },
  // ---- c28: IF EXISTS não olha se o índice é válido; o CIC só espera quem segura snapshot ou lock ----
  {
    find: "-- remove um resto inválido de tentativa anterior (DROP de índice válido não acontece por causa do IF)",
    replace: "-- remove o índice se ele já existir, válido ou não: aqui só pode ser resto de tentativa anterior",
  },
  {
    find: "Uma sessão <em>idle in transaction</em> esquecida faz um CIC ficar parado indefinidamente (sem bloquear ninguém, mas sem terminar).",
    replace: "Uma transação esquecida que ainda segura um snapshot (<code>REPEATABLE READ</code>, cursor aberto, consulta longa), ou que escreveu nesta tabela e não terminou, faz um CIC ficar parado indefinidamente (sem bloquear ninguém, mas sem terminar).",
  },
  {
    find: "Uma única sessão esquecida aberta, mesmo que nunca tenha tocado a tabela, segura o CIC.",
    replace: "Uma única transação esquecida aberta com um snapshot antigo, mesmo que nunca tenha tocado a tabela, segura o CIC.",
  },
  // ---- c30: o capítulo de migrations é o 29; as contas do exercício ----
  {
    find: "E a regra que liga este capítulo ao 28:",
    replace: "E a regra que liga este capítulo ao 29:",
  },
  {
    find: "aqui, todas as contas consultadas são minúsculas, os planos custom são baratíssimos",
    replace: "aqui, nenhuma das contas consultadas passa de algumas dezenas de linhas (várias nem têm lançamentos), os planos custom são baratíssimos",
  },
  // ---- c31: padrão SQL, versões, SQLite, MySQL, JSON e OUTPUT do SQL Server ----
  {
    find: "revisado em 1992, 1999, 2003, 2011, 2016 e 2023",
    replace: "revisado em 1992, 1999, 2003, 2006, 2008, 2011, 2016 e 2023",
  },
  {
    find: "<strong>SQLite 3.4x</strong>",
    replace: "<strong>SQLite 3.5x</strong>",
  },
  {
    find: "<th>SQLite 3.4x</th>",
    replace: "<th>SQLite 3.5x</th>",
  },
  {
    find: "(inteiro para inteiro maior, inteiro para numérico e ponto flutuante, data para timestamp) ou vão de tipos de texto entre si.",
    replace: "(inteiro para inteiro maior, inteiro para numérico e ponto flutuante, data para timestamp), vão de tipos de texto entre si, ou levam a <code>oid</code> e aos tipos <code>reg*</code>, que são identificadores de objeto.",
  },
  {
    find: "os mesmos três INSERTs falham (erros 1406, 1366 e 1264)",
    replace: "os mesmos três INSERTs falham (erros 1406, 1265 e 1264)",
  },
  {
    find: "-- 1366 Incorrect integer value: '3O' for column 'idade'   (gravou 3: prefixo numérico)",
    replace: "-- 1265 Data truncated for column 'idade' at row 1       (gravou 3: prefixo numérico)",
  },
  {
    find: "não acha a linha que guardou <code>'42 '</code> como texto",
    replace: "não acha a linha que guardou <code>'42a'</code> como texto",
  },
  {
    find: "Em todos, <code>-&gt;</code> devolve JSON e <code>-&gt;&gt;</code> devolve texto, mas o lado direito muda:",
    replace: "Em todos, <code>-&gt;</code> devolve JSON e <code>-&gt;&gt;</code> devolve o valor solto (texto no PostgreSQL e no MySQL; no SQLite, texto, inteiro ou real, conforme o valor), mas o lado direito muda:",
  },
  {
    find: "algo que nenhum dos outros três tem. Mover linhas entre tabelas vira um comando atômico:",
    replace: "algo que MySQL e SQLite não têm (no SQL Server, o caminho é <code>DELETE … OUTPUT deleted.* INTO</code>). Mover linhas entre tabelas vira um comando atômico:",
  },
  // ---- c32: tsm_system_rows existe no servidor do app; uniq do ClickHouse não é HLL; índices do DuckDB ----
  {
    find: "acrescenta o método <code>SYSTEM_ROWS</code>; ela não está disponível neste ambiente:</p>",
    replace: "acrescenta o método <code>SYSTEM_ROWS</code>; ela vem com o servidor, mas não está instalada no banco da loja:</p>",
  },
  {
    find: "PostgreSQL (servidor com contrib)</figcaption><pre><code data-lang=\"postgresql (servidor com contrib)\">",
    replace: "PostgreSQL (extensões do contrib)</figcaption><pre><code data-lang=\"postgresql (extensões do contrib)\">",
  },
  {
    find: "<code>uniq</code> (ClickHouse) e da extensão",
    replace: "<code>uniqCombined</code> e <code>uniqHLL12</code> (ClickHouse) e da extensão",
  },
  {
    find: "<code>uniq</code> é um HLL;",
    replace: "<code>uniq</code> é uma contagem aproximada de distintos (por amostragem de hashes; os HLL do ClickHouse são <code>uniqHLL12</code> e <code>uniqCombined</code>);",
  },
  {
    find: "-- aproximado (HLL-like)",
    replace: "-- aproximado               ",
  },
  {
    find: "ClickHouse e DuckDB têm índices esparsos (min/max por bloco), não B-trees por linha.",
    replace: "O índice principal do ClickHouse e os zonemaps do DuckDB são esparsos (uma entrada ou um min/max por bloco), feitos para pular blocos, não para achar uma linha.",
  },
  // ---- c01: FKs da cliente 1, índice GIN que a loja não tem, DISTINCT e o que muda a ordem física ----
  {
    find: "<div class=\"x-hint\">Ela tem pedidos e indicou outros clientes.</div>",
    replace: "<div class=\"x-hint\">Ela tem pedidos, avaliações e indicou outros clientes.</div>",
  },
  {
    find: "Duas FKs protegem a cliente 1: <code>pedidos.cliente_id</code> e a autorreferência <code>clientes.indicado_por</code>.",
    replace: "Três FKs protegem a cliente 1: <code>pedidos.cliente_id</code>, <code>avaliacoes.cliente_id</code> e a autorreferência <code>clientes.indicado_por</code>.",
  },
  {
    find: "um array funciona bem (e tem índice GIN).",
    replace: "um array funciona bem (e aceita índice GIN).",
  },
  {
    find: "então <code>DISTINCT</code> sempre custa uma ordenação ou um hash:",
    replace: "então <code>DISTINCT</code> quase sempre custa uma ordenação ou um hash (a exceção é a entrada já chegar ordenada de um índice):",
  },
  {
    find: "com <code>VACUUM</code>, com reaproveitamento de espaço livre e com",
    replace: "com <code>VACUUM FULL</code>, com o reaproveitamento do espaço que o <code>VACUUM</code> libera e com",
  },
  // ---- c03: o VACUUM comum não move linhas ----
  {
    find: "a ordem física muda com <code>VACUUM</code>, com <code>UPDATE</code>s na tabela de origem,",
    replace: "a ordem física muda com <code>UPDATE</code>s na tabela de origem (e com o espaço que o <code>VACUUM</code> libera para as próximas escritas),",
  },
  // ---- c07: hashed SubPlan, CTE materializada, Eletrônicos, cidades, termo recursivo e memória da recursão ----
  {
    find: "Funciona bem enquanto a hash cabe em <code>work_mem</code>. Se o planner estimar que não cabe",
    replace: "Funciona bem enquanto a hash cabe em <code>work_mem</code> × <code>hash_mem_multiplier</code>. Se o planner estimar que não cabe",
  },
  {
    find: "O resultado materializado não tem índices nem estatísticas de coluna, então joins sobre um <code>CTE Scan</code> são planejados com estimativas genéricas.",
    replace: "O resultado materializado não tem índices, e filtros de fora não entram nele. Até o PostgreSQL 16 também não havia estatísticas de coluna, e joins sobre um <code>CTE Scan</code> eram planejados com estimativas genéricas; desde o 17, o planner aproveita as estatísticas da coluna de origem quando a coluna da CTE é uma referência simples a ela.",
  },
  {
    find: "Categorias sem produto direto (Eletrônicos tem só o Kindle; Casa, Livros e Computadores não têm nenhum) somem por causa do <code>CROSS JOIN</code>, que é o pedido.",
    replace: "Categorias sem produto direto (Casa, Livros e Computadores) somem por causa do <code>CROSS JOIN</code>, que é o pedido; Eletrônicos aparece com uma linha só, porque tem só o Kindle.",
  },
  {
    find: "Com 12 cidades é instantâneo.",
    replace: "Com 11 cidades é instantâneo.",
  },
  {
    find: "<li>Agregados e <code>GROUP BY</code> sobre a autorreferência (<code>42P19</code>): o agregado veria só uma iteração, não o conjunto.</li>",
    replace: "<li>Funções de agregação sobre a autorreferência (<code>42P19</code>): o agregado veria só uma iteração, não o conjunto. <code>GROUP BY</code> sem agregado, <code>DISTINCT</code> e window functions são aceitos, e também só enxergam as linhas da iteração.</li>",
  },
  {
    find: "<li><code>ORDER BY</code>, <code>LIMIT</code> e <code>OFFSET</code> no termo recursivo (<code>0A000</code>, não implementado).</li>",
    replace: "<li><code>ORDER BY</code>, <code>LIMIT</code> e <code>OFFSET</code> escritos depois do termo recursivo sem parênteses (<code>0A000</code>, não implementado): ali eles pertencem à união inteira. Com o termo recursivo entre parênteses são aceitos, e valem para as linhas de cada iteração.</li>",
  },
  {
    find: "O termo recursivo não pode agregar, ordenar, limitar nem referenciar a CTE em subconsulta ou outer join.",
    replace: "O termo recursivo não pode usar funções de agregação nem referenciar a CTE em subconsulta ou outer join; <code>ORDER BY</code> e <code>LIMIT</code> só entre parênteses.",
  },
  {
    find: "Com <code>UNION ALL</code>, o PostgreSQL só precisa guardar a working table atual e a intermediária; o resultado acumulado vai sendo entregue para cima. Com <code>UNION</code>, ele também mantém uma tabela hash com <strong>todas</strong> as linhas já produzidas, para descartar duplicatas: a memória cresce com o resultado inteiro, e se passar de <code>work_mem</code> a recursão fica mais lenta.",
    replace: "Com <code>UNION ALL</code>, o nó <code>Recursive Union</code> só precisa guardar a working table atual e a intermediária; o resultado vai sendo entregue para cima, onde o <code>CTE Scan</code> o acumula inteiro (em memória até <code>work_mem</code>, depois em disco). Com <code>UNION</code>, o <code>Recursive Union</code> também mantém uma tabela hash com <strong>todas</strong> as linhas já produzidas, para descartar duplicatas: ela fica em memória e cresce com o resultado inteiro, sem respeitar <code>work_mem</code>.",
  },
  // ---- c08: ilhas do exemplo, dense_rank e a versão da Run Condition ----
  {
    find: "Os primeiros dias de janeiro têm buracos entre si, e cada um ganha uma chave <code>ilha</code> diferente.",
    replace: "Nos primeiros dias de janeiro as ilhas são curtas (4 e 5, 7, 10, 12 e 13, 17 a 19): a chave <code>ilha</code> muda a cada buraco.",
  },
  {
    find: "Outra opção é trocar <code>row_number</code> por <code>dense_rank</code> sobre os pedidos brutos.",
    replace: "Outra opção é trocar <code>row_number</code> por <code>dense_rank</code> sobre os pedidos brutos e contar <code>count(DISTINCT mes)</code> por ilha, em vez de <code>count(*)</code>.",
  },
  {
    find: "<code>count(…)</code> (e também <code>ntile</code>, <code>percent_rank</code> e <code>cume_dist</code>), funções monotônicas,",
    replace: "<code>count(…)</code> (e, desde o 16, também <code>ntile</code>, <code>percent_rank</code> e <code>cume_dist</code>), funções monotônicas,",
  },
  // ---- c09: o plano com pouca memória, SetOp, as cinco formas e a resolução de tipos do VALUES ----
  {
    find: "<pre class=\"x-src\">SET LOCAL work_mem = '256kB';\nEXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF)\nSELECT usuario_id FROM acessos_app\nUNION\nSELECT usuario_id FROM acessos_web;</pre></div>\n\n<p>Agora o nó mostra mais de um <code>Batch</code> e uma linha de <code>Disk Usage</code>: parte da tabela hash foi para arquivos temporários e voltou.",
    replace: "<pre class=\"x-src\">SET LOCAL work_mem = '256kB';\nSET LOCAL enable_sort = off;   -- sem isto o planner troca o hash por ordenação em disco\nEXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF)\nSELECT usuario_id FROM acessos_app\nUNION\nSELECT usuario_id FROM acessos_web;</pre></div>\n\n<p>Agora o nó mostra mais de um <code>Batch</code> e uma linha de <code>Disk Usage</code>: parte da tabela hash foi para arquivos temporários e voltou. (Com tão pouca memória, o planner preferiria ordenar cada ramo em disco e deduplicar com <code>Unique</code>; o <code>enable_sort = off</code> está ali para manter o hash à vista.)",
  },
  {
    find: "Os dois ramos são sempre lidos por inteiro e depois combinados.",
    replace: "Os dois ramos são lidos por inteiro e depois combinados (o PostgreSQL 18 só deixa de ler o lado direito quando o esquerdo não devolve nenhuma linha).",
  },
  {
    find: "Há quatro jeitos comuns de escrever isso",
    replace: "Há cinco jeitos comuns de escrever isso",
  },
  {
    find: "<div class=\"x-title\">As quatro formas lado a lado</div>",
    replace: "<div class=\"x-title\">As cinco formas lado a lado</div>",
  },
  {
    find: "A resolução de tipos de cada coluna é exatamente a do <code>UNION</code>: um <code>VALUES</code> com várias linhas é, semanticamente, um <code>UNION ALL</code> de <code>SELECT</code>s de uma linha.",
    replace: "A resolução de tipos de cada coluna segue as regras do <code>UNION</code>, com uma diferença: o <code>VALUES</code> olha todas as linhas da coluna de uma vez, e o <code>UNION</code> resolve par a par. <code>VALUES (NULL), (NULL), (1)</code> funciona; a cadeia de <code>UNION ALL</code> equivalente cai na armadilha dos três ramos.",
  },
  // ---- c10: entregamos contém entrega; o PG 18 tem WITHOUT OVERLAPS ----
  {
    find: "não acha “entregamos”, acha “reentrega”",
    replace: "não acha “entregue”, acha “reentrega”",
  },
  {
    find: "Isso não dá para garantir com <code>CHECK</code> nem com trigger sem condição de corrida:",
    replace: "Isso não dá para garantir com <code>CHECK</code>, nem com um trigger que só consulta a tabela, sem condição de corrida:",
  },
  {
    find: "(com <code>btree_gist</code>) é a única forma sem corrida de impedir sobreposição; violação é <code>23P01</code>.",
    replace: "(com <code>btree_gist</code>) é a forma declarativa de impedir sobreposição sem corrida; violação é <code>23P01</code>. O PG 18 trouxe o atalho do padrão: <code>UNIQUE (sala_id, periodo WITHOUT OVERLAPS)</code>.",
  },
  // ---- c11: o CASCADE do DROP não é exigido pelas FKs entre as tabelas listadas ----
  {
    find: "(necessário porque há FKs entre as tabelas)",
    replace: "(aqui é só precaução: com as quatro tabelas no mesmo <code>DROP</code>, as FKs entre elas não impedem nada; ele seria necessário para derrubar uma delas sozinha)",
  },
  // ---- c13: unicidade na tabela particionada, float para numeric, MySQL 5.7 e o alcance da injeção ----
  {
    find: "e os ids passam a ser únicos na tabela inteira. Repare que a PK precisa incluir",
    replace: "e os ids deixam de colidir entre anos, porque vêm de uma única identity (a PK só garante o par <code>(id, vendido_em)</code>). Repare que a PK precisa incluir",
  },
  {
    find: "o PostgreSQL converte cada <code>float8</code> para o decimal mais curto que o representa (0.1 vira 0.1)",
    replace: "o cast de <code>float8</code> para <code>numeric</code> arredonda para 15 dígitos significativos (0.1 vira 0.1), o que descarta o resíduo binário",
  },
  {
    find: "um valor como <code>19.995</code> gravado em float pode virar 19.99 ou 20.00 dependendo da representação binária (19.995 é, em binário, um pouco menos que 19.995), e é melhor saber disso antes.",
    replace: "um valor como <code>19.995</code> gravado em float vira 20.00 por este caminho (o cast para <code>numeric</code> descarta o resíduo binário e o <code>round</code> de <code>numeric</code> leva o meio para cima), mas pode virar 19.99 em quem arredonda o próprio float, e é melhor saber disso antes.",
  },
  {
    find: "desligado (o padrão até a versão 5.7)",
    replace: "desligado (o padrão até a versão 5.6; a 5.7 passou a ligá-lo)",
  },
  {
    find: "Com um termo como <code>x'; DROP TABLE clientes; --</code>, o estrago depende dos privilégios do usuário que executa.",
    replace: "Nesta função o estrago fica no alcance de um <code>SELECT</code> (ler o que não devia, inclusive de outras tabelas com <code>UNION</code>), porque <code>RETURN QUERY EXECUTE</code> recusa mais de um comando. Numa aplicação que concatena e manda o texto direto, um termo como <code>x'; DROP TABLE clientes; --</code> executa, e o estrago depende dos privilégios do usuário.",
  },
  // ---- c12: quais comentários órfãos a FK impediria; jsonpath de faixa não usa GIN ----
  {
    find: "Com FK, os dois primeiros casos teriam sido impedidos (ou tratados com <code>ON DELETE</code>), e o terceiro não teria como ser digitado.",
    replace: "Com FK, o primeiro e o terceiro casos teriam sido impedidos (ou tratados com <code>ON DELETE</code>), e o segundo não teria como ser digitado.",
  },
  {
    find: "ou, tipada e indexável, <code>WHERE atributos @? '$.ram_gb ? (@ &gt;= 16)'</code>.",
    replace: "ou, tipada, <code>WHERE atributos @? '$.ram_gb ? (@ &gt;= 16)'</code> (o índice GIN só aproveita JSON path de igualdade; para faixa, o índice certo é um B-tree em <code>((atributos-&gt;&gt;'ram_gb')::int)</code>).",
  },
  // ---- c14: índice COLLATE "C" atende o LIKE sem mudar a consulta; chaves WITHOUT OVERLAPS usam GiST ----
  {
    find: "Mas aí a consulta também precisa dizer <code>email COLLATE \"C\" LIKE …</code> para casar com o índice, porque a expressão indexada é <code>email COLLATE \"C\"</code>, não <code>email</code>. Com <code>text_pattern_ops</code> a consulta não muda, e é por isso que ela é a resposta usual.",
    replace: "Para o <code>LIKE</code> com prefixo a consulta também não muda: o planner olha a collation do índice, não a da expressão. A diferença aparece nas outras comparações: esse índice só atende <code>=</code>, <code>&lt;</code>, <code>&gt;</code> e <code>ORDER BY</code> se a consulta disser <code>email COLLATE \"C\"</code>, e o de <code>text_pattern_ops</code> atende a igualdade, mas nunca faixa nem ordenação.",
  },
  {
    find: "toda <code>PRIMARY KEY</code> e toda constraint <code>UNIQUE</code> é implementada por um índice B-tree único, criado automaticamente com o nome da constraint.",
    replace: "toda <code>PRIMARY KEY</code> e toda constraint <code>UNIQUE</code> é implementada por um índice B-tree único, criado automaticamente com o nome da constraint (a exceção são as chaves temporais <code>WITHOUT OVERLAPS</code> do PostgreSQL 18, que usam GiST).",
  },
  // ---- c15: letras de stxkind, Incremental Sort é um nó, auto_explain.log_format ----
  {
    find: "(d = dependencies, f = ndistinct, m = mcv)",
    replace: "(d = ndistinct, f = dependencies, m = mcv)",
  },
  {
    find: "guarda os tipos como letras (<code>d</code>, <code>m</code>)",
    replace: "guarda os tipos como letras (<code>f</code> de dependências funcionais, <code>m</code> de MCV; <code>d</code> é ndistinct)",
  },
  {
    find: "<li><code>Incremental Sort</code>: a entrada já está ordenada por um prefixo da chave (<code>Presorted Key</code>); ordena só grupos com prefixo igual.</li>",
    replace: "<li><code>Incremental Sort</code> não é um método do <code>Sort</code>, é outro nó: a entrada já está ordenada por um prefixo da chave (<code>Presorted Key</code>), e ele ordena só grupos com prefixo igual, mostrando o método usado em cada grupo.</li>",
  },
  {
    find: "faz com <code>log_format = json</code>)",
    replace: "faz com <code>auto_explain.log_format = json</code>)",
  },
  // ---- c16: contraexemplo da divisão inteira, vendas do usuário 42, ILIKE, página do OFFSET, coluna renomeada, o que muda reltuples ----
  {
    find: "<code>x * 2 &gt; 7</code> com <code>x int</code> não é o mesmo que <code>x &gt; 7 / 2</code> (que é <code>x &gt; 3</code>).",
    replace: "<code>x * 2 &gt;= 7</code> com <code>x int</code> não é o mesmo que <code>x &gt;= 7 / 2</code> (que é <code>x &gt;= 3</code>, e deixa passar o 3).",
  },
  {
    find: "O resultado começa com as três vendas mais antigas do usuário 42",
    replace: "O resultado começa com as duas vendas mais antigas do usuário 42",
  },
  {
    find: "tempo de leitura/escrita em blk_read_time etc.",
    replace: "tempo de leitura/escrita em shared_blk_read_time etc.",
  },
  {
    find: "<code>ILIKE</code> com B-tree nunca funciona (repare que o planner não tenta).",
    replace: "<code>ILIKE</code> com B-tree não funciona quando o prefixo tem letras, que é o caso comum (repare que o planner não tenta); só um prefixo sem letras, como <code>'123%'</code>, é aproveitado.",
  },
  {
    find: "Para a página 5.000 de 20 itens, o banco gera 100.020 linhas",
    replace: "Para a página 5.001 de 20 itens, o banco gera 100.020 linhas",
  },
  {
    find: "Esses números só mudam com <code>ANALYZE</code> (manual ou do autovacuum).",
    replace: "As estatísticas de coluna só mudam com <code>ANALYZE</code> (manual ou do autovacuum); <code>reltuples</code> e <code>relpages</code> também são atualizados por <code>VACUUM</code> e <code>CREATE INDEX</code>.",
  },
  // ---- c17: o Vitess divide faixas, não move shards lógicos fixos ----
  {
    find: "sistemas como Citus e Vitess usam uma variação mais simples e igualmente eficaz:",
    replace: "sistemas como o Citus (e o Redis Cluster, com seus 16.384 slots) usam uma variação mais simples e igualmente eficaz:",
  },
  {
    find: "sem recalcular o hash de nenhuma chave.</p>\n\n<h3>Citus: sharding dentro do PostgreSQL",
    replace: "sem recalcular o hash de nenhuma chave. O Vitess segue outro caminho: os shards são faixas do espaço de chaves, e crescer é dividir uma faixa em duas, copiando os dados com o sistema no ar.</p>\n\n<h3>Citus: sharding dentro do PostgreSQL",
  },
  // ---- c17-e16: o enunciado pede ordem, a solução não ordenava e a correção ignorava a ordem; MG e RS empatam ----
  {
    find: '<div class="x-ex" id="c17-e16" data-check="result" data-level="2">',
    replace: '<div class="x-ex" id="c17-e16" data-check="result" data-ordered="1" data-level="2">',
  },
  {
    find: "e a porcentagem do total (arredondada para 1 casa), da maior para a menor. Colunas: <code>uf</code>, <code>pedidos</code>, <code>pct</code>.",
    replace: "e a porcentagem do total (arredondada para 1 casa), da maior para a menor; UFs empatadas, em ordem alfabética. Colunas: <code>uf</code>, <code>pedidos</code>, <code>pct</code>.",
  },
  {
    find: "WHERE c.uf IS NOT NULL\nGROUP BY c.uf;</pre>",
    replace: "WHERE c.uf IS NOT NULL\nGROUP BY c.uf\nORDER BY pct DESC, uf ASC;</pre>",
  },
  // ---- c18: fsync religado não sincroniza o que passou, sobras de conexão única, READ ONLY no meio da transação ----
  {
    find: "volte para <code>on</code> e rode <code>CHECKPOINT</code> (ou reinicie) para garantir que tudo foi para o disco.",
    replace: "volte para <code>on</code> e force o sistema a gravar tudo (<code>initdb --sync-only</code> no diretório de dados, <code>sync</code> ou reiniciar a máquina): um <code>CHECKPOINT</code> depois só sincroniza o que for alterado dali em diante.",
  },
  {
    find: "fsync = off durante a carga, depois on + checkpoint",
    replace: "fsync = off durante a carga, depois on + initdb --sync-only",
  },
  {
    find: "Perder os últimos centésimos de segundo de cliques",
    replace: "Perder os últimos décimos de segundo de cliques",
  },
  {
    find: "Aqui só existe uma conexão, então <code>xmin</code> e <code>xmax</code> coincidem e a lista está vazia.",
    replace: "Se nenhuma outra transação estiver escrevendo neste momento, <code>xmin</code> e <code>xmax</code> coincidem e a lista está vazia.",
  },
  {
    find: "Aqui não há outras transações, então o snapshot seguro é imediato;",
    replace: "Sem outra transação serializável de escrita em andamento, o snapshot seguro é imediato;",
  },
  {
    find: "o mesmo vale para <code>READ ONLY</code> e <code>DEFERRABLE</code>.",
    replace: "o mesmo vale para <code>DEFERRABLE</code> e para voltar a <code>READ WRITE</code> (ligar <code>READ ONLY</code> pode ser feito a qualquer momento).",
  },
  // c18-e19: no PGlite só havia uma conexão, e o xid atual menos 1 sempre tinha terminado. Aqui ele
  // pode ser de outra conexão ainda aberta, e o próprio xid, atribuído antes da consulta, fica
  // visível se uma transação mais nova já terminou (o snapshot não lista o próprio xid entre os
  // ativos). Com o xid nascido na própria consulta e o xmin menos 1, a resposta não muda.
  {
    find: "<p>Depois de fazer uma escrita qualquer em <code>contas</code> (para que a transação receba um xid), devolva numa linha duas colunas booleanas: <code>proprio</code>, se o xid da transação atual é visível no snapshot atual segundo <code>pg_visible_in_snapshot</code>; e <code>anterior</code>, se o xid imediatamente anterior ao seu (xid atual menos 1) é visível.</p>",
    replace: "<p>Numa consulta só, sem escrever nada antes, devolva numa linha duas colunas booleanas: <code>proprio</code>, se o xid da transação atual (que <code>pg_current_xact_id()</code> atribui ali mesmo) é visível no snapshot da consulta segundo <code>pg_visible_in_snapshot</code>; e <code>anterior</code>, se o xid imediatamente anterior ao <code>xmin</code> desse snapshot (<code>xmin</code> menos 1) é visível.</p>",
  },
  {
    find: "Converta para fazer a conta: <code>(pg_current_xact_id()::text::bigint - 1)::text::xid8</code>.",
    replace: "O <code>xmin</code> sai de <code>pg_snapshot_xmin(pg_current_snapshot())</code>; converta para fazer a conta: <code>(… ::text::bigint - 1)::text::xid8</code>.",
  },
  {
    find: "UPDATE contas SET saldo = saldo WHERE id = 2;\nSELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS proprio,\n       pg_visible_in_snapshot((pg_current_xact_id()::text::bigint - 1)::text::xid8, pg_current_snapshot()) AS anterior;",
    replace: "SELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS proprio,\n       pg_visible_in_snapshot((pg_snapshot_xmin(pg_current_snapshot())::text::bigint - 1)::text::xid8, pg_current_snapshot()) AS anterior;",
  },
  {
    find: "<p><code>proprio</code> é falso e <code>anterior</code> é verdadeiro: o xid anterior terminou antes do snapshot (aqui ele está abaixo de <code>xmin</code>), enquanto o seu é o próprio <code>xmax</code> ou está acima.",
    replace: "<p><code>proprio</code> é falso e <code>anterior</code> é verdadeiro. O snapshot é tirado antes de a consulta rodar e o seu xid nasce durante ela, então fica no <code>xmax</code> ou acima. Tudo abaixo de <code>xmin</code> terminou antes do snapshot e é visível, aconteça o que acontecer nas outras conexões; o xid atual menos 1, não: pode ser de outra transação ainda aberta. Escrever antes também tiraria a certeza de <code>proprio</code>: o snapshot nunca lista o próprio xid entre os ativos, e se uma transação mais nova que a sua já terminou, o seu xid, ainda aberto, aparece como visível.",
  },
  // ---- c19: catalog_xmin só segura os catálogos; o HOT é decidido por UPDATE; sobra de sessão única ----
  {
    find: "Um replication slot lógico cujo consumidor está desligado.",
    replace: "Um replication slot físico cujo <code>xmin</code> ficou parado porque a réplica saiu do ar.",
  },
  {
    find: "o slot mantém <code>catalog_xmin</code> (e, se for físico com feedback, <code>xmin</code>).",
    replace: "o slot físico mantém o <code>xmin</code> que a réplica informou por último (um slot lógico parado só tem <code>catalog_xmin</code>, que segura os catálogos e o WAL, não as tabelas comuns).",
  },
  {
    find: "<li>o <code>xmin</code> e o <code>catalog_xmin</code> de cada replication slot;</li>",
    replace: "<li>o <code>xmin</code> de cada replication slot (o <code>catalog_xmin</code> dos slots lógicos segura só as tabelas de catálogo);</li>",
  },
  {
    find: "-- 3. pg_replication_slots: slot inativo com xmin/catalog_xmin antigo.",
    replace: "-- 3. pg_replication_slots: slot inativo com xmin antigo (catalog_xmin antigo prende só os catálogos e o WAL).",
  },
  {
    find: "desliga o HOT para a tabela toda.",
    replace: "tira o HOT de todo <code>UPDATE</code> que mexe nela; se quase todo <code>UPDATE</code> mexe, como em <code>updated_at</code>, a tabela fica sem HOT.",
  },
  {
    find: "Um índice numa coluna “quente” desliga o HOT da tabela.",
    replace: "Um índice numa coluna “quente” tira o HOT de todo <code>UPDATE</code> que a altera.",
  },
  {
    find: "aqui ele é praticamente o próximo xid, porque não existe outra sessão.",
    replace: "aqui ele é praticamente o próximo xid, porque nenhuma outra sessão segura um snapshot ou um xid antigo.",
  },
  // ---- c20: a validação da FK não trava linhas do pai; tabelas sem ANALYZE não caem em Seq Scan ----
  {
    find: "o <code>RowShareLock</code> em <code>pais</code> vem da consulta de validação, que trava os pais com <code>FOR KEY SHARE</code>.)",
    replace: "o <code>RowShareLock</code> em <code>pais</code> é pego pelo próprio <code>ALTER TABLE</code> para a consulta de validação, um anti-join que não trava linha nenhuma.)",
  },
  {
    find: "Faça a mesma leitura em <code>jobs</code>, com 10 linhas: o planner prefere Seq Scan e você recebe um único lock de <code>relation</code>, ou seja, para o SSI a busca “por intervalo” virou uma leitura da tabela inteira.",
    replace: "Leia agora <code>jobs</code> por uma coluna sem índice (<code>WHERE worker IS NULL</code>): o plano é Seq Scan e você recebe um único lock de <code>relation</code>, ou seja, para o SSI o filtro virou uma leitura da tabela inteira.",
  },
  {
    find: "garante que a busca pela PK use o índice.",
    replace: "tem linhas suficientes para que três ids vizinhos caiam na mesma página do heap.",
  },
  {
    find: "Numa tabela minúscula, como <code>contas</code>, o planner faria Seq Scan e o lock já nasceria na relação inteira.",
    replace: "Quando o plano é Seq Scan (um filtro sem índice, como <code>SELECT * FROM contas WHERE saldo &gt; 0</code>), o lock já nasce na relação inteira.",
  },
  // ---- c21: o app é um servidor com vários processos; tipos preferidos; tamanho da gramática ----
  {
    find: "Aqui aparece uma linha só. O <code>max_connections</code> existe, mas é a configuração de um servidor que este processo nunca vai ser.",
    replace: "O servidor do app mostra quase todos; falta o <code>autovacuum launcher</code>, porque o autovacuum está desligado de propósito, e aparecem os <code>io worker</code> do PostgreSQL 18. O <code>max_connections</code> é o teto de conexões desse servidor.",
  },
  {
    find: "na categoria <code>N</code> (numérica) o preferido é <code>float8</code>; na <code>S</code> (string), <code>text</code>.",
    replace: "na categoria <code>N</code> (numérica) os preferidos são <code>float8</code> e <code>oid</code>, e só o primeiro tem <code>round</code>; na <code>S</code> (string), <code>text</code>.",
  },
  {
    find: "um parser LALR(1) com algumas centenas de regras)",
    replace: "um parser LALR(1) com centenas de não-terminais e milhares de regras)",
  },
  // ---- c22: limites que eram do ambiente de origem, t_hoff com nulos, tamanho do anel de leitura ----
  {
    find: "Este ambiente tem limites: um único backend sem checkpointer, bgwriter, walwriter nem autovacuum; <code>fsync</code> desligado; sem <code>lz4</code> e sem <code>pg_freespacemap</code>. As estruturas em disco e na memória são as mesmas de um servidor.",
    replace: "O servidor do app tem duas diferenças para um de produção: o autovacuum fica desligado de propósito, para os exemplos darem sempre o mesmo resultado, e a extensão <code>pg_freespacemap</code> não está instalada. O resto (checkpointer, background writer, walwriter, <code>fsync</code> ligado, <code>lz4</code>) é o de qualquer servidor.",
  },
  {
    find: "5.200 páginas lidas, algumas dezenas no cache",
    replace: "5.200 páginas lidas, pouco mais de cem no cache",
  },
  {
    find: "(<code>BAS_BULKREAD</code>, 256 KB, um pouco mais quando a leitura é combinada)",
    replace: "(<code>BAS_BULKREAD</code>, 256 KB mais uma folga para as leituras combinadas; neste servidor, pouco mais de 1 MB)",
  },
  // ---- c24: Materialize não é bloqueante; números de memória medidos no app ----
  {
    find: "  <li><code>Materialize</code>: guarda a saída do filho para reler várias vezes.</li>\n",
    replace: "",
  },
  {
    find: "<p>Esses nós <strong>materializam</strong> e quebram o pipeline.",
    replace: "<p>Esses nós <strong>materializam</strong> e quebram o pipeline. (O nó <code>Materialize</code>, apesar do nome, não entra na lista: ele repassa cada linha assim que a lê e guarda uma cópia para as releituras.)",
  },
  {
    find: "Sort, Hash, HashAggregate, Materialize e bitmaps têm startup alto",
    replace: "Sort, Hash, HashAggregate e bitmaps têm startup alto",
  },
  {
    find: "ficou por volta de 94 kB: dentro dos 128 kB de <code>hash_mem</code>.",
    replace: "ficou por volta de 164 kB, um pouco acima dos 128 kB de <code>hash_mem</code>: o limite não é rígido, e o número inclui o array de buckets.",
  },
  {
    find: "(cerca de 12 MB), quase o dobro dos 6,6 MB",
    replace: "(cerca de 14 MB), pouco mais que o dobro dos 6,6 MB",
  },
  // ---- c23: metapage lida no planejamento, sexta folha pela metade ----
  {
    find: "Se for o primeiro acesso ao índice na sessão, aparece mais uma: a metapage, antes de ir para o cache.",
    replace: "No primeiro acesso ao índice na sessão há mais uma leitura, a da metapage, mas ela acontece no planejamento (aparece em <code>Planning: Buffers</code>) e fica no cache; o nó mostra as mesmas 4 páginas.",
  },
  {
    find: "-- 6 folhas, todas cheias",
    replace: "-- 6 folhas: cinco cheias e a última pela metade",
  },
  // ---- c26: o DETAIL do WITH CHECK OPTION não vaza colunas para quem só tem a view ----
  {
    find: "O <code>DETAIL</code> mostra a linha que falhou, com todas as colunas da tabela base (inclusive as que a view esconde). Isso é um vazamento menor a considerar quando a view é usada como fronteira de segurança.",
    replace: "O <code>DETAIL</code> mostra a linha que falhou, com todas as colunas da tabela base (inclusive as que a view esconde), porque quem está rodando tem <code>SELECT</code> na tabela. Para um usuário que só tem privilégio na view, o PostgreSQL mostra apenas as colunas que ele mesmo forneceu, então a mensagem não é um canal de vazamento.",
  },
  // ---- c27: pg_has_role com SET, RETURN QUERY EXECUTE recusa o DELETE, formato do pgaudit, escapeIdentifier do pg ----
  {
    find: "As funções <code>pg_has_role(role, grupo, 'USAGE')</code> e <code>pg_has_role(role, grupo, 'MEMBER')</code> respondem às duas perguntas: “tem os privilégios agora?” e “pode assumir?”.",
    replace: "A função <code>pg_has_role(role, grupo, modo)</code> responde a três perguntas: <code>'USAGE'</code>, “tem os privilégios agora?”; <code>'SET'</code>, “pode assumir com <code>SET ROLE</code>?”; <code>'MEMBER'</code>, “é membro, direto ou indireto?”, qualquer que seja a opção.",
  },
  {
    find: "a pergunta certa quase sempre é <code>MEMBER</code>: quem <em>pode</em> agir como a role, não só quem age automaticamente.",
    replace: "a pergunta certa quase sempre é <code>MEMBER</code>: quem <em>pode</em> agir como a role, não só quem age automaticamente. (Desde o 16, quando uma concessão pode ter <code>SET FALSE</code>, o modo exato para “pode fazer <code>SET ROLE</code>” é <code>'SET'</code>; aqui os dois coincidem.)",
  },
  {
    find: "E como <code>EXECUTE</code> aceita várias instruções num texto só quando não há parâmetros, a mesma função aceitaria <code>'; DELETE FROM c27.documentos; --</code>.",
    replace: "Apagar por aqui não dá, porque <code>RETURN QUERY EXECUTE</code> exige que toda instrução do texto devolva linhas e recusa um <code>; DELETE FROM c27.documentos; --</code>. Num <code>EXECUTE</code> simples, sem <code>RETURN QUERY</code> e sem parâmetros, o mesmo texto rodaria as duas instruções.",
  },
  {
    find: "# AUDIT: SESSION,1,1,WRITE,UPDATE,TABLE,public.contas,UPDATE contas SET saldo = $1 WHERE id = $2,&lt;none&gt;",
    replace: "# AUDIT: SESSION,1,1,WRITE,UPDATE,,,UPDATE contas SET saldo = $1 WHERE id = $2,\"150.00,42\"",
  },
  {
    find: "const col = pool.escapeIdentifier?.(ordenarPor) ?? `\"${ordenarPor.replace(/\"/g, '\"\"')}\"`;",
    replace: "const col = escapeIdentifier(ordenarPor);   // exportada pelo pacote pg (8.11+); também existe em client",
  },
  // ---- c33: ORDER BY 1::text é uma constante e não ordena; função SQL em texto é conferida na criação; padding; exceção dos pinned ----
  {
    find: "WHERE c.oid = 'c33.v_pedido_cliente'::regclass\nORDER BY 1::text, 2;",
    replace: "WHERE c.oid = 'c33.v_pedido_cliente'::regclass\nORDER BY a.grantee::regrole::text, 2;",
  },
  {
    find: "&lt;@ c.conkey)\nORDER BY 1::text, 2;",
    replace: "&lt;@ c.conkey)\nORDER BY c.conrelid::regclass::text, 2;",
  },
  {
    find: "ORDER BY 2::text;",
    replace: "ORDER BY relation::regclass::text;",
  },
  {
    find: "ORDER BY 1::text;",
    replace: "ORDER BY c.oid::regclass::text;",
  },
  {
    find: "ORDER BY 1::text, 2::text;",
    replace: "ORDER BY r.indexrelid::regclass::text, c.indexrelid::regclass::text;",
  },
  {
    find: "GROUP BY 1 ORDER BY 2, 1::text;",
    replace: "GROUP BY 1 ORDER BY 2, view_oid::regclass::text;",
  },
  {
    find: "ORDER BY 1, 2::text;",
    replace: "ORDER BY 1, c.oid::regclass::text;",
  },
  {
    find: "<li><strong>PL/pgSQL</strong> (e funções SQL escritas com <code>AS '…'</code>): o corpo é texto em <code>prosrc</code>. Na criação, o validador da linguagem confere a sintaxe; os nomes de tabela só são resolvidos quando a função executa.",
    replace: "<li><strong>PL/pgSQL</strong> (e funções SQL escritas com <code>AS '…'</code>): o corpo é texto em <code>prosrc</code>. Na criação, o validador do PL/pgSQL confere só a sintaxe, e os nomes de tabela são resolvidos quando a função executa; o da linguagem SQL confere também os nomes, mas descarta a análise e guarda só o texto.",
  },
  {
    find: "Com <code>total</code> declarado antes de <code>nome</code>, o padding sumiria:",
    replace: "Com <code>total</code> como primeira coluna, o padding sumiria:",
  },
  {
    find: "se recusa a removê-los, mesmo com <code>CASCADE</code>, mesmo para superusuário.",
    replace: "se recusa a removê-los, mesmo com <code>CASCADE</code>, mesmo para superusuário (há poucas exceções, como o schema <code>public</code>, de OID 2200, que pode ser removido).",
  },
  // ---- explicações que citavam alternativas pela posição: o extract.mjs muda a ordem delas ----
  {
    find: "Em código de aplicação, a terceira forma exige tratar <code>rows.length === 0</code>.",
    replace: "Em código de aplicação, a forma com <code>GROUP BY</code> exige tratar <code>rows.length === 0</code>.",
  },
  {
    find: "<p>A primeira é o caso ideal (duas igualdades no prefixo e ordenação pela terceira coluna). A segunda usa <code>cliente_id</code> para delimitar o intervalo e avalia <code>criado_em</code> dentro dele, pulando os <code>status</code>. A quarta faz duas descidas. A terceira omite as duas primeiras colunas;",
    replace: "<p>A consulta com igualdade em <code>cliente_id</code> e <code>status</code> é o caso ideal (duas igualdades no prefixo e ordenação pela terceira coluna). A que filtra <code>cliente_id</code> e <code>criado_em</code> usa <code>cliente_id</code> para delimitar o intervalo e avalia <code>criado_em</code> dentro dele, pulando os <code>status</code>. A do <code>IN</code> faz duas descidas. A que só filtra <code>criado_em</code> omite as duas primeiras colunas do índice;",
  },
  {
    find: "<p>Só a terceira deixa a coluna sozinha de um lado do operador.",
    replace: "<p>Só o intervalo entre <code>current_date</code> e <code>current_date + 1</code> deixa a coluna sozinha de um lado do operador.",
  },
  {
    find: "Um índice de expressão também não salvaria as duas primeiras: <code>::date</code> e <code>date_trunc</code> sobre <code>timestamptz</code> dependem do fuso",
    replace: "Um índice de expressão também não salvaria as versões com <code>::date</code> e <code>date_trunc</code>: sobre <code>timestamptz</code>, os dois dependem do fuso",
  },
  {
    find: "A primeira e a última vão a todos os shards. A terceira não informa o tenant:",
    replace: "O <code>count(*)</code> e o <code>DISTINCT tenant_id</code> vão a todos os shards. A consulta por <code>p.id = 1000</code> não informa o tenant:",
  },
  {
    find: "As outras três opções eliminam a janela entre leitura e escrita: a primeira faz a conta no banco, a segunda trava a linha na leitura, a terceira detecta o conflito e força a repetição.",
    replace: "As outras três opções eliminam a janela entre leitura e escrita: o <code>UPDATE</code> condicional faz a conta no banco, o <code>FOR UPDATE</code> trava a linha na leitura e o <code>REPEATABLE READ</code> detecta o conflito e força a repetição.",
  },

  // ---- Leitura dos laboratórios, 14 de dezembro de 2026 ----
  // c25: o EvalPlanQual é explicado no capítulo de isolamento (c18-8); o de MVCC só remete para lá.
  {
    find: "(o mecanismo <em>EvalPlanQual</em>, do capítulo de MVCC)",
    replace: "(o mecanismo <em>EvalPlanQual</em>, do capítulo de isolamento)",
  },
  // c20: depois da segunda passada, o CIC espera qualquer transação com snapshot anterior, mesmo
  // só de leitura e em outra tabela do banco (sql-createindex, "Building Indexes Concurrently").
  {
    find: "faz uma segunda passada para pegar o que mudou e marca o índice como válido.",
    replace: "faz uma segunda passada para pegar o que mudou, espera terminarem as transações com snapshot anterior a essa passada e só então marca o índice como válido.",
  },
  {
    find: "ele não termina enquanto houver transações antigas que possam ter escrito na tabela.",
    replace: "ele não termina enquanto houver transações antigas, que possam ter escrito na tabela ou que só seguram um snapshot anterior à segunda passada (um relatório em REPEATABLE READ, mesmo sobre outra tabela, basta).",
  },
  // c29: o ACCESS SHARE do pg_dump só conflita com ACCESS EXCLUSIVE; VALIDATE CONSTRAINT, ADD FOREIGN
  // KEY e SET STATISTICS pedem locks mais fracos e passam.
  {
    find: "DDL não: qualquer <code>ALTER TABLE</code> entra na fila",
    replace: "DDL que pede <code>ACCESS EXCLUSIVE</code> não: a maioria dos <code>ALTER TABLE</code> (<code>ADD COLUMN</code>, <code>DROP COLUMN</code>, <code>ALTER COLUMN TYPE</code>) entra na fila",
  },
  // c19: a frase não tinha verbo para a transação da réplica.
  {
    find: "a mesma coisa acontece em escala: uma transação de 3 horas numa réplica com <code>hot_standby_feedback</code>, e uma tabela de filas no primário com milhares de updates por segundo acumula milhões de versões",
    replace: "a mesma coisa acontece em escala: basta uma transação de 3 horas numa réplica com <code>hot_standby_feedback</code> para que uma tabela de filas no primário, com milhares de updates por segundo, acumule milhões de versões",
  },

  // ---- Afirmações sobre outros bancos, conferidas nas documentações em 14 de dezembro de 2026 ----
  // c09: o Oracle aceita EXCEPT desde o 21c.
  {
    find: "(alguns bancos, como o Oracle, chamam essa operação de <code>MINUS</code>, que não é do padrão SQL; o PostgreSQL só aceita <code>EXCEPT</code>)",
    replace: "(o Oracle a chamou de <code>MINUS</code> por décadas, um nome fora do padrão SQL, e só no 21c passou a aceitar <code>EXCEPT</code> também; o PostgreSQL só aceita <code>EXCEPT</code>)",
  },
  // c23 e c32: o ClickHouse 25.7 trouxe o UPDATE comum, que grava uma part de correção (em beta).
  {
    find: "ClickHouse, por exemplo, implementa UPDATE como uma <em>mutation</em> assíncrona que reescreve parts.",
    replace: "No ClickHouse, por exemplo, <code>ALTER TABLE … UPDATE</code> é uma <em>mutation</em> assíncrona que reescreve parts; o <code>UPDATE</code> comum (desde a 25.7, ainda em beta) grava uma part de correção só com as linhas alteradas, que o merge incorpora depois.",
  },
  {
    find: "consultas que precisam de exatidão usam <code>FINAL</code> (mais caro). Não há UPDATE barato.",
    replace: "consultas que precisam de exatidão usam <code>FINAL</code> (mais caro). <code>UPDATE</code> existe, mas é exceção: <code>ALTER TABLE … UPDATE</code> reescreve parts, e o <code>UPDATE</code> leve (25.7 em diante, em beta) grava correções que o merge aplica depois.",
  },
  // c30: no Prisma 7 o pool é do driver adapter, com `max`; `connection_limit` é do Prisma 6.
  {
    find: "<code>connection_limit</code> no Prisma)",
    replace: "<code>max</code> no adapter do Prisma 7, <code>connection_limit</code> na URL do Prisma 6)",
  },
  // c31: em tabela não transacional, o modo estrito para no erro mas deixa gravadas as linhas anteriores.
  {
    find: "<code>STRICT_ALL_TABLES</code> fecha esse buraco.",
    replace: "<code>STRICT_ALL_TABLES</code> troca a conversão por erro, mas as linhas anteriores ao erro continuam gravadas (o manual chama de atualização parcial); só uma tabela transacional desfaz o comando inteiro.",
  },
  // c31: a MariaDB 13.0 (GA em setembro de 2026) tem UPDATE … RETURNING de uma tabela só.
  {
    find: "A MariaDB tem <code>RETURNING</code> em <code>INSERT</code> e <code>DELETE</code>.",
    replace: "A MariaDB tem <code>RETURNING</code> em <code>INSERT</code> e <code>DELETE</code> e, desde a 13.0, em <code>UPDATE</code> de uma tabela só.",
  },
  // c31: com Accelerated Database Recovery (sempre ligado no Azure SQL) as versões ficam no próprio banco.
  {
    find: "(padrão no Azure SQL), leituras usam versões guardadas no tempdb, como no PostgreSQL.",
    replace: "(padrão no Azure SQL Database), leituras usam versões antigas das linhas, como no PostgreSQL: no tempdb, por padrão, no SQL Server instalado, ou no próprio banco quando o Accelerated Database Recovery está ligado, como sempre está no Azure SQL.",
  },
  // c31: o MySQL não tem JSON_QUERY nem JSON_EXISTS.
  {
    find: "com a mesma sintaxe do Oracle e do MySQL (que tem <code>JSON_TABLE</code> desde o 8.0).",
    replace: "com a mesma sintaxe do Oracle; o MySQL tem só <code>JSON_TABLE</code> (desde o 8.0) e <code>JSON_VALUE</code> (desde o 8.0.21).",
  },
  // c32: o Redshift separa armazenamento e computação nos nós RA3 (2019) e no Serverless.
  {
    find: "execução massivamente paralela e, nos dois primeiros, separação total entre armazenamento (barato, em object storage) e computação (cobrada por uso).",
    replace: "execução massivamente paralela e separação entre armazenamento (barato, em object storage) e computação (cobrada por uso), que no Redshift vale para os nós RA3 e o Redshift Serverless.",
  },
  // ---- Revisão de dezembro de 2026, conferida rodando o SQL no 18.7 ----
  // remissões a capítulos e seções
  {
    find: "ficam mais simples e mais baratas com <code>lead()</code>/<code>lag()</code> (capítulo 7)",
    replace: "ficam mais simples e mais baratas com <code>lead()</code>/<code>lag()</code> (capítulo 8)",
  },
  {
    find: "você precisa de <code>WITH RECURSIVE</code> (capítulo 8)",
    replace: "você precisa de <code>WITH RECURSIVE</code> (capítulo 7)",
  },
  {
    find: "fatal para um <code>ALTER TABLE</code>, como a seção 7 mostra",
    replace: "fatal para um <code>ALTER TABLE</code>, como a seção 8 mostra",
  },
  {
    find: "o laboratório da seção 7 mostra a diferença ao vivo",
    replace: "o laboratório da seção 8 mostra a diferença ao vivo",
  },
  {
    find: "A seção 7 mostra a receita para evitar isso: <code>NOT VALID</code>",
    replace: "A seção 8 mostra a receita para evitar isso: <code>NOT VALID</code>",
  },
  {
    find: "E lembre do capítulo 31: sequências não voltam",
    replace: "E lembre do capítulo 18: sequências não voltam",
  },
  // c02-x66 e x67: os setups dos outros capítulos vivem no mesmo banco e também dependem de clientes
  {
    find: "o <code>CASCADE</code> removeu a view e as <em>constraints</em> de FK de <code>pedidos</code> e <code>avaliacoes</code> que apontavam para clientes, mas não as tabelas <code>pedidos</code> e <code>avaliacoes</code>.",
    replace: "o <code>CASCADE</code> removeu a view e as <em>constraints</em> de FK de <code>pedidos</code> e <code>avaliacoes</code> que apontavam para clientes, mas não as tabelas <code>pedidos</code> e <code>avaliacoes</code>. (Os objetos dos schemas <code>c12</code> e <code>c21</code> que aparecem na lista são de outros capítulos do curso, que usam as mesmas tabelas da loja.)",
  },
  {
    find: "é o caso das FKs de <code>pedidos</code> e <code>avaliacoes</code>.",
    replace: "é o caso das FKs de <code>pedidos</code> e <code>avaliacoes</code>, e também dos objetos que outros capítulos do curso criaram sobre <code>clientes</code>, nos schemas <code>c12</code> e <code>c21</code>.",
  },
  // c01 e c16: o limite do hashed SubPlan inclui hash_mem_multiplier
  {
    find: "que precisa caber em <code>work_mem</code>; se não couber, a subconsulta é reexecutada",
    replace: "que precisa caber em <code>work_mem</code> × <code>hash_mem_multiplier</code>; se não couber, a subconsulta é reexecutada",
  },
  {
    find: "(hashed, se couber em <code>work_mem</code>; linha a linha, se não)",
    replace: "(hashed, se couber em <code>work_mem</code> × <code>hash_mem_multiplier</code>; linha a linha, se não)",
  },
  // c18, c20 e c30: a espera do retry acontecia com a conexão do pool ainda presa
  {
    find: `      if (!RETRYABLE.has(err.code) || attempt &gt;= maxAttempts) throw err;
      const base = 10 * 2 ** attempt;           // 20, 40, 80, 160 ms...
      await new Promise((r) =&gt; setTimeout(r, base / 2 + Math.random() * base));
    } finally {
      client.release();
    }
`,
    replace: `      if (!RETRYABLE.has(err.code) || attempt &gt;= maxAttempts) throw err;
    } finally {
      client.release();                         // a espera abaixo não segura a conexão
    }
    const base = 10 * 2 ** attempt;             // 20, 40, 80, 160 ms...
    await new Promise((r) =&gt; setTimeout(r, base / 2 + Math.random() * base));
`,
  },
  {
    find: `      await new Promise((r) =&gt; setTimeout(r, 1000 + Math.random() * 2000));
    } finally {
      await c.query('RESET lock_timeout').catch(() =&gt; {});
      c.release();
    }
`,
    replace: `    } finally {
      await c.query('RESET lock_timeout').catch(() =&gt; {});
      c.release();
    }
    await new Promise((r) =&gt; setTimeout(r, 1000 + Math.random() * 2000));   // já sem a conexão
`,
  },
  {
    find: `      await new Promise((ok) =&gt; setTimeout(ok, Math.random() * 20 * 2 ** i));   // backoff com jitter
    } finally {
      client.release(quebrada);   // com erro, o pool descarta a conexão em vez de reaproveitá-la
    }
`,
    replace: `    } finally {
      client.release(quebrada);   // com erro, o pool descarta a conexão em vez de reaproveitá-la
    }
    await new Promise((ok) =&gt; setTimeout(ok, Math.random() * 20 * 2 ** i));   // backoff com jitter, já sem a conexão
`,
  },
  // exercícios cujos dados não tinham o caso que o enunciado cobra (cliente sem pedido, faixa vazia, empate), e a resposta errada passava
  {
    find: "Reescreva-a para devolver, para os clientes que têm pedidos, <code>cliente_id</code>, <code>itens</code> (número de linhas em <code>itens_pedido</code>) e <code>total_pago</code> (soma de <code>pagamentos.valor</code>; clientes só com pedidos pendentes aparecem com 0).",
    replace: "Reescreva-a para devolver, para <strong>todos os clientes</strong>, <code>cliente_id</code>, <code>itens</code> (número de linhas em <code>itens_pedido</code>) e <code>total_pago</code> (soma de <code>pagamentos.valor</code>). Quem nunca comprou aparece com 0 nas duas colunas.",
  },
  {
    find: "Junte as duas por <code>cliente_id</code> e use <code>COALESCE(total, 0)</code> para quem não tem pagamento.",
    replace: "Parta de <code>clientes</code>, junte cada subconsulta com <code>LEFT JOIN</code> e use <code>COALESCE(…, 0)</code> para quem não tem linhas nela.",
  },
  {
    find: `SELECT it.cliente_id, it.itens, COALESCE(pg.total, 0) AS total_pago
FROM it LEFT JOIN pg ON pg.cliente_id = it.cliente_id;`,
    replace: `SELECT c.id AS cliente_id, COALESCE(it.itens, 0) AS itens, COALESCE(pg.total, 0) AS total_pago
FROM clientes c
LEFT JOIN it ON it.cliente_id = c.id
LEFT JOIN pg ON pg.cliente_id = c.id;`,
  },
  {
    find: "(quantos desses indicados têm pelo menos um pedido) e <code>receita_indicados</code> (soma de <code>pagamentos.valor</code> com <code>pago_em</code> preenchido, de todos os pedidos dos indicados; 0 se nenhum).",
    replace: "(quantos desses indicados fizeram pelo menos um pedido em <strong>dezembro de 2025</strong>) e <code>receita_indicados</code> (soma de <code>pagamentos.valor</code> com <code>pago_em</code> preenchido, dos pedidos que os indicados fizeram nesse mês; 0 se nenhum).",
  },
  {
    find: "ajudam a contar só os indicados com pedidos;",
    replace: "ajudam a contar só os indicados com pedidos no mês;",
  },
  {
    find: `  WHERE pg.pago_em IS NOT NULL
  GROUP BY p.cliente_id
), compradores AS (
  SELECT DISTINCT cliente_id FROM pedidos
)
SELECT ind.nome AS indicador`,
    replace: `  WHERE pg.pago_em IS NOT NULL
    AND p.criado_em &gt;= '2025-12-01' AND p.criado_em &lt; '2026-01-01'
  GROUP BY p.cliente_id
), compradores AS (
  SELECT DISTINCT cliente_id FROM pedidos
  WHERE criado_em &gt;= '2025-12-01' AND criado_em &lt; '2026-01-01'
)
SELECT ind.nome AS indicador`,
  },
  {
    find: "faria <code>count(*)</code> contar pedidos em vez de indicados.",
    replace: "faria <code>count(*)</code> contar pedidos em vez de indicados. E os <code>LEFT JOIN</code>s são o que mantém na lista quem indicou alguém que não comprou em dezembro.",
  },
  {
    find: "(<code>'até 10k'</code>: 0 a 10000; <code>'10k-20k'</code>: 10000 a 20000; <code>'acima de 20k'</code>: 20000 a 1000000, todas semiabertas)",
    replace: "(<code>'abaixo de 2,5k'</code>: 0 a 2500; <code>'2,5k a 12,5k'</code>: 2500 a 12500; <code>'de 12,5k em diante'</code>: 12500 a 1000000, todas semiabertas)",
  },
  {
    find: "<code>FROM (VALUES ('até 10k', 0, 10000), …) AS f(faixa, de, ate) LEFT JOIN funcionarios …</code>",
    replace: "<code>FROM (VALUES ('abaixo de 2,5k', 0, 2500), …) AS f(faixa, de, ate) LEFT JOIN funcionarios …</code>",
  },
  {
    find: "FROM (VALUES ('até 10k', 0, 10000), ('10k-20k', 10000, 20000), ('acima de 20k', 20000, 1000000))",
    replace: "FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))",
  },
  {
    find: "garante que todas apareçam, mesmo vazias. Repare que um salário exatamente de 10.000 ou 20.000 cai numa faixa só, graças ao intervalo semiaberto.",
    replace: "garante que todas apareçam, mesmo vazias, como a primeira. Repare que os salários de exatamente 2.500 e 12.500 caem numa faixa só, graças ao intervalo semiaberto; com <code>BETWEEN</code>, seriam contados duas vezes.",
  },
  {
    find: "criados em cada semana do <strong>último trimestre de 2025</strong>.",
    replace: "criados em cada semana do <strong>fim de 2025 e da virada do ano</strong>.",
  },
  {
    find: "gere todas as semanas de <code>2025-09-29</code> a <code>2025-12-29</code>.",
    replace: "gere todas as semanas de <code>2025-09-29</code> a <code>2026-01-05</code>.",
  },
  {
    find: "Série de <code>date '2025-09-29'</code> a <code>date '2025-12-29'</code>",
    replace: "Série de <code>date '2025-09-29'</code> a <code>date '2026-01-05'</code>",
  },
  {
    find: "generate_series(date '2025-09-29', date '2025-12-29', interval '1 week')",
    replace: "generate_series(date '2025-09-29', date '2026-01-05', interval '1 week')",
  },
  {
    find: "<p>Para cada cliente com pedidos, mostre <code>cliente_id</code>, <code>pedidos</code>, <code>unidades</code> (soma de <code>quantidade</code>) e <code>avaliacoes</code> (quantas avaliações ele escreveu, 0 se nenhuma).",
    replace: "<p>Para cada cliente, <strong>inclusive os que nunca compraram</strong>, mostre <code>cliente_id</code>, <code>pedidos</code>, <code>unidades</code> (soma de <code>quantidade</code>) e <code>avaliacoes</code> (quantas avaliações ele escreveu), com 0 onde não houver nada.",
  },
  {
    find: "Agregue avaliações por cliente numa subconsulta e unidades por pedido em outra, antes de juntar.",
    replace: "Agregue avaliações por cliente numa subconsulta e unidades por pedido em outra, antes de juntar. Parta de <code>clientes</code>, para não perder quem não tem pedidos.",
  },
  {
    find: `SELECT u.cliente_id, u.pedidos, u.unidades, COALESCE(a.avaliacoes, 0) AS avaliacoes
FROM u LEFT JOIN a ON a.cliente_id = u.cliente_id;`,
    replace: `SELECT c.id AS cliente_id,
       COALESCE(u.pedidos, 0) AS pedidos,
       COALESCE(u.unidades, 0) AS unidades,
       COALESCE(a.avaliacoes, 0) AS avaliacoes
FROM clientes c
LEFT JOIN u ON u.cliente_id = c.id
LEFT JOIN a ON a.cliente_id = c.id;`,
  },
  {
    find: "cada CTE entrega exatamente uma linha por <code>cliente_id</code>, e só então",
    replace: "cada CTE entrega no máximo uma linha por <code>cliente_id</code>, e só então",
  },
  {
    find: "<p>Para cada cliente que tem pedidos, mostre <code>cliente_id</code>, o total dos itens de todos os seus pedidos",
    replace: "<p>Para cada cliente, <strong>inclusive os que nunca compraram</strong>, mostre <code>cliente_id</code>, o total dos itens de todos os seus pedidos",
  },
  {
    find: "Clientes sem nenhum pagamento aparecem com <code>total_pago</code> nulo (é o que o <code>LEFT JOIN</code> produz naturalmente).",
    replace: "Quem não tem pedidos aparece com os dois totais nulos (é o que o <code>LEFT JOIN</code> produz naturalmente).",
  },
  {
    find: "pagamentos por cliente em outra; só então junte as duas.",
    replace: "pagamentos por cliente em outra; só então junte cada uma a <code>clientes</code>.",
  },
  {
    find: `SELECT it.cliente_id, it.total_itens, pg.total_pago
FROM (SELECT p.cliente_id, sum(i.quantidade * i.preco_unitario) AS total_itens
      FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
      GROUP BY p.cliente_id) it
LEFT JOIN (SELECT p.cliente_id, sum(g.valor) AS total_pago
           FROM pagamentos g JOIN pedidos p ON p.id = g.pedido_id
           GROUP BY p.cliente_id) pg ON pg.cliente_id = it.cliente_id;`,
    replace: `SELECT c.id AS cliente_id, it.total_itens, pg.total_pago
FROM clientes c
LEFT JOIN (SELECT p.cliente_id, sum(i.quantidade * i.preco_unitario) AS total_itens
           FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
           GROUP BY p.cliente_id) it ON it.cliente_id = c.id
LEFT JOIN (SELECT p.cliente_id, sum(g.valor) AS total_pago
           FROM pagamentos g JOIN pedidos p ON p.id = g.pedido_id
           GROUP BY p.cliente_id) pg ON pg.cliente_id = c.id;`,
  },
  {
    find: "<span class=\"x-ex-title\">Calendário de fevereiro</span>",
    replace: "<span class=\"x-ex-title\">Calendário de maio</span>",
  },
  {
    find: "Mostre todos os dias de <strong>fevereiro de 2025</strong>",
    replace: "Mostre todos os dias de <strong>maio de 2025</strong>",
  },
  {
    find: "(zero nos dias sem pedido). Colunas: <code>dia</code> (tipo <code>date</code>)",
    replace: "(zero nos dias sem pedido, ou só com cancelados). Colunas: <code>dia</code> (tipo <code>date</code>)",
  },
  {
    find: `generate_series(timestamp '2025-02-01', timestamp '2025-02-28', interval '1 day') AS d
LEFT JOIN pedidos p
       ON p.criado_em &gt;= d`,
    replace: `generate_series(timestamp '2025-05-01', timestamp '2025-05-31', interval '1 day') AS d
LEFT JOIN pedidos p
       ON p.criado_em &gt;= d`,
  },
  {
    find: "(<code>WITH RECURSIVE dias(d) AS (SELECT date '2025-02-01' UNION ALL SELECT d + 1 FROM dias WHERE d &lt; '2025-02-28')</code>)",
    replace: "(<code>WITH RECURSIVE dias(d) AS (SELECT date '2025-05-01' UNION ALL SELECT d + 1 FROM dias WHERE d &lt; '2025-05-31')</code>)",
  },
  {
    find: "<span class=\"x-ex-title\">Posição de preço na categoria</span>",
    replace: "<span class=\"x-ex-title\">Posição salarial no departamento</span>",
  },
  {
    find: "<p>Para cada produto, mostre <code>categoria_id</code>, <code>nome</code>, <code>preco</code> e <code>posicao</code>: a posição do preço dentro da categoria, do mais caro para o mais barato, <strong>sem buracos</strong> na numeração quando houver empate.</p>",
    replace: "<p>Para cada funcionário, mostre <code>departamento</code>, <code>nome</code>, <code>salario</code> e <code>posicao</code>: a posição do salário dentro do departamento, do menor para o maior, <strong>sem buracos</strong> na numeração quando houver empate.</p>",
  },
  {
    find: `SELECT categoria_id, nome, preco,
       dense_rank() OVER (PARTITION BY categoria_id ORDER BY preco DESC) AS posicao
FROM produtos;`,
    replace: `SELECT departamento, nome, salario,
       dense_rank() OVER (PARTITION BY departamento ORDER BY salario) AS posicao
FROM funcionarios;`,
  },
  {
    find: "Na categoria 13, Fundação e Neuromancer têm preços diferentes (69,90 e 64,90), mas em outras situações empates são comuns (preços “redondos”). Com <code>rank()</code>, um empate em segundo lugar faria o próximo produto ser o quarto; com <code>dense_rank()</code>, ele é o terceiro. Nenhum dos dois é “o certo”: depende de o número significar “quantos estão na minha frente” (<code>rank</code>) ou “quantos preços distintos são maiores” (<code>dense_rank</code>).",
    replace: "Em Operações, Júlia e Kleber ganham 4.800,00 e dividem a posição 1. Com <code>dense_rank()</code>, Laura, a seguinte, é a 2; com <code>rank()</code>, seria a 3. Nenhum dos dois é “o certo”: depende de o número significar “quantas pessoas estão antes de mim” (<code>rank</code>) ou “quantos salários distintos vêm antes do meu” (<code>dense_rank</code>).",
  },
  {
    find: "<code>'até 100'</code> (de 0 a 100)",
    replace: "<code>'até 199'</code> (de 0 a 199)",
  },
  {
    find: "<code>'100 a 1000'</code> (acima de 100 até 1000) e <code>'acima de 1000'</code>, conte",
    replace: "<code>'199 a 10999'</code> (acima de 199 até 10999) e <code>'acima de 10999'</code>, conte",
  },
  {
    find: "conte quantos produtos há em cada faixa. Limites: faixa inclui",
    replace: "conte quantos produtos há em cada faixa (zero, se não houver nenhum). Limites: a faixa inclui",
  },
  {
    find: "<code>FROM (VALUES ('até 100', 0, 100), …) AS f(faixa, minimo, maximo)</code>",
    replace: "<code>FROM (VALUES ('até 199', 0, 199), …) AS f(faixa, minimo, maximo)</code>",
  },
  {
    find: "FROM (VALUES ('até 100', 0, 100), ('100 a 1000', 100, 1000), ('acima de 1000', 1000, 1000000000))",
    replace: "FROM (VALUES ('até 199', 0, 199), ('199 a 10999', 199, 10999), ('acima de 10999', 10999, 1000000000))",
  },
  {
    find: "garante que uma faixa vazia aparece com zero, o que",
    replace: "garante que uma faixa vazia, como a última, aparece com zero, o que",
  },
  {
    find: "<p>Para cada cliente que tem pedidos, mostre <code>id</code>, quantidade de pedidos (<code>pedidos</code>), soma dos pagamentos com <code>pago_em</code> preenchido (<code>total_pago</code>, 0 se não houver) e quantidade de avaliações que ele escreveu (<code>avaliacoes</code>, 0 se nenhuma).",
    replace: "<p>Para cada cliente, <strong>inclusive os que nunca compraram</strong>, mostre <code>id</code>, quantidade de pedidos (<code>pedidos</code>), soma dos pagamentos com <code>pago_em</code> preenchido (<code>total_pago</code>) e quantidade de avaliações que ele escreveu (<code>avaliacoes</code>), com 0 onde não houver nada.",
  },
  {
    find: "Use <code>LEFT JOIN</code> e <code>coalesce(…, 0)</code> para pagamentos e avaliações.",
    replace: "Parta de <code>clientes</code> e use <code>LEFT JOIN</code> e <code>coalesce(…, 0)</code> para as três.",
  },
  {
    find: `SELECT ped.cliente_id AS id, ped.pedidos,
       coalesce(pag.total, 0) AS total_pago,
       coalesce(av.n, 0) AS avaliacoes
FROM ped
LEFT JOIN pag ON pag.cliente_id = ped.cliente_id
LEFT JOIN av  ON av.cliente_id  = ped.cliente_id;`,
    replace: `SELECT c.id,
       coalesce(ped.pedidos, 0) AS pedidos,
       coalesce(pag.total, 0) AS total_pago,
       coalesce(av.n, 0) AS avaliacoes
FROM clientes c
LEFT JOIN ped ON ped.cliente_id = c.id
LEFT JOIN pag ON pag.cliente_id = c.id
LEFT JOIN av  ON av.cliente_id  = c.id;`,
  },
  // c31-e9: com TOP (2), um LIMIT 2 comum dava o mesmo resultado; empatados em primeiro, só WITH TIES serve
  {
    find: "TOP (2) WITH TIES nome, salario",
    replace: "TOP (1) WITH TIES nome, salario",
  },
  {
    find: "FETCH FIRST 2 ROWS WITH TIES;",
    replace: "FETCH FIRST 1 ROW WITH TIES;",
  },
  {
    find: "Os dois atendentes com 4.800 empatam no topo, então <code>TOP (2)</code> sozinho já os pegaria; mas se o segundo valor tivesse empatados, <code>WITH TIES</code> os traria também. Um <code>LIMIT 2</code> daria o mesmo resultado <em>hoje</em> e um diferente quando entrar outro atendente com o mesmo salário.",
    replace: "Os dois atendentes que ganham 4.800 empatam no menor salário, e <code>WITH TIES</code> traz os dois, embora a consulta peça uma linha. Um <code>LIMIT 1</code> devolveria só um deles, e o banco nem promete qual.",
  },
  {
    find: "<code>rank() OVER (ORDER BY salario) &lt;= 2</code>",
    replace: "<code>rank() OVER (ORDER BY salario) = 1</code>",
  },
  // a collation padrão é a C.UTF-8 embutida, não a C
  {
    find: "Repare também que o <code>COLLATE \"C\"</code> deste banco ordena por bytes: o PostgreSQL deixa você escolher collation por coluna, por expressão e por banco, sem depender da instalação.",
    replace: "Repare também que o PostgreSQL deixa você escolher a collation por banco, por coluna e por expressão. A deste banco é a <code>C.UTF-8</code> embutida no servidor, que ordena pelo código de cada caractere e não depende do sistema operacional.",
  },
  // c31-e23: de outubro em diante todo pagamento tem pago_em, e o filtro não fazia diferença
  {
    find: "WHERE p.criado_em &gt;= '2025-10-01' GROUP BY mes ORDER BY mes;",
    replace: "WHERE p.criado_em &gt;= '2025-09-01' GROUP BY mes ORDER BY mes;",
  },
  {
    find: `WHERE p.criado_em &gt;= '2025-10-01'
GROUP BY 1
ORDER BY 1;`,
    replace: `WHERE p.criado_em &gt;= '2025-09-01'
GROUP BY 1
ORDER BY 1;`,
  },
  // c18-e10 e e11: com uma linha só, que atendia à condição, a resposta sem a guarda passava
  {
    find: "debite 300 da conta do Bruno (<code>id = 2</code>) apenas se o saldo for suficiente, e devolva <code>id</code> e o <code>saldo</code> resultante.",
    replace: "debite 300 da conta do Bruno (<code>id = 2</code>, saldo 500) e 300 da conta da Carla (<code>id = 3</code>, saldo 250), cada uma <strong>apenas se o saldo dela for suficiente</strong>, e devolva <code>id</code> e o <code>saldo</code> resultante das contas debitadas.",
  },
  {
    find: `WHERE id = 2 AND saldo &gt;= 300
RETURNING id, saldo;`,
    replace: `WHERE id IN (2, 3) AND saldo &gt;= 300
RETURNING id, saldo;`,
  },
  {
    find: "mas por erro (<code>23514</code>), que aborta a transação.",
    replace: "mas por erro (<code>23514</code>), que aborta a transação: a conta da Carla derrubaria também o débito do Bruno.",
  },
  {
    find: "A tela de estoque leu o item <code>CAD-002</code> com <code>quantidade = 4</code> e <code>versao = 1</code>. O usuário vendeu 3 unidades. Escreva o <code>UPDATE</code> otimista que grava a nova quantidade (calculada no banco a partir da atual), incrementa a versão e só se aplica se ninguém mexeu no item desde a leitura.",
    replace: "A tela de estoque leu dois itens: <code>CAD-002</code> com <code>versao = 1</code> e <code>CAN-001</code> com <code>versao = 2</code>. O usuário vendeu 3 unidades de cada um. Escreva um único <code>UPDATE</code> otimista que grava a nova quantidade (calculada no banco a partir da atual), incrementa a versão e só se aplica aos itens em que ninguém mexeu desde a leitura.",
  },
  {
    find: "A condição de versão vai no <code>WHERE</code>; <code>versao = versao + 1</code> no <code>SET</code>.",
    replace: "A condição de versão vai no <code>WHERE</code>, junto com o <code>sku</code> de cada item: <code>(sku, versao) IN (…)</code> compara os dois de uma vez. <code>versao = versao + 1</code> vai no <code>SET</code>.",
  },
  {
    find: `WHERE sku = 'CAD-002' AND versao = 1
RETURNING sku, quantidade, versao;`,
    replace: `WHERE (sku, versao) IN (('CAD-002', 1), ('CAN-001', 2))
RETURNING sku, quantidade, versao;`,
  },
  {
    find: "Com a versão checada, tanto faz gravar <code>quantidade = 1</code> (valor calculado na tela) ou <code>quantidade - 3</code>: se a versão bateu, ninguém mexeu na linha.",
    replace: "Só <code>CAD-002</code> volta. <code>CAN-001</code> já está na versão 3: alguém o alterou depois da leitura, e a aplicação percebe pela falta da linha, relê o item e decide de novo. Com a versão checada, tanto faz gravar a quantidade calculada na tela ou <code>quantidade - 3</code>: se a versão bateu, ninguém mexeu na linha.",
  },
  // c05-e17: em Periféricos, tirar o filtro de categoria não mudava o resultado
  {
    find: "Clientes que compraram periféricos e nunca avaliaram",
    replace: "Clientes que compraram móveis e nunca avaliaram",
  },
  {
    find: "da categoria <strong>Periféricos</strong> (<code>categoria_id = 4</code>) e que <strong>nunca avaliaram nenhum periférico</strong>.",
    replace: "da categoria <strong>Móveis</strong> (<code>categoria_id = 9</code>) e que <strong>nunca avaliaram nenhum móvel</strong>.",
  },
  {
    find: "filtrar <code>categoria_id = 4</code>.",
    replace: "filtrar <code>categoria_id = 9</code>.",
  },
  {
    find: "WHERE p.cliente_id = c.id AND pr.categoria_id = 4)",
    replace: "WHERE p.cliente_id = c.id AND pr.categoria_id = 9)",
  },
  {
    find: "WHERE a.cliente_id = c.id AND pr.categoria_id = 4);",
    replace: "WHERE a.cliente_id = c.id AND pr.categoria_id = 9);",
  },
  // c30-e10, c27-e10 e c26-e4: a verificação não via o que a tarefa pede
  {
    find: "       (SELECT payload FROM outbox WHERE agregado_id = 108 AND tipo = 'pedido.cancelado') AS payload;",
    replace: `       (SELECT count(*) FROM pedidos WHERE status = 'cancelado') AS cancelados,
       (SELECT jsonb_agg(jsonb_build_array(agregado, agregado_id, criado_em, payload) ORDER BY agregado_id)
          FROM outbox WHERE tipo = 'pedido.cancelado') AS eventos;`,
  },
  {
    find: "SELECT policyname, permissive, cmd, roles::text, qual FROM pg_policies WHERE tablename = 'tickets' ORDER BY policyname;",
    replace: `SELECT policyname, permissive, cmd, roles::text, qual,
       (SELECT count(*) || ' apagados, até o ' || max(id) FROM tickets WHERE apagado_em IS NOT NULL) AS tickets
FROM pg_policies WHERE tablename = 'tickets' ORDER BY policyname;`,
  },
  {
    find: "SELECT id, nome, cidade, uf, indicado_por FROM clientes WHERE id IN (4, 100) ORDER BY id;",
    replace: `SELECT id, nome, cidade, uf, indicado_por,
       (SELECT check_option FROM information_schema.views
        WHERE table_schema = current_schema() AND table_name = 'v_clientes_sp') AS check_option,
       (SELECT count(*) FROM v_clientes_sp) AS na_view
FROM clientes WHERE id IN (4, 100) ORDER BY id;`,
  },
  // c15-e4: a escala do exemplo não era a de 10 vezes
  {
    find: "(200 mil loops em vez de 18 mil)",
    replace: "(200 mil loops em vez de 20 mil)",
  },
  // c16: o que o plano e o pg_trgm mostram de fato
  {
    find: "Os três primeiros nomes que você verá no plano contam a história:",
    replace: "As condições dos três planos contam a história:",
  },
  {
    find: "(<code>\"123\"</code>, <code>\"234\"</code>, <code>\"34@\"</code>…)",
    replace: "(<code>\"123\"</code>, <code>\"234\"</code>, <code>\"exe\"</code>…; a pontuação, como o <code>@</code>, só separa palavras)",
  },
  {
    find: "<code>Sort Method: top-N heapsort  Memory: 17kB</code>",
    replace: "<code>Sort Method: top-N heapsort  Memory: 25kB</code>",
  },
  // outros capítulos também têm uma tabela importacao
  {
    find: "FROM pg_class WHERE relname = 'importacao';",
    replace: "FROM pg_class WHERE oid = 'importacao'::regclass;",
  },
  {
    find: "(hierarquias como <code>categorias.pai_id</code>), que com",
    replace: "(hierarquias como <code>categorias.pai_id</code>), além das de outros capítulos do curso, que com",
  },
  // c16-e6: a dica dizia que dava para fazer parcial e a explicação dizia que não
  {
    find: "também falha pelo mesmo motivo: o predicado do índice não é implicado pelo da consulta. Quando a consulta é fixa, o índice tem que seguir a consulta, letra por letra. O índice completo guarda as 120 mil linhas para atender 1% delas; se a ferramenta permitir uma view,",
    replace: "também falha pelo mesmo motivo: o predicado do índice não é implicado pelo da consulta. Quando a consulta é fixa, o índice tem que seguir a consulta, letra por letra, inclusive no predicado: com <code>WHERE coalesce(canal, 'desconhecido') = 'desconhecido'</code> o parcial é aceito, e guarda só 1% das 120 mil linhas do completo. Se a ferramenta permitir uma view,",
  },
  {
    find: "é bem mais barato.</p>",
    replace: "é ainda mais simples.</p>",
  },
  // c16-e16: a resposta era true com ou sem os filtros
  {
    find: "tem alguma venda com <code>total</code> acima de 400?",
    replace: "tem alguma venda com <code>total</code> acima de 480?",
  },
  {
    find: "WHERE usuario_id = 42 AND total &gt; 400) AS tem;",
    replace: "WHERE usuario_id = 42 AND total &gt; 480) AS tem;",
  },
  // c17-x6: a conta 3 já era do Sul, e o UPDATE não trocava de partição
  {
    find: `SELECT tableoid::regclass, id, regiao FROM contas WHERE id = 3;
UPDATE contas SET regiao = 'sul', uf = 'RS' WHERE id = 3
`,
    replace: `SELECT tableoid::regclass, id, regiao FROM contas WHERE id = 4;
UPDATE contas SET regiao = 'sul', uf = 'RS' WHERE id = 4
`,
  },
  // c17-x14: nenhum evento tinha esses instantes, e o join voltava vazio
  {
    find: `timestamptz '2025-03-10 10:00:00-03'),
             (timestamptz '2025-07-01 00:00:48-03')`,
    replace: `timestamptz '2025-03-01 00:02:56-03'),
             (timestamptz '2025-07-01 00:05:12-03')`,
  },
  // c21-e19: um PREPARE que ignora o parâmetro tinha os mesmos tipos
  {
    find: `SELECT name, parameter_types::text, result_types::text
FROM pg_prepared_statements
WHERE prepare_time`,
    replace: `SELECT name, parameter_types::text, result_types::text,
       statement LIKE '%$1%' AS usa_o_parametro
FROM pg_prepared_statements
WHERE prepare_time`,
  },
  // c21-e23: com duas linhas, contar sem DISTINCT dava o mesmo 2
  {
    find: "atualize o produto 1 (<code>SET estoque = estoque</code>), crie um <code>SAVEPOINT</code>, atualize o produto 2 da mesma forma e então conte quantos <code>xmin</code> distintos existem entre as linhas 1 e 2 de <code>produtos</code>.",
    replace: "atualize os produtos 1 e 3 (<code>SET estoque = estoque</code>), crie um <code>SAVEPOINT</code>, atualize o produto 2 da mesma forma e então conte quantos <code>xmin</code> distintos existem entre as linhas 1, 2 e 3 de <code>produtos</code>.",
  },
  {
    find: `UPDATE produtos SET estoque = estoque WHERE id = 1;
SAVEPOINT s;`,
    replace: `UPDATE produtos SET estoque = estoque WHERE id IN (1, 3);
SAVEPOINT s;`,
  },
  {
    find: "AS xids FROM produtos WHERE id IN (1, 2);",
    replace: "AS xids FROM produtos WHERE id IN (1, 2, 3);",
  },
  // c22-q4: no 18 o anel passa de 1 MB, como a seção mostra
  {
    find: "um anel de poucas centenas de KB reaproveitado em círculo",
    replace: "um anel pequeno (pouco mais de 1 MB na seção acima) reaproveitado em círculo",
  },
  // c23-e17: uma função que não esvazia a memtable passava, porque o verificador já a esvaziava
  {
    find: "O verificador simula o crash apagando a memtable, chama sua função e compara a memtable.",
    replace: "O verificador simula o crash apagando a memtable, chama sua função duas vezes seguidas (repetir a recuperação não pode mudar nada) e compara a memtable.",
  },
  {
    find: `DELETE FROM memtable;
SELECT lsm_recuperar();
SELECT k, v, seq`,
    replace: `DELETE FROM memtable;
SELECT lsm_recuperar();
SELECT lsm_recuperar();
SELECT k, v, seq`,
  },
  // c24-2: no próprio exemplo o Sort tem startup de 25 mil sobre um filho de 3 mil
  {
    find: "Num nó que materializa, o startup é quase igual ao total do filho.",
    replace: "Num nó que materializa, o startup já inclui o custo total do filho: no <code>Hash</code> os dois são iguais; no <code>Sort</code> o startup é bem maior, porque soma o preço de ordenar.",
  },
  // c28: o quadro nunca falava de tabela particionada
  {
    find: "FK em tabela particionada e FK para tabela grande",
    replace: "FK entre tabelas grandes: a validação e os DELETEs",
  },
  // c28-6: faltava a última espera do CIC, a que prende o índice pronto
  {
    find: "faz uma segunda varredura para incluir as linhas escritas durante a primeira, e marca <code>indisvalid = true</code>.",
    replace: "faz uma segunda varredura para incluir as linhas escritas durante a primeira, espera as transações com snapshot anterior a ela (que poderiam não achar no índice uma linha que ainda enxergam) e marca <code>indisvalid = true</code>.",
  },
  // c30: o resumo dizia que se resolve sozinho, mas a consulta única volta vazia nessa corrida
  {
    find: "Retry concorrente espera no índice único e resolve sozinho.</li>",
    replace: "Retry concorrente espera no índice único; se a resposta vier vazia, repita só a busca.</li>",
  },
  // c33: dois índices únicos nas mesmas colunas são redundantes entre si
  {
    find: "Índices únicos nunca são redundantes: eles são constraints.",
    replace: "Um índice único só é redundante diante de outro índice único nas mesmas colunas, porque também garante a unicidade.",
  },
  // os esquemas dos outros capítulos têm tabelas com os mesmos nomes: filtrar por relname trazia as deles
  {
    find: "FROM pg_class WHERE relname IN ('cache_cep', 'rascunho', 'eventos')",
    replace: "FROM pg_class WHERE oid IN ('cache_cep'::regclass, 'rascunho'::regclass, 'eventos'::regclass)",
  },
  {
    find: "FROM pg_class WHERE relname IN ('eventos', 'eventos_gin_ops', 'eventos_gin_path');",
    replace: "FROM pg_class WHERE oid IN ('eventos'::regclass, 'eventos_gin_ops'::regclass, 'eventos_gin_path'::regclass);",
  },
  {
    find: "WHERE tablename = 'eventos' AND attname IN ('id', 'usuario_id', 'criado_em');",
    replace: "WHERE schemaname = 'c14' AND tablename = 'eventos' AND attname IN ('id', 'usuario_id', 'criado_em');",
  },
  {
    find: "FROM pg_class WHERE relname = 'eventos';",
    replace: "FROM pg_class WHERE oid = 'eventos'::regclass;",
  },
  {
    find: "FROM pg_class WHERE relname = 'leituras';",
    replace: "FROM pg_class WHERE oid = 'leituras'::regclass;",
    times: 2,
  },
  {
    find: "FROM pg_class WHERE relname IN ('vendas', 'mv_vendas_dia', 'mv_vendas_dia_pk');",
    replace: "FROM pg_class WHERE oid IN ('vendas'::regclass, 'mv_vendas_dia'::regclass, 'mv_vendas_dia_pk'::regclass);",
  },
  {
    find: "WHERE c.relname = 'documentos'",
    replace: "WHERE c.oid = 'documentos'::regclass",
  },
  {
    find: "FROM pg_class WHERE relname = 'documentos';",
    replace: "FROM pg_class WHERE oid = 'documentos'::regclass;",
  },
  // c27-6: EXECUTE com USING também aceita várias instruções, como o capítulo 26 já diz
  {
    find: "sem <code>RETURN QUERY</code> e sem parâmetros, o mesmo texto",
    replace: "sem <code>RETURN QUERY</code>, o mesmo texto",
  },
  // c10-7: a ordem não muda (a resposta da 11 também tem a palavra); o que cai é a nota
  {
    find: "Troque <code>'A'</code> por <code>'D'</code> e veja a ordem mudar.",
    replace: "Troque <code>'A'</code> por <code>'D'</code>: a nota dele cai de 0,6687 para 0,3040. Ele continua em primeiro, mas por pouco, porque também tem a palavra na resposta.",
  },
  // c11-e16: nenhum cliente do planilhão mudava de dados entre pedidos, e a regra invertida passava
  {
    find: "</code>). Colunas: <code>email</code>, <code>nome</code>, <code>cidade</code>, <code>uf</code>.</p></div>",
    replace: "</code>). Mostre também o pedido e o <code>sku</code> da linha que venceu. Colunas: <code>email</code>, <code>nome</code>, <code>cidade</code>, <code>uf</code>, <code>pedido_id</code>, <code>sku</code>.</p></div>",
  },
  {
    find: `cliente_cidade AS cidade, cliente_uf AS uf
FROM planilhao_sujo`,
    replace: `cliente_cidade AS cidade, cliente_uf AS uf,
       pedido_id, sku
FROM planilhao_sujo`,
  },
  // c12-e21: fechar a vigência de todos os produtos passava, porque só o 23 era conferido
  {
    find: "SELECT preco, lower(vigencia) AS inicio, upper(vigencia) AS fim FROM precos_hist WHERE produto_id = 23 ORDER BY lower(vigencia);",
    replace: "SELECT produto_id, preco, lower(vigencia) AS inicio, upper(vigencia) AS fim FROM precos_hist ORDER BY produto_id, lower(vigencia);",
  },
  // c13-2: a raiz e cinco níveis de resposta, contados como o exercício seguinte conta
  {
    find: "A thread do comentário 1 tem cinco níveis, e",
    replace: "A thread do comentário 1 tem cinco níveis de resposta, e",
  },
  // c19-lab6: ela ainda segura o AccessShareLock da tabela, como mostra o c19-lab4
  {
    find: "sem backend_xmin. Não segura nada.",
    replace: "sem backend_xmin. Não segura o horizonte, só o AccessShareLock da tabela.",
  },
  // c07-e3: nenhum Pix pendente passava do maior Pix pago, e esquecer o filtro de dentro dava no mesmo
  {
    find: "tanto na lista quanto no cálculo do maior Pix.</p>",
    replace: "tanto na lista quanto no cálculo do maior Pix. O código inicial desfaz a confirmação dos Pix acima de 13.000: mantenha essa linha e escreva a consulta depois dela.</p>",
  },
  {
    find: "<pre class=\"x-starter\" hidden></pre><template class=\"x-hints\"><div class=\"x-hint\">O maior Pix é uma",
    replace: `<pre class="x-starter" hidden>UPDATE pagamentos SET pago_em = NULL WHERE metodo = 'pix' AND valor &gt; 13000;

-- sua consulta:
</pre><template class="x-hints"><div class="x-hint">O maior Pix é uma`,
  },
  {
    find: `<pre class="x-solution" hidden>SELECT id, metodo, valor
FROM pagamentos
WHERE pago_em IS NOT NULL`,
    replace: `<pre class="x-solution" hidden>UPDATE pagamentos SET pago_em = NULL WHERE metodo = 'pix' AND valor &gt; 13000;

SELECT id, metodo, valor
FROM pagamentos
WHERE pago_em IS NOT NULL`,
  },
  // c12-e7: sem uma raiz que fosse folha, o INNER JOIN passava
  {
    find: "(raízes têm profundidade 0). Colunas: <code>nome</code> e <code>profundidade</code>.</p>",
    replace: "(raízes têm profundidade 0). O código inicial acrescenta uma raiz sem filhas: mantenha essa linha e escreva a consulta depois dela. Colunas: <code>nome</code> e <code>profundidade</code>.</p>",
  },
  {
    find: "<pre class=\"x-starter\" hidden></pre><template class=\"x-hints\"><div class=\"x-hint\">Folha: <code>rgt = lft + 1</code>",
    replace: `<pre class="x-starter" hidden>INSERT INTO cat_nested VALUES (16, 'Vale-presente', 31, 32);

-- sua consulta:
</pre><template class="x-hints"><div class="x-hint">Folha: <code>rgt = lft + 1</code>`,
  },
  {
    find: "hidden>SELECT n.nome, count(a.id) AS profundidade",
    replace: `hidden>INSERT INTO cat_nested VALUES (16, 'Vale-presente', 31, 32);

SELECT n.nome, count(a.id) AS profundidade`,
  },
  {
    find: "é necessário para as raízes que são folhas (não há nenhuma nesta árvore, mas a consulta precisa estar correta para qualquer árvore): sem ancestrais",
    replace: "é necessário para as raízes que são folhas, como o vale-presente: sem ancestrais",
  },
  // c12-e22: a tabela só tinha o funcionário 8, e esquecer o filtro passava
  {
    find: "(tempo de transação aberto). Colunas: <code>data_ref</code>",
    replace: "(tempo de transação aberto). O código inicial registra o salário de um segundo funcionário: mantenha essa linha e escreva a consulta depois dela. Colunas: <code>data_ref</code>",
  },
  {
    find: "<pre class=\"x-starter\" hidden></pre><template class=\"x-hints\"><div class=\"x-hint\">Gere as duas datas com",
    replace: `<pre class="x-starter" hidden>INSERT INTO salarios_bitemporal VALUES (9, 9000, '[2025-01-01,)', '[2025-01-05 10:00-03,)');

-- sua consulta:
</pre><template class="x-hints"><div class="x-hint">Gere as duas datas com`,
  },
  {
    find: `hidden>SELECT d.data_ref,
       (SELECT salario FROM salarios_bitemporal s`,
    replace: `hidden>INSERT INTO salarios_bitemporal VALUES (9, 9000, '[2025-01-01,)', '[2025-01-05 10:00-03,)');

SELECT d.data_ref,
       (SELECT salario FROM salarios_bitemporal s`,
  },
  // c12-e25: não havia tenant sem pedidos, e o INNER JOIN passava
  {
    find: "<p>Mostre, para cada tenant (inclusive um tenant sem pedidos, se houver), o nome, a quantidade de pedidos e o total faturado (0 quando não há pedidos).",
    replace: "<p>Mostre, para cada tenant (inclusive os que não têm pedidos), o nome, a quantidade de pedidos e o total faturado (0 quando não há pedidos). O código inicial cadastra uma loja que ainda não vendeu: mantenha essa linha e escreva a consulta depois dela.",
  },
  {
    find: "<pre class=\"x-starter\" hidden></pre><template class=\"x-hints\"><div class=\"x-hint\"><code>LEFT JOIN</code> de <code>tenants</code> para",
    replace: `<pre class="x-starter" hidden>INSERT INTO tenants VALUES (3, 'Loja Cais');

-- sua consulta:
</pre><template class="x-hints"><div class="x-hint"><code>LEFT JOIN</code> de <code>tenants</code> para`,
  },
  {
    find: "hidden>SELECT t.nome AS tenant, count(p.id) AS pedidos",
    replace: `hidden>INSERT INTO tenants VALUES (3, 'Loja Cais');

SELECT t.nome AS tenant, count(p.id) AS pedidos`,
  },
  // c13-e15: em junho nenhuma assinatura estava por começar, e só olhar o fim passava
  {
    find: "Assinaturas ativas em junho</span>",
    replace: "Assinaturas ativas em 30 de abril</span>",
  },
  {
    find: "as assinaturas ativas em <code>2025-06-15</code> (início",
    replace: "as assinaturas ativas em <code>2025-04-30</code> (início",
  },
  {
    find: "Ativa: <code>inicio &lt;= '2025-06-15' AND fim &gt; '2025-06-15'</code>",
    replace: "Ativa: <code>inicio &lt;= '2025-04-30' AND fim &gt; '2025-04-30'</code>",
  },
  {
    find: `FROM assinaturas
WHERE inicio &lt;= '2025-06-15' AND fim &gt; '2025-06-15';`,
    replace: `FROM assinaturas
WHERE inicio &lt;= '2025-04-30' AND fim &gt; '2025-04-30';`,
  },
  // c13-e18: não há pedido antes de 2025, e um trimestre sem o limite de baixo passava
  {
    find: "O primeiro trimestre inteiro</span>",
    replace: "Fevereiro inteiro</span>",
  },
  {
    find: "<p>Quantos pedidos foram feitos no primeiro trimestre de 2025 (janeiro a março, horário de Brasília)?",
    replace: "<p>Quantos pedidos foram feitos em fevereiro de 2025 (horário de Brasília)?",
  },
  {
    find: "FROM pedidos WHERE criado_em BETWEEN '2025-01-01' AND '2025-03-31';</pre>",
    replace: "FROM pedidos WHERE criado_em BETWEEN '2025-02-01' AND '2025-02-28';</pre>",
  },
  {
    find: "O código inicial perde o dia 31 de março, exceto a meia-noite.",
    replace: "O código inicial perde o dia 28 de fevereiro, exceto a meia-noite.",
  },
  {
    find: "FROM pedidos WHERE criado_em &gt;= '2025-01-01' AND criado_em &lt; '2025-04-01';</pre>",
    replace: "FROM pedidos WHERE criado_em &gt;= '2025-02-01' AND criado_em &lt; '2025-03-01';</pre>",
  },
  {
    find: "<code>criado_em &lt; '2025-01-01'::timestamptz + interval '3 months'</code>",
    replace: "<code>criado_em &lt; '2025-02-01'::timestamptz + interval '1 month'</code>",
  },
  {
    find: "<code>criado_em &lt;@ tstzrange('2025-01-01', '2025-04-01')</code>.</p></template>",
    replace: "<code>criado_em &lt;@ tstzrange('2025-02-01', '2025-03-01')</code>.</p></template>",
  },
  // c18-e13: a Ana sempre tinha saldo, e a transferência sem a guarda passava
  {
    find: "<div class=\"x-ex\" id=\"c18-e13\" data-check=\"result\" data-level=\"3\">",
    replace: "<div class=\"x-ex\" id=\"c18-e13\" data-check=\"script\" data-level=\"3\" data-ordered=\"1\">",
  },
  {
    find: "que transfira 150 da Ana (1) para a Carla (3): debita só se a Ana tiver saldo, credita só se o débito aconteceu, registra em <code>transferencias</code> só se o crédito aconteceu, e devolve <code>de</code>, <code>para</code>, <code>valor</code> da linha registrada.</p>",
    replace: "que cobre, para a Ana (1), 300 do Bruno (2) e 300 da Carla (3): cada um só é debitado se tiver saldo, a Ana recebe a soma do que foi debitado de fato, e <code>transferencias</code> ganha uma linha (<code>de</code>, <code>para</code>, <code>valor</code>) por débito feito. O verificador confere os saldos e as transferências.</p>",
  },
  {
    find: "<code>credito</code> (com <code>WHERE EXISTS (SELECT 1 FROM debito)</code>) e o <code>INSERT … SELECT … FROM credito RETURNING …</code>.",
    replace: "<code>debito</code> com <code>RETURNING id</code>, <code>credito</code> somando <code>300 * (SELECT count(*) FROM debito)</code>, e o <code>INSERT … SELECT … FROM debito</code>.",
  },
  {
    find: "Três CTEs encadeadas: <code>debito</code>, <code>debito</code> com",
    replace: "Três partes encadeadas: <code>debito</code> com",
  },
  {
    find: `WITH debito AS (
  UPDATE contas SET saldo = saldo - 150
  WHERE id = 1 AND saldo &gt;= 150
  RETURNING id
), credito AS (
  UPDATE contas SET saldo = saldo + 150
  WHERE id = 3 AND EXISTS (SELECT 1 FROM debito)
  RETURNING id
), registro AS (
  INSERT INTO transferencias (de, para, valor)
  SELECT 1, 3, 150 FROM credito
  RETURNING de, para, valor
)
SELECT de, para, valor FROM registro;</pre>`,
    replace: `WITH debito AS (
  UPDATE contas SET saldo = saldo - 300
  WHERE id IN (2, 3) AND saldo &gt;= 300
  RETURNING id
), credito AS (
  UPDATE contas SET saldo = saldo + 300 * (SELECT count(*) FROM debito)
  WHERE id = 1
)
INSERT INTO transferencias (de, para, valor)
SELECT id, 1, 300 FROM debito;</pre><pre class="x-verify" hidden>SELECT c.id, c.saldo, t.para, t.valor
FROM contas c LEFT JOIN transferencias t ON t.de = c.id
ORDER BY c.id, t.id;</pre>`,
  },
  // c26-e6: nenhum teste apagava um pedido que não estava pendente
  {
    find: "DELETE FROM v_carrinho WHERE pedido_id = 29;</pre><pre class=\"x-verify\" hidden>SELECT p.id, p.status,",
    replace: `DELETE FROM v_carrinho WHERE pedido_id = 29;</pre><pre class="x-verify" hidden>DO $$
BEGIN
  DELETE FROM v_carrinho WHERE pedido_id = 28;
  PERFORM set_config('c26.recusou', 'não', true);
EXCEPTION WHEN raise_exception THEN
  PERFORM set_config('c26.recusou', 'sim', true);
END $$;
SELECT current_setting('c26.recusou') AS recusou_o_28,
       p.id, p.status,`,
  },
  {
    find: "Depois apague pela view o carrinho do pedido 29 (que está pendente).</p>",
    replace: "Depois apague pela view o carrinho do pedido 29 (que está pendente). O verificador tenta apagar também o do 28, que não está.</p>",
  },
  // c29-e14: todas as sequências do capítulo já tinham sido usadas, e o filtro de last_value não fazia diferença
  {
    find: "Ignore sequências ainda não usadas (<code>last_value</code> nulo).</p>",
    replace: "Ignore sequências ainda não usadas (<code>last_value</code> nulo). O código inicial cria uma delas: mantenha essa linha e escreva a consulta depois dela.</p>",
  },
  {
    find: "<pre class=\"x-starter\" hidden></pre><template class=\"x-hints\"><div class=\"x-hint\"><code>format('SELECT setval(%L, %s, true);', schemaname",
    replace: `<pre class="x-starter" hidden>CREATE SEQUENCE c29.protocolos;

-- sua consulta:
</pre><template class="x-hints"><div class="x-hint"><code>format('SELECT setval(%L, %s, true);', schemaname`,
  },
  {
    find: "hidden>SELECT format('SELECT setval(%L, %s, true);', schemaname",
    replace: `hidden>CREATE SEQUENCE c29.protocolos;

SELECT format('SELECT setval(%L, %s, true);', schemaname`,
  },
  // c32-e13: a receita nunca empata, e row_number() passava; em pedidos, três dias empatam no 2º trimestre
  {
    find: "com a maior receita e mostre a participação dele na receita do trimestre, em percentual com 1 casa. Colunas: <code>trimestre</code>, <code>nome_dia</code>, <code>receita</code>, <code>pct</code>.</p>",
    replace: "com mais pedidos e mostre a participação dele nos pedidos do trimestre, em percentual com 1 casa. Se houver empate, mostre todos os empatados. Colunas: <code>trimestre</code>, <code>nome_dia</code>, <code>pedidos</code>, <code>pct</code>.</p>",
  },
  {
    find: "Agregue por trimestre e dia da semana; calcule <code>sum(receita) OVER (PARTITION BY trimestre)</code>",
    replace: "Agregue por trimestre e dia da semana com <code>count(DISTINCT pedido_id)</code> (a fato tem uma linha por item); calcule <code>sum(pedidos) OVER (PARTITION BY trimestre)</code>",
  },
  {
    find: `  SELECT d.trimestre, d.nome_dia, sum(f.receita) AS receita
  FROM fato_vendas f JOIN dim_data d ON d.data_key = f.data_key
  GROUP BY 1, 2
), r AS (
  SELECT trimestre, nome_dia, receita,
         round(100 * receita / sum(receita) OVER (PARTITION BY trimestre), 1) AS pct,
         rank() OVER (PARTITION BY trimestre ORDER BY receita DESC) AS pos
  FROM t
)
SELECT trimestre, nome_dia, receita, pct FROM r WHERE pos = 1;`,
    replace: `  SELECT d.trimestre, d.nome_dia, count(DISTINCT f.pedido_id) AS pedidos
  FROM fato_vendas f JOIN dim_data d ON d.data_key = f.data_key
  GROUP BY 1, 2
), r AS (
  SELECT trimestre, nome_dia, pedidos,
         round(100.0 * pedidos / sum(pedidos) OVER (PARTITION BY trimestre), 1) AS pct,
         rank() OVER (PARTITION BY trimestre ORDER BY pedidos DESC) AS pos
  FROM t
)
SELECT trimestre, nome_dia, pedidos, pct FROM r WHERE pos = 1;`,
  },
  {
    find: "Com <code>rank()</code>, empates trariam duas linhas; com <code>row_number()</code>, uma arbitrária.",
    replace: "No 2º trimestre, três dias empatam com 9 pedidos: <code>rank()</code> traz os três; <code>row_number()</code> traria um, arbitrário.",
  },
  // c32-e19: também sem empates de receita; em pedidos, quatro clientes empatam no Sul
  {
    find: "<p>Traduza esta consulta DuckDB para PostgreSQL. Colunas: <code>regiao</code>, <code>cliente_id</code>, <code>receita</code>.</p>",
    replace: "<p>Traduza esta consulta DuckDB para PostgreSQL. Colunas: <code>regiao</code>, <code>cliente_id</code>, <code>pedidos</code>.</p>",
  },
  {
    find: "<code>SELECT c.regiao, c.cliente_id, sum(f.receita) AS receita FROM fato_vendas f JOIN dim_cliente c USING (cliente_key) WHERE c.regiao IS NOT NULL GROUP BY ALL QUALIFY rank() OVER (PARTITION BY c.regiao ORDER BY sum(f.receita) DESC) = 1;</code>",
    replace: "<code>SELECT c.regiao, c.cliente_id, count(DISTINCT f.pedido_id) AS pedidos FROM fato_vendas f JOIN dim_cliente c USING (cliente_key) WHERE c.regiao IS NOT NULL GROUP BY ALL QUALIFY rank() OVER (PARTITION BY c.regiao ORDER BY count(DISTINCT f.pedido_id) DESC) = 1;</code>",
  },
  {
    find: `SELECT regiao, cliente_id, receita
FROM (
  SELECT c.regiao, c.cliente_id, sum(f.receita) AS receita,
         rank() OVER (PARTITION BY c.regiao ORDER BY sum(f.receita) DESC) AS pos`,
    replace: `SELECT regiao, cliente_id, pedidos
FROM (
  SELECT c.regiao, c.cliente_id, count(DISTINCT f.pedido_id) AS pedidos,
         rank() OVER (PARTITION BY c.regiao ORDER BY count(DISTINCT f.pedido_id) DESC) AS pos`,
  },
  {
    find: "um cliente que mudou de região apareceria em duas regiões com receitas parciais.",
    replace: "um cliente que mudou de região apareceria em duas regiões com contagens parciais. E <code>rank()</code> devolve todos os empatados: no Sul, são quatro clientes.",
  },
  // c32-e22: a primeira carga podia trazer o ano inteiro, porque só o estado final era conferido
  {
    find: "<pre class=\"x-verify\" hidden>SELECT ano_mes, categoria_raiz, receita FROM agg_categoria_mes ORDER BY ano_mes, categoria_raiz;</pre>",
    replace: `<pre class="x-verify" hidden>-- cmin é o número do comando que escreveu a linha: o maior é o da segunda carga
SELECT ano_mes, categoria_raiz, receita,
       cmin::text::int = max(cmin::text::int) OVER () AS escrita_na_segunda_carga
FROM agg_categoria_mes ORDER BY ano_mes, categoria_raiz;</pre>`,
  },
  {
    find: "de forma que, no fim, a tabela tenha todos os meses de 2025.</p>",
    replace: "de forma que, no fim, a tabela tenha todos os meses de 2025. O verificador olha também que linhas a segunda carga escreveu: outubro, novembro e dezembro.</p>",
  },
  // c08-4: nas linhas do exemplo as janelas de 7 linhas cobrem de 9 a 14 dias
  {
    find: "que podem cobrir 10 ou 12 dias de calendário.",
    replace: "que nas linhas acima cobrem de 9 a 14 dias de calendário.",
  },
  // c31-10: o valor do PRAGMA é DELETE; rollback journal é o nome do mecanismo
  {
    find: "No modo de journal padrão (<code>rollback</code>), o escritor",
    replace: "No modo padrão (<em>rollback journal</em>, o <code>DELETE</code> do <code>PRAGMA journal_mode</code>), o escritor",
  },
  // c25: o curso roda num app, não numa página
  {
    find: "A página mostra a mensagem, o <code>Detalhe</code>",
    replace: "O app mostra a mensagem, o <code>Detalhe</code>",
  },
  {
    find: "e o contador da página mostra <code>INSERT 0 2</code>",
    replace: "e o resultado mostra <code>INSERT 0 2</code>",
  },
  {
    find: "Como os exemplos da página terminam em <code>ROLLBACK</code>",
    replace: "Como os exemplos do guia terminam em <code>ROLLBACK</code>",
  },
  // c27: escapeIdentifier era usada sem ser importada
  {
    find: `import { Pool } from 'pg';
const pool = new Pool();

// VULNERÁVEL`,
    replace: `import { Pool, escapeIdentifier } from 'pg';
const pool = new Pool();

// VULNERÁVEL`,
  },
  // O que o enunciado proíbe e o resultado não mostra
  {
    find: '<div class="x-ex" id="c01-e3" data-check="result"',
    replace: '<div class="x-ex" id="c01-e3" data-check="result" data-forbid="@>|ANY"',
  },
  {
    find: '<div class="x-ex" id="c01-e12" data-check="result"',
    replace: '<div class="x-ex" id="c01-e12" data-check="result" data-forbid="DISTINCT|GROUP BY"',
  },
  {
    find: '<div class="x-ex" id="c04-e9" data-check="result"',
    replace: '<div class="x-ex" id="c04-e9" data-check="result" data-forbid="(SELECT"',
  },
  {
    find: '<div class="x-ex" id="c08-e1" data-check="result"',
    replace: '<div class="x-ex" id="c08-e1" data-check="result" data-forbid="(SELECT"',
  },
  {
    find: '<div class="x-ex" id="c08-e2" data-check="result"',
    replace: '<div class="x-ex" id="c08-e2" data-check="result" data-forbid="(SELECT"',
  },
  {
    find: '<div class="x-ex" id="c14-e6" data-check="result"',
    replace: '<div class="x-ex" id="c14-e6" data-check="result" data-forbid="LIKE"',
  },
  {
    find: '<div class="x-ex" id="c16-e10" data-check="result"',
    replace: '<div class="x-ex" id="c16-e10" data-check="result" data-forbid="OFFSET"',
  },
  {
    find: '<div class="x-ex" id="c21-e17" data-check="result"',
    replace: '<div class="x-ex" id="c21-e17" data-check="result" data-forbid="WHERE|CASE"',
  },
  {
    find: '<div class="x-ex" id="c33-e2" data-check="result"',
    replace: '<div class="x-ex" id="c33-e2" data-check="result" data-forbid="relnatts"',
  },
  {
    find: '<div class="x-ex" id="c33-e23" data-check="result"',
    replace: '<div class="x-ex" id="c33-e23" data-check="result" data-forbid="decodifica_tupla|tuple_data_split"',
  },
  // c22-e13: o congelamento de página inteira do PostgreSQL 16
  {
    find: 'o <code>VACUUM</code> comum só congela tuplas mais velhas que <code>vacuum_freeze_min_age</code> (50 milhões de transações).',
    replace: 'o <code>VACUUM</code> comum congela tuplas mais velhas que <code>vacuum_freeze_min_age</code> (50 milhões de transações). Desde o PostgreSQL 16 ele também congela a página inteira quando limpar tuplas mortas já gravou uma imagem completa dela no WAL, o que não aconteceu aqui.',
  },
  // c13-q2: ORDER BY random() também é uma amostra sem viés; o que a descarta é o custo
  {
    find: 'Qual amostragem dá a estimativa menos enviesada?',
    replace: 'Qual amostragem dá uma estimativa confiável sem precisar ordenar a tabela?',
  },
  {
    find: '<code>ORDER BY random()</code> daria uma amostra boa ao custo de ordenar 2 bilhões de linhas.',
    replace: '<code>ORDER BY random()</code> daria uma amostra tão boa quanto, mas teria de dar um número a cada uma das 2 bilhões de linhas e ordená-las.',
  },
  // c14-e7: o índice por data também passava, lendo os outros tipos
  {
    find: 'ler direto do índice, sem <code>Sort</code> e sem <code>Seq Scan</code>:',
    replace: 'ler direto do índice, sem <code>Sort</code>, sem <code>Seq Scan</code> e sem passar pelos eventos de outros tipos:',
  },
  // c14-e8: idem, com os outros usuários
  {
    find: '(ou <code>Index Scan Backward</code>) sem nenhum <code>Sort</code>:',
    replace: '(ou <code>Index Scan Backward</code>) sem nenhum <code>Sort</code> e sem passar pelos eventos de outros usuários:',
  },
  // c16-e21: idem, com os outros status
  {
    find: 'sem ordenar e sem ler a tabela inteira.',
    replace: 'sem ordenar e sem passar pelas vendas de outros status.',
  },
  // c16-e23: desligar os outros joins não é a resposta
  {
    find: 'Sem criar índices nem mudar a consulta, faça',
    replace: 'Sem criar índices, sem desligar tipos de join e sem mudar a consulta, faça',
  },
  // c06-e4: o enunciado pede 2025 e a solução não filtrava o ano
  {
    find: '       count(*) FILTER (WHERE cupom IS NULL)     AS sem_cupom\nFROM pedidos\nGROUP BY 1;',
    replace: '       count(*) FILTER (WHERE cupom IS NULL)     AS sem_cupom\nFROM pedidos\nWHERE criado_em &gt;= \'2025-01-01\' AND criado_em &lt; \'2026-01-01\'\nGROUP BY 1;',
  },
  // c07-e11: idem, na solução
  {
    find: '    WHERE p.cliente_id = c.id\n      AND extract(quarter FROM p.criado_em) = q',
    replace: '    WHERE p.cliente_id = c.id\n      AND p.criado_em &gt;= \'2025-01-01\' AND p.criado_em &lt; \'2026-01-01\'\n      AND extract(quarter FROM p.criado_em) = q',
  },
  // c07-e11: na dica
  {
    find: 'WHERE p.cliente_id = c.id AND extract(quarter FROM p.criado_em) = q))',
    replace: 'WHERE p.cliente_id = c.id AND extract(year FROM p.criado_em) = 2025 AND extract(quarter FROM p.criado_em) = q))',
  },
  // c07-e11: e na explicação
  {
    find: 'Ela funciona aqui porque todos os pedidos são de 2025; a versão com <code>NOT EXISTS</code> continua correta mesmo se existirem pedidos de outros anos, desde que você filtre o ano na subconsulta mais interna.',
    replace: 'Nas duas formas, o ano precisa ser filtrado: no <code>WHERE</code> da contagem ou na subconsulta mais interna do <code>NOT EXISTS</code>. Hoje todos os pedidos são de 2025, mas sem o filtro um pedido de 2024 completaria um trimestre que faltou.',
  },
  // c02-e17: a verificação agora insere linhas
  {
    find: 'A verificação confere os nomes e tipos, então tanto',
    replace: 'A verificação insere faixas válidas e inválidas, então tanto',
  },
  // c02-e23: idem
  {
    find: 'é aceito e <code>\'ana.ex.com\'</code> é recusado.',
    replace: 'é aceito e <code>\'ana.ex.com\'</code> é recusado, e tenta outros textos válidos e inválidos.',
  },
  // c06-e23: diz o que é a posição quando há empate
  {
    find: 'uma pessoa contratada com <strong>R$ 15.000</strong>, e quantas',
    replace: 'uma pessoa contratada com <strong>R$ 15.000</strong> (1 mais o número de pessoas que ganham mais que isso), e quantas',
  },
  // c33-e28: a solução não excluía índice parcial, ao contrário do que a explicação diz
  {
    find: '        WHERE i.indrelid = c.conrelid\n          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @&gt; c.conkey\n          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] &lt;@ c.conkey);</pre><template class="x-explain"><p>Para conferir',
    replace: '        WHERE i.indrelid = c.conrelid AND i.indpred IS NULL\n          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @&gt; c.conkey\n          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] &lt;@ c.conkey);</pre><template class="x-explain"><p>Para conferir',
  },
  // c28-e6: a verificação mudou
  {
    find: 'A verificação confere <code>atthasmissing</code>, <code>attmissingval</code> e o filenode.',
    replace: 'A verificação confere o tipo, o <code>NOT NULL</code>, o valor padrão, <code>atthasmissing</code>, <code>attmissingval</code> e o filenode.',
  },
  // c28-e7: idem
  {
    find: 'A verificação confere nome, definição e <code>convalidated</code>.',
    replace: 'A verificação confere o nome, os valores aceitos, <code>convalidated</code> e se a constraint foi criada sem validar.',
  },
  // c28-e10: idem
  {
    find: 'A verificação confere <code>attnotnull</code>, a ausência do CHECK e a contagem de nulos.',
    replace: 'A verificação confere cada passo da receita, <code>attnotnull</code>, a ausência do CHECK e quantas linhas ficaram com <code>0</code>.',
  },
  // c32-e14: 100% em todas as coortes parece erro
  {
    find: '<p>Não é preciso materializar a matriz inteira:',
    replace: '<p>Nos dados da loja todos os clientes voltaram, por isso todas as coortes dão 100,0; a correção também testa clientes que não voltaram. Não é preciso materializar a matriz inteira:',
  },
  // c07-6: a seta da tabela intermediária leva as linhas novas ao resultado; "vazia: fim" é o outro ramo do laço
  {
    find: 'middle">não vazia: vira a nova working table</text>',
    replace: 'middle">vira a nova working table; se vier vazia, fim</text>',
  },
  {
    find: 'y="150" text-anchor="end">vazia: fim</text>',
    replace: 'y="150" text-anchor="end">acrescenta as linhas novas</text>',
  },
  // c10-9: o INSERT que encosta está na terceira caixa
  {
    find: 'A primeira inserção da segunda caixa passa porque',
    replace: 'Na caixa “Encostar é permitido”, a primeira inserção passa porque',
  },
  // c13-4: a tabela de hash é a de `clientes c`, o lado preservado
  {
    find: 'o lado “de dentro” virou a tabela de hash);',
    replace: 'a tabela de hash guarda <code>clientes c</code>, as linhas que podem sair, e a subconsulta a percorre marcando quem indicou alguém; saem as que ficaram sem marca);',
  },
  // c13: resumo
  {
    find: '<code>EXISTS</code> para por na primeira linha,',
    replace: '<code>EXISTS</code> para na primeira linha,',
  },
  // c17-e14: 90 dias de 20 milhões por mês não dão 300 milhões
  {
    find: 'tem 300 milhões de linhas e cresce 20 milhões por mês.',
    replace: 'tem 300 milhões de linhas e recebe 100 milhões por mês.',
  },
  {
    find: 'em vez de um <code>DELETE</code> de dezenas de milhões de linhas.',
    replace: 'em vez de um <code>DELETE</code> de mais de 3 milhões de linhas por noite.',
  },
  // c18-e20: a função inteira num <code> só virava um parágrafo corrido
  {
    find: "<p><code>async function pagar(pedidoId) { const { rows } = await pool.query('SELECT total FROM pedidos WHERE id = $1', [pedidoId]); for (let i = 0; i &lt; 3; i++) { try { await client.query('BEGIN ISOLATION LEVEL SERIALIZABLE'); await gateway.cobrar(rows[0].total); await client.query('INSERT INTO pagamentos …'); await client.query('COMMIT'); return; } catch (e) { if (e.code !== '40001') throw e; } } }</code></p>",
    replace: `<pre>async function pagar(pedidoId) {
  const { rows } = await pool.query(
    'SELECT total FROM pedidos WHERE id = $1', [pedidoId]);
  for (let i = 0; i &lt; 3; i++) {
    try {
      await client.query('BEGIN ISOLATION LEVEL SERIALIZABLE');
      await gateway.cobrar(rows[0].total);
      await client.query('INSERT INTO pagamentos …');
      await client.query('COMMIT');
      return;
    } catch (e) {
      if (e.code !== '40001') throw e;
    }
  }
}</pre>`,
  },
  // c23-e9: 12% de densidade é de expurgo espalhado, não de uma faixa de datas inteira
  {
    find: 'depois de um expurgo que apagou pedidos de 2019 a 2023.',
    replace: 'depois de um expurgo que apagou quase todos os pedidos de 2019 a 2023 e manteve só os de clientes corporativos, espalhados pelo período inteiro.',
  },
  {
    find: 'Densidade de 12% indica que o expurgo foi espalhado (por exemplo, por status ou cliente), deixando folhas quase vazias que o PostgreSQL nunca funde.',
    replace: 'Aqui sobraram alguns pedidos em quase toda folha, então elas ficaram quase vazias, e o PostgreSQL nunca funde folhas assim: é o que os 12% mostram.',
  },
  // c25-x38: o CALL grava também a procedure
  {
    find: 'então o reajuste vai persistir na tabela <code>contas</code> do capítulo).',
    replace: 'então o reajuste e a procedure ficam gravados: para rodar de novo, troque <code>CREATE</code> por <code>CREATE OR REPLACE</code>, senão o erro é <code>42723</code>).',
  },
  // c26-x23: o banco guarda as views dos capítulos já abertos
  {
    find: '<p>Repare que <code>v_contatos_sp</code> depende de',
    replace: '<p>Views de outros capítulos que você já abriu também podem aparecer. Repare que <code>v_contatos_sp</code> depende de',
  },
  // c28-e19: o CHECK NOT VALID antes do backfill recusa qualquer UPDATE de uma fatura paga antiga
  {
    find: "<p><code>BEGIN; ALTER TABLE faturas ADD COLUMN pago_em timestamptz; UPDATE faturas SET pago_em = vence_em WHERE status = 'paga'; ALTER TABLE faturas ADD CONSTRAINT pago_ck CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL); CREATE INDEX ON faturas (pago_em); COMMIT;</code></p>",
    replace: `<pre>BEGIN;
ALTER TABLE faturas ADD COLUMN pago_em timestamptz;
UPDATE faturas SET pago_em = vence_em WHERE status = 'paga';
ALTER TABLE faturas ADD CONSTRAINT pago_ck
  CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL);
CREATE INDEX ON faturas (pago_em);
COMMIT;</pre>`,
  },
  {
    find: `ALTER TABLE faturas ADD COLUMN pago_em timestamptz;
ALTER TABLE faturas ADD CONSTRAINT pago_ck CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL) NOT VALID;

-- passo 2 (script, fora de transação longa): backfill em lotes`,
    replace: `ALTER TABLE faturas ADD COLUMN pago_em timestamptz;

-- passo 2: deploy do código que preenche pago_em em todo pagamento novo

-- passo 3 (script, fora de transação longa): backfill em lotes`,
  },
  {
    find: `-- migration 3 (transação curta, lock fraco)
ALTER TABLE faturas VALIDATE CONSTRAINT pago_ck;

-- migration 4 (sem transação)`,
    replace: `-- migration 4 (transação curta)
SET lock_timeout = '3s';
ALTER TABLE faturas ADD CONSTRAINT pago_ck CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL) NOT VALID;

-- migration 5 (outra transação, lock fraco)
ALTER TABLE faturas VALIDATE CONSTRAINT pago_ck;

-- migration 6 (sem transação)`,
  },
  {
    find: '<p>Repare num detalhe da migration 1: o CHECK <code>NOT VALID</code> entra <em>antes</em> do backfill. Como ele vale para linhas novas e alteradas, ele obriga o código (ou um trigger) a preencher <code>pago_em</code> em toda fatura que for paga a partir de agora, e o backfill só precisa tratar o passado. Se o código atual ainda não preenche <code>pago_em</code>, inverter a ordem (deploy do código primeiro) é necessário, senão os pagamentos começam a falhar com <code>23514</code>.',
    replace: '<p>A ordem é o ponto do exercício. O CHECK <code>NOT VALID</code> não olha as linhas antigas ao ser criado, mas vale para toda linha nova <em>ou alterada</em>. Se ele entrasse antes do backfill, qualquer <code>UPDATE</code> numa fatura paga antiga, mesmo numa coluna que não tem a ver com isso, falharia com <code>23514</code>, porque <code>pago_em</code> ainda é <code>NULL</code>. Se entrasse antes do deploy, os pagamentos novos falhariam do mesmo jeito. Com o código novo no ar, o backfill só precisa tratar o passado.',
  },
  // c29-1: a saída soma 170 bytes
  {
    find: '<p>Dezenas de bytes. Sem checkpoint no meio,',
    replace: '<p>Menos de 200 bytes no total, e o <code>HOT_UPDATE</code> sozinho tem menos de 100. Sem checkpoint no meio,',
  },
  // c33-1: trocar o LIMIT por count(*) dá erro de sintaxe
  {
    find: 'Troque <code>LIMIT 10</code> por <code>count(*)</code> para ver quantas tabelas de catálogo esta versão tem.',
    replace: 'Para ver quantas tabelas de catálogo esta versão tem, troque a lista do <code>SELECT</code> por <code>count(*)</code> e apague o <code>ORDER BY</code> e o <code>LIMIT</code>.',
  },
  // c33-e28: a correção cobra o índice parcial, o enunciado não dizia
  {
    find: '<p>Liste as FKs do schema <code>c33</code> sem índice que comece pelas colunas da FK.',
    replace: '<p>Liste as FKs do schema <code>c33</code> sem índice que comece pelas colunas da FK. Um índice parcial não conta, porque não cobre todas as linhas.',
  },
  // c22-3: relfilenode só é único dentro de um banco, e a cópia de correção repete os da loja
  {
    find: "WHERE relfilenode = pg_relation_filenode('contas') AND relforknumber = 0\nORDER BY relblocknumber",
    replace: "WHERE relfilenode = pg_relation_filenode('contas') AND relforknumber = 0\n  AND reldatabase = (SELECT oid FROM pg_database WHERE datname = current_database())\nORDER BY relblocknumber",
  },
  {
    find: "FROM pg_buffercache WHERE relfilenode = pg_relation_filenode('grande');",
    replace: "FROM pg_buffercache\nWHERE relfilenode = pg_relation_filenode('grande')\n  AND reldatabase = (SELECT oid FROM pg_database WHERE datname = current_database());",
  },
  {
    find: "WHERE relfilenode = pg_relation_filenode('contas') AND relforknumber = 0;</pre>",
    replace: "WHERE relfilenode = pg_relation_filenode('contas') AND relforknumber = 0\n  AND reldatabase = (SELECT oid FROM pg_database WHERE datname = current_database());</pre>",
  },
  {
    find: "WHERE c.relname IN ('contas', 'grande') AND c.relnamespace = 'c22'::regnamespace\nGROUP BY c.relname",
    replace: "WHERE c.relname IN ('contas', 'grande') AND c.relnamespace = 'c22'::regnamespace\n  AND b.reldatabase = (SELECT oid FROM pg_database WHERE datname = current_database())\nGROUP BY c.relname",
    times: 2,
  },
  // c14-e17: a correção passou a tentar cadastros repetidos
  {
    find: '<p>A verificação lê <code>pg_index</code>: <code>indexprs</code> guarda',
    replace: '<p>A verificação tenta cadastrar e-mails repetidos. No catálogo, o índice está em <code>pg_index</code>: <code>indexprs</code> guarda',
  },
  // c26-e10: a view v_precos do capítulo 21 também depende de produtos.preco
  {
    find: '(coluna <code>view</code>, como texto) que dependem da coluna <code>produtos.preco</code>.</p>',
    replace: '(coluna <code>view</code>, como texto, sem o schema) que dependem da coluna <code>produtos.preco</code>. Conte só as views do schema deste capítulo, <code>c26</code>: outros capítulos têm as suas.</p>',
  },
  {
    find: "<code>pg_attribute WHERE attrelid = 'produtos'::regclass AND attname = 'preco'</code>.</div>",
    replace: "<code>pg_attribute WHERE attrelid = 'produtos'::regclass AND attname = 'preco'</code>. O schema da view está em <code>pg_class.relnamespace</code>.</div>",
  },
  {
    find: "SELECT DISTINCT r.ev_class::regclass::text AS view\nFROM pg_depend d\nJOIN pg_rewrite r ON r.oid = d.objid\nJOIN pg_attribute a ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid\nWHERE d.classid = 'pg_rewrite'::regclass\n  AND d.refobjid = 'produtos'::regclass\n  AND a.attname = 'preco'\n",
    replace: "SELECT DISTINCT v.relname::text AS view\nFROM pg_depend d\nJOIN pg_rewrite r ON r.oid = d.objid\nJOIN pg_class v ON v.oid = r.ev_class\nJOIN pg_attribute a ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid\nWHERE d.classid = 'pg_rewrite'::regclass\n  AND d.refobjid = 'produtos'::regclass\n  AND a.attname = 'preco'\n  AND v.relnamespace = 'c26'::regnamespace\n",
  },
  // c32-e17: o enunciado falava da "consulta abaixo" e não a mostrava
  {
    find: 'usar um <code>Bitmap Index Scan</code> nele, em vez de um Seq Scan.</p>',
    replace: 'usar um <code>Bitmap Index Scan</code> nele, em vez de um Seq Scan.</p>\n<p><code>SELECT count(*) FROM eventos WHERE sessao_id BETWEEN 1000 AND 1200</code></p>',
  },
  // c05-4: WITH RECURSIVE está no capítulo 7
  {
    find: 'você precisa de recursão (<code>WITH RECURSIVE</code>, capítulo 8).',
    replace: 'você precisa de recursão (<code>WITH RECURSIVE</code>, capítulo 7).',
  },
  // c02-e27: o DETAIL do erro lista também a view do capítulo 21, que o aluno não criou
  {
    find: 'de modo que o PostgreSQL recuse por causa da view.</p>',
    replace: 'de modo que o PostgreSQL recuse por causa da view.</p>\n<p>O detalhe do erro cita também <code>c21.v_precos</code>, uma view que o capítulo 21 do curso criou no mesmo banco. A sua precisa aparecer na lista.</p>',
  },
  // c24-e3: plano() não traz custos, e só a dica dizia
  {
    find: '(coluna booleana <code>usaria_jit</code>), supondo LLVM disponível.</p>',
    replace: '(coluna booleana <code>usaria_jit</code>), supondo LLVM disponível.</p>\n<p>A função <code>plano()</code> deste capítulo usa <code>COSTS OFF</code>, então não traz o custo. Rode o <code>EXPLAIN</code> da consulta, leia o custo total do nó raiz e escreva esse número na resposta. Se já conhece PL/pgSQL (capítulo 26), pode criar uma função que o leia.</p>',
  },
  // c13-e29: a reserva cancelada continuava bloqueando o quarto
  {
    find: "  periodo    tstzrange NOT NULL,              -- copiado da reserva, para a exclusão abaixo\n  PRIMARY KEY (reserva_id, quarto),\n  EXCLUDE USING gist (quarto WITH =, periodo WITH &amp;&amp;)   -- o mesmo quarto não pode ter duas reservas sobrepostas\n);",
    replace: "  periodo    tstzrange NOT NULL,              -- copiado da reserva, para a exclusão abaixo\n  ativa      boolean NOT NULL DEFAULT true,   -- vira false quando a reserva é cancelada\n  PRIMARY KEY (reserva_id, quarto),\n  EXCLUDE USING gist (quarto WITH =, periodo WITH &amp;&amp;) WHERE (ativa)   -- o mesmo quarto não pode ter duas reservas ativas sobrepostas\n);",
  },
  {
    find: 'o truque do capítulo de normalização).</p>',
    replace: 'o truque do capítulo de normalização).</p>\n<p>O cancelamento também precisa chegar a <code>reserva_quartos</code>, porque a constraint não enxerga <code>reservas.cancelada_em</code>. Ao cancelar, a aplicação (ou o mesmo trigger) põe <code>ativa = false</code> nos quartos da reserva, e o <code>WHERE (ativa)</code> os tira da exclusão. Sem isso, uma reserva cancelada continuaria impedindo outra no mesmo quarto e período.</p>',
  },
  // c14-x5: eventos_pkey existe em vários schemas
  {
    find: "WHERE relname IN ('ix_tipo', 'ix_tipo_nodedup', 'eventos_pkey')\nORDER BY relname;",
    replace: "WHERE oid IN ('ix_tipo'::regclass, 'ix_tipo_nodedup'::regclass, 'eventos_pkey'::regclass)\nORDER BY relname;",
  },
  // c15: 2.07 é arredondado, e 2.07 × 2000 não dá 4134
  {
    find: 'total de linhas do interno = rows × loops = 2.07 × 2000 ≈ 4134',
    replace: 'linhas do interno = rows × loops = 2.07 × 2000 ≈ 4140 (o exato é 4134)',
  },
  {
    find: 'devolvendo em média 2.07 linhas por vez: 4134 no total.',
    replace: 'devolvendo em média 2.07 linhas por vez, 4134 no total (o plano arredonda a média, por isso 2.07 × 2000 dá 4140).',
  },
  {
    find: 'somando todos os loops (coluna <code>total</code>), como inteiros.</p>',
    replace: 'somando todos os loops (coluna <code>total</code>), como inteiros. O total é o exato: <code>rows × loops</code> dá só um valor aproximado, porque o plano arredonda <code>rows</code>.</p>',
  },
  // c21-e18: o "sem ordenar e sem filtrar" é da consulta dada, não da resposta
  {
    find: '<p>Sem ordenar e sem filtrar, use <code>ctid</code> para descobrir qual o maior <code>LIMIT</code> com que <code>SELECT id, 100 / estoque FROM produtos LIMIT n</code> roda sem erro: devolva',
    replace: '<p>A consulta <code>SELECT id, 100 / estoque FROM produtos LIMIT n</code> não ordena nem filtra: ela lê as linhas na ordem física e para com erro no primeiro produto de estoque zero. Para descobrir o maior <code>LIMIT</code> com que ela roda sem erro, escreva outra consulta, que pode filtrar e ordenar, usando <code>ctid</code>: devolva',
  },
  // ---- textos que confundiam: c08-e24, c13-e4, c18, c20-e12 ----
  {
    find: 'calcula uma média móvel sobre todas as leituras de meia hora, em ordem de tempo e sensor.',
    replace: 'calcula uma média móvel sobre as leituras de um intervalo de meia hora, em ordem de tempo e sensor.',
  },
  {
    find: '<p><code>tableoid</code> é uma coluna de sistema que diz de qual tabela física veio cada linha: num particionamento, mostra a partição.',
    replace: '<p>Para conferir a carga, a correção roda <code>SELECT tableoid::regclass, count(*), sum(valor) FROM vendas_todas GROUP BY 1</code>. <code>tableoid</code> é uma coluna de sistema que diz de qual tabela física veio cada linha: num particionamento, mostra a partição.',
  },
  {
    find: 'Rode <code>SELECT * FROM contas</code> num exemplo vazio para confirmar',
    replace: 'Rode <code>SELECT * FROM c18.contas</code> no Editor de consultas para confirmar',
  },
  {
    find: '<code>FOR UPDATE</code> travaria as tabelas inteiras para um relatório.',
    replace: '<code>FOR UPDATE</code> não serve: o PostgreSQL o recusa numa consulta com <code>sum</code>, e, sem a agregação, ele travaria todas as linhas lidas até o fim do relatório.',
  },
  {
    find: 'o painel do passo 4 mostra três linhas para a sessão C? Duas? Quais modos e <code>granted</code> aparecem para A, B e C nesse momento, e qual o valor de <code>bloqueado_por</code> de cada uma?',
    replace: 'quantas linhas o painel do passo 4 mostra? Quais modos e <code>granted</code> aparecem para A, B e C nesse momento, e qual o valor de <code>bloqueado_por</code> de cada uma?',
  },
  // ---- "starter" é o nome interno do código inicial: c09-e2, c13-e28 e a dica do cast ----
  { find: 'O starter ', replace: 'O código inicial ', times: 3 },
  // ---- c21-e26: a solução trazia só o sexto comando ----
  {
    find: '<pre class="x-solution" hidden>SELECT nome FROM produtos WHERE estoque IS NULL AND 1000 / estoque &gt; 1;</pre>',
    replace: `<pre class="x-solution" hidden>-- Rode um de cada vez: um script para no primeiro erro.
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
  },
  // ---- Itens baixos da varredura de 23 de dezembro de 2026 ----
  // capítulos sem parágrafo de abertura: o original só marcava que faltava um
  {
    find: `"title":"JOINs a fundo","lede":true`,
    replace: `"title":"JOINs a fundo","lede":"Todo join é um produto de linhas com um filtro. Este capítulo parte dessa definição para explicar os outer joins, a explosão de linhas, os semi-joins, o LATERAL e o algoritmo que o PostgreSQL escolhe para executar cada um."`,
  },
  {
    find: `"title":"Agregação","lede":true`,
    replace: `"title":"Agregação","lede":"Agregar é resumir um grupo de linhas num valor. Aqui entram o efeito do NULL e do conjunto vazio, os pivôs com FILTER, os subtotais com ROLLUP e CUBE, os percentis e a contagem dupla que aparece depois de um join."`,
  },
  {
    find: `"title":"Subqueries e CTEs","lede":true`,
    replace: `"title":"Subqueries e CTEs","lede":"Uma consulta pode usar o resultado de outra. Este capítulo compara subconsultas, EXISTS, tabelas derivadas e CTEs, mostra quando uma CTE é materializada e usa a recursão para percorrer árvores e grafos."`,
  },
  {
    find: `"title":"Operações de conjunto","lede":true`,
    replace: `"title":"Operações de conjunto","lede":"UNION, INTERSECT e EXCEPT combinam resultados inteiros. Este capítulo mostra quanto custa tirar duplicatas, como cada operação trata o NULL e como comparar duas versões de uma tabela."`,
  },
  {
    find: `"title":"SQL moderno: JSONB, arrays, busca textual e ranges","lede":true`,
    replace: `"title":"SQL moderno: JSONB, arrays, busca textual e ranges","lede":"O PostgreSQL também guarda documentos, listas, textos e intervalos. Este capítulo mostra como consultar e indexar cada um, e quando uma coluna comum ainda é a melhor escolha."`,
  },
  {
    find: `"title":"ACID e níveis de isolamento","lede":true`,
    replace: `"title":"ACID e níveis de isolamento","lede":"Uma transação dá quatro garantias, e o isolamento é a que mais surpreende. Este capítulo mostra o mecanismo por trás de cada uma e as anomalias que cada nível de isolamento deixa passar, com laboratórios de sessões simultâneas."`,
  },
  {
    find: `"title":"MVCC","lede":true`,
    replace: `"title":"MVCC","lede":"Um UPDATE não altera a linha: escreve outra versão dela. Este capítulo mostra como cada transação escolhe a versão que enxerga, o que o VACUUM limpa e o que o impede de limpar."`,
  },
  {
    find: `"title":"Locks","lede":true`,
    replace: `"title":"Locks","lede":"O MVCC separa quem lê de quem escreve, mas duas escritas na mesma linha ainda precisam esperar uma pela outra. Este capítulo mostra os modos de lock, as filas de jobs com SKIP LOCKED, os deadlocks e por que um ALTER TABLE pode parar uma aplicação."`,
  },
  {
    find: `"title":"O caminho de uma query","lede":true`,
    replace: `"title":"O caminho de uma query","lede":"Entre o texto que a aplicação manda e as linhas que voltam há um parser, um analyzer, um rewriter, um planner e um executor. Este capítulo segue uma consulta por essas etapas e mostra em qual delas cada erro acontece."`,
  },
  {
    find: `"title":"Storage: páginas, heap, TOAST e WAL","lede":true`,
    replace: `"title":"Storage: páginas, heap, TOAST e WAL","lede":"Uma tabela é um arquivo dividido em páginas de 8 KB. Este capítulo abre essas páginas byte a byte, mostra para onde vão os valores grandes e explica como o WAL protege os dados de uma queda."`,
  },
  {
    find: `"title":"Estruturas de dados: B+tree, LSM e colunar","lede":true`,
    replace: `"title":"Estruturas de dados: B+tree, LSM e colunar","lede":"A estrutura em que os dados ficam guardados decide quantas páginas cada operação lê e escreve. Este capítulo compara a B+tree, o hash, a LSM-tree e o formato colunar, com medidas feitas no banco."`,
  },
  {
    find: `"title":"Migrations sem downtime","lede":true`,
    replace: `"title":"Migrations sem downtime","lede":"A maioria das migrations que derrubam produção funciona: o problema é o lock que elas seguram ou esperam. Este capítulo mostra como descobrir o lock e o custo de cada mudança, e como dividi-la em passos que não param a aplicação."`,
  },
  // c06-x2: soma_ou_zero vale 0, não NULL
  {
    find: 'devolve uma linha com <code>n = 0</code> e <code>NULL</code> no resto.',
    replace: 'devolve uma linha com <code>n = 0</code>, <code>NULL</code> em <code>soma</code>, <code>media</code> e <code>maior</code>, e 0 em <code>soma_ou_zero</code>.',
  },
  // exercícios que mandam rodar uma consulta: ela já vem no editor
  {
    find: `AND i.quantidade &gt; 1 ORDER BY pr.nome;</code></p></div><pre class="x-starter" hidden></pre>`,
    replace: `AND i.quantidade &gt; 1 ORDER BY pr.nome;</code></p></div><pre class="x-starter" hidden>SELECT pr.nome, i.quantidade
FROM itens_pedido i
JOIN produtos pr ON pr.id = i.produto_id
WHERE pr.preco &gt; 1000 AND i.quantidade &gt; 1
ORDER BY pr.nome;</pre>`,
  },
  {
    find: `rank() OVER (ORDER BY criado_em) FROM pedidos ORDER BY cliente_id, criado_em;</code></p></div><pre class="x-starter" hidden></pre>`,
    replace: `rank() OVER (ORDER BY criado_em) FROM pedidos ORDER BY cliente_id, criado_em;</code></p></div><pre class="x-starter" hidden>SELECT cliente_id, id,
       row_number() OVER (PARTITION BY cliente_id ORDER BY criado_em),
       count(*)     OVER (PARTITION BY cliente_id),
       rank()       OVER (ORDER BY criado_em)
FROM pedidos
ORDER BY cliente_id, criado_em;</pre>`,
  },
  {
    find: `antes do <code>WindowAgg</code>? Depois confira com <code>EXPLAIN</code>.</p></div><pre class="x-starter" hidden></pre>`,
    replace: `antes do <code>WindowAgg</code>? Depois confira com <code>EXPLAIN</code>.</p></div><pre class="x-starter" hidden>CREATE VIEW v_ranking_cliente AS
SELECT id, cliente_id, valor, vendido_em,
       row_number() OVER (PARTITION BY cliente_id ORDER BY vendido_em DESC, id DESC) AS recencia
FROM vendas;

SELECT * FROM v_ranking_cliente WHERE recencia = 1 AND valor &gt; 400;</pre>`,
  },
  {
    find: `      <li><code>WITH a AS NOT MATERIALIZED (SELECT id, clock_timestamp() AS t FROM pedidos) SELECT * FROM a WHERE id = 1;</code></li>
    </ol></div><pre class="x-starter" hidden></pre>`,
    replace: `      <li><code>WITH a AS NOT MATERIALIZED (SELECT id, clock_timestamp() AS t FROM pedidos) SELECT * FROM a WHERE id = 1;</code></li>
    </ol></div><pre class="x-starter" hidden>WITH a AS (SELECT * FROM pedidos WHERE status = 'pago')
SELECT count(*) FROM a;

WITH a AS (SELECT * FROM pedidos)
SELECT * FROM a x JOIN a y ON y.id = x.id + 1;

WITH a AS (SELECT id, clock_timestamp() AS t FROM pedidos)
SELECT * FROM a WHERE id = 1;

WITH a AS NOT MATERIALIZED (
  SELECT id, clock_timestamp() AS t FROM pedidos
)
SELECT * FROM a WHERE id = 1;</pre>`,
  },
  // c07-e16: a solução trazia duas das quatro consultas, em linhas largas
  {
    find: `EXPLAIN (COSTS OFF) WITH a AS (SELECT id, clock_timestamp() AS t FROM pedidos) SELECT * FROM a WHERE id = 1;
EXPLAIN (COSTS OFF) WITH a AS NOT MATERIALIZED (SELECT id, clock_timestamp() AS t FROM pedidos) SELECT * FROM a WHERE id = 1;`,
    replace: `EXPLAIN (COSTS OFF)
WITH a AS (SELECT * FROM pedidos WHERE status = 'pago')
SELECT count(*) FROM a;

EXPLAIN (COSTS OFF)
WITH a AS (SELECT * FROM pedidos)
SELECT * FROM a x JOIN a y ON y.id = x.id + 1;

EXPLAIN (COSTS OFF)
WITH a AS (SELECT id, clock_timestamp() AS t FROM pedidos)
SELECT * FROM a WHERE id = 1;

EXPLAIN (COSTS OFF)
WITH a AS NOT MATERIALIZED (
  SELECT id, clock_timestamp() AS t FROM pedidos
)
SELECT * FROM a WHERE id = 1;`,
  },
  // c07-e29: o separador tem de existir no teclado
  {
    find: `(as cidades separadas por <code>' → '</code>,`,
    replace: `(as cidades separadas por <code>' -&gt; '</code>,`,
  },
  {
    find: `SELECT km, array_to_string(rota, ' → ') AS rota
FROM caminhos
WHERE destino = 'Recife'
ORDER BY km, rota`,
    replace: `SELECT km, array_to_string(rota, ' -&gt; ') AS rota
FROM caminhos
WHERE destino = 'Recife'
ORDER BY km, rota`,
  },
  // c09-1: o texto falava do setup sem dizer o que é nem onde se vê
  {
    find: '<p>Com tabelas grandes o custo fica visível. O <code>setup</code> deste capítulo criou',
    replace: '<p>Com tabelas grandes o custo fica visível. O setup deste capítulo é o script que prepara as tabelas dele, e o painel da direita o mostra. Ele criou',
  },
  // c25-lab1: o trigger que o laboratório roda não aparecia em lugar nenhum
  {
    find: `em <code>READ COMMITTED</code>. O laboratório mostra os dois:</p>
`,
    replace: `em <code>READ COMMITTED</code>. O laboratório mostra os dois, com este trigger, que reconta:</p>

<figure class="x-static"><figcaption>O trigger do laboratório</figcaption><pre><code data-lang="sql">CREATE FUNCTION tg_reconta() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE posts
  SET n_comentarios = (SELECT count(*) FROM comentarios WHERE post_id = NEW.post_id)
  WHERE id = NEW.post_id;
  RETURN NULL;
END $$;

CREATE TRIGGER reconta AFTER INSERT ON comentarios
FOR EACH ROW EXECUTE FUNCTION tg_reconta();</code></pre></figure>
`,
  },
  // c30: o laboratório e a alternativa usavam "chave"; a tabela do capítulo tem chave_idempotencia
  {
    find: 'INSERT INTO cobrancas (chave, valor)',
    replace: 'INSERT INTO cobrancas (chave_idempotencia, valor)',
    times: 2,
  },
  {
    find: 'ON CONFLICT (chave) DO NOTHING',
    replace: 'ON CONFLICT (chave_idempotencia) DO NOTHING',
    times: 2,
  },
  {
    find: `WHERE chave = 'req-123'`,
    replace: `WHERE chave_idempotencia = 'req-123'`,
  },
  {
    find: `{"name":"chave","dataTypeID":25}`,
    replace: `{"name":"chave_idempotencia","dataTypeID":25}`,
    times: 7,
  },
  {
    find: 'ON CONFLICT (chave) DO UPDATE SET chave = EXCLUDED.chave RETURNING *',
    replace: 'ON CONFLICT (chave_idempotencia) DO UPDATE SET chave_idempotencia = EXCLUDED.chave_idempotencia RETURNING *',
  },
  // c31-e17: a resposta certa dependia do fuso da sessão
  {
    find: 'Considere só pagamentos com <code>pago_em</code> preenchido.</p>',
    replace: 'Considere só pagamentos com <code>pago_em</code> preenchido. As meias-noites são as de Brasília, qualquer que seja o <code>TimeZone</code> da sessão.</p>',
  },
  {
    find: 'Subtraia as <em>datas</em> (no fuso da sessão), não os timestamps.',
    replace: 'Subtraia as <em>datas</em> no horário de Brasília (<code>AT TIME ZONE</code>), não os timestamps.',
  },
  {
    find: `SELECT pg.pago_em::date - p.criado_em::date AS dias, count(*) AS pagamentos
FROM pedidos p
JOIN pagamentos pg ON pg.pedido_id = p.id
WHERE pg.pago_em IS NOT NULL
GROUP BY 1;`,
    replace: `SELECT (pg.pago_em AT TIME ZONE 'America/Sao_Paulo')::date
       - (p.criado_em AT TIME ZONE 'America/Sao_Paulo')::date AS dias,
       count(*) AS pagamentos
FROM pedidos p
JOIN pagamentos pg ON pg.pedido_id = p.id
WHERE pg.pago_em IS NOT NULL
GROUP BY 1;`,
  },
  {
    find: `A conversão <code>::date</code> usa o fuso da sessão; se o servidor estivesse em UTC, as fronteiras seriam outras. Para fixar o fuso, use <code>(pago_em AT TIME ZONE 'America/Sao_Paulo')::date</code>.`,
    replace: 'Um <code>::date</code> direto usaria o fuso da sessão, e numa conexão em UTC as fronteiras seriam outras. Por isso a solução passa cada instante para o horário de Brasília com <code>AT TIME ZONE</code> antes de tirar a data.',
  },
  // c32-x1: na primeira vez as páginas vêm como read
  {
    find: 'Repare em <code>Buffers: shared hit=…</code>: o número de páginas lidas é o número de páginas da tabela.',
    replace: 'Repare em <code>Buffers: shared hit=… read=…</code>: <code>hit</code> conta as páginas que já estavam no cache, e <code>read</code>, as que não estavam. A soma dos dois é o número de páginas da tabela.',
  },
  // c33-e30: a solução já exigia que o índice que cobre não fosse parcial, e o enunciado não dizia
  {
    find: 'são um prefixo (ou o todo) das colunas de outro índice <code>coberto_por</code> da mesma tabela.',
    replace: 'são um prefixo (ou o todo) das colunas de outro índice <code>coberto_por</code> da mesma tabela, também sem predicado.',
  },
];

// Diagramas que o original escreve em texto e o app desenha (`SQLFigures`, no SQLUI): a figura
// leva o id do desenho, e a legenda diz em palavras o que se vê, para a busca e o VoiceOver.
export const drawings = [
  // c21-2: a troca de mensagens de uma consulta com parâmetro
  {
    find: `<figure class="x-static"><figcaption>protocolo</figcaption><pre><code data-lang="protocolo">Cliente → Parse     name="" query="SELECT nome FROM produtos WHERE id = $1" paramtypes=[int4]
Cliente → Bind      portal="" statement="" params=[ 3 ]  (formato texto ou binário)
Cliente → Describe  portal=""
Cliente → Execute   portal="" max_rows=0      (0 = todas; &gt;0 = busca em lotes, como um cursor)
Cliente → Sync
Servidor ← ParseComplete, BindComplete, RowDescription, DataRow, CommandComplete, ReadyForQuery('I')</code></pre></figure>`,
    replace: `<figure class="x-drawing" data-drawing="extended-protocol" data-title="Uma consulta no protocolo estendido"><figcaption>O cliente manda cinco mensagens, e as respostas vêm na mesma ordem, cada uma na cor da mensagem a que responde: <code>ParseComplete</code>, <code>BindComplete</code>, <code>RowDescription</code>, <code>DataRow</code>, <code>CommandComplete</code> e <code>ReadyForQuery</code>. O <code>Parse</code> declara o <code>$1</code> como <code>int4</code>; o statement e o portal são anônimos, com o nome <code>""</code>. Um <code>max_rows</code> acima de 0 busca em lotes, como um cursor.</figcaption></figure>`,
  },
];

// O que cada capítulo ganhou depois: teoria nova, figuras e correções, num arquivo por capítulo
// (`chapters/c14.mjs`, que exporta `edits`, na mesma forma das listas daqui). Vêm por último, na ordem
// dos capítulos, e veem o texto já corrigido.
const folder = new URL('./chapters/', import.meta.url);
const chapters = await Promise.all(
  readdirSync(folder).filter((name) => /^c\d\d\.mjs$/.test(name)).sort()
    .map(async (name) => ({ name, edits: (await import(new URL(name, folder))).edits })),
);

export function adapt(html) {
  const lists = [{ name: 'native.mjs', edits: [...adaptations, ...corrections, ...drawings] }, ...chapters];
  for (const { name, edits } of lists) {
    for (const { find, replace, times = 1 } of edits) {
      const found = html.split(find).length - 1;
      if (found !== times) throw new Error(`${name}: esperava ${times} ocorrência(s), achei ${found}: ${find.slice(0, 90)}`);
      html = html.replaceAll(find, () => replace);
    }
  }
  return curlQuotes(html, ['c28', 'c29', 'c30']);
}

// Só estes três capítulos vieram com aspas retas no texto. Nos outros, as retas que sobram são de nomes do SQL
// (column "id"), e ficam. Aqui a abertura e o fechamento se alternam dentro de cada bloco, fora de <code> e <pre>.
export function curlQuotes(html, chapters) {
  for (const id of chapters) {
    const start = html.indexOf(`<template id="tpl-${id}">`);
    const next = html.indexOf('<template id="tpl-c', start + 1);
    const end = next < 0 ? html.length : next;
    html = html.slice(0, start) + curl(html.slice(start, end), id) + html.slice(end);
  }
  return html;
}

export function curl(html, where) {
  let open = false, code = 0;
  return html.replace(/<[^>]+>|[^<]+/g, (piece) => {
    if (!piece.startsWith('<')) return code ? piece : piece.replace(/"|&quot;/g, () => ((open = !open) ? '“' : '”'));
    const [, slash, tag] = /^<(\/?)([a-z0-9]*)/i.exec(piece);
    if (tag === 'code' || tag === 'pre') code += slash ? -1 : 1;
    else if (open && !['strong', 'em', 'a', 'span'].includes(tag)) throw new Error(`${where}: aspas sem par antes de ${piece}`);
    return piece;
  });
}
