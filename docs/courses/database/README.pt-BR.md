<h1 align="center">Banco do zero</h1>

<p align="center"><em>da varint ao planner e ao log, num arquivo que o SQLite abre</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Você escreve um banco de dados relacional, peça por peça, em TypeScript:<br>
os bytes de uma linha, a página de 4 KB, o pager, a B+tree e o índice, os operadores e o planner<br>
que rodam SQL em cima deles, e o log que sobrevive a uma queda de energia.<br>
Os arquivos que as suas peças gravam são um banco SQLite de verdade, e o <code>/usr/bin/sqlite3</code> confere.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
  <img src="https://img.shields.io/badge/SQLite-formato%20de%20arquivo-003B57?logo=sqlite&logoColor=white" alt="Formato de arquivo do SQLite">
</p>

Faz parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![Banco de bolso: os comandos e os resultados à esquerda, o mapa das páginas do arquivo à direita](../../screenshots/pt-BR/database.png)

## O que tem dentro

- **19 checkpoints** com 302 testes, em cinco partes. Parte 1, o arquivo: varint, registro, página e pager. Parte 2, a árvore: cursor, inserir, remover e índice. Parte 3, a consulta: catálogo, operadores, junção e planner. Parte 4, a queda: WAL, recuperação, checkpoint e snapshot. Parte 5, mais perto do SQLite: afinidade de tipo, ALTER TABLE e o índice compartilhado. Você escreve cada peça em TypeScript, dentro do app.
- **15 leituras**, de duas a quatro por parte, do que um banco promete ao que um banco de verdade tem além deste curso.
- **67 figuras**, 50 nas leituras e 17 nos checkpoints: insira linhas até uma página se dividir, desça um rowid pela árvore, veja duas conexões perderem uma soma, corte a energia entre dois syncs.
- **Banco de bolso:** um console de SQL sobre um arquivo no formato do SQLite. Depois de cada comando ele mostra o plano e, passo a passo, que páginas foram lidas, gravadas, divididas e liberadas, e desenha as páginas do arquivo, a árvore da tabela e os quadros do `-wal`.
- **Queda de energia:** um roteiro roda enquanto o disco anota cada gravação e cada sync; você corta a energia depois de qualquer uma delas e reabre os arquivos, com o log desligado e ligado.
- **Dois processos:** este banco e o `/usr/bin/sqlite3` abrem um arquivo ao mesmo tempo; três roteiros rodam passo a passo e mostram as travas, o cabeçalho do `-shm`, as marcas de leitura e o log depois de cada passo.
- **Desafios:** sete, com o banco inteiro sobre 100.000 linhas contra um limite de páginas lidas, e todo corte de energia de três roteiros.
- **Minhas peças:** um seletor faz os laboratórios rodarem com as peças que você escreveu no lugar das de referência, cada uma na última versão que passou nos testes.
- **Conferir com o SQLite:** abre o mesmo arquivo, e o `-wal` dele, no `sqlite3` que vem no macOS, roda o `PRAGMA integrity_check`, compara quantas linhas cada tabela tem e as linhas da última consulta.
- **76 dicas**, quatro por checkpoint, uma de cada vez, e a peça de referência a um clique, depois de uma confirmação.
- **Português do Brasil e inglês:** leituras, enunciados, comentários do código inicial, dicas e mensagens dos testes existem nos dois.

## As peças

Cada peça usa só as anteriores, e as que você ainda não escreveu são as de referência: dá para começar por qualquer uma. A parte 1 faz o arquivo existir.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 1 | `varintLength`, `putVarint`, `getVarint` | inteiros de 0 a 2^53 − 1 em 1 a 8 bytes, 7 bits por byte, ida e volta |
| 2 | `encodeRecord`, `decodeRecord` | a linha em bytes: um cabeçalho de tipos, depois `NULL`, inteiros na menor de seis larguras, float64 e texto em UTF-8 |
| 3 | `Page` | a página de 4.096 bytes: os ponteiros das células crescem do começo, as células do fim; inserir, remover, compactar |
| 4 | `Pager` | um cache de páginas que solta a página limpa usada há mais tempo e segura as sujas até o `flush()`, e a lista de livres, que aloca e libera páginas |

A parte 2 monta a B+tree em cima dessas páginas.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 5 | `Cursor` | descer da raiz até a folha, `seek` num rowid e `next` em ordem subindo pelo caminho, porque as folhas não são ligadas |
| 6 | `insertRow` | pôr a linha na folha certa, dividir a página cheia por bytes até lá em cima e manter a raiz na mesma página |
| 7 | `deleteRow` | tirar uma linha; a folha que esvazia sai da árvore e a página vai para a lista de livres, e toda folha fica na mesma profundidade |
| 8 | `compareKeys`, `indexInsert`, `IndexCursor` | a ordem entre `NULL`, números e texto, e uma B-tree de índice com chaves (valor, rowid) que guarda entradas também nas páginas internas |

A parte 3 roda SQL sobre as árvores. O parser e o binder vêm prontos; você escreve o que lê o esquema, o que move as linhas e o que escolhe o caminho.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 9 | `Catalog` | o esquema lido da `sqlite_schema` na página 1, tabelas e índices pelo nome, e os novos gravados ali com a versão do esquema somando um |
| 10 | `evaluate`, `Filter`, `Project`, `Sort`, `Limit` | expressões com a lógica de três valores do SQL, e operadores que puxam uma linha de cada vez; o `Sort` precisa ver todas antes |
| 11 | `NestedLoopJoin`, `HashJoin`, `GroupBy` | uma junção que busca na tabela de dentro para cada linha de fora, uma que lê cada lado uma vez por uma tabela de hash, e o agrupamento com `count`, `sum`, `min`, `max` e `avg` |
| 12 | `planAccess`, `planJoin` | as regras do SQLite sem estatísticas: o rowid, depois um índice com igualdade, depois um intervalo, depois a varredura; e que lado da junção fica dentro |

A parte 4 põe um log de escrita antecipada entre o pager e o disco, no formato `-wal` do próprio SQLite.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 13 | `walChecksum`, `walAppend` | o cabeçalho de 32 bytes, quadros de 24 bytes mais uma página, a soma que corre de quadro em quadro, e um commit que é um sync no fim do log |
| 14 | `walOpen`, `walFind` | a recuperação: ler quadros enquanto sais e somas batem, parar no último commit inteiro, e achar a cópia mais nova de uma página |
| 15 | `walCheckpoint` | copiar as páginas confirmadas de volta para o arquivo do banco, fazer o sync dele e recomeçar o log com sais novos |
| 16 | `beginRead`, `endRead`, `beginWrite`, `endWrite`, `checkpointLimit` | um snapshot como um número de quadro, um escritor de cada vez, o `database is locked`, e um checkpoint que para no leitor mais antigo |

A parte 5 traz o banco para mais perto do que o SQLite faz: converter valores pelo tipo declarado da coluna, mudar o esquema no lugar, e deixar processos separados dividirem o log, como as conexões do SQLite fazem. Ela também amplia o `Catalog` do checkpoint 9, que agora guarda cada tipo declarado como foi escrito e se a tabela é `STRICT`.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 17 | `typeAffinity`, `applyAffinity`, `compareAffinity`, `storeValue` | a afinidade de uma coluna a partir do tipo declarado, pelas cinco regras do SQLite, as conversões na entrada e antes de uma comparação, o rowid inteiro, e o que uma tabela `STRICT` recusa |
| 18 | `renameTable`, `renameColumn`, `addColumn`, `dropColumn` | o `ALTER TABLE` como edição do texto do `CREATE TABLE` na `sqlite_schema`, pelos tokens; linhas antigas que terminam antes e leem o `DEFAULT`, convertido pela afinidade da coluna; e o `DROP COLUMN`, a única forma que regrava linhas |
| 19 | `shmAppend`, `shmFind`, `shmWriteHeader`, `shmReadHeader`, `shmBeginRead` | o `-shm` no formato do SQLite: uma tabela de hash de página para quadro em cada bloco de 32 KB, um cabeçalho gravado duas vezes para que os leitores não precisem de trava, e marcas de leitura seguras com travas em bytes do arquivo |

Um checkpoint tem uma leitura curta com as regras da peça, um enunciado que lista o que vem pronto e o que os testes cobram, um editor de TypeScript com sugestões depois do ponto e os testes. **Testar** (⌘↩) roda tudo. Cada teste é uma lista de passos; um passo que falha mostra o valor esperado e o obtido, e uma exceção aponta a linha do seu arquivo.

![Checkpoint Página com a solução de referência: o editor, os testes passando, os passos do primeiro teste e a página desenhada por área](../../screenshots/pt-BR/courses/database/page.png)

No checkpoint Página, cada passo desenha a página como uma barra com as quatro áreas, cabeçalho, ponteiros, espaço livre e células, em bytes; quando a sua página difere da de referência, aparecem as duas. Na parte 2, os passos desenham a árvore nível por nível, com o número da página e as chaves de cada nó.

![Checkpoint Remover: os passos de um teste e a árvore que ele montou, uma raiz sobre as folhas](../../screenshots/pt-BR/courses/database/delete.png)

**Ver no laboratório** abre o Banco de bolso com as suas peças ligadas; na parte 4, abre a Queda de energia, e na parte 5, Dois processos.

## Banco de bolso

Um console à esquerda e o arquivo à direita. Os comandos são um SQL que roda nas peças:

- `CREATE TABLE` com qualquer tipo declarado, como o SQLite aceita (`VARCHAR(20)`, `DECIMAL(10, 2)` ou nenhum), convertendo os valores pela afinidade da coluna, ou `STRICT`, com `INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB` e `ANY`; e `CREATE INDEX` de uma coluna
- `ALTER TABLE` com `RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` (com `DEFAULT` constante) e `DROP COLUMN`
- `INSERT`, `UPDATE` e `DELETE`; `SELECT` com `WHERE`, `JOIN … ON`, `GROUP BY` com `count`, `sum`, `min`, `max` e `avg`, `ORDER BY` e `LIMIT`
- `EXPLAIN QUERY PLAN`, com as mesmas palavras do SQLite: `SEARCH customer USING INTEGER PRIMARY KEY (rowid=?)`, `USING INDEX`, `SCAN`, `USE TEMP B-TREE FOR ORDER BY`; todo `SELECT` mostra o plano
- `BEGIN`, `COMMIT` e `ROLLBACK`, `PRAGMA journal_mode = WAL` e `PRAGMA wal_checkpoint`
- `.fill <tabela> <n>`, que insere de 1 a 100.000 linhas de exemplo de uma vez, para ver a árvore crescer

Embaixo de cada comando, o registro diz quantas páginas ele tocou, quantas leu do disco, quantas gravou e quantas dividiu. A barra de passos percorre o mesmo comando um evento por vez: a página já estava no cache, foi lida do disco, saiu do cache para abrir espaço, foi alocada, dividida ou liberada. O pager guarda 16 páginas na memória, então uma tabela grande mostra leituras de verdade.

![Banco de bolso com Minhas peças ligado: os comandos rodam nas dezenove soluções, e o inspetor mostra o cabeçalho do arquivo e a sqlite_schema](../../screenshots/pt-BR/courses/database/pocket-mine.png)

À direita, **Páginas** é o mapa do arquivo: cada página com o número, o tipo e a tabela ou o índice a que pertence, acesa quando o último comando passou por ela. Escolher uma mostra os 4.096 bytes dela divididos em cabeçalho, ponteiros, espaço livre e células. **Árvore** desenha a árvore da tabela ou do índice que você escolher, com os níveis e as folhas. O inspetor mostra o cabeçalho do arquivo (páginas, páginas livres, contador de mudanças, versão do esquema, cada um com o byte onde mora), a `sqlite_schema` com a página raiz de cada tabela e índice e, numa página escolhida, os bytes em hexadecimal e as células na ordem das chaves.

![A vista Árvore da tabela cliente depois dos comandos de exemplo: a raiz na página 2 sobre quatro folhas, cada uma com os rowids que guarda](../../screenshots/pt-BR/courses/database/tree.png)

**Referência** e **Minhas peças** trocam quem roda os comandos. Com **Minhas peças**, cada peça sua que passou em todos os testes entra no lugar da de referência, na última versão que passou: mexer numa peça nunca quebra o laboratório no meio do caminho, e o código novo entra quando passar de novo. Um aviso diz quais estão em uso. Uma peça que não carrega deixa a referência no lugar e o aviso diz qual falhou; um comando que passa do prazo, de 20 segundos ou mais quando ele mexe em muitas linhas, é interrompido. **Parar** (⌘.) encerra um antes disso. Um comando que falha ou é interrompido não muda nada no arquivo.

No modo WAL, uma terceira vista, **Log**, lista o `-wal` quadro a quadro: a página que cada um guarda, os quadros de commit com o tamanho do banco, as somas, e se o quadro é a cópia mais nova, se já foi copiado de volta ou se ficou fora do último commit. A linha do cabeçalho mostra os sais e quantos checkpoints houve; as marcas mostram até onde vai o último commit, até onde o checkpoint já copiou e onde termina o snapshot de cada leitor. No mapa de páginas, uma página cuja versão mais nova está no log avisa. Um seletor ao lado da linha de comando escolhe a conexão **A** ou **B**: um `BEGIN` e um `DELETE` na A, depois um `SELECT` na B, mostram a B ainda lendo o snapshot dela, e uma escrita na B enquanto a A escreve responde `database is locked`.

![A vista Log depois do exemplo com WAL: seis quadros com as páginas e as somas, o quadro do commit, e a conexão B contando as linhas do snapshot dela](../../screenshots/pt-BR/courses/database/wal.png)

**Conferir com o SQLite** grava uma cópia do arquivo, e do `-wal` quando ele tem quadros, abre com o `/usr/bin/sqlite3`, roda o `PRAGMA integrity_check`, conta as linhas de cada tabela nos dois bancos e roda de novo o último `SELECT` para comparar as linhas, na ordem quando ele tem `ORDER BY`. O banco fica guardado entre uma sessão e outra; a lista de comandos recomeça. **Novo banco vazio…** pergunta antes de apagar as tabelas. **Exportar…** salva o `.db`, e o `-wal` ao lado, para abrir no Terminal ou em outro programa.

![Conferir com o SQLite depois dos comandos de exemplo: o SQLite 3.54.0 leu todas as páginas, o integrity_check diz ok, e os dois bancos contam 401 clientes](../../screenshots/pt-BR/courses/database/sqlite.png)

## Queda de energia

Três roteiros, cada um rodando enquanto o disco anota cada operação: três transferências entre contas em páginas diferentes, cinquenta inserções numa tabela com índice, e uma transferência, uma inserção, um checkpoint e mais uma transferência. O roteiro aparece comando por comando, com as operações de disco de cada um em fichas embaixo dele (`db p5` grava a página 5 do arquivo, `wal 3·p5` acrescenta o quadro 3 com a página 5, `sync wal`), e uma marca onde cada commit voltou para quem pediu. Clicar numa ficha, ou no controle deslizante, corta a energia logo depois dela.

O disco é um modelo: uma gravação espera num cache até o próximo sync do arquivo dela, e quando a energia acaba o cache **chega ao disco**, **se perde**, ou chega com a **última gravação pela metade**. Os arquivos são refeitos como ficariam, reabertos com as peças em uso e julgados: toda árvore inteira e em ordem, o índice com uma entrada por linha, e as linhas no estado depois da última transação confirmada ou depois da que estava a caminho, nunca uma mistura. Quando o banco não sobrevive, o veredito lista as contas ou as linhas que não batem, com o valor esperado e o encontrado, e a soma dos saldos. **Conferir com o SQLite** abre os mesmos dois arquivos no `sqlite3`.

Com **Sem log**, as páginas vão direto para o arquivo, e alguns cortes o quebram. Com **WAL**, todo corte sobrevive. **Cortar em todo ponto** tenta todos eles com os três destinos do cache, conta quantos sobrevivem e leva ao primeiro que não sobreviveu.

![Queda de energia, cinquenta inserções sem log: as operações de cada inserção, o veredito do corte escolhido, e todos os cortes, com o primeiro que quebrou o índice](../../screenshots/pt-BR/courses/database/crash.png)

## Dois processos

Um arquivo de banco, aberto ao mesmo tempo por dois processos: este banco, rodando nas peças, e o `/usr/bin/sqlite3`, o do macOS. Eles não combinam nada além do formato do SQLite. Os dois mapeiam o mesmo `-shm` na memória e pegam travas POSIX nos bytes dele, e nenhum espera por trava: uma recusa é `database is locked` na hora.

Três roteiros rodam um passo por vez: **um leitor que não espera** mantém o snapshot enquanto o `sqlite3` grava, e para o checkpoint do `sqlite3` na marca dele; **um escritor por vez** recusa cada processo enquanto o outro segura a trava de escrita; **o log recomeça** recusa um escritor com snapshot velho e depois recomeça o `-wal` com sais novos que o `sqlite3` lê. Todo roteiro termina com `PRAGMA integrity_check` no `sqlite3`. Clicar num passo roda o roteiro até ele; voltar recomeça os dois processos num arquivo novo e repete os passos anteriores, então os mesmos passos sempre dão os mesmos arquivos. Depois do roteiro, uma linha de comando roda o seu SQL em qualquer dos dois processos.

À direita, depois de cada passo: os nove bytes de trava com quem segura cada um, compartilhada ou exclusiva; as duas cópias do cabeçalho do `-shm`; o backfill e as cinco marcas de leitura; e os quadros do `-wal`, copiados ou não. Com **Minhas peças**, este banco acha páginas, grava o cabeçalho e pega a marca de leitura com o seu código.

![Dois processos, um leitor que não espera: este banco segura a marca de leitura 1 enquanto o sqlite3 faz commit, e o checkpoint do sqlite3 para nessa marca](../../screenshots/pt-BR/courses/database/processes.png)

## Desafios

Sete desafios rodam o banco inteiro com as peças em uso. Cada consulta abre um arquivo com 100.000 clientes e 20.000 vendas, montado uma vez com a referência, com o cache vazio, então toda página lida conta, e as linhas dela são comparadas com as da referência.

| Desafio | Consulta | Limite |
| --- | --- | --- |
| Uma linha pela chave | `SELECT * FROM customer WHERE id = 77777` | 4 páginas |
| Uma linha pelo nome | `SELECT id, city FROM customer WHERE name = 'client 31337'` | 8 páginas |
| Só o que o índice tem | `SELECT id FROM customer WHERE name = 'client 31337'` | 4 páginas |
| As dez primeiras | `SELECT * FROM customer ORDER BY id LIMIT 10` | 4 páginas |
| Visitas e lojas | `SELECT v.id, s.id FROM visit v JOIN store s ON s.city = v.city` | as duas tabelas uma vez, mais uma página |
| Um quinto da tabela | `SELECT count(*), sum(points) FROM sale WHERE place < 200` | a tabela uma vez, mais uma página |
| Sobreviver a todo corte | os três roteiros da Queda de energia com WAL, em todo ponto de corte | nenhum corte pode quebrar |

Os limites são páginas, e não tempo: as mesmas peças leem as mesmas páginas em qualquer Mac. O inspetor mostra o plano que o seu planner escolheu e, em três das consultas, quanto a mesma pergunta custa por outro caminho.

**Um quinto da tabela** vai além do curso: as regras fixas do checkpoint 12 usam o índice e passam do limite de propósito, também com as peças de referência. Para passar, o seu planner precisa comparar custos com as estatísticas que o desafio entrega.

![Desafios com as soluções de referência: as páginas lidas contra cada limite, o intervalo de um quinto da tabela passando do seu de propósito, e o plano da junção no inspetor](../../screenshots/pt-BR/courses/database/challenges.png)

## Leituras

| Parte | Leitura | Do que trata |
| --- | --- | --- |
| 1 | O que um banco promete | quatro promessas, o arquivo como contrato e as oito peças que cumprem as duas primeiras |
| 1 | Bytes, bits e hexadecimal | hexadecimal, máscaras e deslocamentos, big-endian, números negativos, `Uint8Array` e `DataView` |
| 1 | Páginas, e não linhas | por que um banco lê em blocos, o cabeçalho do arquivo, as quatro áreas de uma página, uma linha em bytes |
| 1 | Páginas na memória | o que o pager guarda e o que tira da memória, a página suja, a varredura que esvazia o cache, quando gravar, a lista de páginas livres |
| 2 | Por que uma B+tree | páginas internas largas, linhas só nas folhas, divisões que fazem a árvore crescer por cima, o que a remoção faz |
| 2 | Índice é outra árvore | uma chave feita do valor e do rowid, duas descidas por linha e quando uma basta, o que um índice custa em cada escrita |
| 3 | De texto a plano | parser, binder, planner e executor, o esquema como tabela na página 1, e as regras que o SQLite segue sem estatísticas |
| 3 | Uma linha de cada vez | operadores que puxam linhas, os que precisam ver tudo antes, `NULL` como desconhecido, três jeitos de juntar, contar páginas |
| 4 | O que é uma transação | o que cada letra de ACID promete e quem a entrega, a soma que some quando duas conexões leem ao mesmo tempo, por que esperar o disco é o que custa |
| 4 | O que o disco garante | caches de escrita e `fsync`, páginas rasgadas, o journal de rollback contra o log, o que a Queda de energia faz em cada corte |
| 4 | Muitos leitores, um escritor | um snapshot como um número, por que o checkpoint espera o leitor mais antigo, o `database is locked`, e o que o `-shm` acrescenta |
| 4 | O que falta para um banco de verdade | processos que dividem o `-shm`, páginas de overflow, `VACUUM` e o resto do SQL |
| 5 | Tipos do jeito do SQLite | classes de armazenamento e afinidade, as conversões na entrada e antes de uma comparação, o que o `STRICT` acrescenta, e o que o banco de bolso deixa de fora |
| 5 | Mudar o esquema no lugar | um nome de coluna que mora só no texto do `CREATE TABLE`, a edição pelos tokens, o registro que termina antes, por que o `DROP COLUMN` regrava, e o catálogo do PostgreSQL |
| 5 | Dois processos, um arquivo | o que processos conseguem dividir, o `-shm` byte a byte, o cabeçalho gravado duas vezes, as marcas de leitura, os nove bytes de trava, o checkpoint e o recomeço que esperam os leitores |

Onde o assunto encosta no curso de SQL, a leitura aponta para o capítulo dele sobre o PostgreSQL em vez de repetir.

## Visão geral

O curso abre com um cartão que leva à primeira leitura por abrir ou à próxima peça, sobre um mapa das dezenove peças em cinco camadas: em cima, a parte mais perto do SQLite (tipos, `ALTER TABLE` e o índice compartilhado), sobre a consulta, a consulta em cima da árvore, a árvore em cima do arquivo, o log embaixo deles e, embaixo de tudo, as páginas de 4.096 bytes e o `-wal` que o `sqlite3` lê. Cada peça aparece como sua (passa em todos os testes), em construção ou ainda de referência. Escolher uma mostra, no inspetor, o que você escreve nela, o capítulo, quantos testes passam e um botão para abri-la.

![Visão geral do Banco de dados: o mapa das dezenove peças em cinco camadas, com a afinidade, o ALTER TABLE e o índice compartilhado em cima, e a Varint, a peça escolhida, no inspetor](../../screenshots/pt-BR/courses/database/overview.png)

## O que fica de fora

Linhas maiores que uma página (o limite é 4.061 bytes numa tabela e 1.002 numa chave de índice), inteiros acima de 2^53 − 1, a fusão de páginas meio vazias, o `VACUUM`, a espera por uma trava (um busy timeout) entre processos, estatísticas para o planner, subconsultas, `OUTER JOIN`, `HAVING`, valores blob, a diferença entre 3 e 3.0, `typeof()`, `CAST` e ordenações (collations). O parser e o binder de SQL vêm prontos, em vez de serem peças. A última leitura conta o que a maior parte disso acrescentaria e onde o curso de SQL mostra cada coisa no PostgreSQL. O formato permite cada uma dessas escolhas, por isso o SQLite lê os arquivos que o curso grava.

## Como é conferido

Os testes do Banco de dados no `swift test` conferem que:

- nos dois idiomas, cada solução de referência passa em todos os testes do checkpoint, e o código inicial falha num valor esperado, e não numa exceção;
- 332 respostas erradas plausíveis, de 6 a 34 por checkpoint, falham em pelo menos um teste nos dois idiomas;
- um laço infinito estoura o prazo só do teste em que roda;
- todo passo que desenha uma página ou uma árvore tem a forma que a tela espera;
- o arquivo que a referência grava passa no `integrity_check` do `/usr/bin/sqlite3` com as mesmas contagens de linhas, e as oito soluções, carregadas como peças suas, gravam o mesmo arquivo que a referência, byte a byte;
- o Banco de bolso abre um arquivo que o `sqlite3` gravou e o mantém válido depois de escrever nele, e um comando que falha ou é interrompido deixa o arquivo como estava;
- o `sqlite3` lê o `-wal` que a referência grava, com as mesmas contagens e as mesmas linhas numa consulta, e continua satisfeito depois de um checkpoint;
- oito consultas, com intervalos, um índice, agrupamento, ordenação e junções, devolvem as mesmas linhas nas peças e no `sqlite3`;
- uma tabela sem `STRICT` converte os valores pela afinidade como o `sqlite3`, uma `STRICT` recusa o que não cabe, na língua do aluno, e as soluções ligadas como suas peças fazem o mesmo;
- a conexão B lê o snapshot dela enquanto a A tem uma transação aberta, e um segundo escritor recebe `database is locked`;
- este banco e o `/usr/bin/sqlite3` dividem um arquivo no modo WAL: cada roteiro de Dois processos imprime o que diz nos dois idiomas, com o cabeçalho do `-shm` válido depois de cada passo, uma marca de leitura segura o checkpoint do `sqlite3`, a trava de escrita é vista pelo outro processo, o log recomeça com sais que o `sqlite3` lê, e os roteiros rodam iguais com as soluções como suas peças;
- com o log, todo corte dos três roteiros da Queda de energia sobrevive, e um corte no meio de um commit deixa arquivos que o `sqlite3` lê como ok; sem log, algum corte das inserções quebra;
- as quatro formas do `ALTER TABLE` deixam um arquivo que o `sqlite3` lê como ok, com as mesmas linhas, as linhas antigas leem o `DEFAULT`, e um `ALTER` recusado deixa o arquivo como estava;
- seis dos Desafios passam com as peças de referência, e o que vai além do curso não, até o planner comparar custos;
- o que as figuras desenham sai das peças, ou é comparado com o `sqlite3`;
- os dois idiomas têm os mesmos checkpoints, dicas, regras, testes e capítulos, o mesmo código inicial e a mesma solução fora os comentários, nenhum português no texto em inglês e nenhum inglês na prosa em português.

Três scripts de Node rodam as mesmas peças fora do app:

```bash
node tools/database/check.mjs varint
node tools/database/check.mjs tree/insert --lang pt -v
node tools/database/check.mjs crash/recovery
```

```bash
node tools/database/wrong.mjs
```

```bash
node tools/database/conform.mjs
```

O `check.mjs` roda os testes de um checkpoint contra a solução e contra o código inicial; os das partes seguintes começam com `tree/`, `query/`, `crash/` ou `closer/`. O `wrong.mjs` aplica cada resposta errada e confere que algum teste a pega. O `conform.mjs` roda nove cenários contra o `/usr/bin/sqlite3`, com milhares de inserções e remoções embaralhadas, linhas largas, um arquivo que o SQLite gravou, os comandos que o banco recusa, consultas com junção e agrupamento, um arquivo no modo WAL, o `ALTER TABLE` nos dois sentidos, com o texto do esquema e as recusas comparados letra por letra, e valores guardados e comparados em toda afinidade, em tabelas com e sem `STRICT`, e confere o `integrity_check` e o resultado das mesmas consultas nos dois.

## Como é construído

- [`Resources/database/js`](../../../Resources/database/js): `kernel.ts` (o disco com o cache de escrita e os syncs, o UTF-8, o cabeçalho do arquivo), `pieces.ts` (as peças de referência das partes 1 e 2, um trecho por checkpoint), `sql.ts` (o parser e o binder), `query.ts` (as peças da parte 3), `wal.ts` (as peças da parte 4), `closer.ts`, `alter.ts` e `shm.ts` (as peças da parte 5), `commands.ts` (as conexões e as transações), `processes.ts` (este banco como um processo entre outros) e `lab.ts` (o que o Banco de bolso, a Queda de energia e os Desafios leem).
- [`Resources/database/en`](../../../Resources/database/en) e [`pt`](../../../Resources/database/pt): o `checkpoint.json`, o `starter.ts` e o `tests.ts` de cada checkpoint, e as leituras.
- [`Sources/DatabaseCore`](../../../Sources/DatabaseCore): o motor em JavaScriptCore por trás dos laboratórios, a conferência com o `sqlite3`, e o `-shm` mapeado, as travas de byte e o processo do `sqlite3` de Dois processos.
- [`Sources/DatabaseUI`](../../../Sources/DatabaseUI): a Visão geral, o Banco de bolso e o inspetor dele, a vista do log, a Queda de energia, Dois processos, os Desafios, os desenhos da página e da árvore.
- [`Sources/PieceCore`](../../../Sources/PieceCore) e [`Sources/PieceUI`](../../../Sources/PieceUI): as telas de checkpoint, de testes e de leitura que este curso divide com o TCP, o Editor de texto, o Navegador e a Projeção 3D.
