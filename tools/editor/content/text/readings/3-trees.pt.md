# Quando a lista fica longa
summary: Uma árvore de pedaços que acha uma posição ou uma linha em vinte passos, como ela se mantém baixa, e a rope, que guarda cada versão do texto por quase nada.

## Mil edições, dois mil pedaços

A piece table do capítulo anterior guarda os pedaços num array. Uma edição num lugar novo divide um pedaço e põe outro no meio, então soma dois à lista: depois de 1.000 edições espalhadas são 2.001 pedaços, e achar o de uma posição lê metade deles em média. Depois de uma substituição que mexe em um milhão de lugares, cada busca lê um milhão de pedaços.

O índice das linhas sofre pelo outro lado. Ele acha depressa, mas uma letra no começo do arquivo soma 1 em todos os começos que vêm depois. Nos dois casos a lista cobra por tudo o que está de um lado da edição: para achar, tudo o que vem antes; para corrigir, tudo o que vem depois.

## Uma árvore que soma

Ponha os pedaços numa **árvore binária**. Cada nó guarda um pedaço e tem até dois filhos: abaixo, à esquerda, ficam os pedaços que vêm antes dele no texto, e à direita os que vêm depois. O nó de cima de todos é a **raiz**. Falta dar a cada nó um número a mais: **quantas letras há em tudo o que está à esquerda e abaixo dele**.

Achar uma posição é descer a partir da raiz, com três casos em cada nó. Se a posição é menor que o número da esquerda, desça à esquerda. Se ela cai dentro do pedaço do nó, achou. Senão, desconte o que ficou para trás, as letras da esquerda e as do próprio nó, e desça à direita com o que sobrou.

```figure piece-tree
Sete pedaços numa árvore. Cada nó sabe quanto texto há à esquerda dele, e isso basta para achar uma posição ou uma linha.
```

Para a posição 52, a raiz D tem 37 letras à esquerda e 3 dela: 52 não é menor que 40, então a busca desce à direita procurando 12. F tem 9 à esquerda e 8 dele, e 12 fica entre 9 e 17: é a célula 3 de F. Foram 2 nós, onde a lista leria 6 pedaços.

A diferença cresce com o texto. Cada passo desce um nível, e numa árvore cheia cada nível tem o dobro de nós do anterior. Um milhão de pedaços cabem em 20 níveis, porque 2 multiplicado por si mesmo 20 vezes passa de um milhão. A busca lê no máximo 20 nós, e não 500.000 pedaços.

Editar também é barato, e a razão é o que o número deixa de contar. Ele só soma o lado esquerdo, então uma letra a mais num pedaço muda apenas os nós acima dele que o têm à esquerda. No modo de editar da figura, duas letras em C levam o número de D de 37 para 39, e nenhum outro muda. A regra que a árvore precisa manter é essa: o número de um nó é sempre a soma do que está à esquerda dele.

## As linhas de graça

Guarde um segundo número em cada nó: quantas quebras de linha há à esquerda dele. "Onde começa a linha 5?" vira "onde está a quebra de número 5?", e a resposta é a mesma descida, contando quebras em vez de letras. O índice das linhas inteiro vira um número por nó, e nenhuma edição precisa mais somar 1 em 99.999 começos: ela corrige os nós do caminho e para.

É assim a árvore do VS Code, que a equipe chama de *piece tree*. Cada nó tem um `left_subtree_length`, em caracteres, e um `left_subtree_lfcnt`, em quebras. O arquivo lido do disco fica em blocos de 64 KB, cada um com a lista das quebras dele. Um nó pode cobrir um bloco inteiro, com mil linhas, e só dentro dele é que entra a busca binária do capítulo anterior.

## Manter a árvore baixa

A conta dos 20 passos vale para uma árvore cheia. Quem digita no fim do arquivo acrescenta sempre à direita do último nó, e a árvore vira uma fila inclinada: sete pedaços, sete níveis. Procurar nela é andar pela lista outra vez.

A saída é **girar**. Quando um lado fica fundo demais, o filho sobe para o lugar do pai, e o pai desce para o outro lado dele. A ordem do texto não muda, porque quem vinha antes continua à esquerda, e só os nós que giraram refazem a soma.

```figure tree-balance
Sete pedaços de 10 letras, digitados sempre no fim, em duas árvores. A da direita gira quando um lado fica dois níveis mais fundo que o outro.
```

O critério para girar dá nome à árvore. A **AVL** gira como a da figura, com dois níveis de diferença. A **rubro-negra**, que o VS Code usa, aceita mais desnível em troca de girar menos. No pior caso, a primeira fica uma vez e meia mais alta que uma árvore cheia, e a segunda, duas: para um milhão de pedaços são no máximo 40 passos, e nunca um milhão. O curso para nesse ponto: a peça 3 guarda uma lista, que dá conta dos arquivos do Editor de bolso.

## Rope: o texto nas folhas

Uma **rope**, corda em inglês, é outra árvore para o mesmo problema. Em vez de apontar para duas strings grandes, ela corta o texto em trechos pequenos e os guarda nas **folhas**, os nós sem filhos. Os nós de cima só têm a contagem do que há à esquerda. E há uma regra a mais: **nenhum nó muda depois de criado**.

Como nada pode mudar, uma edição cria nós. Ela escreve uma folha nova, depois um nó que aponta para essa folha no lugar da velha, e assim por diante até uma raiz nova. O que está fora desse caminho serve às duas versões do jeito que está:

```figure rope-versions
Uma mudança numa rope: três nós novos, e o resto dividido com a versão de antes.
```

Numa árvore de 20 níveis, uma versão a mais do texto custa 20 nós, por maior que seja o arquivo. Desfazer é voltar a usar a raiz antiga. E outra parte do programa, como a que colore o código ou a que grava no disco, pode continuar lendo a versão que recebeu enquanto a pessoa digita: aquela versão nunca vai mudar.

O preço são os nós. Cada tecla cria alguns, e os que ninguém mais usa precisam ser recolhidos da memória; ler uma letra exige descer a árvore, onde um array responde na hora. As ropes de verdade diminuem os dois custos com muitos filhos em cada nó e um trecho maior em cada folha, de até 128 caracteres no Zed. O `+=` do JavaScript do capítulo anterior é a menor rope possível: um nó com duas partes, que o motor junta quando alguém lê.

## Quem escolheu o quê

| Editor | Estrutura | O que ela resolve |
| --- | --- | --- |
| Kilo | array de linhas | o editor inteiro cabe em mil linhas de C |
| Emacs | gap buffer | digitar no mesmo lugar não move nada |
| Vim | linhas em blocos, com uma árvore por cima | o texto mora num arquivo no disco, e a memória só tem os blocos em uso |
| VS Code | piece table numa árvore | abrir arquivos grandes sem copiá-los |
| Zed | rope | várias partes do programa leem versões ao mesmo tempo |
| Helix | rope | guardar uma versão do texto custa quase nada |
| CodeMirror 6 | árvore de linhas que nunca muda | cada estado do editor pode ser guardado e comparado |

Nenhum desses motivos é "é a mais rápida". Cada equipe tinha uma ação que doía, como abrir um arquivo enorme ou colorir enquanto alguém digita, e escolheu a estrutura em que essa ação é barata.

## Experimente

No Editor de bolso, escolha Piece table e ponha uma letra em dez lugares diferentes do texto, com `w`, `i` e `<Esc>`. O painel mostra a lista crescer de um pedaço para uns vinte. Conte quantos a próxima edição no fim do texto precisa percorrer, e compare: uma árvore de 5 níveis guarda até 31 pedaços, e leria 5.
