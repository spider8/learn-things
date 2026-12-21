# Banco do zero: os tipos além do STRICT básico

Desenho de 20 de dezembro de 2026, com o trabalho já aprovado. Até a parte 4, o banco de bolso
tratava toda tabela como `STRICT`, com três tipos (`INTEGER`, `REAL`, `TEXT`), e não fazia nenhuma
das conversões que o SQLite faz. Este documento diz o que da página
[datatype3](https://www.sqlite.org/datatype3.html) entrou, onde, e o que ficou de fora e por quê.
Tudo o que está aqui foi conferido no `/usr/bin/sqlite3` 3.54.0 do macOS.

## O que entrou

| Assunto do datatype3 | Onde |
|---|---|
| afinidade a partir do tipo declarado, pelas cinco regras e na ordem delas | peça `typeAffinity` (checkpoint 17) |
| afinidade na entrada: TEXT escreve números como texto; INTEGER, REAL e NUMERIC leem números de um texto bem formado; BLOB não converte | peça `applyAffinity` (17), chamada pelo `INSERT` e pelo `UPDATE` |
| afinidade nas comparações: coluna numérica contra qualquer coisa, coluna TEXT contra um valor, duas colunas de texto | peça `compareAffinity` (17), usada pelo binder antes do planner |
| `STRICT` contra não-`STRICT`; os seis tipos do STRICT (`INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB`, `ANY`) e as mensagens do SQLite | parser (pronto), peça `storeValue` (17) e `Catalog` (9) |
| `ANY`: NUMERIC fora do STRICT, BLOB dentro | `typeAffinity` |
| `INTEGER PRIMARY KEY` com afinidade INTEGER e `datatype mismatch` | `storeValue` |
| tipo declarado com qualquer nome (`VARCHAR(20)`, `DECIMAL(10, 2)`, `DOUBLE PRECISION`) ou sem nenhum | parser (pronto) e `Catalog` (9) |
| reais escritos como texto do jeito do SQLite (`1.0e+20`, `10000000000000000.0`) | `numberText`, pronto no `sql.ts` |
| o console mostra `21.0` numa coluna REAL, como o `sqlite3` | `reals` no resultado do `SELECT`, `PocketView` |

## Decisões

1. **Um checkpoint novo, o 17, numa parte 5 nova.** Título "Afinidade" / "Affinity", id
   `affinity`, pasta `closer` (o `rawValue` da parte), quatro peças: `typeAffinity`,
   `applyAffinity`, `compareAffinity` e `storeValue`. A parte se chama "Mais perto do SQLite" /
   "Closer to SQLite"; os checkpoints 18 (ALTER TABLE) e 19 (processos) vêm depois dele. A
   referência fica num arquivo novo, `Resources/database/js/closer.ts`, depois do `wal.ts`.
2. **A peça existente ampliada é o `Catalog` (checkpoint 9).** O `createTable` ganha o terceiro
   parâmetro `strict`, o `TableInfo` ganha o campo `strict`, e `Column.type` vira o tipo declarado
   como foi escrito (`''` quando não há). O SQL gravado na `sqlite_schema` termina em ` STRICT` só
   numa tabela STRICT, e uma coluna sem tipo é só o nome. Um teste novo cobre a tabela sem STRICT, e
   duas respostas erradas novas cobrem o `STRICT` sempre e o `strict` perdido no `tables()`.
   Consequência: um catálogo escrito antes desta mudança não passa mais nos testes, e o laboratório
   volta à referência para ele, como já faz com qualquer peça que não passa.
3. **`CREATE TABLE` sem `STRICT` agora cria uma tabela comum**, com afinidade, como o `sqlite3`.
   Antes, toda tabela era STRICT de fato. O cenário 5 do `conform.mjs`, que esperava recusas numa
   tabela sem STRICT, passou a usar uma tabela STRICT.
4. **As conversões de comparação acontecem no binder, nos valores escritos na consulta.** O
   `foldAffinity` do `sql.ts` percorre a expressão e converte o literal do outro lado de uma coluna,
   antes do planner. Assim `age = '30'` vira `age = 30` e usa o índice, como no SQLite (conferido
   com `EXPLAIN QUERY PLAN`). Coluna contra coluna e coluna contra uma conta, que o SQLite converte
   linha a linha, ficam como estão. A leitura diz isso.
5. **Sem valores BLOB.** O `Value` do banco continua `null | number | string`. BLOB mudaria o
   registro, o `compareValues` e o console, e não ensina nada novo sobre afinidade. Uma coluna BLOB
   numa tabela STRICT recusa tudo o que o banco de bolso guarda.
6. **Sem `typeof()` nem `CAST`.** Os dois mexem no `evaluate` (checkpoint 10) e pedem a classe de
   armazenamento de cada valor, que o JavaScript não separa (ver 7).
7. **Um real redondo é um inteiro.** No JavaScript, 3 e 3.0 são o mesmo número. Numa coluna TEXT o
   banco de bolso guarda `'3'` onde o SQLite guarda `'3.0'`, e o STRICT diz `INT value` onde o
   SQLite diz `REAL value`. O console mostra as colunas de afinidade REAL com o ponto, pelo `reals`,
   para a tela bater com o `sqlite3`. Os testes e o cenário 9 usam reais com parte fracionária.
8. **Collations fora.** Só `BINARY`. `NOCASE` e `RTRIM` são explicados na leitura.
9. **Inteiros acima de 2^53 continuam virando reais**, como antes.
10. **O `numberText` pode diferir do SQLite no 17º algarismo** de um real como 1/3. Os casos dos
    testes e do console (até 15 algarismos, e os que pedem 17 para voltar ao mesmo número) batem.
11. **Uma leitura nova, `tipos`** ("Types the SQLite way" / "Tipos do jeito do SQLite"), capítulo
    do checkpoint 17. A seção "Tipos" da leitura `falta` passou a apontar para ela.
12. **O `DEFAULT` do `ADD COLUMN` (checkpoint 18) passa pela afinidade.** Ao juntar com o ALTER
    TABLE, o `addColumn` passou a conferir o `DEFAULT` com o `storeValue`, como a única coluna da
    tabela: numa tabela STRICT com linhas ele converte e recusa o que não cabe (`TEXT DEFAULT 3`
    entra como `'3'`, `REAL DEFAULT 'x'` dá `type mismatch on DEFAULT`); sem STRICT nada é recusado.
    O `tableRow` converte o `DEFAULT` pela afinidade ao ler uma linha antiga, então `INTEGER DEFAULT
    ' 8 '` se lê 8. Um teste novo no 18, uma resposta errada trocada e outra nova, e sete comandos
    `ALTER TABLE` no cenário 9 cobrem isso.
13. **Nenhuma tela nova.** O que muda na tela é o cartão da parte 5 e a camada nova no mapa das
    peças da Visão geral, o `.0` no console, e um roteiro `-scenario types` no Banco de bolso.

## Em aberto

- **Converter coluna contra coluna nas comparações.** Daria a resposta exata do SQLite em
  `WHERE a.texto = b.numero`. Recomendação: deixar de fora; pede afinidade em cada nó da expressão
  durante a execução, e mexe no `evaluate` do aluno.
- **`typeof()`.** É a ferramenta que o aluno usaria para ver a afinidade agindo. Recomendação: só
  junto com um `Value` que separe inteiro de real (por exemplo, inteiros como `bigint`), num
  checkpoint próprio; sem isso ela mentiria em `typeof(3.0)`.
- **BLOB de verdade.** Recomendação: só se um checkpoint futuro precisar (o ALTER TABLE e os
  processos não precisam).

## Como foi conferido

- `node tools/database/check.mjs closer/affinity` e `query/catalog`, nos dois idiomas: a solução
  passa em tudo e o código inicial falha em conferências.
- `node tools/database/wrong.mjs`: nove respostas erradas novas no 17 e duas no 9, todas pegas.
- `node tools/database/conform.mjs`, cenário 9: o mesmo roteiro no banco de bolso e num arquivo do
  `sqlite3`, com uma tabela sem STRICT de onze colunas tipadas e uma STRICT, 21 valores, chaves
  convertidas, `UPDATE`, índices, 16 consultas comparadas linha a linha, três planos, e a volta
  numa tabela que o próprio `sqlite3` criou com `varchar( 8 )` e `double`. Depois da junção com o
  ALTER TABLE, também `ADD COLUMN` com `DEFAULT` convertido nas duas tabelas e duas recusas na STRICT.
- `swift test --filter DatabaseCoreTests`, com `affinityConvertsAndStrictRefuses` rodando a
  referência e as soluções como peças do aluno.
