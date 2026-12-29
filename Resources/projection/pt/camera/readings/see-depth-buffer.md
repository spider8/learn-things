## Quando não existe ordem

A etapa 8 terminou com três barras em ciclo, e nenhuma ordem de pintura acertava os três cruzamentos. O problema está na pergunta. "Qual peça está na frente?" pede uma resposta para a tela inteira, e com barras assim a resposta muda de um cruzamento para outro.

Num lugar só, a pergunta sempre tem resposta. Escolha um pixel e veja quem passa por ele: das peças que o cobrem, uma está mais perto do olho. Se cada pixel decidir por conta própria, ninguém precisa pôr as peças em fila.

## Comparar em vez de ordenar

Ao lado da imagem, guarde uma segunda folha do mesmo tamanho, com um número por pixel: a menor profundidade que já chegou ali. O nome dela é **z-buffer**, porque z é como muitos programas chamam a profundidade. No começo do quadro todos os números valem infinito. Depois, para cada face, a rasterização diz quais pixels ela cobre, e em cada um deles roda isto:

```ts
if (depth < buffer[i]) {
  buffer[i] = depth;
  color[i] = tone;
}
```

A imagem sai igual em qualquer ordem, porque o menor número de uma lista não depende de como você a percorre. A exceção é o empate: com duas faces na mesma profundidade, fica a que chegou primeiro. Peças que se atravessam, que o pintor não sabia tratar, saem certas sem nenhum cuidado a mais.

O preço é memória e trabalho por pixel. Uma tela de 1920 × 1080 com 4 bytes por pixel pede 8,3 MB, e cada face paga uma comparação em todo pixel que cobre, até naqueles em que perde. Wolfgang Straßer e Edwin Catmull descreveram a ideia em 1974, cada um na sua tese, quando uma memória desse tamanho custava muito. Hoje toda placa de vídeo já vem com ela.

## A profundidade entre dois cantos

A rasterização recebe só os cantos de uma face, cada um com a sua profundidade. Nos pixels do meio alguém tem de calculá-la, e a primeira ideia é um `lerp`. Ela dá errado.

Tome `f = 200` e uma aresta vista de cima. Uma ponta está 50 à esquerda, na profundidade 100, e a outra 200 à direita, na profundidade 400. Na tela elas caem em −100 e em 100. No centro da tela, o meio das duas profundidades é 250. Mas quem cai ali é o ponto da aresta que está bem no eixo da câmera, e a profundidade dele é 160. A metade de perto da aresta ocupa muito mais tela que a de longe, e por isso o centro da tela não mostra o meio dela.

O que anda em linha reta na tela é **1 dividido pela profundidade**. Nas pontas ele vale 0,01 e 0,0025, a média é 0,00625, e 1 / 0,00625 é 160. Na figura, a aresta disputa oito pixels com uma parede que está de frente, na profundidade 160:

```figure depth-scanline
Uma linha de oito pixels: cada um guarda a menor profundidade que já chegou, e o resultado é o mesmo em qualquer ordem de pintura.
```

Pela conta certa a aresta ganha os quatro primeiros pixels. Interpolando a profundidade em linha reta ela ganha só os dois primeiros, e o encontro com a parede sai dois pixels fora do lugar.

## Por que 1 dividido pela profundidade anda em linha reta

Os pontos de uma face plana cumprem uma equação: a·x + b·y + c·z = d, em que (a, b, c) é a normal da face e d é um número fixo. Aqui x, y e z são as coordenadas da câmera, com z como profundidade.

Agora leve isso para a tela. Contando u e v a partir do centro, com v para cima, a perspectiva da etapa 11 diz que u = f·x / z, e portanto x = u·z / f. Do mesmo jeito, y = v·z / f. Ponha os dois na equação da face, e todos os termos da esquerda ficam multiplicados por z. Divida os dois lados por d·z:

```ts
const inverse = (a * u / f + b * v / f + c) / d; // 1 / z
```

Do lado direito só há números fixos, u e v. É uma soma de pesos, como as linhas da matriz da etapa 5, e somas de pesos respeitam a média. Andar um pixel para o lado muda `inverse` sempre na mesma quantidade. A profundidade é 1 dividido por isso, e não tem essa propriedade.

A conta pede d diferente de zero. Quando d é zero, o plano da face passa pelo olho: ela está de perfil, e não há o que pintar.

## O número que a placa guarda

Já que é 1/z que anda em linha reta, é um número feito dele que a placa guarda. Ela precisa de dois limites, o plano próximo da etapa 12 e um plano **distante**, `far`, além do qual nada é desenhado. A profundidade z vira `(1/near − 1/z) / (1/near − 1/far)`, que vale 0 no próximo e 1 no distante.

Com `near = 10` e `far = 1000`, a profundidade 20 vira 0,505, a 100 vira 0,909 e a 500 vira 0,990. Metade dos valores é gasta nas dez primeiras unidades, e toda a segunda metade da cena divide o último centésimo.

```figure depth-precision
Os valores guardados se amontoam perto do olho: afastar o plano próximo é o que devolve precisão ao fundo da cena.
```

Um número de 24 bits tem 16.777.216 valores. Na profundidade 500, com `near = 10`, dois valores vizinhos estão a 0,0015 um do outro. Com `near = 0,1`, a 0,15, cem vezes mais. Duas faces mais próximas que isso recebem o mesmo número em alguns pixels e números diferentes em outros, e uma pisca através da outra quando a câmera anda. O defeito se chama *z-fighting*.

A regra prática é afastar o plano próximo o quanto a cena permitir. Mexer no distante quase não muda nada: com `near = 10`, levar `far` de 1000 a 100000 só aumenta o intervalo em 1%. Muitos motores guardam o número ao contrário, 1 no próximo e 0 no distante, em ponto flutuante. Esse formato tem mais valores perto do zero, e eles vão para o fundo da cena, onde faltavam.

## O que ele não resolve

Um vidro mistura a cor dele com a que já está no pixel, então o que fica atrás precisa ter sido pintado antes. As faces opacas entram em qualquer ordem, e as transparentes vêm depois delas, da mais distante para a mais próxima. O pintor continua trabalhando nessa parte.

O descarte de faces de costas também continua valendo a pena. O z-buffer acertaria a imagem sem ele, mas cada face descartada poupa uma comparação em todos os pixels que ela cobriria.

O motor deste curso escreve contornos num SVG e não chega a ver pixels, e por isso fica com o pintor e com os limites que a etapa 8 combinou para a cena. Numa placa de vídeo, as suas peças entregariam os cantos já projetados, e o resto seria feito como nesta leitura.
