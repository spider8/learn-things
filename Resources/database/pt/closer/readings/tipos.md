## O valor tem o tipo

Na maioria dos bancos, o tipo de uma coluna é uma regra. No SQLite, quem tem tipo é o valor, e você já conhece esses tipos: são os tipos seriais do checkpoint do registro. Um registro guarda um NULL, um inteiro de 0 a 8 bytes (o 0 e o 1 ficam no próprio tipo), um real de 8, um texto ou um blob. Essas são as cinco **classes de armazenamento**, e nada no arquivo prende uma coluna a uma delas. Duas linhas da mesma tabela podem guardar um inteiro e um texto na mesma coluna, e o SQLite lê as duas sem reclamar.

Então para que serve o tipo em `CREATE TABLE person(age INTEGER)`? Ele dá à coluna uma **afinidade**: a classe que a coluna prefere. O SQLite lê o tipo com cinco regras, em ordem, e a primeira que bate decide:

```figure affinity-rules
As cinco regras em ordem, com os tipos que cada uma pega: a primeira que bate decide a afinidade, e as seguintes nem são tentadas.
```

As regras olham pedaços do nome porque o SQLite quis aceitar o `CREATE TABLE` de outros bancos como foi escrito. O preço são umas surpresas: `FLOATING POINT` contém `INT` e é uma coluna de inteiros, `CHARINT` também, e `STRING` não bate em nada e é NUMERIC. O tipo fica guardado exatamente como foi declarado, no SQL da `sqlite_schema`, e a afinidade é calculada de novo toda vez que o esquema é lido.

## Na entrada

Antes de um valor ser guardado, a afinidade da coluna tem a chance de convertê-lo:

- Uma coluna **TEXT** transforma números em texto. O inteiro 7 vira `'7'`, o real 7.5 vira `'7.5'`, e 1e20 vira `'1.0e+20'`, do jeito que o SQLite escreve reais.
- Uma coluna **INTEGER**, **REAL** ou **NUMERIC** transforma texto em número quando o texto inteiro é um número decimal, com espaços em volta permitidos: `'12'`, `' 3.5 '`, `'1e3'`. Um texto com qualquer outra coisa continua texto: `'12abc'`, `'0x10'`, `'1e'`, e o texto vazio.
- Uma coluna **BLOB** não converte nada.
- NULL nunca é convertido.

Nada é recusado. Uma coluna de temperatura que recebe `'n/a'` guarda `'n/a'`, e um programa que a lê recebe um texto onde esperava um número. É o acordo que o SQLite oferece: uma conversão que não muda nada importante acontece em silêncio, e o resto é problema do programa.

Uma coluna é mais rígida que as outras. A `INTEGER PRIMARY KEY` é o rowid, a chave da árvore B, e só pode ser um inteiro. Ela converte com a afinidade INTEGER, então `'6.0'` e `' 8 '` viram 6 e 8, e o que sobra sem ser inteiro falha com `datatype mismatch`.

## Antes de uma comparação

A afinidade também age quando dois valores são comparados, porque um texto e um número nunca são iguais. A ordem entre as classes é fixa: NULL, depois os números, com inteiros e reais misturados, depois os textos, e por último os blobs. É ela que o `ORDER BY` e os índices seguem. Sem conversão, `WHERE age = '30'` não acharia nada numa coluna de inteiros. Por isso, antes de comparar, o SQLite olha os dois lados. Um lado que é coluna tem a afinidade dela; um valor escrito na consulta, ou o resultado de uma conta, não tem nenhuma.

- Se algum lado tem afinidade INTEGER, REAL ou NUMERIC, o outro lado é convertido como uma coluna numérica o converteria.
- Se não, quando um lado é uma coluna TEXT e o outro não tem afinidade, o outro lado vira texto.
- Fora isso, nada muda.

Assim `age = '30'` acha o 30, e `name = 42`, numa coluna TEXT, acha o texto `'42'`. Comparações entre textos seguem a ordem dos bytes, então `name < 9` numa coluna TEXT põe `'10'` antes de `'9'`.

```figure affinity-converter
O que uma coluna faz com um valor na entrada e numa comparação: só quem é coluna converte o outro lado.
```

O banco de bolso converte só os valores escritos na consulta, antes de planejar. Isso basta para o índice: `age = '30'` vira `age = 30` e o índice de `age` pode ser usado. O SQLite de verdade também converte entre duas colunas e entre uma coluna e uma conta, linha por linha; o banco de bolso deixa esses casos como estão.

## STRICT

Em 2021 o SQLite ganhou as tabelas `STRICT`, para programas que querem a regra em vez da preferência. Uma tabela STRICT aceita só seis tipos, `INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB` e `ANY`, e recusa qualquer outro nome quando a tabela é criada. Todo valor ainda passa pela afinidade antes, então `'42'` numa coluna INTEGER é guardado como 42. O que ainda não cabe depois disso é recusado:

```text
cannot store TEXT value in INTEGER column person.age
```

Uma coluna REAL aceita inteiros, e `ANY` aceita tudo, sem converter: numa tabela STRICT, ANY tem afinidade BLOB. Fora do STRICT, uma coluna declarada `ANY` não bate em nenhuma regra e é NUMERIC.

## O que o banco de bolso deixa de fora

- **Blobs.** Os valores do banco de bolso são só NULL, números e texto, e o checkpoint do registro recusa o tipo serial de um blob. Uma coluna BLOB numa tabela STRICT recusa todo valor que não seja NULL.
- **Inteiros e reais.** O JavaScript tem um tipo só de número, então 3 e 3.0 são o mesmo valor. O banco de bolso guarda um real redondo como inteiro, e uma coluna TEXT recebe `'3'` onde o SQLite escreve `'3.0'`. O console mostra os números de colunas REAL com o ponto, como o `sqlite3` faz.
- **`typeof()` e `CAST`.** Os dois exigiriam que o avaliador soubesse a classe de armazenamento de cada valor.
- **Ordenações (collations).** Texto é comparado byte a byte. O SQLite também tem `NOCASE`, que ignora maiúsculas das letras ASCII, e `RTRIM`, que ignora espaços no fim, declarados numa coluna ou escritos numa comparação.
- **Inteiros grandes.** Passando de 2^53, os inteiros perdem os últimos algarismos, como em todo o JavaScript.
