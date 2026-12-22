## Do chão para cima

O quadrado da etapa 6 é a planta de uma caixa. Para ganhar volume ele precisa de três coisas: os cantos de baixo, os mesmos cantos erguidos e alguma coisa que diga quais cantos formam cada lado. Nada disso pede matemática nova. A projeção continua sendo a da etapa 5, um ponto por vez.

O laboratório começa com a altura em zero de propósito. A caixa está lá, inteira, achatada no chão. Subir a altura mostra o que cada parte da descrição faz.

## Oito cantos

O nome de um canto desses, em 3D, é **vértice**, e a lista deles é o campo `vertices`. Uma caixa de largura 2, profundidade 3 e altura 5 começa pela base. Pegue o quadrado de lado 1, estique por 2 ao longo de X e por 3 ao longo de Y, e ponha zero na altura. Depois copie os quatro cantos com 5 na altura:

```figure box-corners
Os oito cantos da caixa de largura 2 e profundidade 3: de 0 a 3 é a base e de 4 a 7 é o tampo, cada um bem em cima do seu par.
```

A ordem da lista é uma combinação que vale para o curso inteiro: os índices 0 a 3 são a base e os índices 4 a 7 são o tampo, na mesma ordem. Com isso o canto `i + 4` fica sempre em cima do canto `i`, e a diferença entre os dois é `(0, 0, 5)`: só a altura. Na tela, pela etapa 5, mexer só em z não muda a primeira coordenada. É por isso que, ao subir a altura, os cantos de cima sobem em linha reta.

A caixa nasce com um canto na origem. Essas são as coordenadas **locais** dela. Para pôr uma peça em outro lugar da cena, o laboratório soma a posição da peça a cada canto, e o resultado são as coordenadas do **mundo**. A forma não muda com isso.

## Seis faces

Uma face é uma lista de quatro índices, em volta da borda dela, como as arestas em anel do losango. O tampo é `[4, 5, 6, 7]`. Cada parede fica em pé sobre uma aresta da base: da aresta `[1, 2]` sai a parede `[1, 2, 6, 5]`, que anda pela base do canto 1 ao 2, sobe para o 6 e volta pelo tampo até o 5.

```ts
const faces = [[0, 3, 2, 1], [4, 5, 6, 7]];
for (const [i, j] of ringEdges(4)) faces.push([i, j, j + 4, i + 4]);
```

São seis faces: a base, o tampo e quatro paredes. Cada canto aparece em exatamente três delas, e as bordas, contadas sem repetir, dão doze arestas. Pontos numa lista e faces por índices em outra: essa estrutura é a **malha**, e é assim que quase todo programa de 3D guarda o que vai desenhar.

## O sentido de cada face

A base está escrita como `[0, 3, 2, 1]`, e não `[0, 1, 2, 3]`. O motivo é uma combinação que parece capricho agora e vira ferramenta na etapa seguinte: olhando a caixa **de fora**, toda face lista os cantos girando para o mesmo lado. Neste curso, na tela, esse lado é o dos ponteiros do relógio.

O tampo é visto por cima, e `[4, 5, 6, 7]` gira no sentido certo. A base só pode ser vista por baixo, e por baixo a mesma volta parece girar ao contrário. Para ela ficar igual às outras quando vista de fora, a lista precisa ser invertida. As paredes já saem no sentido certo pela regra `[i, j, j + 4, i + 4]`.

Um dos testes desta etapa confere isso sem olhar para a tela: ele calcula, para cada face, uma seta perpendicular a ela a partir da ordem dos cantos, e exige que as seis apontem para longe do meio da caixa.

## Altura zero

Com altura zero, o tampo cai em cima da base. O desenho mostra quatro pontos, e cada um traz dois rótulos, como 0/4, porque dois cantos da malha ocupam o mesmo lugar. A lista continua com oito cantos e seis faces. As paredes viraram riscos sem área, e a base e o tampo são o mesmo losango visto pelos dois lados.

Nenhuma conta quebra nesse caso, e esse é um bom hábito para levar adiante: uma forma degenerada deve dar um desenho pobre, e não um erro. A mesma preocupação volta quando um vetor tiver comprimento zero, na etapa 9, e quando um trecho da rota do sinal não tiver comprimento, na etapa 13.

## Onde isso volta

Tudo o que a cena final mostra é feito desta peça. A placa é uma caixa larga e baixa. A CPU é uma caixa em cima dela, e os módulos da RAM são caixas em cima de outra caixa. A etapa 8 usa a ordem dos cantos de cada face para decidir quais ficam à mostra, a etapa 9 usa as mesmas faces para escolher o tom de cada uma, e o inspetor do laboratório mostra, para qualquer face que você escolher, os índices dela nesta mesma ordem.
