## Um ponto com três números

Um ponto do mundo é uma receita de caminhada: ande x ao longo do eixo X, depois y ao longo de Y, depois suba z. O ponto `(40, 40, 15)` quer dizer 40 em X, 40 em Y e 15 de altura. A etapa 4 já disse para onde cada eixo aponta na tela. Falta seguir a receita.

A etapa 5 do percurso guiado faz isso às claras. Cada coordenada tem a sua seta, de uma cor, e cada seta começa onde a anterior terminou. Esconder uma seta mostra o que ela contribuía.

## Uma seta por eixo

Um passo de comprimento 1 em X vale `(√3/2, 1/2)` na tela: é `direction(30)`. Quarenta passos valem quarenta vezes isso, (34,64; 20). A seta de X desce para a direita.

Um passo em Y vale `(−√3/2, 1/2)`, que é `direction(150)`. Quarenta passos valem (−34,64; 20). A seta de Y desce para a esquerda, e como ela sai da ponta da seta de X, termina em (34,64 − 34,64; 20 + 20), ou seja, (0; 40). Os dois passos para os lados se cancelaram, e os dois passos para baixo se somaram. Quem anda o mesmo tanto em X e em Y termina bem embaixo de onde saiu.

Um passo em Z vale `(0, −1)`: para cima, e na tela para cima é menos. Quinze passos levam a ponta de (0; 40) para (0; 25). Z nunca mexe na primeira coordenada da tela.

## A fórmula

Para não confundir os três números do mundo com os dois da tela, daqui em diante os da tela têm letras próprias: **u** cresce para a direita e **v** cresce para baixo. Junte as três setas por coordenada, com x, y e z no lugar dos números:

```ts
const u = (x * Math.sqrt(3)) / 2 - (y * Math.sqrt(3)) / 2;
const v = x / 2 + y / 2 - z;
```

Pondo em evidência o que se repete, fica `u = (x - y) * Math.sqrt(3) / 2` e `v = (x + y) / 2 - z`. Cada pedaço conta uma parte da história. O `x - y` diz que X e Y puxam para lados opostos. O `x + y` diz que os dois descem juntos. O `- z` diz que a altura sobe.

O nome dessa projeção é **isométrica**, "de mesma medida": uma unidade ao longo de qualquer um dos três eixos ocupa o mesmo comprimento na tela, 1. É por isso que dá para medir com a régua num desenho isométrico, desde que ao longo dos eixos. Fora deles a medida engana, e a etapa 6 mostra duas diagonais iguais que saem com tamanhos diferentes.

## Uma tabela de pesos

Olhe a fórmula como uma tabela. Cada coordenada da tela é uma soma de x, y e z, cada um com um peso:

```figure iso-weights
A matriz de duas linhas: cada coluna é a seta de um eixo, e o ponto na tela é a soma das três, cada uma multiplicada pela sua coordenada.
```

Essa tabela é uma **matriz** de duas linhas e três colunas. Cada coluna é a seta de um eixo, e cada linha é a receita de uma coordenada da tela. Aplicar a matriz a um ponto é multiplicar cada linha por `(x, y, z)` e somar. Não há nada novo nela: é a soma das três setas, arrumada. Vale a pena conhecer a forma porque a câmera da etapa 10 é outra tabela dessas, com pesos que mudam quando você gira.

Uma soma de pesos tem uma propriedade que o desenho usa o tempo todo: ela respeita a média. O meio da aresta de `(0, 0, 0)` a `(40, 40, 15)` é `(20, 20, 7,5)`, que cai em (0; 12,5), e esse é também o meio entre (0; 0) e (0; 25), as duas pontas na tela. O mesmo vale para um quarto do caminho ou qualquer outra fração. Por isso basta projetar os dois cantos de uma aresta e ligá-los com uma reta. Na etapa 11, com perspectiva, a reta continua reta, mas o meio deixa de cair no meio.

## Centro, escala e origem

A projeção com escala 1 e origem em zero raramente é o desenho que você quer. Faltam três ajustes, e a ordem deles importa.

Primeiro tire do ponto o **centro** da cena, ainda no mundo. Assim o centro passa a valer `(0, 0, 0)` e cai na origem da projeção. Depois projete. Depois multiplique u e v pela mesma **escala**, que amplia o desenho em volta da origem sem deformar. Por último some a **origem**, o lugar da tela onde o centro deve ficar.

Com centro zero, escala 4 e origem `(320, 110)`, o ponto `(40, 40, 15)` vai para `(320 + 4 × 0; 110 + 4 × 25)`, que é (320; 210). Se a origem fosse somada antes da escala, mexer no tamanho arrastaria o desenho inteiro pela tela.

## Misturar não é girar

A barra da etapa 5 vai da planta, que é o chão visto de cima com `u = x` e `v = y`, até a isométrica. Ela mostra dois caminhos entre os mesmos extremos.

O caminho reto mistura as duas posições prontas com um `lerp`. Para o ponto `(40, 0, 0)`, a planta dá (40; 0), a isométrica dá (34,64; 20) e o meio do caminho é (37,32; 10). O caminho tracejado é o que uma câmera faria se girasse de verdade da vista de cima até a isométrica: na metade do giro o mesmo ponto está perto de (41; 15), fora do segmento entre os dois extremos. Girar recalcula as direções com senos e cossenos, e um ponto que gira anda em arco. A mistura é útil para transições, mas não passa por nenhuma vista intermediária que exista.

## O que se perde

Três números entraram e dois saíram. O ponto `(1, 1, 1)` cai em `(0, 0)`, o mesmo lugar da origem do mundo. Toda uma fila de pontos, um atrás do outro na direção do olho, ocupa um único ponto da tela.

```figure line-of-sight
Cinco pontos na direção do olho: na isométrica todos caem no mesmo lugar da tela, e basta girar a vista para eles se separarem.
```

A direção que se perde é sempre a do olho. Vistos de cima, os mesmos cinco pontos caem em cinco lugares, e quem some é a altura: dois pontos um em cima do outro viram um só. Trocar de vista troca a direção perdida, e nenhuma vista mostra as três.

A projeção não tem como desfazer isso, e as etapas da parte 3 existem por causa dessa perda: decidir o que fica na frente e o que fica escondido.
