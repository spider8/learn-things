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

## Verificar

- `node tools/database/check.mjs <checkpoint>` roda os testes de um checkpoint com a solução e
  com o código inicial, nos dois idiomas; `node tools/database/wrong.mjs` roda as respostas
  erradas; `node tools/database/conform.mjs` compara o motor com o `/usr/bin/sqlite3` em cinco
  cenários, com `integrity_check`.
- No app, `-route database/pocket -scenario demo` abre o Banco de bolso com uma tabela, um
  índice e alguns comandos já rodados, e `-test solution` liga Minhas peças com as soluções.
- **A tela da VM apaga, e a captura falha com "could not create image from window".** Mova o
  ponteiro na VM antes de fotografar. Um `caffeinate -d` de duas horas não bastou numa rodada de
  quatro minutos; o que segurou foi um `caffeinate -u -t 3` antes de cada `open` e de cada foto,
  que conta como uso e acende a tela. Rode o `fotos.sh` em primeiro plano: em segundo plano o
  `vmpal_exec` mata o processo quando termina. Para a janela de 2200×1300 caber, a tela da VM
  precisa ser fixa e maior (`2560x1440@1x`); devolva `window` no fim.
