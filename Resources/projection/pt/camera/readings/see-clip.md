## Um ponto atrás do olho

A perspectiva da etapa 11 funciona bem enquanto a cena inteira está diante da câmera. Chegue perto o bastante e isso deixa de ser verdade: uma aresta comprida pode ter uma ponta à frente e a outra ao lado do olho, ou atrás dele.

Veja o que a divisão faz nesses casos, com `f = 200` e um ponto 10 à direita. Na profundidade 2 ele cai a 1000 do centro. Na profundidade 0,1, a 20000. Na profundidade zero a conta divide por zero. Na profundidade −1 ela devolve −2000: o ponto, que está à direita, aparece do lado esquerdo. Uma aresta com uma ponta assim atravessa a tela inteira no sentido errado.

A fórmula não tem culpa. Ela descreve um vidro diante do olho, e um ponto atrás do olho não tem como furar esse vidro. O erro é entregar a ela um ponto que não deveria chegar lá.

## O plano próximo

A saída é um limite. Escolha uma profundidade mínima, `near`, e combine que só existe para a câmera o que está nela ou além dela. Esse limite é um plano em pé diante do olho, o **plano próximo**. Ele fica um pouco à frente do olho, e não no próprio olho, para manter os resultados da divisão em tamanhos razoáveis.

A distância até ele tem um preço de cada lado. A maior ampliação possível é `f / near`: com `f = 200`, ela é 20 quando `near` vale 10, e 2000 quando vale 0,1. Um `near` muito pequeno também atrapalha quem guarda a profundidade de cada pixel, como mostra a leitura **Um número por pixel**. Um `near` grande demais corta o que está perto e deveria aparecer.

Jogar fora os pontos de trás não basta. Se uma aresta perde uma ponta, ela some inteira, e metade dela estava visível. É preciso cortar: achar onde a aresta fura o plano e ficar com o trecho da frente. Isso é o **recorte**.

## Cortar uma aresta

Tome a aresta de `a = (0, 0, −1)` até `b = (6, 3, 2)`, com `near = 1`. O terceiro número é a profundidade. Andando de `a` para `b` ela vai de −1 a 2, três unidades, e passa por 1 depois de andar duas. A fração do caminho é 2/3.

```ts
const t = (near - a[2]) / (b[2] - a[2]);
const point = [lerp(a[0], b[0], t), lerp(a[1], b[1], t), near];
```

É a interpolação da etapa 3, agora com um `t` calculado em vez de escolhido. A parte visível vai de `(4, 2, 1)` até `b`. A peça `clipSegment` devolve as duas pontas na ordem em que vieram, trocando só a que estava atrás.

```figure clip-edge
A aresta de A até B vista de lado e na tela: sem recorte o traço vai para o lado oposto, e com recorte ele segue até o ponto em que a profundidade chega a near.
```

Na tela, com `f = 40`, B cai em `(120, −60)` e o corte, em `(160, −80)`: quem se aproxima do olho corre para fora. Sem recorte, A cai em `(0, 0)`, e o traço que sai de B vai para dentro.

Sobram três casos fáceis. Com as duas pontas à frente, a aresta volta como veio. Com as duas atrás, não há nada a desenhar e a resposta é `null`. E um ponto exatamente sobre o plano conta como à frente: uma aresta deitada sobre ele, com as duas profundidades iguais a `near`, é devolvida inteira, sem passar pela conta do `t`, que dividiria por zero.

## Cortar uma face

Uma face é um contorno fechado, e cortá-la pode mudar o número de cantos. Percorra as arestas em anel, com a `ringEdges` da etapa 6, e aplique duas regras a cada uma. Se o canto de partida está à frente, ele fica. Se a aresta atravessa o plano, em qualquer sentido, a interseção entra na lista.

```figure clip-face
Um triângulo contra o plano próximo, visto de cima: percorra as três arestas e arraste os cantos para ver o que cada uma deixa na lista.
```

O triângulo tinha um canto atrás. Esse canto saiu, e as duas arestas que chegavam nele deixaram um canto novo cada uma: três cantos viraram quatro. Com dois cantos atrás, o resultado é um triângulo menor. Com todos atrás, uma lista vazia. Na etapa 12 do percurso guiado, arraste o canto A através da linha e veja a contagem mudar no instante da travessia. Percorrer a borda assim, contra um plano, é o algoritmo de Sutherland–Hodgman.

Ele foi publicado em 1974 e tem um limite. Um contorno em L, cortado por um plano que passa pelos dois braços, deveria virar duas peças. O algoritmo devolve um contorno só, com um trecho dobrado sobre o plano. As faces deste motor não têm reentrância, e nelas isso não acontece.

A ordem dos cantos é preservada. Uma face recortada continua girando no mesmo sentido, e o teste da etapa 8 segue valendo para ela.

## Antes de dividir

O recorte acontece no espaço da câmera, **antes** da projeção. Depois dela é tarde: um ponto que passou pela divisão com profundidade negativa já está do lado errado, e nada na tela diz de onde ele veio. A ordem completa de um canto até virar desenho é esta: do mundo para a câmera, recorte, projeção.

Vale seguir um canto pela fila inteira. Na peça ele está em `(20, 0, 10)`. A peça gira 90° em torno de Z e soma `(30, 0, 0)`, e no mundo o canto fica em `(30, 20, 10)`. O olho está em `(0, 120, 0)`, com os dois ângulos em zero, e na câmera o canto é `(30, 10, 100)`. Com `f = 200` e o centro em `(320, 200)`, ele cai em `(380, 180)` na tela. Num painel de 1000 × 400, com 180 de margem à esquerda, aparece em `(560, 180)`.

Cada espaço responde a uma pergunta: onde o canto está na peça, onde a peça está, de onde se olha, de que tamanho aparece e onde fica na janela. O recorte entra entre a câmera e a tela, enquanto o sinal da profundidade ainda diz de que lado do olho o ponto está.

```figure space-chain
O mesmo canto em cinco espaços: mudar a peça, a câmera ou a janela só altera os números daquele ponto da fila em diante.
```

Depois do recorte, toda profundidade que chega à divisão vale pelo menos `near`. Os resultados podem cair fora da tela, como o `(1120, −200)` de um dos testes, e isso não é problema. São números válidos, e o que passa das bordas do desenho é cortado pelo próprio SVG. O que nunca pode chegar ao SVG é um infinito ou um `NaN`.

Uma placa de vídeo recorta no mesmo momento, antes de dividir, com os quatro números da leitura **Quatro números e uma divisão**. O quarto deles, w, é a profundidade. Fica o que tem x e y entre −w e w. O z vai de −w a w no WebGL, e de 0 a w no Direct3D, no Vulkan e no WebGPU. Um ponto atrás do olho tem w negativo e nunca passa, porque com w = −1 ele precisaria ser maior que 1 e menor que −1.

## Três perguntas diferentes

Agora o motor faz três perguntas sobre visibilidade, e vale não misturá-las. A da etapa 8, por face: ela está virada para o olho? A resposta sai do sinal de um produto escalar com a normal. Na perspectiva a outra seta desse produto já não é a mesma para todas as faces, como o `(1, 1, 1)` da isométrica: ela vai de um ponto da face até o olho, e o projetor a refaz para cada uma. A do pintor, entre peças: qual está na frente de qual? A resposta sai da ordem das profundidades. E a desta etapa, por ponto: ele está diante da câmera? A resposta sai da comparação com `near`.

Uma face pode passar numa e falhar em outra. O globo da etapa 10 tinha uma quarta pergunta com cara parecida, a do lado de trás da esfera, e ela também era do primeiro tipo: um sinal, e não uma distância até a câmera.

## Os outros cinco planos

O pedaço do mundo que a câmera vê é uma pirâmide sem a ponta, o **tronco de visão**, *frustum* em inglês. Seis planos o fecham: o próximo, o distante e quatro lados, que passam pelo olho e pelas bordas da tela. Um ponto da câmera está dentro quando a profundidade z fica entre `near` e `far`, |y| não passa de z × tan(field / 2), e |x| não passa disso vezes 640 / 400. Com 60° de campo e profundidade 100, os limites são 57,7 e 92,4.

```figure frustum-orbit
O pedaço do mundo que a câmera vê é uma pirâmide sem a ponta: gire por fora, mova os planos e veja quais arestas cada um corta.
```

O algoritmo da face serve para os seis, com a saída de um plano como entrada do seguinte. Só mudam duas contas: se o canto está dentro e onde a aresta cruza. No plano próximo as duas saem de `z − near`, que é positivo dentro e zero no plano. No lado direito saem de z × tan(field / 2) × 1,6 − x, que se comporta do mesmo jeito.

Este motor só faz o próximo. Os lados, o SVG corta sozinho. O distante interessa a quem guarda profundidades com precisão limitada. O próximo é o único que evita um resultado errado, e os outros evitam trabalho.

Esse trabalho pode ser grande. Se os oito cantos de uma caixa estão do lado de fora de um mesmo plano, ela não aparece, e dá para descartá-la antes de projetar um canto sequer. O teste só erra para o lado seguro: uma caixa perto de uma quina do tronco pode estar fora sem estar inteira além de nenhum dos planos, e então é desenhada à toa.
