## Uma pergunta que a tabela não responde

A árvore da tabela acha uma linha pelo rowid em três ou quatro leituras de página. Pergunte a ela quais clientes se chamam `'ana'` e ela não tem o que oferecer: os nomes estão dentro dos registros, sem ordem nenhuma, então o único jeito é ler todas as folhas. Numa tabela de um milhão de linhas, é a varredura de 25.000 páginas que a árvore existe para evitar.

Um **índice** é uma segunda árvore, ordenada pela coluna que você quer procurar. Ele não guarda as linhas, só o bastante para achá-las.

## A chave é o valor e o rowid

Cada entrada de um índice sobre `name` é um registro com dois valores: o nome e o rowid da linha que o tem.

```figure index-entries
As mesmas cinco linhas duas vezes: no índice pelo nome, na tabela pelo rowid. O rowid de cada entrada leva à linha dela, e as duas entradas `'ana'` só ficam vizinhas no índice.
```

O rowid no fim tem dois papéis. Ele faz toda entrada ser única, mesmo quando dez linhas têm o mesmo nome, e assim a árvore nunca precisa decidir onde entra uma repetida. E ele é o caminho de volta até a linha: o índice responde "quais rowids têm `'ana'`", e a tabela responde o resto.

Para achar todas as `'ana'`, o cursor faz `seek(['ana'])`. Uma chave mais curta é igual a qualquer chave que ela começa, então o seek cai no primeiro `['ana', …]`, e o `next()` passa pelos outros até o nome mudar.

## Uma B-tree, e não uma B+tree

A árvore de um índice difere da de uma tabela num ponto que muda muita coisa: **as páginas internas também guardam entradas**. Uma célula interna é um filho da esquerda e uma chave inteira, e essa chave é uma entrada de verdade, que não aparece em nenhum outro lugar da árvore. Tudo no filho da esquerda vem antes dela, e tudo entre ela e a chave da próxima célula fica no próximo filho.

```figure index-tree
A raiz guarda `['caio', 18]`, que não está em nenhuma das folhas. Andar em ordem é passar pela folha da esquerda, subir até essa entrada e descer à folha da direita.
```

Isso muda a divisão. Quando uma página de índice enche, a entrada do meio não fica em nenhuma das metades: ela sobe para o pai. Numa árvore de tabela o pai só ganha uma cópia de uma chave, e a linha fica na folha. Aqui é a própria entrada que sobe.

```figure split-copy-or-promote
A quinta entrada divide os dois lados: na tabela a chave é copiada para o pai, no índice a própria entrada sobe.
```

A entrada guardada uma vez só economiza espaço quando a chave é longa: uma de 300 bytes copiada para o pai ocuparia 300 bytes a mais. Na tabela as chaves são rowids de poucos bytes, e copiar uma delas custa quase nada. Quem paga pela economia é o cursor, já que andar em ordem quer dizer visitar entradas internas entre uma folha e outra.

O tamanho da chave também decide a altura. Quando a chave é um rowid, uma página interna tem 400 filhos; quando é um texto de 300 letras, tem 13. Medido com índices de 200.000 entradas: com chaves de 10 letras, 3 níveis e umas 930 páginas; de 100 letras, 4 níveis e 5.417 páginas; de 300, 5 níveis e 15.478. Por isso o formato limita o que uma chave ocupa dentro da página, 1.002 bytes numa de 4 KB: assim cabem pelo menos quatro em cada uma, e a árvore nunca vira uma lista. O SQLite guarda o resto de uma chave maior em outras páginas; o banco de bolso a recusa.

## Duas descidas por linha

Uma consulta por uma coluna indexada desce por duas árvores. Primeiro o índice, da raiz dele até a primeira entrada que casa. Depois, para cada entrada, a tabela, da raiz dela até a linha com aquele rowid.

```sql
CREATE TABLE customer (
  id INTEGER PRIMARY KEY, name TEXT, city TEXT
);
CREATE INDEX customer_name ON customer (name);
EXPLAIN QUERY PLAN
SELECT * FROM customer WHERE name = 'ana';
```

```console
QUERY PLAN
`--SEARCH customer USING INDEX customer_name (name=?)
```

`SEARCH` quer dizer que a consulta não lê a tabela inteira; `USING INDEX` diz por qual árvore ela passa primeiro. Sem o índice, a mesma consulta diz `SCAN customer`. O console do laboratório escreve a mesma linha, porque faz a mesma escolha.

```figure index-descents
A mesma pergunta por três caminhos: índice e tabela, só o índice, e só a tabela, com cada página visitada.
```

A segunda descida é o que encarece o índice. Cada linha achada custa a altura da tabela e, na prática, uma página, porque as de cima já estão na memória. As entradas de um nome estão lado a lado no índice, mas as linhas delas estão espalhadas pela tabela, quase sempre uma em cada folha.

Dá para calcular quando isso deixa de valer a pena. Numa folha cabem 41 linhas de 95 bytes. Varrer a tabela lê uma página a cada 41 linhas; buscar pelo índice lê uma página a cada linha que casa. Se casar mais de 1 linha em cada 41, uns 2,4%, a varredura lê menos. Medido numa tabela de um milhão de linhas, a troca acontece em 2,5%. O índice ganha quando a consulta quer **poucas linhas**, e o limite é mais baixo do que parece.

## Quando o índice basta

O rowid está em toda entrada, junto com o valor. Uma consulta que só pede essas duas coisas não precisa da tabela: `SELECT id FROM customer WHERE name = 'ana'` lê o índice e acaba, porque `id` é o rowid. Diz-se que o índice **cobre** a consulta, e o plano passa a dizer `USING COVERING INDEX`. `SELECT city` com o mesmo `WHERE` não é coberto: a cidade só está na linha.

A diferença é a segunda descida inteira. Pegue 10.000 linhas, 1% de uma tabela de um milhão. Pelo índice comum a consulta lê 9.564 páginas do disco, quase uma por linha. Pelo índice que a cobre, lê 27, porque as 10.000 entradas são vizinhas. Varrer a tabela leria umas 24.400.

Por isso há quem ponha no índice uma coluna que ninguém procura, só para cobrir uma consulta muito usada. Tem preço: cada entrada fica maior, cabem menos por página, e mudar essa coluna passa a mudar também o índice. O planner da parte 3 reconhece um índice que cobre, e o laboratório mostra as páginas que cada comando tocou, então dá para ver a diferença.

## Um índice em duas colunas

Uma entrada pode ter mais de um valor antes do rowid. Num índice em `(city, name)`, as entradas ficam em ordem de cidade e, dentro de cada cidade, em ordem de nome, como numa lista telefônica com uma cidade depois da outra. O que decide se ele serve a uma consulta é se as entradas pedidas ficam juntas.

```figure composite-order
Um índice por cidade e nome: a consulta que cai numa faixa contínua usa o índice inteiro; a que pede só o nome salta.
```

Por isso a ordem das colunas importa. Este índice serve a `city = 'Natal'` e a `city = 'Natal' AND name > 'b'`, e não serve a `name = 'ana'`, que pediria outro índice, começando por `name`. Depois de uma comparação de intervalo, como `city > 'N'`, as colunas seguintes só filtram o que já foi lido. A peça que compara chaves aceita quantas colunas vierem, mas o banco de bolso só cria índices de uma.

## Quanto custa um índice

A leitura fica mais rápida e a escrita mais lenta. Todo `INSERT` põe a linha na tabela e uma entrada em cada índice daquela tabela. Todo `DELETE` tira de todos. Um `UPDATE` que muda uma coluna indexada remove a entrada antiga e insere uma nova.

Uma tabela com cinco índices faz seis inserções em árvores para cada linha. São seis descidas e pelo menos seis folhas mudadas, e a parte 4 mostra que cada página mudada vai inteira para um log antes de chegar ao arquivo: 6 × 4.120 bytes, uns 25 KB, para guardar uma linha de 100 bytes. As folhas dos índices ainda são as mais caras de mudar, porque linhas que chegam juntas costumam ter valores distantes.

Índices também ocupam espaço, às vezes tanto quanto a tabela. Por isso não se indexa toda coluna: cada índice é uma aposta de que as buscas que ele acelera valem as escritas que ele atrasa.

## Uma ordem para todo valor

Para manter uma árvore ordenada, todo par de valores precisa ter uma ordem, mesmo valores de tipos diferentes. A regra do SQLite é fixa: NULL primeiro, depois números, depois texto, depois blobs. Números se comparam pelo valor, então o inteiro 2 e o real 2.0 são iguais. Texto se compara pelos bytes em UTF-8, o que dá o mesmo que comparar code points: `'B'` vem antes de `'a'`, e `'Z'` antes de `'é'`. Outras ordens, como ignorar maiúsculas, são collations que uma coluna pode pedir; a padrão, `BINARY`, é a ordem dos bytes.

O curso de SQL chega às mesmas estruturas pelo PostgreSQL nos capítulos 14, 15 e 23: o que é um índice, como o planner decide usar um, e como a B-tree fica organizada no disco.
