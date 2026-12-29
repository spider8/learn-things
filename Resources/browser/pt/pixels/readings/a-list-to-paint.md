## Por que o layout não desenha

Quando o layout termina, cada caixa tem um lugar e cada palavra tem uma posição numa linha, mas nada foi desenhado ainda. O último passo do caminho transforma a árvore de caixas numa **lista de pintura**: uma lista plana do que pintar, em ordem, em que cada item é um retângulo de uma cor ou um pedaço de texto num ponto. Depois outra coisa desenha a lista. A página do WorldWideWeb do Navegador de bolso, com 40 caixas, vira 204 itens numa janela de 800 pixels.

Separar a lista do desenho compensa. A mesma lista pode ser desenhada de novo sem refazer o layout, mandada para outra thread ou outro processo, ou cortada em ladrilhos desenhados separadamente. O WebKit faz isso: o `DisplayList::Recorder` dele grava o que uma página pinta, e um processo de GPU separado pode fazer o desenho. No curso, o Navegador de bolso desenha a lista num canvas do HTML, e esse é o único lugar em que ele toca em pixels.

## Primeiro os fundos, depois os textos

A lista é desenhada do primeiro ao último item, e por isso o que vem depois cobre o que veio antes. A ordem mais natural seria pintar um bloco inteiro, fundo e texto, e passar para o seguinte. Ela erra quando um texto sai do bloco dele. Um bloco com `height: 18px` e duas linhas de 18 deixa a segunda em cima do bloco seguinte, e o fundo do seguinte, pintado depois, a apagaria.

Por isso a pintura de um texto comum tem duas passadas. A primeira pinta os **fundos e as bordas** de todos os blocos, na ordem da árvore, e assim o fundo de um filho cobre o do pai. A segunda pinta o **conteúdo em linha** de todos os blocos: os fundos dos elementos em linha e, por cima deles, o texto. Nenhum fundo de bloco vem depois de um texto, e nenhum texto some.

```figure paint-order
Cada item cobre os anteriores. Em duas passadas, o texto que transborda fica por cima do fundo do bloco seguinte; pintando um bloco de cada vez, ele some.
```

## A ordem completa

A ordem não fica a critério de cada motor. O CSS 2 a define na seção 9.9 e no Apêndice E, para um grupo de caixas que se pinta junto, o **contexto de empilhamento**. A página inteira é um deles, aberto pelo `html`. De trás para a frente:

1. o fundo e a borda de quem abre o contexto;
2. os contextos de dentro com `z-index` negativo, do mais negativo ao menos;
3. os fundos e as bordas dos blocos no fluxo normal;
4. os floats;
5. o conteúdo em linha: fundos em linha e textos;
6. as caixas posicionadas com `z-index` `auto` ou `0`, na ordem do documento;
7. os contextos de dentro com `z-index` positivo, do menor ao maior.

O curso não tem floats nem posicionamento, e faz o 1, o 3 e o 5. As suas duas passadas são a terceira e a quinta linha dessa lista, com o `html` na frente da primeira.

O fundo do `html` tem uma regra só dele: ele não pinta a caixa, e sim a janela inteira, a **tela** da página. Quando o `html` não tem fundo, o do `body` é que vai para a tela (CSS Backgrounds 3, seção 2.11). É por isso que `body { background-color: pink }` deixa tudo rosa, até as margens e o espaço abaixo da última linha, embora a caixa do `body` termine bem antes. No curso, quem pinta a tela é o Navegador de bolso, antes de desenhar a sua lista, e `paint` trata o `body` como qualquer bloco.

## Por que `z-index: 9999` às vezes perde

Um menu tem `z-index: 9999` e mesmo assim aparece atrás de um cabeçalho com `2`. O número está certo, e a comparação não é a que parece. Um contexto de empilhamento é **atômico**: as caixas de dentro se ordenam entre si, e o resultado entra no contexto de fora como uma peça só, com o `z-index` de quem o abriu. Se o menu está dentro de uma caixa com `z-index: 1`, a disputa é 1 contra 2, e o 9999 só vale lá dentro.

```figure stacking-contexts
O `9999` de C só vale dentro de A. Enquanto A for um contexto com `1`, B, com `2`, passa na frente dos dois; solte A para `auto` e C ganha.
```

Abrem um contexto a raiz, uma caixa posicionada com `z-index` diferente de `auto`, as `fixed` e as `sticky` sempre, e qualquer caixa com `opacity` menor que 1, `transform`, `filter`, `clip-path` ou `mask`. Um item de flex ou de grid com `z-index` também abre, mesmo sem posicionamento. Há ainda `isolation: isolate`, que não faz mais nada além disso, e serve para prender os `z-index` de um componente dentro dele.

`auto` e `0` parecem iguais, porque pintam na mesma altura, a linha 6 da lista. A diferença é que só o `0` fecha o contexto. Uma caixa `position: relative` sem `z-index` deixa os filhos disputarem direto com o que está fora dela.

## O caminho de volta: do clique ao elemento

Um clique chega como um ponto, e o navegador precisa saber em que elemento ele caiu. A resposta é o que está por cima naquele ponto, e a ordem da pintura já diz o que está por cima: o último item pintado que o cobre. O **teste de clique** percorre a mesma ordem de trás para a frente e para no primeiro acerto. Ele inclui os blocos sem fundo, que não pintam nada mas ocupam um lugar.

```figure hit-test-order
Um clique percorre a lista de trás para a frente e para no primeiro item que cobre o ponto. Depois sobe pelos pais à procura de um link.
```

O texto pertence ao elemento que o contém, e não ao bloco em que ele está desenhado. Na figura, a linha que transborda é do `div`, mesmo em cima do fundo amarelo do `p`. As margens não são de caixa nenhuma, e um clique na margem do `body` cai no `html`.

O elemento acertado raramente é quem trata o clique. Num link com uma palavra em negrito, o acerto é o `b`, e o endereço está no `a` em volta dele. Por isso o navegador sobe pelos pais até achar quem responda. É o que a sua `linkAt` faz com o `href`, e é também o caminho que um evento do JavaScript percorre, em que tem o nome de **propagação**. Uma caixa com `pointer-events: none` fica fora da busca, e o clique vai para o que está atrás dela.

O custo é linear: no pior caso, um clique na página do WorldWideWeb pergunta a cada texto e a cada bloco dela. Os motores cortam isso por subárvore. Cada caixa sabe o retângulo que contém tudo o que ela e os filhos desenham, e se o ponto está fora dele nenhum filho precisa ser perguntado.

## Bordas são quatro retângulos

Uma borda sólida são quatro retângulos: o de cima e o de baixo da largura da caixa, o da esquerda e o da direita entre eles. Quando dois lados de cores diferentes se encontram, o WebKit divide o canto pela diagonal, e cada lado termina num corte inclinado; o curso deixa os lados de cima e de baixo cobrirem os cantos. A diferença é de poucos pixels em cada canto, e a conferência de pixels do curso admite esse tanto.

Bordas pontilhadas, tracejadas, duplas e arredondadas pedem muito mais que quatro retângulos. O curso fica com `solid` e `none`.

## Da posição quebrada ao pixel

O layout trabalha em múltiplos de 1/64, e uma caixa pode começar em 21,4375. A tela não tem esse lugar. Pintado ali, um retângulo cobriria só uma parte da primeira fileira de pixels, e a borda dele sairia borrada, um tom entre a cor dele e a de trás. Por isso os motores **encaixam** cada lado do retângulo no pixel mais próximo da tela: 21 numa tela comum, 21,5 numa Retina, que tem dois pixels em cada um do CSS. O encaixe é só do desenho, e as contas do layout continuam com o 21,4375.

O texto se encaixa só na vertical. Um item de texto leva o texto, o ponto da **linha de base** em que ele começa, a fonte e a cor, e os glifos ficam pendurados nessa linha. Ela vai para o pixel mais próximo, e na horizontal cada letra fica onde caiu, com as bordas suavizadas; encaixar também as letras deixaria os espaços entre elas desiguais. O canvas do Navegador de bolso desenha com o mesmo código de texto do WebKit, e quando as duas figuras foram comparadas pixel a pixel, para conferir o curso, o que diferiu foram poucos pixels nas bordas dos glifos e nos cantos das bordas.

## Camadas, e por que não usar muitas

O WebKit não pinta a página inteira numa figura só, e tem dois tipos de camada que é fácil confundir. As `RenderLayer` cuidam da ordem: há uma para cada caixa posicionada, transparente, transformada ou que rola, e elas guardam o empilhamento desta leitura. As `GraphicsLayer` cuidam dos pixels: cada uma é uma imagem própria, que no Mac vira uma camada do Core Animation, e quem as junta na tela é a GPU. Só algumas das primeiras ganham uma das segundas.

Ganham imagem própria um vídeo, um canvas, uma caixa com transformação 3D, com `will-change: transform` ou com uma animação de `transform` ou `opacity` em curso, uma `fixed` ou `sticky` numa página que rola, e o que estiver por cima de uma dessas, que senão ficaria embaixo. Uma `opacity: 0.5` parada ou um `transform: translate(10px)` não ganham: são pintadas junto com o resto.

O ganho é mover sem pintar: a GPU redesenha a imagem pronta em outro lugar. O preço é a memória da imagem, largura vezes altura vezes 4 bytes. Uma camada de 800 por 600 numa tela Retina tem 1600 por 1200 pixels, e 1600 × 1200 × 4 são 7,68 milhões de bytes. Vinte delas passam de 150 MB, e por isso `will-change` em tudo deixa a página mais lenta em vez de mais rápida. O curso não tem camadas: quando algo muda, o Navegador de bolso pinta a lista inteira de novo. A próxima leitura mostra o que um navegador faz para não precisar disso.
