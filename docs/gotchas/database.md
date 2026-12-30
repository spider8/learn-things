# Gotchas do curso de banco de dados

O que custou tempo no curso "Banco de dados" (banco relacional do zero) e a regra que evita
repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## JavaScriptCore e Node

- **Uma `class` do topo de um script não é propriedade do objeto global, mas é uma variável do
  escopo global.** No Node, `ctx.Disk` dava `undefined` em `tools/database/conform.mjs`; a saída
  foi avaliar `var __api = { Database, Disk, ... }` e ler `ctx.__api`. A mesma regra é o que
  faz o Banco de bolso trocar as peças: um script posterior atribui `Page = __user[i].Page`, e
  `insertRow`, declarada antes, passa a usar a `Page` do aluno.
- **`spawnSync` estoura com saída grande.** A conferência com o `sqlite3` de 20 mil linhas deu
  `ENOBUFS`; o `conform.mjs` passa `maxBuffer: 1 << 28`.
- **Nas fotos dos testes, o que o Swift lê é JSON simples.** `view: "page"` é
  `{ start, header, pointers, free, cells }` em bytes, somando 4096; `view: "tree"` é
  `{ levels: [[{ page, leaf, keys, index? }]] }`. Um teste confere as duas formas.

## Formato do SQLite

- **O cursor não serve para achar onde inserir.** O `next()` do cursor pula para a folha
  seguinte; `insertRow` e `deleteRow` usam `findLeaf`, que devolve o caminho de verdade.
- **O pager não grava antes do fim do comando** (no-steal): só páginas limpas saem do cache. Por
  isso desfazer um comando que falhou é jogar o cache fora e reabrir o mesmo disco.
- **Comparar textos por ponto de código, sem montar arrays.** A primeira versão do DELETE
  reconstruía o índice inteiro e comparava strings com `Array.from`, e o `conform.mjs` passou de
  10 minutos. Hoje a remoção tira a entrada da folha quando ela não é a última, e só reconstrói
  o índice nesse caso.
- **Toda mudança de esquema sobe o schema cookie (byte 40)** e toda gravação sobe o contador de
  mudanças (byte 24) e o version-valid-for (byte 92). Sem isso o `sqlite3` lê um esquema velho
  do próprio cache.
- **O começo do `-journal` fica zerado até o primeiro sync.** Os 12 primeiros bytes, a assinatura e a
  contagem, só são gravados depois que as páginas velhas estão seguras. Um teste que copia o journal
  antes do commit para imitar uma queda precisa escrevê-los, ou o SQLite o trata como vazio.
- **O busy timeout não espera por uma transação que já leu.** O SQLite recusa na hora, porque a visão
  dela já vai estar velha. Para medir a espera, a segunda conexão não pode ter lido nada.
- **Remover não pode só pular o nível que esvaziou.** A primeira versão trocava uma página interna
  sem células pelo filho único, direto no avô, e a folha ficava um nível acima das irmãs: o
  `integrity_check` diz `Child page depth differs`. A página vazia pega um filho emprestado de uma
  irmã ou se junta a ela; o teste "As folhas ficam na mesma profundidade" lê a árvore a cada 10
  remoções.
- **Uma folha vazia que não é a raiz quebra as leituras do SQLite**, não só as escritas: ele ainda
  acha uma linha pelo rowid, mas `SELECT count(*)` dá `database disk image is malformed`.
- **Dividir em duas metades nem sempre basta.** Uma linha de 4.000 bytes no meio de uma folha cheia
  de linhas pequenas deixa uma metade maior que a página. A divisão enche quantas páginas precisar.
- **Um objeto `Page` não sobrevive a outra leitura do pager.** Com cache de uma página, `allocate`
  mudava a página 1, lia o tronco (que tirava a página 1 do cache) e marcava como suja uma página 1
  relida, sem a mudança. Guarde o objeto e marque esse mesmo objeto.
- **As peças ignoram os bytes reservados (byte 20).** O `/usr/bin/sqlite3` do macOS cria arquivos
  com 12 bytes reservados no fim de cada página; uma página refeita do zero num desses arquivos põe
  células ali, e o `integrity_check` diz `Offset 4088 out of range 1945..4080`. Por isso os
  cenários em que o SQLite escreve começam pelo arquivo vazio do curso. Consertar é ensinar a peça
  `page` a ler o byte 20; não foi feito.
- **Um registro pode ter menos valores do que a tabela tem colunas.** Depois de um `ADD COLUMN`, as
  linhas antigas terminam antes, e só o `tableRow` completa com o `DEFAULT`. Quem lê uma coluna de
  um registro cru (`record()[posição]`) recebe `undefined`: o `createIndex` lia assim e indexava
  `undefined` nas linhas antigas.
- **O SQLite só confere o tipo do `DEFAULT` quando a tabela tem linhas.** Numa tabela vazia,
  `ADD COLUMN c INTEGER DEFAULT 'x'` passa, e o erro só aparece no `INSERT` que usa o padrão. Um
  teste de recusa com tabela vazia passava no nosso e falhava no `sqlite3`.

- **A página 1 tem 100 bytes a menos, e uma célula pode caber em todas as folhas menos nela.** A
  primeira linha do esquema com mais de 3.950 letras estourava um `TypeError` na divisão. Como no
  SQLite, a raiz fica com zero células e um filho da direita, e o `deleteRow` aceita essa raiz: não
  sobe um filho que não cabe, e volta a ser folha quando ele esvazia. O cenário 10 do `conform.mjs`
  passa por isso com o `ALTER TABLE` e com remoções em toda ordem.
- **Um `BEGIN` simples não tira o snapshot no SQLite**: quem tira é a primeira leitura. O laboratório
  tira no `BEGIN`, e a leitura `leitores` diz a diferença.
- **O `sqlite3` da Apple reserva 12 bytes no fim de cada página** (byte 20 do cabeçalho), e as
  posições das células saem 12 abaixo das de um arquivo do curso. Os testes que leem uma página
  pela `sqlite_dbpage` somam esse byte.
- **Um real redondo numa coluna REAL vai para o disco como inteiro.** `typeof()` diz `real`, e o
  tipo serial é o de um inteiro: não deduza um do outro.

## Conteúdo e testes

- **O `find` de uma resposta errada não pode ter comentário.** A solução de cada idioma perde os
  comentários do outro (`// en:`, `// pt:`), e um trecho com comentário só existe num deles: o
  teste `wrongAnswerFailsSomeTest` falha por não achar o trecho.
- **O código inicial precisa falhar numa conferência, não numa exceção.** Um teste que lê a página
  3 logo depois de uma divisão estoura `page(3): the database has 2 pages` com uma peça que ainda
  não divide. Ponha um `t.expect('pageCount', …)` antes de ler uma página que pode não existir.
- **Um teste que confere em que página cada célula foi parar usa células do mesmo tamanho**, com a
  conta no rótulo do passo (`39 × 107 = 4.173 bytes, e a metade é 2.086,5`). Com tamanhos variados
  ninguém confere a conta de cabeça, nem quem escreveu o teste.
- **Os ramos raros da remoção não aparecem inserindo e removendo linhas.** Para a irmã que
  empresta, a que se junta e o pai que se divide, os testes montam a árvore página por página
  (`grove`, `plant`, `wide`); com `insertRow` e `deleteRow` a árvore quase nunca chega lá.
- **"Não muda nada" inclui não sujar página.** Um `markDirty` antes do `return false` ou do `throw`
  passava em todos os testes. O jeito de pegar: `flush()` antes do comando recusado, e depois
  conferir `isDirty`.
- **A camada de SQL só usa das peças o que o enunciado pede.** O `DELETE` lia `cursor.path`, um
  campo privado da referência; no Banco de bolso o cursor pode ser o do aluno. Na dúvida, ligue
  Minhas peças com uma solução escrita de outro jeito.
- **Uma regra nova no enunciado pede uma resposta errada que a quebre.** Rode a mutação contra os
  testes de antes: se ela passa, a regra não estava sendo cobrada.
- **Os números das leituras saem do `sqlite3`, não da memória.** O `/usr/bin/sqlite3` do macOS cria
  arquivos com 12 bytes reservados por página, o que muda os limites de overflow; para medir
  limites, crie o arquivo com o motor do curso e abra com o `sqlite3`.
- **O tipo do erro só entra no enunciado se o teste olha o nome.** Os testes de posição fora do
  intervalo aceitam qualquer erro; os de `rewrite`, `insertRow` e `indexInsert` conferem
  `RangeError`. O enunciado diz "lança um erro" no primeiro caso e `RangeError` no segundo.
- **Uma peça lança mensagens em inglês, como o SQLite.** O catálogo usava `tr(en, pt)`, e a
  solução em inglês saía com português dentro (`solutionsKeepOnlyTheirLanguageComments` pega). As
  mensagens que o aluno escreve ficam em inglês, e o `localize` do `sql.ts` traduz no laboratório.
- **Cada linha de plano esperada nos testes do planner foi conferida no `sqlite3`.** No empate o
  SQLite usa o índice criado por último, e `IS NULL` usa índice (`name=?`); de memória, as duas
  saíram erradas na primeira versão.
- **O planner do curso não é o do SQLite quando duas coisas competem.** Com `age = 20 AND id < 50`
  o SQLite usa o índice com `(age=? AND rowid<?)`, e um `ORDER BY` em outra coluna pode fazê-lo
  largar um intervalo. A ordem fixa é uma simplificação dita na leitura `plano`; não escreva "o
  mesmo plano aqui e lá". As linhas dos testes que divergem têm um comentário.
- **Rowid 1 não ocupa byte no registro, rowid 2 ocupa um.** Um teste de limite de célula de índice
  que troca o rowid muda o tamanho em 1 byte: o caso de "1.003 bytes" tinha 1.004, e um limite
  errado por um passava. Use rowid 1 nos dois lados do limite.
- **`open()` recomeça mesmo sem `close()`.** A junção abre o lado de dentro de novo a cada linha, então
  o teste que reabre precisa parar no meio, e não depois de esgotar e fechar.
- **Um real redondo não existe no JavaScript.** `3.0` e `3` são o mesmo número, e o SQLite os
  trata diferente: numa coluna TEXT ele guarda `'3.0'`, e o STRICT diz `REAL value`. O cenário 9
  do `conform.mjs` falhou cinco vezes só por causa de um `3.0`. Os testes e os cenários de tipos
  usam reais com parte fracionária (`-2.25`), e a leitura `tipos` diz a simplificação.
- **Mudar o que um `CREATE TABLE` sem `STRICT` faz muda testes antigos.** O cenário 5 do
  `conform.mjs` esperava recusas de uma tabela sem `STRICT`, que antes era sempre STRICT. Ao mexer
  na semântica do SQL, rode o `conform.mjs` inteiro, não só o cenário novo.
- **`Number(texto)` não é o teste de "é um número".** Ele aceita `''`, `'0x10'` e `'Infinity'`, que
  o SQLite deixa como texto. A afinidade confere a forma com uma expressão regular antes, e há
  uma resposta errada que usa `Number` sozinho.
- **Número de página, de quadro e de rowid no teste passa de 9.** O `sort()` do JavaScript sem comparador ordena texto, e
  com 1, 2 e 3 dá certo. Os testes usam 2, 9, 10 e 11, e chaves perto de 2^53.
- **Para testar a ordem de duas gravações, o disco do teste anota o estado no `sync`.** Conferir só o fim não separa quem
  zera o log antes de sincronizar o banco. O disco falso guarda os quadros, as páginas e os sais naquele instante.

## Telas

- **Controles de cabeçalho precisam de uma variante empilhada de verdade.** A Queda de energia
  tinha um `ViewThatFits` cuja segunda opção punha os mesmos quatro controles `fixedSize` numa
  `HStack` dentro de uma `VStack`: na janela mínima nada cabia, e a tela inteira ficava mais
  larga que a janela, cortada à direita. Cada opção do `ViewThatFits` tem de ser mais estreita
  que a anterior (peças numa linha, roteiro e modo na outra, depois um por linha). Fotografe na
  janela mínima (`-window 100x100`) com a barra lateral e o painel abertos.
- **O laboratório da Queda de energia e os Desafios dividem o motor do Banco de bolso.** O
  desafio da queda grava os roteiros e apaga a gravação no fim; por isso o `CrashLab` grava de
  novo quando um corte volta `nil`, e tudo o que mostra resultado se refaz quando
  `PocketLab.generation` muda (outras peças, outro idioma).

- **O motor do Banco de bolso abre uma vez com as peças do aluno.** Resolver ou mudar uma peça
  depois disso não chegava ao laboratório: a Queda de energia seguia com a peça antiga, e a faixa
  "Suas peças em uso", que lê o progresso na hora, já dizia que a nova estava lá. O `PocketLab`
  guarda as peças com que abriu (`openedWith`), e o `loadIfNeeded`, que toda tela do laboratório
  chama ao aparecer, reabre o mesmo arquivo quando elas mudaram. Para conferir na tela, mude uma
  peça resolvida e volte à Queda de energia sem tocar em Referência e Minhas peças.
- **Conferir com o SQLite só compara a consulta que ainda vale.** Ele rodava de novo o último
  `SELECT`, mesmo com um `INSERT` ou um `ALTER TABLE` depois dela, e o `sqlite3` acusava "não as
  mesmas" num arquivo certo (achado ao tirar uma coluna na VM). Hoje um comando que deu certo
  depois da consulta deixa a conferência só com as contagens; `DatabaseLabCheckTests` cobra.
- **Uma vista com `aspectRatio` dentro de um `ViewThatFits` mede errado.** A medida vem com largura
  nula, e a opção larga ou perde a vez ou passa por cima do que vem embaixo. Dê à opção larga um
  `idealWidth` (`index-descents`) ou largura e altura fixas (`page-size-tradeoff`).
- **O que muda de lugar numa `StageView` precisa do mesmo `id` nos dois passos.** Uma página que
  sai do disco e entra no cache é o mesmo `id`; a que fica no lugar dela é outro. Uma cópia à
  espera de partir fica por cima da original: deixe-a sem texto e sem cor, senão a cor dobra.

## Dois processos

- **Travas POSIX são do processo.** Duas conexões no mesmo processo nunca se bloqueiam, e fechar
  qualquer descritor do arquivo solta todas as travas dele. Por isso o outro lado de Dois
  processos é sempre o `/usr/bin/sqlite3` num subprocesso, e nunca o `import SQLite3` dentro do app.
- **O `sqlite3` da Apple cria bancos com 12 bytes reservados por página** (é compilado com
  `SQLITE_HAS_CODEC`). O motor do curso não lida com isso: o banco de Dois processos nasce do
  nosso motor e só depois o `sqlite3` o abre.
- **Os outros núcleos veem as gravações no `-shm` fora de ordem.** Num ARM, um leitor pode ver o
  cabeçalho novo antes das entradas que ele anuncia. O `Shm.barrier()` fica em volta do
  `shmWriteHeader` e do `shmReadHeader`, no motor e não na peça do aluno. Um programa em C com o mesmo
  padrão de bytes achou a entrada velha em 3% das leituras sem a barreira; pelo JavaScriptCore isso
  nunca apareceu, e por isso o teste cobra a ordem das chamadas, e não a corrida.
- **`Process.waitUntilExit()` travou numa tarefa do pool cooperativo** depois de o `sqlite3` já ter
  saído, e o teste ficou parado para sempre. O `SQLiteShell` usa `posix_spawn` com
  `POSIX_SPAWN_CLOEXEC_DEFAULT` e o próprio `waitpid`: o fim é deste código, e o filho não herda
  descritores do app.
- **A ordem com o `sqlite3` vem de um marcador, nunca de tempo.** Cada comando vai seguido de
  `.print @@learn-things-N@@`, e a leitura para nele; `.timeout 0` faz toda trava ocupada virar
  `Error: database is locked` na hora (no modo `-batch` o erro sai sem "Runtime error near line").
- **Um `@Observable` chama o `didSet` de uma propriedade atribuída no `init`.** O `ProcessesLab`
  tinha `scenarioID` com `didSet` que recomeçava a rodada; o `-scenario` no `init` disparava uma
  segunda rodada no passo 0 que vencia a do `-step`. Troca de roteiro agora passa pelo `sync()`.
- O `-shm` é mapeado com `mmap` e entregue ao JavaScript sem cópia; no macOS o `mmap` é coerente
  com `pread` e `pwrite`, então o que o `sqlite3` grava aparece na hora para a peça.

## Figuras conferidas no SQLite

- **Um arquivo criado pelo SQLite do macOS estraga as contas de página.** Para conferir um tamanho
  (o limite de 4.061 bytes na célula, as páginas de uma tabela), comece de um arquivo do nosso motor,
  como o `pocketFile` do `OverflowFigureTests`. A biblioteca do sistema traz a `dbstat`.
- **`anchorPreference` num pai apaga as âncoras dos filhos.** Quando a caixa e uma parte dela mandam a
  mesma chave, a de fora usa `transformAnchorPreference`.
- **Numa tabela pequena o cache esconde o custo do índice.** O `accessCostFollowsSQLite` usa
  `PRAGMA cache_size = 10`; com o padrão, cada página só seria lida uma vez.

## Verificar

- `node tools/database/check.mjs <checkpoint>` roda os testes de um checkpoint com a solução e
  com o código inicial, nos dois idiomas; `node tools/database/wrong.mjs` roda as respostas
  erradas; `node tools/database/conform.mjs` compara o motor com o `/usr/bin/sqlite3` em nove
  cenários, com `integrity_check`.
- `-route database/processes -scenario writers -step 3` abre Dois processos com três passos
  rodados; os testes de `ProcessTests.swift` rodam os três roteiros contra o `sqlite3` de verdade.
- No app, `-route database/pocket -scenario demo` abre o Banco de bolso com uma tabela, um
  índice e alguns comandos já rodados, e `-test solution` liga Minhas peças com as soluções.
  `-scenario types` roda a afinidade: uma tabela sem `STRICT` convertendo, e uma `STRICT`
  recusando.
- **A tela da VM apaga, e a captura falha com "could not create image from window".** Mova o
  ponteiro na VM antes de fotografar. Um `caffeinate -d` de duas horas não bastou numa rodada de
  quatro minutos; o que segurou foi um `caffeinate -u -t 3` antes de cada `open` e de cada foto,
  que conta como uso e acende a tela. Rode o `fotos.sh` em primeiro plano: em segundo plano o
  `vmpal_exec` mata o processo quando termina. Para a janela de 2200×1300 caber, a tela da VM
  precisa ser fixa e maior (`2560x1440@1x`); devolva `window` no fim.
- **O `vmpal_send_files` não sobrescreve: um zip com o mesmo nome chega como `nome 2.zip`.**
  Descompactar o nome fixo abre o app velho, e uma rodada inteira de capturas mostrou texto que já
  tinha mudado. Apague o zip da mesa da VM depois de descompactar, ou abra sempre o mais novo.
- **Os níveis da árvore vêm sem os pais.** O JSON de `levels` traz só as páginas de cada nível; o
  `TreeBox` deduz o pai pela conta de chaves + 1 e, se a conta não fecha, não desenha ligação
  nenhuma. É melhor uma lista sem linhas que uma linha para o pai errado (`TreePictureTests`).
- **A lista do rastro tem teto; conta nenhuma sai dela.** O console contava páginas e divisões nos
  600 passos que chegam à tela, e um `.fill` grande dizia menos do que fez. `splits` e `touched`
  são contados no `trace()`, antes do corte.
- **Dentro de um `ScrollView`, um painel que rola pede a altura do conteúdo inteiro.** No Banco de
  bolso estreito, o histórico e o mapa usam `fillsHeight(atLeast:)`, que dá mínimo e ideal iguais:
  dividem a altura que sobra e, quando ela falta, quem rola é a tela.
- **Um seletor segmentado não encolhe abaixo dos rótulos e invade o vizinho.** Meça o rótulo em
  português antes de fixar a largura de um painel (`Theme.crashResultMin`). Dentro de um
  `ViewThatFits` ele pede mais do que precisa e perde a vez cedo demais.
- **Um desenho novo das leituras cabe em 53 colunas.** É o que a janela de 800 pontos mostra; o
  resto só aparece rolando de lado. Blocos antigos de outras leituras ainda passam disso.
- **Um teste só de recusas passa com o arquivo vazio**, porque chamar uma peça que falta também
  lança erro. Comece-o por um caso que vale (`emptyFilePassesNoTest`).
- **Um log que recomeça tem `frames` 0 e arquivo cheio.** Os testes do WAL só partiam de um `Wal` novo, em que
  os dois são 0, e aceitavam gravar o cabeçalho quando o arquivo está vazio: depois de um checkpoint os sais
  velhos ficavam no cabeçalho, e o commit seguinte sumia na leitura.
- **Um teste de ordem precisa de números de larguras diferentes e de um texto que parece número.** Com chaves
  de texto, ordenar por `String(chave)` e por `compareKeys` dá o mesmo; 9, 10, 100 e `'10'` separam os dois.
- **Figura conferida no motor: carregue só `kernel.ts` e `pieces.ts`.** O `reference.ts` cita as peças de
  todas as partes, e sem elas lança uma exceção que aparece como JSON inválido.
- **Ao desenhar a execução de uma consulta, percorra `built.root` num teste.** O `buildSelect` sempre põe um
  `Filter` com o `WHERE` inteiro, mesmo quando o índice já estreitou o intervalo; o diagrama antigo o pulava.
- **Uma busca cuja linha é a última da folha lê também a folha seguinte.** Compare o começo dos eventos, não
  o conjunto de páginas tocadas.
- **O parser aceita uma restrição como parte do tipo.** `TEXT UNIQUE` vira um tipo de duas palavras, e é
  assim que um arquivo do SQLite com restrições abre. Quem escreve no esquema precisa recusá-la
  (`refuseConstraints`): um `UNIQUE` sem o índice automático deixa o arquivo "malformed" para o sqlite3.
- **Reabrir o motor leva o banco e o `-wal`.** Só com os bytes do banco, trocar as peças ou o idioma perdia tudo o
  que ainda estava no log. O `PocketEngine.file()` devolve os dois do mesmo momento.
- **Uma página toda igual tem a mesma soma nas duas ordens de bytes.** Um teste da ordem da soma
  do WAL precisa de bytes diferentes numa mesma palavra; com `pageOf(n)` a resposta errada passava.
- **O `trace()` não está nos enunciados.** Um laboratório que depende dele para acender páginas fica apagado com a
  peça do aluno: o `openPager` conta a página por fora.
- **O `integrity_check` não julga valores.** Um corte sem log pode perder dinheiro num arquivo que ele aprova.
- **Uma exceção numa função pronta pode vir sem a linha do aluno.** No modo estrito, `return getVarint(b, at)`
  tira a função do aluno da pilha. O harness diz então o nome da função pronta (`readyFunction`).
- **Um teste de "não muda nada" passa com o código inicial.** Comece-o por uma conferência que exija a peça
  funcionando. O `starterFailsOnAnExpectationInBothLanguages` cobra que nenhum teste passe.
- **Uma palavra que o parser não conhece pode virar apelido.** `a LEFT JOIN b` rodava como junção comum, com `LEFT`
  de apelido. As palavras do SQL que o banco não tem ficam em `UNSUPPORTED` e `NOT_ALIAS`, no `sql.ts`.
- **O desenho da página lê os bytes do aluno.** Com lixo no cabeçalho as áreas passam da página: `PageLayout` corta em
  4.096 bytes e avisa.
- **A marca de leitura do `-shm` não limita o que o leitor lê.** Ele lê até o `mxFrame` do cabeçalho, mesmo com
  uma marca menor; a marca só diz ao checkpoint onde parar. O texto do curso dizia o contrário, e o motor não.
- **Num `Slider`, o `accessibilityValue` é só a descrição.** O valor que o leitor de tela recebe é o do binding:
  com um expoente nele, 50% vira 1,7. Use o `LogSlider`. Num grupo, o valor não chega: ponha o texto no nome.
- **Uma exceção que vai para a tela passa pelo `errorText` (TypeScript) ou pelo `EngineErrors.text` (Swift).** O
  JavaScriptCore e as funções prontas falam inglês, e `\(e)` punha isso no meio de uma frase em português.
- **O prazo do Banco de bolso cresce com o trabalho.** Um `.fill` grande num Mac lento passava dos 20 segundos sem
  laço nenhum. O `extraTime` conta as linhas pedidas e as páginas do arquivo.
- **Uma aspa sem fechar engole a marca do `SQLiteShell`.** O comando passa antes pelo `sqlite3_complete`; o que
  não fecha é recusado sem chegar ao processo.
- **O JavaScriptCore não se deixa parar de outra thread.** O `Watchdog` com um `StopSignal` arma o prazo em
  fatias de 0,1 s de CPU, e o botão Parar é atendido no fim de uma delas. Chamar `JSContextGroupSetExecutionTimeLimit`
  de fora espera o comando acabar.
- **UPDATE e DELETE não têm índice que cubra.** Eles mudam a linha inteira, e o plano do SQLite diz `SCAN t` ou
  `SEARCH t USING INDEX`. O `SELECT` do mesmo WHERE pode dizer `COVERING`.
- **Uma página de bytes iguais esconde a ordem dos bytes da soma.** Com `fill(7)`, a soma do `-wal` dá o mesmo em
  big-endian e little-endian, e um `walChecksum` com a ordem errada passava. Página de teste para soma tem bytes
  diferentes dentro de uma palavra de 4.
