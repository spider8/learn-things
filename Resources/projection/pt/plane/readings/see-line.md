## Dois pontos, dois caminhos

Marque A em `(60, 90)` e B em `(300, 160)`. Para ir de um ao outro sobre a grade, o jeito mais simples de descrever o trajeto é em duas pernas: ande para o lado até ficar embaixo ou em cima de B, depois ande na vertical até chegar. A etapa 2 do percurso guiado mostra as pernas uma por vez justamente para você medir cada uma antes de ver o segmento.

A perna para o lado só mexe no primeiro número. A perna para baixo só mexe no segundo. Essa independência é o que torna a conta fácil: cada coordenada é resolvida sozinha.

## O passo de A até B

Quanto mede cada perna? O destino menos a partida, coordenada por coordenada:

```figure step-vector
De A até B em duas pernas: a do lado é o primeiro número do vetor, a vertical é o segundo.
```

O par `(240, 70)` é o **vetor** de A até B. Ele tem a mesma forma de um ponto, dois números, mas responde a outra pergunta. Um ponto diz onde algo está. Um vetor diz quanto andar e para que lado, e serve em qualquer lugar da folha: somado a A ele dá B, e somado a outro ponto ele desenha uma seta igual em outra posição.

A regra para não se perder é curta: ponto menos ponto dá vetor, ponto mais vetor dá ponto. A peça `subtract(b, a)` faz a primeira metade dela.

Somar dois pontos não quer dizer nada: onde fica São Paulo mais Recife? Já a média de dois pontos tem sentido, e é o meio do caminho entre eles. Ela cabe na regra, porque é A mais metade do vetor de A até B: ponto mais vetor.

## A ordem da subtração

`subtract(b, a)` é o passo de `a` até `b`. O destino vem primeiro, como em "B menos A". Trocar a ordem dá o passo de volta: de B para A o vetor é `(−240, −70)`, os mesmos tamanhos com os sinais invertidos.

O sinal carrega a direção. Um primeiro número negativo quer dizer "para a esquerda", e um segundo número negativo quer dizer "para cima", porque na tela y cresce para baixo. Arraste B para a esquerda de A na etapa 2 e veja o passo para o lado mudar de sinal sem que nada mais precise de tratamento especial.

Subtrair um ponto dele mesmo dá `(0, 0)`: o passo de quem não saiu do lugar.

## O caminho direto

As duas pernas somam 240 + 70 = 310 unidades. O segmento que liga A a B direto é mais curto, e dá para saber quanto sem medir na tela. As pernas se encontram num ângulo reto, então as duas e o segmento formam um triângulo retângulo, e para ele vale o teorema de **Pitágoras**: o quadrado do lado maior é a soma dos quadrados dos outros dois.

```figure squares-on-sides
Um quadrado em cada lado do triângulo: as duas áreas menores somam a maior, e o lado dela é o comprimento.
```

O caminho direto mede 250, e as pernas mediam 310. Um exemplo menor para fazer de cabeça: o vetor `(4, 3)` mede a raiz de 16 + 9 = 25, que é 5.

Como cada componente é elevada ao quadrado, o sinal desaparece. O vetor de ida e o de volta têm o mesmo comprimento, e um comprimento nunca é negativo. Quando uma das pernas é zero, o comprimento é o tamanho da outra: `(−12, 0)` mede 12.

## Com três números

Nada na conta depende de serem só dois números. Com três, some três quadrados: o vetor `(2, 3, 6)` mede a raiz de 4 + 9 + 36 = 49, que é 7. A subtração também continua componente a componente: de `(1, 2, 3)` até `(4, 6, 9)` o passo é `(3, 4, 6)`.

Por isso as duas peças desta etapa são escritas para listas de qualquer tamanho. Na parte 2 os pontos ganham a altura como terceiro número, e `subtract` e `lengthOf` seguem funcionando sem uma linha nova.

## Onde isso volta

Quase toda etapa seguinte começa com um vetor. A posição no meio do caminho, na etapa 3, é o ponto de partida mais uma fração do passo. A seta perpendicular a uma face, na etapa 8, sai de dois passos ao longo das bordas dela. A câmera, na etapa 10, mede cada ponto pelo passo que vai do olho até ele. E o comprimento da rota do sinal, na última etapa, é a soma dos comprimentos dos trechos, cada um medido com as duas peças que você escreve agora.
