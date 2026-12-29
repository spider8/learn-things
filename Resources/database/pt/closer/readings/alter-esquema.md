## Um nome mora num lugar só

Renomeie uma coluna numa planilha e cada célula embaixo dela guarda o valor; só o cabeçalho muda. Uma tabela do SQLite funciona igual, pelo mesmo motivo: um registro guarda os valores por posição, e nada numa linha diz a que coluna um valor pertence. Os nomes existem em exatamente um lugar do arquivo inteiro, a coluna `sql` da `sqlite_schema`.

```figure schema-rename
As duas linhas da `sqlite_schema` para `customer`: os nomes das colunas só estão escritos no `sql` de cada uma. O `RENAME COLUMN` troca `city` por `town` nos dois textos, e o `RENAME TO`, o nome da tabela nas duas linhas.
```

Por isso `ALTER TABLE customer RENAME COLUMN city TO town` é, neste exemplo, a edição de dois textos, o da tabela e o do índice, e `RENAME TO client` a edição da linha da tabela e das linhas dos índices dela. As páginas raiz ficam, as árvores ficam, e uma tabela de um milhão de linhas é renomeada tão rápido quanto uma vazia.

A edição é feita nos tokens, os mesmos que o parser lê. Uma busca e troca de `city` mudaria também `cust_city`, uma coluna chamada `city_code` e um DEFAULT `'city'`. O SQLite lê o esquema inteiro, descobre a que coluna cada nome se refere e troca todos os tokens que são ela: na tabela, nos índices, nas restrições, nas views e nos gatilhos. As peças deste curso só têm tabelas e índices, e nelas o nome aparece uma vez em cada texto. Renomear uma tabela também põe o nome novo entre aspas duplas, `CREATE TABLE "client"(…)`, para que qualquer nome, até um com espaço, volte a passar pelo parser.

## Uma linha que termina antes

Acrescentar uma coluna não poderia sair de graça do mesmo jeito, parece: cada linha precisa de mais um valor. A resposta do SQLite é que não precisa. Um registro começa com um cabeçalho que lista um tipo serial por valor, e o cabeçalho tem o próprio tamanho, então quem lê sempre sabe quantos valores um registro tem. Uma linha gravada antes do `ADD COLUMN` simplesmente tem menos.

```sql
CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT) STRICT
INSERT INTO customer VALUES (1, 'ana')
ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0
INSERT INTO customer VALUES (2, 'bia', 1)
```

```figure short-record
Os dois registros, byte a byte: o gravado antes do `ADD COLUMN` termina no `name`, e o `vip` que ele lê é o DEFAULT do esquema; o gravado depois tem o próprio.
```

Quando um registro termina antes de uma coluna, o valor é o DEFAULT da coluna, e o DEFAULT está no texto do esquema, não na linha. O cabeçalho do arquivo tem um número para isso, o formato de esquema: o 2 permite linhas da mesma tabela com números diferentes de valores, e o 3 permite que os que faltam tenham um DEFAULT diferente de NULL. Arquivos novos usam o formato 4, que inclui os dois, no SQLite desde 2012 e neste curso.

As regras do `ADD COLUMN` saem todas dessas linhas antigas. A coluna nova não pode ser a `PRIMARY KEY` nem `UNIQUE`, porque as linhas antigas precisariam de um valor ou de uma entrada de índice agora mesmo. Não pode ser `NOT NULL` com padrão NULL, porque as linhas antigas leriam NULL. O padrão precisa ser uma constante, porque ele é lido depois, talvez muitas vezes. O padrão passa pela afinidade da coluna como um valor inserido, então `TEXT DEFAULT 3` se lê `'3'`. Numa tabela `STRICT` com linhas, o padrão convertido precisa caber no tipo da coluna, senão uma linha antiga leria um valor que a tabela nunca poderia guardar; o SQLite só confere isso quando há linhas, e este curso faz o mesmo.

## O único que paga

O `DROP COLUMN` é a exceção. Os valores são achados pela posição, então remover a terceira de quatro colunas move a quarta uma casa para trás em todo registro que a tem. O SQLite lê cada linha e grava de novo sem o valor, dentro do ALTER, o que numa tabela grande demora tanto quanto copiá-la.

```figure drop-column
`DROP COLUMN city`: a definição sai do texto da tabela, e em toda linha o `age` passa da posição 3 para a 2.
```

As recusas protegem o resto do esquema. A `INTEGER PRIMARY KEY` é o próprio rowid; a única coluna de uma tabela deixaria uma tabela sem nenhuma; e uma coluna que um índice usa deixaria um índice cujo comando não passa mais pelo parser. O SQLite confere esta última lendo o esquema de novo depois da edição, e por isso a mensagem dele diz `error in index cust_city after drop column: no such column: city`.

## Avisar as outras conexões

Todo ALTER muda o esquema, e toda mudança no esquema soma um à versão no byte 40 do cabeçalho, exatamente como um `CREATE`. Uma conexão que leu o esquema antes compara a versão que guardou com a do arquivo, vê a diferença e lê a `sqlite_schema` de novo; sem isso, ela continuaria procurando uma coluna pelo nome velho. O contador de mudanças no byte 24 sobe com o commit, como em qualquer gravação.

## No Banco de bolso

Crie uma tabela e encha, `CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)` e `.fill customer 300`, depois rode `ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0` e um `INSERT` com um valor para ela. Em **Páginas**, as células das linhas antigas ainda mostram três valores e a nova quatro, enquanto um `SELECT` mostra quatro para todas. O `DROP COLUMN` diz quantas linhas regravou, e **Conferir com o SQLite** abre o resultado no `sqlite3`.

## O outro jeito: o PostgreSQL

O PostgreSQL guarda uma linha por coluna na tabela do catálogo `pg_attribute`, cada uma com um número, e uma linha gravada se refere às colunas por esse número. Isso muda os custos. Remover uma coluna só a marca como removida no catálogo, e os valores antigos ficam nas linhas até cada uma ser gravada de novo. Desde a versão 11, acrescentar uma coluna com padrão constante guarda o padrão no catálogo, como o SQLite guarda no texto, e nenhuma linha é regravada. O curso de SQL mostra que formas de ALTER TABLE regravam uma tabela no PostgreSQL, e que lock cada uma pede, no capítulo 2.
