## Do texto a uma árvore

Até aqui o console entendia um punhado de formatos de comando, cada um ligado a uma peça: um insert chamava o `insertRow`, uma busca pela chave chamava o cursor. Uma linguagem de consulta é diferente. `SELECT name FROM customer WHERE age > 30 ORDER BY name` diz qual é a resposta, e não como chegar nela, e a mesma resposta pode ser alcançada de vários jeitos que leem quantidades muito diferentes de páginas.

Por isso uma consulta passa por três etapas antes de ler qualquer linha. O **parser** transforma o texto numa árvore, o **binder** procura cada nome no catálogo e o troca por uma posição, e o **planner** decide como ler cada tabela. Só então o **executor** roda o plano, puxando linhas por operadores.

```
texto     SELECT name FROM customer WHERE age > 30
parse     select(
            items: [column name],
            from: customer,
            where: binary(>, column age, literal 30))
bind      coluna name → posição 1
          coluna age → posição 3
plano     SEARCH customer
            USING INDEX customer_age (age>?)
execução  IndexRange(customer_age, low 30)
          → busca na tabela → Project(name)
```

O parser e o binder vêm prontos neste curso. São longos mas não fundos: o parser é uma subida por precedência sobre os tokens, e o binder é um laço sobre as tabelas do FROM. As duas peças desta parte que mudam o que o banco consegue fazer são o catálogo, que diz ao binder o que existe, e o planner, que decide quanto a consulta custa.

## Um banco que se descreve

Um arquivo precisa dizer quais tabelas guarda, quais colunas elas têm e onde começam as árvores delas, e precisa dizer isso no mesmo formato de todo o resto, ou um leitor precisaria de um segundo formato só para isso. A resposta do SQLite é uma tabela: a `sqlite_schema`, cuja árvore sempre começa na página 1. Cada linha é uma tabela ou um índice, com cinco colunas.

```
type     'table'
name     'customer'
tbl_name 'customer'
rootpage 2
sql      'CREATE TABLE customer(
            id INTEGER PRIMARY KEY, …) STRICT'

type     'index'
name     'customer_age'
tbl_name 'customer'
rootpage 3
sql      'CREATE INDEX customer_age ON customer(age)'
```

Não há uma lista de colunas à parte. O único lugar onde elas estão escritas é a coluna `sql`, o comando que criou a tabela, e o SQLite o lê de novo toda vez que abre o arquivo. Isso guarda o esquema num lugar só e o deixa legível para qualquer coisa que saiba ler uma tabela, ao custo de um parse a cada abertura. Também explica as linhas com `sql` NULL: os índices que o SQLite cria sozinho para um `UNIQUE` ou para uma chave primária que não é o rowid não têm comando para guardar.

## A versão do esquema

Todo programa que abre o arquivo lê o esquema uma vez e guarda na memória. Se outro programa cria uma tabela depois, essa cópia fica velha. A **versão do esquema** (*schema cookie*), quatro bytes no deslocamento 40 do cabeçalho, é o contador que separa as duas: toda mudança no esquema a sobe em um, e um programa compara a versão que leu com a do arquivo antes de confiar na sua cópia. Quando são diferentes, ele lê a `sqlite_schema` de novo.

O catálogo desta parte sobe a versão a cada `createTable` e `createIndex`. Um programa que esquece de subir deixa um arquivo válido, e é esse o perigo: outra conexão continua planejando com o esquema antigo e pode procurar um índice que não está mais onde ela pensa.

## Regras no lugar de estatísticas

O planner precisa escolher um acesso para cada tabela sem lê-la. As regras dele são palpites simples sobre quantas páginas cada acesso lê, do melhor para o pior:

- Um intervalo de rowids é um seek na própria tabela: três ou quatro páginas, depois as linhas do intervalo, em ordem.
- Uma igualdade numa coluna com índice é um seek no índice e depois uma busca por entrada: as entradas são poucas, mas cada busca são três ou quatro páginas.
- Um intervalo num índice pode ser um punhado de entradas ou metade da tabela.
- A tabela inteira é toda folha, mas lida em ordem, sem mais nada.

Essa ordem é a simplificação do curso. O SQLite estima um custo para cada acesso mesmo sem estatísticas. Quando a consulta usa uma coluna só, ou um índice só, os dois concordam: as linhas que os testes esperam foram comparadas com o que o `EXPLAIN QUERY PLAN` imprime no SQLite 3.54, e o desempate também, que fica com o índice criado por último.

Eles se separam quando duas coisas competem. Em `WHERE age = 20 AND id < 50`, o curso lê o intervalo de rowids, e o SQLite usa o índice de `age` para os dois termos, `(age=? AND rowid<?)`, já que as entradas de uma mesma idade estão na ordem do rowid. Com um `ORDER BY` em outra coluna, o SQLite pode abrir mão de um intervalo para não ordenar. O resto também é mais simples aqui: o SQLite consegue andar num índice de trás para frente num `ORDER BY … DESC`, consegue pular a ordenação de um `GROUP BY` quando as linhas já chegam em ordem, e pode mudar a ordem das tabelas numa junção. O banco de bolso sempre ordena, sempre agrupa com uma ordenação, e mantém a ordem do FROM.

## O que o plano não vê

Uma regra escolhe um índice em `active` para `WHERE active = 1`, mesmo quando 99% das linhas estão ativas e ler a tabela seria mais rápido. Planners de verdade evitam isso com estatísticas: o `ANALYZE` conta quantas linhas cada valor de um índice tem, guarda as contagens na `sqlite_stat1`, e dali em diante o planner compara custos estimados. Os desafios do laboratório são montados para as regras acertarem, e os contadores mostram quantas páginas cada escolha leu de verdade, que é o número que as estatísticas tentam prever.

O curso de SQL lê planos do PostgreSQL no capítulo 15. O PostgreSQL sempre planeja com estatísticas, e os planos dele mostram o número estimado e o número real de linhas lado a lado, então um palpite errado fica visível na tela.
