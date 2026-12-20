<h1 align="center">Banco do zero</h1>

<p align="center"><em>da varint à B-tree, num arquivo que o SQLite abre</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Você escreve a metade de baixo de um banco de dados relacional, peça por peça, em TypeScript:<br>
os bytes de uma linha, a página de 4 KB, o pager, a B+tree da tabela e um índice.<br>
O arquivo que as suas peças gravam é um banco SQLite de verdade, e o <code>/usr/bin/sqlite3</code> confere.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
  <img src="https://img.shields.io/badge/SQLite-formato%20de%20arquivo-003B57?logo=sqlite&logoColor=white" alt="Formato de arquivo do SQLite">
</p>

Faz parte do [Learn Things](../../../README.pt-BR.md), nove cursos práticos num app de macOS.

![Banco de bolso: os comandos e os resultados à esquerda, o mapa das páginas do arquivo e a divisão de uma página à direita](../../screenshots/pt-BR/database.png)

## O que tem dentro

- **8 checkpoints** com 122 testes, em duas partes. Parte 1, o arquivo: varint, registro, página e pager. Parte 2, a árvore: cursor, inserir, remover e índice. Você escreve cada peça em TypeScript, dentro do app.
- **6 leituras**, três por parte, do que um banco promete ao que um banco de verdade tem além deste curso.
- **Banco de bolso:** um console de SQL pequeno sobre um arquivo no formato do SQLite. Depois de cada comando ele mostra, passo a passo, que páginas foram lidas, gravadas, divididas e liberadas, e desenha as páginas do arquivo e a árvore da tabela.
- **Minhas peças:** um seletor faz o Banco de bolso rodar com as peças que você escreveu no lugar das de referência.
- **Conferir com o SQLite:** abre o mesmo arquivo no `sqlite3` que vem no macOS, roda o `PRAGMA integrity_check` e compara quantas linhas cada tabela tem.
- **32 dicas**, quatro por checkpoint, uma de cada vez, e a peça de referência a um clique, depois de uma confirmação.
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

Um checkpoint tem uma leitura curta com as regras da peça, um enunciado que lista o que vem pronto e o que os testes cobram, um editor de TypeScript e os testes. **Testar** (⌘↩) roda tudo. Cada teste é uma lista de passos; um passo que falha mostra o valor esperado e o obtido, e uma exceção aponta a linha do seu arquivo.

![Checkpoint Página com a solução de referência: o editor, os testes passando, os passos do primeiro teste e a página desenhada por área](../../screenshots/pt-BR/courses/database/page.png)

No checkpoint Página, cada passo desenha a página como uma barra com as quatro áreas, cabeçalho, ponteiros, espaço livre e células, em bytes; quando a sua página difere da de referência, aparecem as duas. Na parte 2, os passos desenham a árvore nível por nível, com o número da página e as chaves de cada nó.

![Checkpoint Remover: os passos de um teste e a árvore que ele montou, uma raiz sobre as folhas](../../screenshots/pt-BR/courses/database/delete.png)

**Ver no laboratório** abre o Banco de bolso com as suas peças ligadas.

## Banco de bolso

Um console à esquerda e o arquivo à direita. Os comandos são um SQL pequeno, que um código pronto roda em cima das peças:

- `CREATE TABLE`, `STRICT`, com colunas `INTEGER`, `REAL` e `TEXT`, e `CREATE INDEX` de uma coluna
- `INSERT`, `SELECT` e `DELETE`, com `WHERE` de `=`, `<`, `<=`, `>` e `>=` ligados por `AND`, e `LIMIT` no `SELECT`
- `EXPLAIN QUERY PLAN`, com as mesmas palavras do SQLite: `SEARCH cliente USING INTEGER PRIMARY KEY (rowid=?)`, `USING INDEX` ou `SCAN`
- `.fill <tabela> <n>`, que insere de 1 a 100.000 linhas de exemplo de uma vez, para ver a árvore crescer

Embaixo de cada comando, o registro diz quantas páginas ele tocou, quantas leu do disco, quantas gravou e quantas dividiu. A barra de passos percorre o mesmo comando um evento por vez: a página já estava no cache, foi lida do disco, saiu do cache para abrir espaço, foi alocada, dividida ou liberada. O pager guarda 16 páginas na memória, então uma tabela grande mostra leituras de verdade.

![Banco de bolso com Minhas peças ligado: os comandos rodam nas oito soluções, e o inspetor mostra o cabeçalho do arquivo e a sqlite_schema](../../screenshots/pt-BR/courses/database/pocket-mine.png)

À direita, **Páginas** é o mapa do arquivo: cada página com o número, o tipo e a tabela ou o índice a que pertence, acesa quando o último comando passou por ela. Escolher uma mostra os 4.096 bytes dela divididos em cabeçalho, ponteiros, espaço livre e células. **Árvore** desenha a árvore da tabela ou do índice que você escolher, com os níveis e as folhas. O inspetor mostra o cabeçalho do arquivo (páginas, páginas livres, contador de mudanças, versão do esquema, cada um com o byte onde mora), a `sqlite_schema` com a página raiz de cada tabela e índice e, numa página escolhida, os bytes em hexadecimal e as células na ordem das chaves.

![A vista Árvore da tabela cliente depois dos comandos de exemplo: a raiz na página 2 sobre quatro folhas, cada uma com os rowids que guarda](../../screenshots/pt-BR/courses/database/tree.png)

**Referência** e **Minhas peças** trocam quem roda os comandos. Com **Minhas peças**, cada peça sua que passa em todos os testes entra no lugar da de referência, e um aviso diz quais estão em uso. Uma peça que não carrega deixa a referência no lugar e o aviso diz qual falhou; um comando que passa de 20 segundos, quase sempre um laço infinito numa peça, é interrompido. Um comando que falha não muda nada no arquivo.

**Conferir com o SQLite** grava uma cópia do arquivo, abre com o `/usr/bin/sqlite3`, roda o `PRAGMA integrity_check` e conta as linhas de cada tabela nos dois bancos. **Exportar…** salva o `.db`, para abrir no Terminal ou em outro programa.

![Conferir com o SQLite depois dos comandos de exemplo: o SQLite 3.54.0 leu todas as páginas, o integrity_check diz ok, e os dois bancos contam 401 clientes](../../screenshots/pt-BR/courses/database/sqlite.png)

## Leituras

| Parte | Leitura | Do que trata |
| --- | --- | --- |
| 1 | O que um banco promete | quatro promessas, o arquivo como contrato e as oito peças que cumprem as duas primeiras |
| 1 | Bytes, bits e hexadecimal | hexadecimal, máscaras e deslocamentos, big-endian, números negativos, `Uint8Array` e `DataView` |
| 1 | Páginas, e não linhas | por que um banco lê em blocos, o cabeçalho do arquivo, as quatro áreas de uma página, uma linha em bytes |
| 2 | Por que uma B+tree | páginas internas largas, linhas só nas folhas, divisões que fazem a árvore crescer por cima, o que a remoção faz |
| 2 | Índice é outra árvore | uma chave feita do valor e do rowid, duas descidas por linha, o que um índice custa em cada escrita |
| 2 | O que falta para um banco de verdade | journal e WAL, travas, páginas de overflow, `VACUUM`, o planner e a afinidade de tipos |

Onde o assunto encosta no curso de SQL, a leitura aponta para o capítulo dele sobre o PostgreSQL em vez de repetir.

## Visão geral

O curso abre num mapa das oito peças em duas camadas, a árvore em cima do arquivo e, embaixo das duas, as páginas de 4.096 bytes que o `sqlite3` lê. Cada peça aparece como sua (passa em todos os testes), em construção ou ainda de referência. Escolher uma mostra, no inspetor, o que você escreve nela, o capítulo, quantos testes passam e um botão para abri-la.

![Visão geral do Banco de dados: o mapa das oito peças em duas camadas e a peça escolhida no inspetor](../../screenshots/pt-BR/courses/database/overview.png)

## O que fica de fora

Linhas maiores que uma página (o limite é 4.061 bytes numa tabela e 1.002 numa chave de índice), inteiros acima de 2^53 − 1, a fusão de páginas meio vazias, o `VACUUM`, o log de transações e o lado da consulta: parser de SQL, junções e planner. A última leitura conta o que a maior parte disso acrescentaria e onde o curso de SQL mostra cada coisa no PostgreSQL. O formato permite cada uma dessas escolhas, por isso o SQLite lê os arquivos que o curso grava.

## Como é conferido

Os testes do Banco de dados no `swift test` conferem que:

- nos dois idiomas, cada solução de referência passa em todos os testes do checkpoint, e o código inicial falha num valor esperado, e não numa exceção;
- 83 respostas erradas plausíveis, de 6 a 16 por checkpoint, falham em pelo menos um teste nos dois idiomas;
- um laço infinito estoura o prazo só do teste em que roda;
- todo passo que desenha uma página ou uma árvore tem a forma que a tela espera;
- o arquivo que a referência grava passa no `integrity_check` do `/usr/bin/sqlite3` com as mesmas contagens de linhas, e as oito soluções, carregadas como peças suas, gravam o mesmo arquivo que a referência, byte a byte;
- o Banco de bolso abre um arquivo que o `sqlite3` gravou e o mantém válido depois de escrever nele, e um comando que falha ou é interrompido deixa o arquivo como estava;
- os dois idiomas têm os mesmos checkpoints, dicas, regras, testes e capítulos, o mesmo código inicial e a mesma solução fora os comentários, nenhum português no texto em inglês e nenhum inglês na prosa em português.

Três scripts de Node rodam as mesmas peças fora do app:

```bash
node tools/database/check.mjs varint
node tools/database/check.mjs tree/insert --lang pt -v
```

```bash
node tools/database/wrong.mjs
```

```bash
node tools/database/conform.mjs
```

O `check.mjs` roda os testes de um checkpoint contra a solução e contra o código inicial; os da parte 2 começam com `tree/`. O `wrong.mjs` aplica cada resposta errada e confere que algum teste a pega. O `conform.mjs` roda cinco cenários contra o `/usr/bin/sqlite3`, com milhares de inserções e remoções embaralhadas, linhas largas, um arquivo que o SQLite gravou e os comandos que o banco recusa, e confere o `integrity_check` e o resultado das mesmas consultas nos dois.

## Como é construído

- [`Resources/database/js`](../../../Resources/database/js): `kernel.ts` (o disco, o UTF-8, o cabeçalho do arquivo), `pieces.ts` (as peças de referência, um trecho por checkpoint), `commands.ts` (o SQL pequeno) e `lab.ts` (o que o Banco de bolso lê do arquivo).
- [`Resources/database/en`](../../../Resources/database/en) e [`pt`](../../../Resources/database/pt): o `checkpoint.json`, o `starter.ts` e o `tests.ts` de cada checkpoint, e as leituras.
- [`Sources/DatabaseCore`](../../../Sources/DatabaseCore): o motor em JavaScriptCore por trás do Banco de bolso e a conferência com o `sqlite3`.
- [`Sources/DatabaseUI`](../../../Sources/DatabaseUI): a Visão geral, o Banco de bolso e o inspetor dele, os desenhos da página e da árvore.
- [`Sources/PieceCore`](../../../Sources/PieceCore) e [`Sources/PieceUI`](../../../Sources/PieceUI): as telas de checkpoint, de testes e de leitura que este curso divide com o TCP, o Editor de texto e o Navegador.
