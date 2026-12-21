# Banco relacional do zero

Proposta de 15 de dezembro de 2026. Aprovada em 19 de dezembro com um corte: só as partes 1 e 2
(o arquivo e a árvore). As partes 3 e 4 (a consulta e a queda) foram pedidas em 20 de dezembro e
estão desenhadas abaixo, com as decisões tomadas para elas no fim.

Um curso em que o aluno constrói um banco de dados relacional, peça por peça, em TypeScript: dos
bytes de uma linha até uma tabela com índice, guardadas em B+trees dentro de um arquivo; depois a
consulta que roda em cima delas e o log que faz o arquivo sobreviver a uma queda de energia. É o irmão do TCP: cada peça tem enunciado, código inicial e testes, e a peça pronta troca a
de referência num laboratório onde o banco inteiro roda.

O que o curso tem de próprio: **o arquivo que o banco do aluno grava é um arquivo SQLite de
verdade.** O `sqlite3` que vem no macOS o abre, confere e consulta. A prova de que a peça funciona
não é só o teste do app: é um banco que está em bilhões de aparelhos aceitando o arquivo dele.

## Por que não é o curso de SQL de novo

O SQL ensina a usar o PostgreSQL e, nos capítulos 14, 15 e 19 a 24, a *ler* o que ele faz por dentro
(`EXPLAIN`, `pageinspect`, MVCC). Lá o aluno observa; aqui ele escreve. Onde o assunto encosta, a
leitura aponta para o capítulo do outro curso em vez de repetir:

| Aqui se constrói | Lá já se explica |
|---|---|
| página e linha em bytes | SQL 22 (storage) |
| B+tree, divisão de página | SQL 14 e 23 |
| página de índice, chave + rowid | SQL 14 e 23 |

Há também um contraste que ensina: o PostgreSQL guarda a linha num heap e os índices apontam para
ela; o SQLite guarda a linha na própria B+tree da tabela, pela chave `rowid`. Quem faz os dois cursos
vê duas respostas para o mesmo problema.

## O que o código tem hoje

Conferido na revisão `35d3b82`:

- **O TCP já tem a mecânica de "peças".** 12 checkpoints (6 de TCP, 6 de HTTP), cada um com
  `checkpoint.json`, `starter.ts` e `tests.ts`; a solução sai de um arquivo de referência só
  (`stack.ts`, `http.ts`). O `harness.ts` roda cada teste com a peça do aluno e com a de referência,
  e a tela compara as duas passo a passo.
- **Essa mecânica está presa ao TCP.** `PieceTests.swift` é uma extensão de `NetworkRunner`, o
  `harness.ts` cita as 15 peças pelo nome, e `CheckpointSession`, `CheckpointView`, `TestPanel`,
  `CheckpointInspector`, `ReadingView` e `ProgressStore` são internos do `TCPUI` (perto de 1.700
  linhas). Só três pontos são de rede de fato: a fita do Reassembler, "Ver na rede" e o ramo
  `isHTTP`.
- **TypeScript roda sem instalar nada**: o `sucrase.js` de `Resources/shared` tira os tipos e o
  JavaScriptCore do sistema executa, com prazo pelo `Watchdog`.
- **Registros**: `CourseID` tem seis casos e `legacySupportFolder` não aceita curso sem app antigo.

### O que foi provado antes deste texto

Um motor descartável de cerca de 100 linhas (fora do repositório), conferido com o
`/usr/bin/sqlite3` 3.54.0 deste Mac:

| Pergunta | Resultado |
|---|---|
| O SQLite aceita uma B+tree gravada por JavaScript, com divisões? | Sim: 20.000 linhas, 258 páginas, `integrity_check` = `ok`, busca pela chave certa |
| Aceita um índice nosso e o usa? | Sim, com uma folha: `SEARCH t USING INDEX i (b=?)`. Índice com divisão ainda não foi testado |
| Recupera uma transação do nosso WAL? | Sim; e com o WAL cortado 50 bytes antes do fim, ignora a transação incompleta |
| Uma folha meio vazia depois de `DELETE` atrapalha? | Não |
| E uma folha totalmente vazia? | **Sim**: ele acha uma linha pelo rowid, mas `SELECT count(*)` e qualquer consulta que percorre a tabela param com `database disk image is malformed` (conferido em 19/12). A peça de `DELETE` precisa tirar a folha vazia da árvore e devolver a página |
| É rápido o bastante? | 20.000 inserções em 0,14 s com JIT e 1,8 s sem, no `jsc` do sistema. Falta medir dentro do app |

O `JSContext` não tem `TextEncoder`: a conversão para UTF-8 vem pronta no motor.

## O curso

Quatro partes, 16 peças e 10 leituras. Cada peça usa só as anteriores, e as que o aluno ainda não fez
são as de referência: dá para começar por qualquer uma.

### Parte 1: O arquivo

Leituras: *O que um banco promete* (o que falta a um CSV), *Bytes, bits e hexadecimal* (o que as
peças pedem de JavaScript de baixo nível, com um número feito à mão para cada ideia) e *Páginas, e
não linhas*.

| # | Peça | O que o aluno escreve |
|---|---|---|
| 1 | `varint` | inteiros de 0 a 2⁵³ − 1 em 1 a 8 bytes, ida e volta |
| 2 | `record` | a linha em bytes: cabeçalho de tipos e valores, com `NULL`, inteiro, real e texto |
| 3 | `page` | a página de 4 KB: ponteiros crescem de um lado, células do outro; inserir, remover, compactar |
| 4 | `pager` | ler e gravar páginas com memória limitada: cache, página suja, quem sai quando enche; alocar e liberar páginas pela lista de livres |

### Parte 2: A árvore

Leituras: *Por que uma B+tree* e *Índice é outra árvore*. (Até 20 de dezembro esta parte terminava
com *O que falta para um banco de verdade*; a leitura mudou para o fim da parte 4, com o mesmo id.)

| # | Peça | O que o aluno escreve |
|---|---|---|
| 5 | `cursor` | descer da raiz à folha, achar uma chave, andar em ordem |
| 6 | `insert` | inserir e dividir; a raiz cresce sem mudar de número |
| 7 | `delete` | remover, tirar a folha vazia da árvore e devolver a página à lista de livres |
| 8 | `index` | a ordem entre valores de tipos diferentes e a árvore do índice, que guarda entradas também nas páginas internas |

**Simplificações, ditas na tela onde aparecem:** uma linha cabe numa página (sem páginas de
overflow: até 4.061 bytes na tabela e 1.002 no índice), inteiros até 2⁵³ − 1, sem fusão de páginas
meio vazias, sem `VACUUM`. Sem log, o `flush` grava as páginas direto no arquivo; a parte 4 mostra o
que isso custa numa queda e acrescenta o log.

### Parte 3: A consulta

Leituras: *De texto a plano* (do SQL à árvore de comando, o catálogo que mora no próprio arquivo, e
o planner que escolhe por onde ler contando páginas) e *Uma linha de cada vez* (o modelo de
iteradores, a lógica de três valores do `NULL`, junções e agrupamento).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 9 | `catalog` | o `CREATE TABLE` e o `CREATE INDEX` como linhas da `sqlite_schema`: alocar a raiz, gravar a linha, subir a versão do esquema, e ler as colunas de volta do SQL guardado |
| 10 | `operators` | `evaluate` com a lógica de três valores, e os iteradores `Filter`, `Project`, `Sort` e `Limit`, todos com `open`, `next` e `close` |
| 11 | `join` | junção por laço (`NestedLoopJoin`) e por tabela de hash (`HashJoin`), e o agrupamento (`GroupBy`) com `count`, `sum`, `min`, `max` e `avg` |
| 12 | `planner` | `planAccess`: varrer, buscar pelo rowid ou usar um índice (e quando o índice cobre a consulta e quando ele dispensa a ordenação); `planJoin`: rowid, índice, hash ou laço para a tabela de dentro |

O parser vem pronto (`sql.ts`): tokens, comandos e expressões por precedência, devolvendo uma árvore
que as peças recebem já com cada coluna trocada pela posição dela na linha. Os acessos que as peças
de leitura fazem (varrer pelo `Cursor`, um intervalo de rowid, um intervalo de índice pelo
`IndexCursor`, uma busca por linha) também vêm prontos: o planner escolhe, eles executam.

**O SQL que o banco entende a partir daqui:** `CREATE TABLE`, `CREATE INDEX`, `INSERT`, `SELECT`
(colunas e expressões, `JOIN … ON`, `WHERE` com `AND`, `OR`, `NOT`, `IS NULL`, comparações e
aritmética, `GROUP BY` com as cinco agregações, `ORDER BY` com `ASC` e `DESC`, `LIMIT`), `UPDATE`,
`DELETE`, `EXPLAIN QUERY PLAN`, e na parte 4 `BEGIN`, `COMMIT`, `ROLLBACK` e dois `PRAGMA`.

**Simplificações da parte 3:** junções só internas e na ordem do `FROM` (o SQLite reordena); sem
subconsultas, `HAVING`, `DISTINCT`, junção externa e funções além das cinco agregações; comparações
entre tipos pela ordem do formato (`NULL`, números, texto), sem as conversões de afinidade; `ORDER BY
… DESC` sempre ordena, porque o cursor não anda para trás; o planner segue regras na ordem do
SQLite sem estatísticas, e não estima custo.

### Parte 4: A queda

Leituras: *O que o disco garante* (cache de escrita, `fsync`, página cortada ao meio, journal de
rollback contra WAL), *Muitos leitores, um escritor* (snapshots, o único escritor, por que o
checkpoint para no leitor mais antigo) e *O que falta para um banco de verdade* (a leitura que
fechava a parte 2, reescrita: o que ainda falta depois das quatro partes).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 13 | `wal` | a soma de verificação do WAL (palavras de 32 bits, big-endian ou little-endian) e `walAppend`: o cabeçalho de 32 bytes, um quadro de 24 + 4.096 bytes por página, o último marcado como commit, e o `sync` no fim |
| 14 | `recovery` | `walOpen`: ler o WAL depois de uma queda, conferir cabeçalho, sal e soma de cada quadro, e ficar só até o último commit inteiro; `walFind`: o quadro mais novo de uma página até um limite |
| 15 | `backfill` | `walCheckpoint`: copiar as páginas do WAL de volta para o arquivo do banco até um limite, `sync` no banco, e recomeçar o WAL quando tudo foi copiado e ninguém lê |
| 16 | `snapshot` | `beginRead`, `endRead`, `beginWrite`, `endWrite` e `checkpointLimit`: cada leitor vê o banco de quando começou, só um escreve, o segundo recebe "database is locked", e o checkpoint não passa do leitor mais antigo |

O WAL é o do SQLite, byte a byte: o `sqlite3` abre o banco com o `-wal` que o aluno gravou e recupera
o mesmo que a peça de recuperação recupera, e a peça de recuperação lê um WAL que o próprio `sqlite3`
gravou. O índice do WAL (o `-shm` do SQLite) fica na memória; o `sqlite3` o refaz a partir do `-wal`.

**Simplificações da parte 4:** um processo só, com as conexões dentro dele; o checkpoint copia até
onde pode e recomeça o WAL quando tudo foi copiado (os modos `PASSIVE` e `RESTART` juntos); dentro de
uma transação explícita, um comando que falha desfaz a transação inteira, e não só o comando; o
modo sem log continua existindo, porque é o que as partes 1 e 2 usam e porque é ele que a tela Queda
de energia quebra.

## O Banco de bolso

O equivalente da Rede de bolso. Um console de comandos em cima e o arquivo embaixo: o mapa das
páginas, a árvore da tabela ou do índice escolhido, e os bytes da página aberta, com cada região
identificada (cabeçalho, ponteiros, espaço livre, células). Depois de cada comando, o aluno avança
página por página e vê quais foram lidas, gravadas, divididas e liberadas. Um seletor troca
"referência" por "minhas peças".

Os comandos são um SQL pequeno, executado por uma camada de referência que não é peça do aluno:
`CREATE TABLE` (tabelas `STRICT`, tipos `INTEGER`, `REAL` e `TEXT`), `CREATE INDEX` de uma coluna,
`INSERT`, `SELECT` com `WHERE` por igualdade ou intervalo na chave ou numa coluna com índice, e
`DELETE` com o mesmo `WHERE`. Há também `.fill <tabela> <n>`, que insere `n` linhas de exemplo de uma
vez, para ver a árvore crescer sem digitar mil comandos.

- **Conferir com o SQLite** abre uma cópia do arquivo com o SQLite do sistema, roda o
  `integrity_check` e compara o resultado da mesma consulta nos dois bancos.
- **Exportar…** grava o `.db`, para abrir no Terminal ou em outro programa.

### O que o Banco de bolso ganha com as partes 3 e 4

- **O SQL da parte 3**, executado pelas peças `catalog`, `operators`, `join` e `planner` (do aluno
  com Minhas peças ligado). O plano aparece em linhas, como o `EXPLAIN QUERY PLAN` do `sqlite3`.
- **Conferir com o SQLite** passa a rodar também a última consulta no `sqlite3` e comparar as linhas
  (na ordem, quando há `ORDER BY`; como conjunto, quando não há), e leva o `-wal` junto do arquivo.
- **`PRAGMA journal_mode = WAL`** liga o log; `PRAGMA journal_mode = OFF` copia tudo de volta e
  desliga; `PRAGMA wal_checkpoint` copia o que dá. O mapa marca as páginas que têm versão mais nova
  no WAL, e uma terceira vista, **WAL**, lista os quadros: página, commit, sal, soma, e quais já foram
  copiados de volta.
- **Duas conexões, A e B**, no modo WAL: um seletor no console escolhe quem roda o comando. `BEGIN`
  numa e `INSERT` na outra mostram o snapshot; dois escritores mostram o "database is locked".
- **Exportar…** grava também o `-wal` ao lado, quando ele tem quadros.

## Queda de energia

Uma tela nova (rota `crash`). Um de três roteiros prontos (três transferências entre contas,
cinquenta inserções que dividem páginas, transferências com um checkpoint no meio) roda com o disco gravando cada operação: gravar uma
página do banco, acrescentar um quadro ao WAL, `sync` de cada arquivo. A lista de operações aparece
em ordem; o aluno escolhe depois de qual a energia acaba, se as gravações que ainda não passaram por
um `sync` se perdem (o cache do disco) e se a última gravação chega só pela metade. O banco reabre
com as peças em uso, e a tela diz quantas transações tinham sido confirmadas, se o banco reabriu na
última delas (ou uma à frente, com a que estava a caminho inteira) e se nada pela metade apareceu; o
`sqlite3` diz se os arquivos estão íntegros.

O mesmo roteiro roda no modo sem log e no modo WAL: no primeiro, alguns pontos de corte deixam
árvores quebradas, um índice fora de dia com a tabela ou dinheiro que sumiu; no segundo, nenhum. **Todos os pontos** roda cada corte
com cada escolha e conta quantos sobrevivem. O disco é um modelo determinístico: nada depende do
relógio nem da sorte.

## Desafios

Outra tela nova (rota `challenges`). O banco inteiro, com as peças do aluno, contra um orçamento de
páginas lidas, que é determinístico, e não de tempo. Cada desafio monta os dados com a referência,
esvazia o cache e mede só a parte do aluno:

1. **Uma linha entre 100 mil**: `WHERE id = …` em até 4 páginas lidas (cursor e planner).
2. **Pelo nome**: a mesma busca por uma coluna com índice, em até 8.
3. **Os dez primeiros**: `ORDER BY id LIMIT 10` sem ler a tabela toda (o planner dispensa a ordenação
   e o `Limit` para de pedir linhas).
4. **Uma junção que lê cada tabela uma vez**: uma junção por igualdade sem índice, em até as páginas
   das duas tabelas mais uma (a junção por hash, escolhida pelo planner).
5. **Sobreviver a todos os pontos**: o roteiro da Queda de energia, em todo ponto de corte, com o WAL,
   a recuperação e o checkpoint do aluno.

## Como é construído

- `DatabaseCore` e `DatabaseUI`, curso `database` no fim do `CourseID` (⌃⌘7), título "Database" e
  "Banco de dados", selo `DB`.
- **A mecânica de peças sai do TCP para um lugar comum** (`PieceCore` e `PieceUI`), como o `CodeCore`
  e o `CodeUI` fizeram com Rust, Go e Shell. O TCP passa a usá-la sem mudar de aparência; a fita e
  "Ver na rede" viram encaixes que cada curso preenche. Copiar deixaria duas versões do painel de
  testes na mesma janela.
- O motor fica em `Resources/database/js`: o disco (`kernel.ts`), que é um vetor de páginas em
  memória com o registro de cada leitura, gravação e `sync`, e o arquivo do WAL; as peças de
  referência, uma parte por arquivo (`pieces.ts` para as partes 1 e 2, `query.ts`, `wal.ts`); o
  parser e a execução prontos (`sql.ts`); a camada de comandos (`commands.ts`); e o que as telas
  perguntam (`lab.ts`). O passo a passo do
  Banco de bolso lê esse registro; nada é animado à mão.
- O SQLite entra pela biblioteca do sistema (`import SQLite3`), no app e nos testes. Nada a instalar.
- Os testes do repositório conferem, além do que o TCP já cobra (soluções, respostas erradas,
  paridade de idiomas): todo arquivo gravado pela referência passa no `integrity_check`, inclusive
  depois de muitas inserções e remoções em ordem aleatória, e toda consulta dá o mesmo resultado no
  nosso banco e no SQLite.
- Os checkpoints não voltam na revisão espaçada (`.never`), como no TCP: cada um leva horas.
- Busca, marcadores, anotações, histórico, Explicar e os dois idiomas entram pelo contrato do
  `CourseHost`.

## Fases

Cada uma fecha com a suíte verde, conferência na VM, commit e push.

1. **Extração.** `PieceCore` e `PieceUI` com o TCP em cima, sem mudança visível. Capturas de antes e
   depois.
2. **Motor e peça 1.** O banco de referência das duas partes e a camada de comandos, conferidos
   contra o SQLite (índice com divisão e remoções incluídos). O curso registrado no app, com `varint`
   e a primeira leitura: o molde de tom dos outros.
3. **Protótipo do Banco de bolso** no Claude Design. É a única pausa: ele vê antes da tela ser
   construída.
4. **Parte 1** (`record`, `page`, `pager`) e o Banco de bolso com o mapa e os bytes das páginas.
5. **Parte 2** (`cursor`, `insert`, `delete`, `index`) e a árvore no Banco de bolso.
6. **Fechamento.** READMEs, capturas, `PLANO.md`, gotchas e os textos que dizem "seis cursos".

As partes 3 e 4, pedidas em 20 de dezembro, sem pausa entre as fases (cada uma fecha com `swift
build`, testes e commit; a VM no fim, com todas as telas novas):

7. **Motor.** `sql.ts` (parser e execução), as oito peças de referência em `query.ts` e `wal.ts`, o
   disco com `sync` e registro de operações, e a camada de comandos refeita em cima das peças,
   conferida contra o `sqlite3` (resultados, planos, WAL nos dois sentidos).
8. **Parte 3**: os quatro checkpoints, as duas leituras e as respostas erradas.
9. **Parte 4**: os quatro checkpoints, as três leituras (a última reescrita) e as respostas erradas.
10. **Telas**: o Banco de bolso (plano, WAL, conexões, conferência da consulta), Queda de energia e
    Desafios, com argumentos de abertura para cada estado.
11. **Fechamento**: página do curso, READMEs, gotchas, e a conferência na VM.

## Fora do escopo

Servidor, espera por trava (busy timeout, travas que bloqueiam) entre processos, `VACUUM`,
páginas de overflow, LSM, o journal de rollback como peça (a leitura o explica; a peça é o WAL),
junção externa, subconsultas e estatísticas para o planner (`ANALYZE`). Dos tipos, ficam de fora os
valores blob, `typeof()`, `CAST` e as ordenações além de `BINARY`; a afinidade e o `STRICT` entraram
na parte 5.

## Decisões

Aprovadas em 19 de dezembro de 2026, com o escopo reduzido às partes 1 e 2:

1. **Formato do arquivo:** SQLite.
2. **Linguagem das peças:** TypeScript, rodando no app.
3. **Mecânica do TCP:** extraída para `PieceCore` e `PieceUI`, na fase 1.
4. **Protótipo do Banco de bolso:** sim, antes da tela; é a única pausa.
5. **Tamanho:** partes 1 e 2.

Tomadas depois, por causa do corte (a conferir no protótipo): sem a parte 3, o Banco de bolso aceita
um SQL pequeno executado pela referência, para o aluno ver as peças dele trabalhando com comandos de
verdade; a última leitura conta o que as partes 3 e 4 acrescentariam. Com as partes 3 e 4, as duas mudaram: o SQL passa
pelas peças da parte 3, e a última leitura fecha o curso.

### Partes 3 e 4 (20 de dezembro)

1. **O parser vem pronto; o catálogo é peça.** A proposta tinha os dois. Ler SQL é escrever um
   parser por precedência, que o curso de Parsers ensina a fundo (Pratt), e a sintaxe do SQL é mais
   ruído do que ideia. O catálogo é o que faz um arquivo ser um banco: o esquema guardado como linhas
   da própria `sqlite_schema` e relido pelo SQL que o criou, que é o que o SQLite faz ao abrir.
2. **Quatro peças por parte**, como nas partes 1 e 2. A proposta tinha cinco na parte 3 e duas na
   parte 4; a parte 4 ficou com quatro porque o WAL tem quatro ideias que se separam bem (gravar,
   recuperar, copiar de volta, isolar), cada uma com o seu teste contra o `sqlite3`.
3. **Junção por hash, e não o índice automático do SQLite.** O SQLite, sem índice na coluna, monta
   um índice temporário (`AUTOMATIC COVERING INDEX`). A tabela de hash ensina a mesma coisa (ler a
   tabela de dentro uma vez só) com metade do código; a linha do plano é nossa e a leitura diz isso.
4. **A ordem das tabelas é a do `FROM`.** Reordenar junções é o assunto mais caro de um planner e
   pediria estatísticas. O planner do curso escolhe o acesso de cada tabela, o método de cada junção
   e se a ordenação pode ser dispensada; nos planos de uma tabela só, as linhas saem iguais às do
   `sqlite3`, e um teste confere isso.
5. **WAL, e não o journal de rollback.** O `sqlite3` recupera o nosso WAL (provado antes da
   proposta), e o mesmo mecanismo dá o commit atômico e os leitores que não esperam o escritor. O
   journal de rollback fica na leitura *O que o disco garante*.
6. **O WAL grava as somas em big-endian e lê as duas ordens.** O SQLite grava na ordem da máquina (no
   Mac, little-endian, magic `0x377f0682`); o formato aceita as duas. Gravar em big-endian mantém o
   curso inteiro numa ordem só; ler as duas deixa a recuperação abrir um WAL que o `sqlite3` gravou.
7. **O modo sem log continua sendo o padrão.** As partes 1 e 2 e o Banco de bolso que já existe
   gravam direto no arquivo, e mudar isso mudaria o que o aluno vê nas peças já feitas. O WAL liga
   com o mesmo `PRAGMA` do SQLite, e a Queda de energia compara os dois modos lado a lado.
8. **Conexões no mesmo programa.** Duas conexões no console mostram o snapshot e o escritor único
   sem processos nem locks de arquivo. O teste do repositório roda o mesmo roteiro com duas conexões
   do SQLite de verdade e compara.
9. **O disco da Queda de energia é um modelo.** Cada gravação vai para um cache e só fica no disco
   com `sync`; um corte pode perder o que não passou por `sync` e rasgar a última gravação. É o modelo
   que o SQLite assume do sistema de arquivos, sem relógio nem sorte, e assim cada ponto de corte dá
   sempre o mesmo resultado.
10. **Desafios por páginas lidas, não por tempo.** Tempo depende da máquina; páginas lidas, não. O
    orçamento de cada desafio é o que a solução de referência lê com folga pequena, e uma solução
    que funciona mas lê demais (a junção por laço, a ordenação desnecessária) passa do orçamento.
11. **A última leitura muda de parte.** *O que falta para um banco de verdade* fechava a parte 2
    contando o que as partes 3 e 4 trariam; agora fecha o curso, com o mesmo id (o progresso e os
    marcadores guardam o id), e conta o que ainda fica de fora.

## Revisão de conteúdo (20 de dezembro)

Uma passada pelas 8 peças e pelas leituras, nos dois idiomas, com três perguntas: o enunciado diz
tudo o que os testes cobram, os testes cobram tudo o que o enunciado diz, e o que o texto afirma
sobre o SQLite confere com o `sqlite3` desta máquina ou com a documentação do formato.

- **Testes.** 38 respostas erradas novas (de 45 para 83). 36 delas passavam em todos os testes de
  antes: um `getVarint` que lia um nono byte de 7 bits, um `removeCell` sem conferir a posição, um
  `flush` que esvaziava o cache, uma divisão que cortava pelo número de células e não pelos bytes,
  uma página interna vazia que se juntava à irmã mesmo quando ela podia emprestar um filho. Os
  testes novos conferem em que página cada célula foi parar, montam à mão árvores de três níveis
  para a remoção e olham as páginas sujas depois de um comando recusado.
- **Banco de bolso.** O `DELETE` numa tabela com índice lia o campo `path` do cursor de índice, que
  o enunciado nunca pediu. Com Minhas peças ligado e um cursor que guardasse a posição de outro
  jeito, todo `DELETE` falhava. A camada de SQL agora percorre as páginas do índice por conta
  própria.
- **Enunciados.** Cada um ganhou a lista do que vem pronto (tipos num bloco de código, funções com
  uma linha cada), as regras que só os testes sabiam (o cursor novo, o `false` que não suja página,
  o corte exato da divisão, quando a irmã empresta e quando se junta) e, nas três peças da árvore,
  um plano numerado no lugar do parágrafo corrido. A primeira dica de cada peça deixou de entregar
  a resposta.
- **Leitura nova.** *Bytes, bits e hexadecimal*, antes do varint: byte e hexadecimal, `&`, `|`,
  `<<` e `>>>` com a armadilha dos 32 bits, big-endian, complemento de dois, `Uint8Array` e
  `DataView`.
- **Fatos corrigidos.** A referência lia o nono byte de uma varint como mais 7 bits, e no SQLite
  ele tem 8: o curso para em 8 bytes e recusa o nono; o SQLite faz busca binária nos ponteiros, as
  peças do curso olham um por um; o MIDI usa o mesmo esquema de varint e o Protocol Buffers a
  ordem contrária (o UTF-8 saiu da comparação); um cursor troca de folha umas 25 mil vezes num
  milhão de linhas, e não "alguns milhares"; só no modo padrão o `VACUUM` é o único jeito de
  encolher o arquivo; a documentação do formato diz, sim, que só a raiz de uma tabela vazia pode
  ficar sem células.

O que ficou como estava, de propósito: os testes da remoção conferem que cada chave interna separa
os filhos, e não o valor exato dela; e uma peça pode chamar um ajudante da referência que o
enunciado não lista (o `split` na inserção, por exemplo), porque as peças rodam no mesmo contexto.
Esconder os ajudantes por checkpoint é uma mudança no `PieceCore`, fora deste curso.

Os tipos além do STRICT básico, na parte 5 (checkpoint 17): [banco-do-zero-tipos.md](banco-do-zero-tipos.md).
O ALTER TABLE, na parte 5 (checkpoint 18), tem o próprio desenho em [banco-do-zero-alter.md](banco-do-zero-alter.md).
Vários processos no mesmo arquivo, com o `-shm` e as travas de byte: [banco-do-zero-processos.md](banco-do-zero-processos.md).
