## Uma pergunta que a tabela não responde

A árvore da tabela acha uma linha pelo rowid em três ou quatro leituras de página. Pergunte a ela quais clientes se chamam `'ana'` e ela não tem o que oferecer: os nomes estão dentro dos registros, sem ordem nenhuma, então o único jeito é ler todas as folhas. Numa tabela de um milhão de linhas, é a varredura de 25.000 páginas que a árvore existe para evitar.

Um **índice** é uma segunda árvore, ordenada pela coluna que você quer procurar. Ele não guarda as linhas, só o bastante para achá-las.

## A chave é o valor e o rowid

Cada entrada de um índice sobre `nome` é um registro com dois valores: o nome e o rowid da linha que o tem.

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

Isso muda a divisão. Quando uma página de índice enche, a entrada do meio não fica em nenhuma das metades: ela sobe para o pai. Numa árvore de tabela o pai só ganha uma cópia de uma chave, e a linha fica na folha. Aqui é a própria entrada que sobe. Quem paga é o cursor, já que andar em ordem quer dizer visitar entradas internas entre uma folha e outra.

O efeito aparece no espaço. Uma chave de índice pode ser longa, e uma de 300 bytes copiada para uma página interna ocuparia 300 bytes a mais; promover a entrada faz cada chave ser guardada uma vez só. Na tabela as chaves são rowids de poucos bytes, e copiar uma delas para o pai custa quase nada.

## Duas descidas por linha

Uma consulta por uma coluna indexada desce por duas árvores. Primeiro o índice, da raiz dele até a primeira entrada que casa. Depois, para cada entrada, a tabela, da raiz dela até a linha com aquele rowid.

```sql
CREATE TABLE cliente (
  id INTEGER PRIMARY KEY, nome TEXT, cidade TEXT
);
CREATE INDEX cliente_nome ON cliente (nome);
EXPLAIN QUERY PLAN
SELECT * FROM cliente WHERE nome = 'ana';
```

```console
QUERY PLAN
`--SEARCH cliente USING INDEX cliente_nome (nome=?)
```

`SEARCH` quer dizer que a consulta não lê a tabela inteira; `USING INDEX` diz por qual árvore ela passa primeiro. Sem o índice, a mesma consulta diz `SCAN cliente`. O console do laboratório escreve a mesma linha, porque faz a mesma escolha.

Quando um índice tem todas as colunas que a consulta pede, o SQLite pula a segunda descida e diz `USING COVERING INDEX`. O planner da parte 3 faz a mesma escolha, e o laboratório mostra as páginas que cada comando tocou, então dá para ver a diferença.

## Quanto custa um índice

A leitura fica mais rápida e a escrita mais lenta. Todo `INSERT` põe a linha na tabela e uma entrada em cada índice daquela tabela. Todo `DELETE` tira de todos. Um `UPDATE` que muda uma coluna indexada remove a entrada antiga e insere uma nova. Uma tabela com cinco índices faz seis inserções em árvores para cada linha, e qualquer uma delas pode dividir páginas.

Índices também ocupam espaço, às vezes tanto quanto a tabela. Por isso não se indexa toda coluna: cada índice é uma aposta de que as buscas que ele acelera valem as escritas que ele atrasa.

## Uma ordem para todo valor

Para manter uma árvore ordenada, todo par de valores precisa ter uma ordem, mesmo valores de tipos diferentes. A regra do SQLite é fixa: NULL primeiro, depois números, depois texto, depois blobs. Números se comparam pelo valor, então o inteiro 2 e o real 2.0 são iguais. Texto se compara pelos bytes em UTF-8, o que dá o mesmo que comparar code points: `'B'` vem antes de `'a'`, e `'Z'` antes de `'é'`. Outras ordens, como ignorar maiúsculas, são collations que uma coluna pode pedir; a padrão, `BINARY`, é a ordem dos bytes.

O curso de SQL chega às mesmas estruturas pelo PostgreSQL nos capítulos 14, 15 e 23: o que é um índice, como o planner decide usar um, e como a B-tree fica organizada no disco.
