## Do chão para cima

O quadrado da etapa 6 é a planta de uma caixa. Para ganhar volume ele precisa de três coisas: os cantos de baixo, os mesmos cantos erguidos e alguma coisa que diga quais cantos formam cada lado. Nada disso pede matemática nova. A projeção continua sendo a da etapa 5, um ponto por vez.

Na etapa 7 do percurso guiado, a altura vai a zero de propósito assim que você faz a aposta. A caixa está lá, inteira, achatada no chão. Subir a altura mostra o que cada parte da descrição faz.

## Oito cantos

O nome de um canto desses, em 3D, é **vértice**, e a lista deles é o campo `vertices`. Uma caixa de largura 2, profundidade 3 e altura 5 começa pela base. Pegue o quadrado de lado 1, estique por 2 ao longo de X e por 3 ao longo de Y, e ponha zero na altura. Depois copie os quatro cantos com 5 na altura:

```figure box-corners
A caixa e os cantos dela: de 0 a 3 é a base e de 4 a 7 é o tampo, cada um em cima do seu par. No outro modo, a ordem dos cantos de cada face, que se inverte quando você a vê por dentro.
```

A ordem da lista é uma combinação que vale para o curso inteiro: os índices 0 a 3 são a base e os índices 4 a 7 são o tampo, na mesma ordem. Com isso o canto `i + 4` fica sempre em cima do canto `i`, e a diferença entre os dois é `(0, 0, 5)`: só a altura. Na tela, pela etapa 5, mexer só em z não muda a primeira coordenada. É por isso que, ao subir a altura, os cantos de cima sobem em linha reta.

A caixa nasce com um canto na origem. Essas são as coordenadas **locais** dela. Para pôr uma peça em outro lugar da cena, o projetor soma a posição da peça a cada canto, e o resultado são as coordenadas do **mundo**. A forma não muda com isso.

O canto 6 de `box(2, 3, 5)` é `(2, 3, 5)` nas coordenadas locais. Com a peça em `(10, 0, 0)`, ele está em `(12, 3, 5)` no mundo. A vantagem aparece com peças repetidas: duas CPUs iguais numa placa podem usar a mesma lista de oito cantos e guardar só duas posições. Quando a peça também gira, o giro vem antes da soma, e a leitura **Girar um ponto** mostra por quê.

## Seis faces

Uma face é uma lista de quatro índices, em volta da borda dela, como as arestas em anel do losango. O tampo é `[4, 5, 6, 7]`. Cada parede fica em pé sobre uma aresta da base: da aresta `[1, 2]` sai a parede `[1, 2, 6, 5]`, que anda pela base do canto 1 ao 2, sobe para o 6 e volta pelo tampo até o 5.

```ts
const faces = [[0, 3, 2, 1], [4, 5, 6, 7]];
for (const [i, j] of ringEdges(4)) faces.push([i, j, j + 4, i + 4]);
```

São seis faces: a base, o tampo e quatro paredes. Cada canto aparece em exatamente três delas, e as bordas, contadas sem repetir, dão doze arestas. Pontos numa lista e faces por índices em outra: essa estrutura é a **malha**, e é assim que quase todo programa de 3D guarda o que vai desenhar.

As nossas faces têm quatro cantos, e a placa de vídeo recebe triângulos. O motivo é que três pontos estão sempre num mesmo plano, e quatro podem não estar: basta mexer num canto do tampo para ele deixar de ser plano, e aí não há uma resposta única para onde essa face está virada. Cortar pela diagonal resolve. A face `[4, 5, 6, 7]` vira `[4, 5, 6]` e `[4, 6, 7]`, e as duas andam em volta da borda para o mesmo lado que a original.

Com triângulos dá para contar quanto a lista de índices economiza. A caixa tem 12 triângulos. Escrevendo as três coordenadas de cada canto de cada um deles, com 4 bytes por número, são 12 × 3 × 3 × 4 = 432 bytes. Guardando os 8 cantos uma vez só (96 bytes) e 36 índices de 2 bytes (72 bytes), são 168. O ganho encolhe quando o canto também guarda algo que muda de uma face para outra, como a direção em que ela está virada. Um canto da caixa pertence a três faces, precisa então de três cópias, e a lista passa de 8 para 24.

Os números também servem de conferência. Cantos menos arestas mais faces dá 8 − 12 + 6 = 2. É a fórmula de **Euler**, e ela dá 2 em toda malha fechada que não tenha um furo de lado a lado, como o de uma rosca. Se a sua caixa der 1, falta uma face.

## O sentido de cada face

A base está escrita como `[0, 3, 2, 1]`, e não `[0, 1, 2, 3]`. O motivo é uma combinação que parece capricho agora e vira ferramenta na etapa seguinte: olhando a caixa **de fora**, toda face lista os cantos girando para o mesmo lado. Neste curso, na tela, esse lado é o dos ponteiros do relógio.

O tampo é visto por cima, e `[4, 5, 6, 7]` gira no sentido certo. A base só pode ser vista por baixo, e por baixo a mesma volta parece girar ao contrário. Para ela ficar igual às outras quando vista de fora, a lista precisa ser invertida. As paredes já saem no sentido certo pela regra `[i, j, j + 4, i + 4]`.

Volte à figura dos oito cantos, escolha **sentido das faces** e gire a caixa. O contorno de uma parede anda no sentido horário enquanto você a vê por fora, e passa a anti-horário no instante em que ela vai para o outro lado. A lista não mudou: mudou o lado de onde você a lê.

Um dos testes desta etapa confere isso sem olhar para a tela: ele calcula, para cada face, uma seta perpendicular a ela a partir da ordem dos cantos, e exige que as seis apontem para longe do meio da caixa.

## Altura zero

Com altura zero, o tampo cai em cima da base. O desenho mostra quatro pontos, e cada um traz dois rótulos, como 0/4, porque dois cantos da malha ocupam o mesmo lugar. A lista continua com oito cantos e seis faces. As paredes viraram riscos sem área, e a base e o tampo são o mesmo losango visto pelos dois lados.

Nenhuma conta quebra nesse caso, e esse é um bom hábito para levar adiante: uma forma degenerada deve dar um desenho pobre, e não um erro. A mesma preocupação volta quando um vetor tiver comprimento zero, na etapa 9, e quando um trecho da rota do sinal não tiver comprimento, na etapa 13.

## Onde isso volta

Tudo o que a cena final mostra é feito desta peça. A placa é uma caixa larga e baixa. A CPU é uma caixa em cima dela, e os módulos da RAM são caixas em cima de outra caixa. A etapa 8 usa a ordem dos cantos de cada face para decidir quais ficam à mostra, a etapa 9 usa as mesmas faces para escolher o tom de cada uma, e as contas do projetor mostram, para qualquer face que você escolher, os índices dela nesta mesma ordem.
