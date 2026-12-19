## De uma lista de páginas a uma árvore

As páginas da parte 1 já dão conta de guardar uma tabela: é só escrever as linhas numa página atrás da outra até a tabela acabar. Achar uma linha, então, é ler páginas até ela aparecer. Uma tabela de um milhão de linhas de 100 bytes ocupa umas 25.000 páginas, então uma busca lê 12.500 delas em média, e uma linha que não existe faz ler as 25.000.

Manter as páginas ordenadas pelo rowid não resolve. Daria para fazer uma busca binária num arquivo ordenado, mas só se cada página estivesse num lugar conhecido, em ordem, e uma inserção no meio empurraria todas as linhas seguintes. O banco precisa de um jeito de saber **qual página** guarda um rowid sem ler as outras, e de inserir sem mover tudo.

A resposta é uma árvore de páginas. Algumas páginas, as **páginas internas**, não guardam linha nenhuma: só chaves e números de outras páginas. Para achar um rowid, leia a raiz, escolha o filho cujo intervalo o cobre, e repita até chegar a uma **folha**, onde estão as linhas.

```
                       raiz  [ 4000 | 8000 ]
                    /             |            \
        [ 1300 | 2700 ]    [ 5300 | 6600 ]    [ 9300 ]
         /    |    \         /    |    \        /   \
     folha folha folha   folha folha folha  folha folha
```

## Larga e rasa

O truque todo está na largura de cada página interna. Numa árvore de tabela, uma célula interna é um número de página de 4 bytes e um rowid em varint, em geral de 3 ou 4 bytes, mais o ponteiro de 2 bytes até a célula: uns 10 bytes. Uma página de 4 KB guarda perto de 400 delas. Uma folha guarda as linhas que couberem, digamos 40 linhas de 100 bytes.

```
níveis   linhas ao alcance
     1   40               a raiz é uma folha
     2   400 × 40         = 16.000
     3   400 × 400 × 40   = 6.400.000
     4   400³ × 40        = 2.560.000.000
```

Três níveis alcançam milhões de linhas, e quatro alcançam bilhões. Achar qualquer linha lê uma página por nível, e a raiz e o nível logo abaixo dela são lidos tantas vezes que ficam no cache do pager. Na prática, uma busca numa tabela de milhões de linhas custa uma ou duas leituras do disco.

É por isso que a árvore de um banco não é uma árvore binária. Uma árvore binária com um milhão de chaves tem 20 níveis, e cada nível pode ser uma página diferente no disco. Uma árvore cujos nós são páginas faz cada passo tão largo quanto uma página permite.

## Linhas só nas folhas

As árvores de tabela do SQLite são **B+trees**: as linhas moram só nas folhas, e as páginas internas guardam só chaves e números de páginas filhas. Cada célula interna tem um filho da esquerda e uma chave maior ou igual a todo rowid daquele filho; o cabeçalho da página tem um **filho da direita** para tudo o que passa da última chave.

Deixar as linhas fora das páginas internas é o que as torna tão largas. Uma linha pode ter centenas de bytes; uma chave tem poucos. E quer dizer também que toda busca termina na mesma profundidade, então o custo de procurar não depende da linha que você pediu.

O formato diz onde cada tipo de página se encaixa: o tipo 13 é uma folha de tabela, o tipo 5 é uma página interna de tabela. Quem lê e acha outra coisa onde deveria haver uma página de tabela diz que o arquivo está malformado.

## Dividir, e por que a raiz nunca sai do lugar

Uma folha enche. O checkpoint da inserção a divide: metade das células vai para uma página nova, e o pai ganha uma célula nova apontando para a metade que ficou. Se o pai também estiver cheio, ele se divide do mesmo jeito, e a divisão pode subir até a raiz.

A raiz é especial porque alguma coisa fora da árvore aponta para ela. A tabela `sqlite_schema`, que mora na página 1, tem uma coluna `rootpage` com o número da página de cada tabela e índice. Se a raiz mudasse de lugar a cada divisão, o esquema teria de mudar junto. Então a raiz fica onde está: quando ela se divide, as duas metades vão para páginas novas, e a raiz vira uma página interna que aponta para elas. É o único momento em que a árvore ganha um nível, e o nível novo entra por cima, para todas as folhas de uma vez. Toda folha está sempre na mesma profundidade.

## O que remover faz aqui

Remover uma linha tira a célula dela de uma folha e nada mais, até uma folha ficar sem células. Essa folha sai da árvore: o pai a esquece e a página dela vai para a lista de livres, onde a próxima divisão vai encontrá-la. Uma página interna que fica com um filho só pega um emprestado de uma irmã, ou entrega o filho a uma irmã que tem espaço, para toda folha continuar na mesma profundidade. O SQLite confere essa profundidade: o `PRAGMA integrity_check` dele acusa uma árvore com uma folha um nível acima das outras.

O SQLite de verdade faz mais. Quando uma página fica com menos de um terço ocupado, ele a rebalanceia com as vizinhas, movendo células entre até três páginas irmãs para a árvore continuar densa. O banco de bolso só move páginas quando uma fica vazia: uma folha com uma linha de quarenta fica como está. Isso desperdiça espaço depois de muitas remoções, mas o arquivo continua válido, e o SQLite lê e muda esse arquivo sem reclamar.

O curso de SQL mostra a mesma estrutura por fora, no PostgreSQL, nos capítulos 14 e 23. Os índices B-tree do PostgreSQL ligam cada folha às irmãs, o que as árvores de tabela daqui não fazem; o checkpoint do cursor paga por isso subindo pela árvore.
