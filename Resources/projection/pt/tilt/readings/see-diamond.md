## Quatro cantos

A projeção da etapa 5 leva um ponto do mundo para a tela. Uma forma tem vários pontos, e a mais simples que cabe no chão é um quadrado. Com lado 100 e um canto na origem do mundo, os cantos são:

```figure square-corners
Os mesmos quatro cantos vistos de cima e na isométrica, cada um com o seu índice.
```

O terceiro número de todos é zero: o quadrado está deitado no chão. A lista começa na origem, anda 100 ao longo de X, depois 100 ao longo de Y, depois volta 100 em X. O último trecho, de volta à origem, fica subentendido. Repetir o primeiro canto no fim da lista seria guardar o mesmo ponto duas vezes.

## Do quadrado ao losango

Projete um canto por vez, como a etapa 6 do percurso guiado faz. A origem cai em (0; 0). O canto `(100, 0, 0)` cai em (86,6; 50), para a direita e para baixo. O canto `(100, 100, 0)` andou o mesmo tanto em X e em Y, então cai bem embaixo da origem, em (0; 100). E `(0, 100, 0)` cai em (−86,6; 50).

Na tela os quatro lados continuam medindo 100, porque na isométrica uma unidade ao longo de um eixo ocupa uma unidade na tela. Os cantos é que mudaram: no mundo todos medem 90°, e na tela dois medem 120° e dois medem 60°. As diagonais, iguais no mundo, ficaram diferentes: a que vai de lado a lado mede 173,2 na tela, e a que desce da origem mede 100. Uma figura de quatro lados iguais e cantos assim é um **losango**. Todo quadrado no chão com os lados ao longo de X e de Y vira um losango assim na isométrica, e é pelos losangos que você reconhece o chão num desenho desse tipo.

## A ordem da borda

Quatro pontos soltos não são um contorno. Para desenhar a borda é preciso ligar cada canto ao seguinte, e a lista de `square` já está na ordem certa: cada canto é vizinho do próximo, a um lado de distância. Os testes desta etapa conferem isso medindo com `subtract` e `lengthOf`.

Se a lista viesse em outra ordem, por exemplo com o segundo e o terceiro cantos trocados, os pontos seriam os mesmos e a borda não. O trecho do primeiro ao segundo canto da lista atravessaria o quadrado pela diagonal.

## Arestas são pares de índices

Em vez de mudar a lista de pontos, guarde à parte quem se liga com quem. Uma **aresta** é um par de índices: `[0, 1]` quer dizer "do canto 0 ao canto 1". Para um contorno fechado de `n` cantos, a aresta `i` vai do canto `i` ao canto seguinte, e a última precisa voltar ao 0. O resto da divisão faz isso sem um `if`:

```ts
function ringEdges(count: number): number[][] {
  const edges: number[][] = [];
  for (let i = 0; i < count; i++) edges.push([i, (i + 1) % count]);
  return edges;
}
```

Para 4 cantos, `(3 + 1) % 4` é 0, e a lista fica `[[0, 1], [1, 2], [2, 3], [3, 0]]`. Para 3, são as arestas de um triângulo. Cada canto aparece uma vez como começo e uma vez como fim.

Separar pontos e índices tem uma vantagem prática. A projeção trabalha só na lista de pontos, quatro contas para quatro cantos, e nem sabe que eles formam um quadrado. As arestas dizem quais resultados ligar. Na etapa 7, com uma caixa inteira, dá para contar quanto essa separação economiza de memória.

## Trocar dois índices

A etapa 6 tem um controle que troca dois índices na ordem de ligação: em vez de 0 → 1 → 2 → 3, o contorno passa a ser 0 → 2 → 1 → 3. Nenhum ponto se mexe. O desenho vira um laço cruzado, e nas contas duas arestas passam de 100 para 141,4, o tamanho da diagonal do quadrado.

```figure ring-order
Os mesmos quatro pontos em outra ordem: trocar dois índices cruza o contorno, e percorrer a lista ao contrário só muda o sentido.
```

Esse é o erro mais comum de quem monta formas à mão, e ele não aparece olhando os pontos um por um. Todos estão certos. O que está errado é a segunda lista.

Sem contar por qual canto a lista começa, há duas ordens que não cruzam: a de `square` e a mesma lista lida de trás para a frente. As duas desenham o mesmo contorno, uma no sentido horário e a outra no anti-horário. Por enquanto tanto faz qual delas você usa.

## Onde isso volta

A caixa da etapa 7 tem oito cantos e seis faces, e cada face é uma lista de quatro índices. A base e o tampo são dois quadrados como este. A partir da etapa 8 a ordem deixa de ser só uma questão de não cruzar: o sentido em que os cantos de uma face são listados decide para que lado ela está virada, e com isso se ela aparece ou não. E o recorte da etapa 12 percorre os cantos de um polígono com as mesmas arestas em anel que você escreve agora.
