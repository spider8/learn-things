# Banco relacional do zero

Proposta de 15 de dezembro de 2026. Aprovada em 19 de dezembro com um corte: só as partes 1 e 2
(o arquivo e a árvore). A consulta e as transações ficam para depois, se ele pedir.

Um curso novo em que o aluno constrói a parte de baixo de um banco de dados relacional, peça por
peça, em TypeScript: dos bytes de uma linha até uma tabela com índice, guardadas em B+trees dentro
de um arquivo. É o irmão do TCP: cada peça tem enunciado, código inicial e testes, e a peça pronta troca a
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

Duas partes, 8 peças e 6 leituras. Cada peça usa só as anteriores, e as que o aluno ainda não fez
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

Leituras: *Por que uma B+tree*, *Índice é outra árvore* e *O que falta para um banco de verdade*
(consulta, transações, queda de energia: o que cada uma acrescentaria, e onde o curso de SQL mostra
isso no PostgreSQL).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 5 | `cursor` | descer da raiz à folha, achar uma chave, andar em ordem |
| 6 | `insert` | inserir e dividir; a raiz cresce sem mudar de número |
| 7 | `delete` | remover, tirar a folha vazia da árvore e devolver a página à lista de livres |
| 8 | `index` | a ordem entre valores de tipos diferentes e a árvore do índice, que guarda entradas também nas páginas internas |

**Simplificações, ditas na tela onde aparecem:** uma linha cabe numa página (sem páginas de
overflow: até 4.061 bytes na tabela e 1.002 no índice), inteiros até 2⁵³ − 1, sem fusão de páginas
meio vazias, sem `VACUUM`, sem log de transações (o arquivo é gravado inteiro a cada comando, e a
última leitura diz o que isso custa).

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

## Como é construído

- `DatabaseCore` e `DatabaseUI`, curso `database` no fim do `CourseID` (⌃⌘7), título "Database" e
  "Banco de dados", selo `DB`.
- **A mecânica de peças sai do TCP para um lugar comum** (`PieceCore` e `PieceUI`), como o `CodeCore`
  e o `CodeUI` fizeram com Rust, Go e Shell. O TCP passa a usá-la sem mudar de aparência; a fita e
  "Ver na rede" viram encaixes que cada curso preenche. Copiar deixaria duas versões do painel de
  testes na mesma janela.
- O motor fica em `Resources/database/js`: as peças de referência, a camada de comandos e o disco,
  que é um vetor de páginas em memória com o registro de cada leitura e gravação. O passo a passo do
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

## Fora do escopo

As partes 3 e 4 da proposta original, que podem virar uma continuação: parser do SQL, catálogo como
peça, operadores, junções, planner, log de transações (WAL), recuperação, leitores simultâneos e as
telas Queda de energia e Desafios. Também: servidor, vários processos no mesmo arquivo, `VACUUM`,
páginas de overflow e LSM.

## Decisões

Aprovadas em 19 de dezembro de 2026, com o escopo reduzido às partes 1 e 2:

1. **Formato do arquivo:** SQLite.
2. **Linguagem das peças:** TypeScript, rodando no app.
3. **Mecânica do TCP:** extraída para `PieceCore` e `PieceUI`, na fase 1.
4. **Protótipo do Banco de bolso:** sim, antes da tela; é a única pausa.
5. **Tamanho:** partes 1 e 2.

Tomadas depois, por causa do corte (a conferir no protótipo): sem a parte 3, o Banco de bolso aceita
um SQL pequeno executado pela referência, para o aluno ver as peças dele trabalhando com comandos de
verdade; a última leitura conta o que as partes 3 e 4 acrescentariam.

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
