## Do texto a uma árvore

Até aqui o console entendia um punhado de formatos de comando, cada um ligado a uma peça: um insert chamava o `insertRow`, uma busca pela chave chamava o cursor. Uma linguagem de consulta é diferente. `SELECT name FROM customer WHERE age > 30 ORDER BY name` diz qual é a resposta, e não como chegar nela, e a mesma resposta pode ser alcançada de vários jeitos que leem quantidades muito diferentes de páginas.

Por isso uma consulta passa por três etapas antes de ler qualquer linha. O **parser** transforma o texto numa árvore, o **binder** procura cada nome no catálogo e o troca por uma posição, e o **planner** decide como ler cada tabela. Só então o **executor** roda o plano, puxando linhas por operadores.

```figure query-stages
Uma consulta do texto às linhas: o parser monta a árvore, o binder troca `name` pela posição 1 e `age` pela posição 3, o planner escolhe o índice de `age`, e o executor roda `IndexRange`, `Filter` e `Project`.
```

O parser e o binder vêm prontos neste curso. O parser é uma subida por precedência sobre os tokens, a mesma que o curso de Parsers constrói no capítulo sobre Pratt, e o binder é um laço sobre as tabelas do FROM. As duas peças desta parte que mudam o que o banco consegue fazer são o catálogo, que diz ao binder o que existe, e o planner, que decide quanto a consulta custa.

## Um banco que se descreve

Um arquivo precisa dizer quais tabelas guarda, quais colunas elas têm e onde começam as árvores delas, e precisa dizer isso no mesmo formato de todo o resto, ou um leitor precisaria de um segundo formato só para isso. A resposta do SQLite é uma tabela: a `sqlite_schema`, cuja árvore sempre começa na página 1. Cada linha é uma tabela ou um índice, com cinco colunas.

```figure schema-rows
Duas linhas da `sqlite_schema`: a tabela `customer`, cuja árvore começa na página 2, e o índice `customer_age`, da mesma tabela, cuja árvore começa na página 3. A coluna `sql` guarda o comando que criou cada um.
```

Não há uma lista de colunas à parte. O único lugar onde elas estão escritas é a coluna `sql`, o comando que criou a tabela, e o SQLite o lê de novo toda vez que abre o arquivo. Isso guarda o esquema num lugar só e o deixa legível para qualquer coisa que saiba ler uma tabela, ao custo de um parse a cada abertura. Também explica as linhas com `sql` NULL: os índices que o SQLite cria sozinho para um `UNIQUE` ou para uma chave primária que não é o rowid não têm comando para guardar.

## A versão do esquema

Todo programa que abre o arquivo lê o esquema uma vez e guarda na memória. Se outro programa cria uma tabela depois, essa cópia fica velha. A **versão do esquema** (*schema cookie*), quatro bytes no deslocamento 40 do cabeçalho, é o contador que separa as duas: toda mudança no esquema a sobe em um, e um programa compara a versão que leu com a do arquivo antes de confiar na sua cópia. Quando são diferentes, ele lê a `sqlite_schema` de novo.

O catálogo desta parte sobe a versão a cada `createTable` e `createIndex`. Um programa que esquece de subir deixa um arquivo válido, e é esse o perigo: outra conexão continua planejando com o esquema antigo e pode procurar um índice que não está mais onde ela pensa.

## Quanto custa cada acesso

Um planner compara os acessos pelo número de páginas que cada um deve ler. Varrer a tabela custa todas as páginas dela, seja qual for a condição. Usar um índice custa a descida até a primeira entrada, as folhas do índice que guardam o intervalo e, para cada entrada achada, uma página da tabela. Quando o índice cobre a consulta, essa última parte some.

Tome uma tabela de um milhão de linhas, 41 por página, e um índice na coluna `g`, cujos valores estão espalhados pela tabela. Cada folha do índice guarda umas 375 entradas. A consulta `WHERE g < 10` quer 10.000 linhas:

| acesso | conta | páginas |
|---|---|---|
| varrer a tabela | todas as páginas | 24.444 |
| índice em `g` | 2 de descida + 27 folhas + 10.000 linhas | 10.029 |
| índice que cobre | 2 de descida + 27 folhas | 29 |

O `sqlite3` rodando essa consulta leu 24.444, 9.564 e 27. A busca pelo índice sai um pouco mais barata que a conta porque algumas páginas ainda estavam no cache quando foram pedidas de novo.

A fração das linhas que passa na condição se chama **seletividade**. Multiplicada pelo número de linhas da tabela, ela dá a **cardinalidade**, quantas linhas o acesso entrega. Com `g < 10` a seletividade é 1% e o índice ganha; com `g < 50` ela é 5%, e o índice lê 48.007 páginas, o dobro da tabela inteira. A virada sai da própria conta: a varredura gasta uma página a cada 41 linhas da tabela, e o índice, uma página por linha achada. O índice perde quando a consulta quer mais de uma linha em cada 41, uns 2,4% da tabela.

```figure access-cost-crossover
Páginas lidas conforme a consulta quer mais linhas: o índice ganha até uns 2,4% da tabela, e daí em diante varrer é mais barato. Com menos linhas por página, a virada vai para a direita.
```

Uma página por linha é o que se paga quando as linhas achadas estão espalhadas. Se elas estão juntas, uma página serve para várias. Numa igualdade, as entradas de um mesmo valor estão na ordem do rowid, e as buscas percorrem a tabela numa direção só. Num índice em `active`, uma coluna que vale 1 em 99% de 200.000 linhas, `WHERE active = 1` lê 5.210 páginas pelo índice e 4.777 na varredura: o índice perde, mas por pouco.

## Regras no lugar de estatísticas

Para fazer essa conta é preciso saber quantas linhas a condição deixa passar, e o planner decide antes de ler a primeira. O planner do curso não estima. Ele segue uma ordem fixa, do acesso que costuma ler menos para o que costuma ler mais:

- Um intervalo de rowids é um seek na própria tabela: a descida, depois só as folhas do intervalo, em que toda linha interessa.
- Uma igualdade numa coluna com índice costuma achar poucas entradas, e cada uma custa uma página da tabela.
- Um intervalo num índice pode ser um punhado de entradas ou metade da tabela.
- A tabela inteira é toda folha, mas lida em ordem, sem mais nada.

Essa ordem é a simplificação do curso. O SQLite estima um custo para cada acesso mesmo sem estatísticas. Quando a consulta usa uma coluna só, ou um índice só, os dois concordam: as linhas que os testes esperam foram comparadas com o que o `EXPLAIN QUERY PLAN` imprime no SQLite 3.54, e o desempate também, que fica com o índice criado por último.

Eles se separam quando duas coisas competem. Em `WHERE age = 20 AND id < 50`, o curso lê o intervalo de rowids, e o SQLite usa o índice de `age` para os dois termos, `(age=? AND rowid<?)`, já que as entradas de uma mesma idade estão na ordem do rowid. Com um `ORDER BY` em outra coluna, o SQLite pode abrir mão de um intervalo para não ordenar. O resto também é mais simples aqui: o SQLite consegue andar num índice de trás para frente num `ORDER BY … DESC`, consegue pular a ordenação de um `GROUP BY` quando as linhas já chegam em ordem, e pode mudar a ordem das tabelas numa junção. O banco de bolso sempre ordena, sempre agrupa com uma ordenação, e mantém a ordem do FROM.

## O que o plano não vê

Um planner que compara custos troca a ordem fixa por uma estimativa, e ela vale o que ele sabe sobre os dados. Sem estatísticas, o SQLite chuta: supõe que uma igualdade num índice comum acha 10 linhas e que um intervalo aberto de um lado pega um quarto da tabela.

O comando `ANALYZE` lê os índices e guarda duas contas de cada um na tabela `sqlite_stat1`: quantas linhas ele tem e quantas, em média, dividem o mesmo valor. A média já separa um índice em `email`, com uma linha por valor, de um em `active`, com 100.000. Ela não vê que um dos dois valores de `active` tem 198.000 linhas e o outro, 2.000. Para isso é preciso contar por valor: o PostgreSQL guarda os valores mais comuns com a frequência de cada um, e o SQLite faz algo parecido só quando é compilado com `STAT4`, o que o `sqlite3` do macOS não é.

```figure estimate-active
A média diz 100.000 linhas para os dois valores; só a contagem por valor vê que um tem 198.000 e o outro, 2.000.
```

Um intervalo pede outra estatística, o **histograma**: os limites que partem a coluna em grupos com a mesma quantidade de linhas, de onde sai a fração que fica abaixo de um valor. O PostgreSQL guarda um, e a `sqlite_stat1` não. Sem ele, um intervalo que pega 1% da tabela e um que pega 50% parecem iguais. Na tabela de um milhão de linhas, já com o `ANALYZE` rodado, o `sqlite3` responde a `WHERE g < 500` pelo índice e lê 479.387 páginas no lugar de 24.444, vinte vezes mais.

Contar cada coluna ainda deixa um erro de fora: as colunas que andam juntas. Se 2% das linhas têm `cidade = 'Recife'` e 4% têm `estado = 'PE'`, o planner multiplica as duas frações e espera 0,08% da tabela. Toda linha do Recife é de Pernambuco, e a resposta certa é 2%, vinte e cinco vezes mais linhas.

O banco de bolso erra onde as regras dele erram, e os contadores do laboratório mostram quantas páginas cada escolha leu de verdade, o número que as estatísticas tentam prever. O desafio "Um quinto da tabela" foi montado para a ordem fixa perder, e deixa uma estimativa por histograma à mão do seu planner. O capítulo 15 do curso de SQL lê planos do PostgreSQL, que mostram o número estimado e o número real de linhas lado a lado: ali um palpite errado fica visível na tela.
