## Por que o layout não desenha

Quando o layout termina, cada caixa tem um lugar e cada palavra tem uma posição numa linha, mas nada foi desenhado ainda. O último passo do caminho transforma a árvore de caixas numa **lista de pintura**: uma lista plana do que pintar, em ordem, cada item um retângulo de uma cor ou um pedaço de texto num ponto. Depois outra coisa desenha a lista.

Manter a pintura separada do desenho compensa em todos os motores. A mesma lista pode ser desenhada de novo sem refazer o layout, mandada para outra thread ou outro processo, ou cortada em ladrilhos desenhados separadamente. O WebKit grava listas de pintura para passar o desenho a um processo de GPU separado; o passo de pintura do Chrome monta listas que o compositor dele transforma em pixels em outras threads; o WebRender do Firefox recebe uma lista de pintura e a desenha na GPU. No curso, o Pocket Browser desenha a lista num canvas do HTML, e esse é o único lugar em que ele toca em pixels.

## A ordem da pintura

Uma lista de pintura é desenhada do primeiro ao último item, e por isso o que vem depois cobre o que veio antes. A ordem não fica a critério de cada motor: o Apêndice E do CSS 2.1 a define. Para as caixas no fluxo normal, ela se resume a duas passadas. Primeiro os **fundos e as bordas** de todos os blocos, na ordem da árvore, e assim o fundo de um filho cobre o do pai. Depois o **conteúdo em linha** de todos os blocos: os fundos dos elementos em linha e, por cima deles, o texto.

Essa segunda passada é o motivo de o texto nunca ficar escondido pelo fundo de um bloco que vem depois dele. Se um bloco é baixo demais para o texto, as linhas transbordam para o bloco seguinte e são pintadas por cima do fundo dele, e não por baixo. Pintar as duas passadas um bloco de cada vez erraria isso.

Floats, caixas posicionadas, opacidade e transformações acrescentam passos a essa lista. Cada um deles pode criar um **contexto de empilhamento**, um grupo de caixas pintadas juntas na mesma ordem e depois postas na página como uma peça só, ordenada pelo `z-index`. O curso não tem nenhum deles, e por isso uma página é um único contexto de empilhamento, pintado em duas passadas.

## Bordas são quatro retângulos

Uma borda sólida são quatro retângulos: o de cima e o de baixo da largura da caixa, o da esquerda e o da direita entre eles. Quando dois lados de cores diferentes se encontram, os navegadores dividem o canto pela diagonal, e cada lado termina num corte inclinado; o curso deixa os lados de cima e de baixo cobrirem os cantos. A diferença é de poucos pixels em cada canto, e a conferência de pixels do curso admite esse tanto.

Bordas pontilhadas, tracejadas, duplas e arredondadas são onde os motores de verdade gastam o código de bordas. O curso fica com `solid` e `none`.

## O texto na lista

Um item de texto leva o texto, o ponto da linha de base em que ele começa, a fonte e a cor. Ele não tem caixa própria: os glifos ficam pendurados na linha de base, acima dela pelo ascendente da fonte e abaixo pelo descendente. O canvas o desenha com `fillText`, na linha de base alfabética, pelo mesmo CoreText que o WebKit usa, e por isso as letras dos dois lados do Pocket Browser saem iguais, até a borda de cada glifo.

## Camadas

O WebKit não pinta a página inteira numa figura só. Ele agrupa as caixas em **camadas**, uma para a página e uma para cada caixa que rola, se move, esmaece ou é transformada sozinha, e no Mac cada camada vira uma camada do Core Animation que a GPU compõe. Rolar a página então move camadas em vez de pintar de novo. Esse é o trabalho do compositor, e o curso o deixa de fora: quando algo muda, o Pocket Browser pinta a lista inteira de novo.
