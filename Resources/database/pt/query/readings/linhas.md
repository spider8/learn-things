## Uma árvore de operadores

O executor roda um plano como uma árvore de operadores, e todo operador responde às mesmas três chamadas: `open()`, `next()` e `close()`. A raiz recebe pedidos de linhas uma de cada vez; para responder, ela pede aos filhos, e assim por diante até as folhas, que leem páginas.

```figure operator-tree
Um plano como árvore: o `Project` pede ao `HashJoin`, que varre `customer` do lado de fora e lê `orders`, o lado de dentro, uma vez para uma tabela de hash. Cada `next()` pede uma linha, e só o que essa linha precisa é lido.
```

Nada nesse formato sabe quantas linhas existem. Um `Limit(10)` no topo de um plano sobre um milhão de linhas pede dez e para, e a varredura lá embaixo nunca fica sabendo que havia mais. É por isso que `SELECT * FROM big LIMIT 10` é rápido em qualquer banco: o custo é pago por linha puxada, e não por linha guardada.

Alguns operadores não conseguem responder antes de ver tudo. Um `Sort` precisa ler a entrada inteira antes de entregar a primeira linha, porque a última que entra pode ser a primeira que sai. Um `GroupBy` faz o mesmo, já que um grupo só está completo quando a entrada acaba. Esses são os operadores **bloqueantes**, e um plano com um deles lê a entrada inteira, diga o `LIMIT` o que disser. É também por isso que o planner se esforça tanto para achar um índice que já esteja na ordem do `ORDER BY`: andar no índice em ordem transforma uma ordenação bloqueante em nada.

## NULL é desconhecido

O SQL tem três valores de verdade: verdadeiro, falso e desconhecido, e NULL quer dizer desconhecido. Uma comparação com NULL é desconhecida, até `NULL = NULL`, porque dois valores desconhecidos podem ou não ser iguais. Aritmética com NULL dá NULL. O `AND` é falso assim que um dos lados é falso, seja qual for o outro; o `OR` é verdadeiro assim que um dos lados é verdadeiro. Só quando o lado conhecido não decide é que o desconhecido se espalha.

```figure null-truth-table
AND e OR com verdadeiro, falso e NULL: false AND NULL é false, true OR NULL é true, e nos outros casos com NULL a resposta é NULL.
```

O `WHERE` fica com uma linha só quando a condição dela é verdadeira, então ali o desconhecido se comporta como falso, e é daí que vêm as surpresas. `WHERE city <> 'Recife'` não devolve as linhas sem cidade, e `WHERE NOT (city = 'Recife')` também não. Para perguntar por NULL existe o `IS NULL`, que nunca é desconhecido. A mesma regra decide as junções: uma chave NULL não bate com nada, nem com outro NULL.

## Três jeitos de juntar

Uma junção junta cada linha de fora com as linhas de dentro que batem. A definição é um **laço aninhado**: para cada linha de fora, ler o lado de dentro inteiro e ficar com os pares que batem. Com 1.000 pedidos e 10.000 clientes são dez milhões de pares. Sempre funciona, e é o que o banco usa quando a condição não é uma igualdade.

Quando a condição é uma igualdade e a tabela de dentro tem um índice nessa coluna, ou a coluna é o rowid dela, cada linha de fora vira um seek: três ou quatro páginas em vez da tabela inteira. Essa é a **junção por índice**, e é o motivo para pôr um índice em toda coluna usada para juntar. O plano a escreve como `SEARCH orders USING INDEX orders_customer (customer=?)`, a mesma linha de uma busca por valor, porque é exatamente isso, uma vez por linha de fora.

Com uma igualdade e sem índice, uma **junção por hash** lê o lado de dentro uma vez e o guarda na memória, agrupado pelo valor da coluna. Cada linha de fora é respondida então por uma consulta na memória. O preço é memória para o lado de dentro inteiro, e por isso os bancos montam a tabela a partir do lado menor. O SQLite não tem junção por hash; sem índice ele monta um índice temporário sobre o lado de dentro durante a consulta, e o plano dele diz `AUTOMATIC INDEX`. O banco de bolso escreve a sua própria linha, `SEARCH orders USING HASH TABLE (customer=?)`, a única linha de plano deste curso que o SQLite nunca imprimiria.

## Agrupar

`GROUP BY city` guarda uma entrada por cidade diferente e entrega cada linha às agregações do seu grupo. `count(*)` conta linhas; todas as outras agregações pulam NULL, então `count(total)` conta as linhas em que `total` é conhecido, e `avg(total)` divide por essa contagem, e não pelo número de linhas. Um grupo cujos valores são todos NULL tem `sum` NULL, e não zero. Sem `GROUP BY` nenhum, a tabela inteira é um grupo, e a resposta tem uma linha mesmo com a tabela vazia: `SELECT count(*) FROM empty` é 0, e não nada.

O SQLite agrupa ordenando: ordena as linhas pela chave, depois passa por elas e fecha um grupo cada vez que a chave muda. Quando as linhas já chegam na ordem da chave, vindas de um índice, ele pula a ordenação. O `GroupBy` daqui guarda uma tabela de hash de grupos e ordena os grupos no fim, o que dá as mesmas linhas na mesma ordem.

## Contar páginas

O laboratório mostra, embaixo de cada consulta, quantas páginas ela leu. Esse número é o custo que o planner estava tentando adivinhar, e os desafios pedem consultas que fiquem dentro de um limite: uma busca por rowid em quatro páginas, uma busca por nome em oito, uma junção que lê cada tabela uma vez. Cada um roda uma consulta fixa sobre as suas peças, em tabelas de até 100.000 linhas, e passa quando o seu planner escolhe um acesso que fica dentro do limite e os seus operadores dão as mesmas linhas da referência. É esse o ponto desta parte: o mesmo SQL pode ler quatro páginas ou quatro mil, e a diferença é decidida antes de ler a primeira linha.

O curso de SQL acompanha os mesmos operadores no PostgreSQL, no capítulo 15, com o `EXPLAIN ANALYZE` mostrando quanto tempo cada um levou. O PostgreSQL tem as três junções e escolhe entre elas com estatísticas; os nomes nos planos dele, Nested Loop, Hash Join e Merge Join, são os operadores desta parte e mais um.
