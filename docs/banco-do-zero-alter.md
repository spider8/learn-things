# Banco do zero: ALTER TABLE

Proposta de 20 de dezembro de 2026, junto com os tipos de coluna (checkpoint 17) e os processos que
dividem o arquivo (checkpoint 19), as três da parte 5, *Mais perto do SQLite*. O pedido já veio
aprovado: as decisões abaixo foram tomadas pela recomendação de cada uma, e o que está aqui foi
construído.

O objetivo: o banco do curso muda o esquema de uma tabela que já tem linhas, do jeito que o SQLite
muda no próprio arquivo. `ALTER TABLE … RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` e `DROP COLUMN`
rodam no Banco de bolso, o `sqlite3` lê o arquivo depois de cada um (`integrity_check` = `ok`, as
mesmas linhas), e o texto que fica na `sqlite_schema` é o mesmo que o SQLite escreveria, letra por
letra.

## O que o SQLite faz

Conferido na documentação (`lang_altertable.html`) e rodando o `/usr/bin/sqlite3` 3.54.0 deste Mac:

- **As colunas só existem no texto.** O `sql` da `sqlite_schema` é o único lugar onde uma coluna tem
  nome; uma linha é uma lista de valores por posição. Por isso `RENAME TO`, `RENAME COLUMN` e `ADD
  COLUMN` editam o texto e não tocam em nenhuma linha. O SQLite edita pelos tokens, não por busca e
  troca: renomear `city` não muda `city_index` nem um texto `'city'`.
- **`RENAME TO`** troca o nome no `CREATE TABLE` e põe o nome novo entre aspas
  (`CREATE TABLE "client"(…)`), troca `name` e `tbl_name` da linha da tabela, e em cada índice da
  tabela o `tbl_name` e o nome depois do `ON` (também entre aspas). Um índice automático, sem SQL,
  muda de nome: `sqlite_autoindex_p_1` vira `sqlite_autoindex_q_1`. A página raiz não muda. Recusa
  um nome que outra tabela ou índice já usa, comparado sem caixa, inclusive o próprio: `there is
  already another table or index with this name: X`.
- **`RENAME COLUMN`** troca o token do nome na definição da coluna e em cada `CREATE INDEX` da tabela
  sobre ela. O nome novo sai sem aspas quando é simples e o antigo não tinha aspas; com aspas quando
  o antigo tinha (`"a b"` → `"ab"`) ou quando o novo precisa (`"my col"`, `"select"`). Recusa uma
  coluna que não existe e um nome que outra coluna já tem; mudar só a caixa do próprio nome é aceito.
- **`ADD COLUMN`** copia a definição como foi escrita (espaços de dentro inclusive, os do fim não)
  para antes do `)` que fecha a lista de colunas, com `, ` na frente. Nenhuma linha é regravada: um
  registro tem no cabeçalho quantos valores guarda, e uma linha antiga simplesmente termina antes; ao
  ler, o campo que falta vale o `DEFAULT` da coluna, ou `NULL`. Daí as restrições: a coluna não pode
  ser `PRIMARY KEY` nem `UNIQUE` (as linhas antigas precisariam de um valor e de uma entrada de
  índice), `NOT NULL` exige um `DEFAULT` que não seja `NULL`, e o `DEFAULT` precisa ser constante.
  O `DEFAULT` passa pela afinidade da coluna como um valor inserido (o `storeValue` do checkpoint
  17). Numa tabela `STRICT` com linhas, o convertido tem de caber no tipo da coluna (`type mismatch on
  DEFAULT`); sem `STRICT` nada é recusado; **com a tabela vazia o SQLite não confere**, e a recusa vem no primeiro `INSERT` que
  usar o padrão. O formato chama isso de *schema format 2* (byte 44 do cabeçalho): linhas da mesma
  tabela com números de colunas diferentes. Os arquivos do curso já nascem no formato 4.
- **`DROP COLUMN`** tira a definição do texto com a vírgula que a ligava à vizinha (a de antes; na
  primeira coluna, a de depois) e **regrava cada linha** sem o valor, porque os valores seguintes
  andam uma posição. Recusa a `PRIMARY KEY` (`cannot drop PRIMARY KEY column: "id"`), a única coluna
  (`cannot drop column "x": no other columns exist`) e uma coluna usada por um índice (`error in
  index i after drop column: no such column: c`), nessa ordem.
- **Cada `ALTER` sobe a versão do esquema (byte 40) em um**, como cada `CREATE`. O contador de
  mudanças (byte 24) sobe no commit, como em qualquer gravação.

## Decisões

1. **Uma peça nova, o checkpoint 18 `alter`, na parte 5, e não o catálogo estendido.**
   Recomendação seguida. O ALTER mora com o catálogo no assunto (o SQLite o separa em `alter.c`), mas
   estender o checkpoint 9 tem dois custos: dobra uma peça que já é das mais longas, e reabre um
   checkpoint que o aluno pode ter resolvido, com testes novos falhando no código que antes passava.
   O `alter` usa o catálogo pronto (`Catalog`, `tableRow`) e as peças da árvore para regravar linhas.
   O aluno escreve `renameTable`, `renameColumn`, `addColumn` e `dropColumn`. A referência mora num
   arquivo próprio, `Resources/database/js/alter.ts`, carregado depois do `wal.ts`.

2. **O checkpoint 9 muda numa linha e ganha um teste.** O `createIndex` lia o valor de cada linha
   com `cursor.record()[position]`; numa linha anterior a um `ADD COLUMN`, isso é `undefined`, e o
   índice novo sobre a coluna acrescentada guardaria lixo. A referência passa a usar `tableRow`, que
   o `sql.ts` já tinha e agora completa o campo que falta com o `DEFAULT`; o enunciado diz isso, e um
   teste monta uma linha curta à mão. Um aluno que já resolveu o catálogo volta a ver um teste
   falhando, e o Banco de bolso usa a referência no lugar da peça dele até ele corrigir: é o caminho
   seguro (a alternativa era um índice com chaves erradas no laboratório).

3. **O texto é editado pelos tokens, e o aluno escreve isso.** O `tokenize` do `sql.ts` devolve cada
   token com a posição no texto; o aluno acha as definições de coluna (o que está entre o primeiro
   `(` e o `)` que o fecha, cortado nas vírgulas de fora de outros parênteses) e troca ou remove
   trechos. Cortar o texto nas vírgulas, ou trocar por `replace`, é a resposta errada que os testes
   pegam (`DEFAULT 'a, b'`, uma tabela `city` com um índice `city_index`).

4. **`DEFAULT` entra, só por `ADD COLUMN`.** Sem ele, o `ADD COLUMN` ensinaria só a metade: que a
   linha antiga lê `NULL`. Com ele, o valor que as linhas antigas leem não está nelas, está no texto
   do esquema, e o `sqlite3` lê o mesmo. O parser aceita `DEFAULT` seguido de um número com ou sem
   sinal, um texto ou `NULL` (o necessário para reler o que o `ADD COLUMN` grava). O `CREATE TABLE`
   do Banco de bolso recusa `DEFAULT` com uma mensagem: o catálogo (checkpoint 9) reescreve o `CREATE`
   a partir das colunas, e um catálogo de aluno que não soubesse do `DEFAULT` o perderia calado. Um
   `INSERT` que não cita uma coluna usa o `DEFAULT` dela.

5. **O `DEFAULT` é conferido como o SQLite confere: só com linhas na tabela.** Recomendação seguida,
   depois de ver o `sqlite3` aceitar `INTEGER DEFAULT 'x'` numa tabela vazia. A conferência é a do
   resto do curso (`TEXT` quer texto, `INTEGER` inteiro, `REAL` número), sem as conversões de
   afinidade: o SQLite aceita `INTEGER DEFAULT '7'` numa tabela com linhas, o curso recusa. A
   leitura diz isso.

6. **`DROP COLUMN` regrava tirando e pondo cada linha.** Recomendação seguida. O SQLite sobrescreve
   cada registro no lugar; no curso, `deleteRow` e `insertRow` com o mesmo rowid fazem o mesmo com as
   peças que o aluno já tem, depois de ler todas as linhas (um cursor não sobrevive à árvore mudando
   embaixo dele). Uma linha mais curta que a coluna removida fica como está, e a peça devolve quantas
   regravou; o console mostra o número.

7. **Mensagens do SQLite, com duas simplificações.** As recusas são as do `sqlite3`, conferidas no
   `conform.mjs` lado a lado. As duas exceções: coluna inexistente é `no such column: c` (o SQLite
   põe aspas), e o nome repetido no `RENAME COLUMN` é `duplicate column name: c` (o SQLite diz
   `error in table t after rename: duplicate column name: c`). O `localize` do `sql.ts` traduz todas.

8. **Fora:** `NOT NULL`, `UNIQUE`, `CHECK`, chaves estrangeiras, gatilhos e visões (que o SQLite
   também reescreve num `RENAME`), `DEFAULT` com expressão, o modo legado
   (`legacy_alter_table`) e as aspas em palavras reservadas além das que o nome pede (`"select"`): o
   curso põe aspas quando o nome antigo tinha ou quando o novo não é letras, dígitos e `_`.

## No app

- **Checkpoint 18 `alter`**, parte 5, com enunciado, código inicial, testes e dicas nos dois idiomas,
  e as respostas erradas em `WrongAnswers.json`. "Ver no laboratório" abre o Banco de bolso.
- **Leitura `alter-esquema`** (*Mudar o esquema no lugar*): por que o nome de uma
  coluna só existe no texto, o registro que termina antes, o `DEFAULT` que mora no esquema, o
  formato 2, o que o `DROP COLUMN` custa, e como o PostgreSQL faz o mesmo (catálogo à parte, o
  `attmissingval` do `ADD COLUMN` com padrão), apontando para o curso de SQL.
- **Banco de bolso:** os quatro comandos, a mensagem de cada um (quantas linhas o `DROP COLUMN`
  regravou), uma sugestão de `ALTER TABLE … ADD COLUMN` na lista e `-scenario alter`, que roda o
  roteiro de exemplo, acrescenta uma coluna com `DEFAULT`, insere uma linha nova e renomeia uma
  coluna. A vista Páginas mostra as linhas antigas com menos valores que a nova.
- **Testes:** os do checkpoint (com a solução e o código inicial, nos dois idiomas), as respostas
  erradas, o cenário 8 do `conform.mjs` (o mesmo roteiro no curso e no `sqlite3`, com a
  `sqlite_schema` comparada letra por letra, a versão do esquema, as linhas, um arquivo que o SQLite
  alterou lido pelo curso e alterado de novo, e dez recusas com a mesma mensagem nos dois), e
  `AlterTests.swift` no `DatabaseCoreTests`, que confere o Banco de bolso com o `sqlite3` pelo app.

## Achado no caminho

O `/usr/bin/sqlite3` do macOS cria arquivos com 12 bytes reservados no fim de cada página (byte 20
do cabeçalho). As peças do curso não leem esse byte: num arquivo criado pelo `sqlite3`, uma página
refeita do zero (divisão, remoção que reconstrói) põe células nesses 12 bytes, e o `integrity_check`
reclama (`Offset 4088 out of range 1945..4080`). Não é do ALTER, e o conserto mexe na peça `page`;
fica registrado em `docs/gotchas/database.md`. O cenário 8 começa o arquivo do SQLite pelo arquivo
vazio do curso, como o cenário 4 já fazia.
