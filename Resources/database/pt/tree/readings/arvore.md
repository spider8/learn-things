## De uma lista de páginas a uma árvore

As páginas da parte 1 já dão conta de guardar uma tabela: é só escrever as linhas numa página atrás da outra até a tabela acabar. Achar uma linha, então, é ler páginas até ela aparecer. Uma tabela de um milhão de linhas de 100 bytes ocupa umas 25.000 páginas, então uma busca lê 12.500 delas em média, e uma linha que não existe faz ler as 25.000.

Manter as páginas ordenadas pelo rowid não resolve. Daria para fazer uma busca binária num arquivo ordenado, mas só se cada página estivesse num lugar conhecido, em ordem, e uma inserção no meio empurraria todas as linhas seguintes. O banco precisa de um jeito de saber **qual página** guarda um rowid sem ler as outras, e de inserir sem mover tudo.

A resposta é uma árvore de páginas. Algumas páginas, as **páginas internas**, não guardam linha nenhuma: só chaves e números de outras páginas. Para achar um rowid, leia a raiz, escolha o filho cujo intervalo o cobre, e repita até chegar a uma **folha**, onde estão as linhas.

```figure table-tree
Uma árvore de tabela: a raiz, a página 2, guarda as chaves 4000 e 8000; abaixo dela, três páginas internas com as chaves 1300 e 2700, 5300 e 6600, e 9300; embaixo, oito folhas. Uma busca lê uma página por nível.
```

## Larga e rasa

O truque todo está na largura de cada página interna. Numa árvore de tabela, uma célula interna é um número de página de 4 bytes e um rowid em varint, em geral de 3 ou 4 bytes, mais o ponteiro de 2 bytes até a célula: uns 10 bytes. Uma página de 4 KB guarda perto de 400 delas, e cada uma leva a um filho. O número de filhos por página se chama **fan-out**, e é ele que decide quantos níveis a árvore tem. Uma folha guarda as linhas que couberem, digamos 40 linhas de 100 bytes.

```figure tree-reach
A árvore de uma tabela do tamanho que você escolher, com 400 filhos por página interna: de mil para dez bilhões de linhas de 100 bytes, uma busca passa de 2 para 5 páginas, e as de cima cabem na memória.
```

Três níveis alcançam milhões de linhas, e quatro alcançam bilhões. Achar qualquer linha lê uma página por nível, e a raiz e o nível logo abaixo dela são lidos tantas vezes que ficam no cache do pager. Na prática, uma busca numa tabela de milhões de linhas custa uma ou duas leituras do disco.

É por isso que a árvore de um banco não é uma árvore binária. Uma árvore binária com um milhão de chaves tem 20 níveis, e cada nível pode ser uma página diferente no disco. Uma árvore cujos nós são páginas faz cada passo tão largo quanto uma página permite.

## O que impede a árvore de entortar

Ser larga não basta. Uma árvore em que cada linha entrasse onde desse poderia ter um ramo de três níveis e outro de trinta, e a conta acima não valeria nada. Três regras impedem isso, e elas valem antes e depois de cada mudança:

- **Toda folha está na mesma profundidade.** Nenhuma linha é mais cara de achar que outra.
- **As chaves de uma página interna cercam os filhos.** O filho entre as chaves 3 e 6 só tem rowids maiores que 3 e de no máximo 6. É o que deixa uma busca descartar os outros filhos sem ler nenhum.
- **Toda página, menos a raiz, está pelo menos meio cheia.** É a regra dos livros. O banco de bolso não a cumpre ao remover, e a última seção mostra o preço.

Da terceira sai uma garantia, e é por ela que a árvore se chama **balanceada**. Pegue o pior caso, com metade de tudo: 200 filhos por página interna e 20 linhas por folha. Um bilhão de linhas são 50 milhões de folhas. O nível acima delas tem 50 milhões ÷ 200 = 250.000 páginas, o seguinte tem 1.250, o seguinte tem 7, e em cima de tudo fica a raiz: cinco níveis. A altura é o logaritmo do número de folhas na base do fan-out, então uma tabela 200 vezes maior tem, no pior caso, um nível a mais.

## Linhas só nas folhas

Há duas famílias de árvores com páginas largas. Numa **B-tree**, o dado mora em qualquer nível: uma página interna guarda, junto de cada chave, a linha dela. Numa **B+tree**, as linhas moram só nas folhas, e o que está em cima são placas, com chaves e números de páginas filhas e mais nada. As árvores de tabela do SQLite são B+trees. Cada célula interna tem um filho da esquerda e uma chave maior ou igual a todo rowid daquele filho; o cabeçalho da página tem um **filho da direita** para tudo o que passa da última chave.

Deixar as linhas fora das páginas internas é o que as torna tão largas. Se as linhas de 100 bytes morassem nelas, caberiam umas 38 por página em vez de 400 chaves, e um milhão de linhas pediria quatro níveis em vez de três. A B-tree tem a vantagem dela: uma busca pode acabar antes de chegar à folha, e nenhuma chave é guardada duas vezes. Com linhas isso não compensa; com as entradas de um índice compensa, e a próxima leitura mostra por quê.

O formato diz onde cada tipo de página se encaixa: o tipo 13 é uma folha de tabela, o tipo 5 é uma página interna de tabela. Quem lê e acha outra coisa onde deveria haver uma página de tabela diz que o arquivo está malformado.

## Dividir, e por que a raiz nunca sai do lugar

Uma folha enche, e a linha seguinte que deveria ficar nela não cabe. A folha então se divide: a primeira metade das células fica onde está, a segunda vai para uma página nova, e o pai ganha a chave que separa as duas. A figura faz isso com páginas de brinquedo, em que cabem 4 linhas por folha e 3 chaves por página interna:

```figure tree-grows
Linhas entrando uma a uma numa árvore de folhas de 4 linhas: a folha cheia se divide, a chave sobe, e o nível novo nasce em cima da raiz. O número em cima de cada página é o dela no arquivo.
```

Acompanhe a linha 5. A folha tinha `1 2 3 4`; com a 5 são cinco linhas, e a metade cai na terceira. Ficam `1 2 3` de um lado e `4 5` do outro, e o pai recebe uma **cópia** da chave 3. A linha 3 continua na folha, porque é lá que as linhas moram: o 3 do pai só diz que até ali se vai pela esquerda.

Numa página interna é diferente. Quando a linha 14 chega, o pai já tem `3 6 9` e recebe o 12. São quatro chaves onde cabem três, e a do corte, a 9, **sobe** e some do nível de baixo. Ela pode sair porque numa página interna uma chave não é dado: nenhuma linha vai embora com ela, e entre as duas metades não sobrou nada para ela separar. Se o pai também enchesse, ele se dividiria do mesmo jeito, e a divisão pode subir até a raiz.

A raiz é especial porque alguma coisa fora da árvore aponta para ela. A tabela `sqlite_schema`, que mora na página 1, tem uma coluna `rootpage` com o número da página de cada tabela e índice. Se a raiz mudasse de lugar a cada divisão, o esquema teria de mudar junto. Então a raiz fica onde está: quando ela se divide, as duas metades vão para páginas novas, e a raiz vira uma página interna que aponta para elas. É o único momento em que a árvore ganha um nível, e o nível novo entra por cima, para todas as folhas de uma vez. É assim que toda folha está sempre na mesma profundidade.

A ordem em que as linhas chegam também conta. Com rowids que só crescem, toda linha nova cai na última folha, e cada folha que se divide fica para trás pela metade. Medido com 100.000 linhas de uns 95 bytes: em ordem, as folhas do banco de bolso terminam 52% cheias; com as mesmas linhas embaralhadas, 70%. O SQLite tem um atalho para esse caso. Quando a linha nova é a maior da tabela, ele deixa a folha cheia como está e abre outra só com ela, e numa tabela de um milhão de linhas em ordem as folhas ficam 98,5% cheias. Por isso uma chave que só cresce é barata. Uma chave aleatória, como um UUID, espalha as gravações por todas as folhas, e numa tabela maior que a memória quase toda inserção começa por uma leitura do disco.

## O que remover faz aqui

Remover uma linha tira a célula dela de uma folha e nada mais, até uma folha ficar sem células. Essa folha sai da árvore: o pai a esquece, e a página dela vai para a lista de livres, onde a próxima divisão vai encontrá-la. Às vezes isso deixa uma página interna com um filho só e nenhuma chave. Ela então pega um filho emprestado de uma irmã, ou se junta a uma irmã que não tem o que emprestar, para toda folha continuar na mesma profundidade. O SQLite confere essa profundidade: o `PRAGMA integrity_check` dele acusa uma árvore com uma folha um nível acima das outras.

```figure tree-shrinks
A mesma árvore ao perder linhas: emprestar, juntar e descer um nível, e no fim três folhas quase vazias que ninguém arruma. As páginas que saem caem na lista de livres.
```

O SQLite de verdade faz mais. Quando uma página fica com menos de um terço ocupado, ele a rebalanceia com as vizinhas, movendo células entre até três páginas irmãs para a árvore continuar densa. O banco de bolso só move páginas quando uma fica vazia: uma folha com uma linha de quarenta fica como está. O arquivo continua válido, e o SQLite lê e muda esse arquivo sem reclamar, mas a terceira regra deixou de valer, e isso tem preço.

O preço se mede. De uma tabela de 20.000 linhas em 956 páginas, remova 19 de cada 20. As 1.000 linhas que sobram continuam espalhadas pelas mesmas 956 páginas no banco de bolso, uma ou duas por folha, e toda varredura dali em diante lê todas elas. O `sqlite3`, com a mesma remoção no mesmo arquivo, fica com 31 páginas e devolve 925 à lista de livres. A garantia da altura também se perde: ela passa a depender do maior tamanho que a tabela já teve, e não do que ela tem hoje.

O curso de SQL mostra a mesma estrutura por fora, no PostgreSQL, nos capítulos 14 e 23. Os índices B-tree do PostgreSQL ligam cada folha às irmãs, o que as árvores de tabela daqui não fazem. Quem paga é o cursor do próximo checkpoint, que ao acabar uma folha precisa subir para achar a seguinte. Paga pouco: com 39 linhas por folha é uma subida a cada 39 linhas, quase sempre de um nível só, até um pai que ainda está na memória.
