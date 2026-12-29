## O que a tabela não sabe fazer

A etapa 5 pôs as três setas dos eixos numa matriz, e **Girar um ponto** fez o mesmo com um giro. Cada número que sai é uma soma de três produtos: um peso vezes x, outro vezes y, outro vezes z. Serve para girar, esticar e inclinar.

Não serve para mover. Com x, y e z iguais a zero toda soma dá zero, e a origem vai sempre para a origem. Levar uma peça até `(30, 0, 0)` pede uma conta à parte, fora da tabela. É por isso que `toCamera` tem dois passos: subtrair o olho e só então medir nas três setas.

O incômodo aparece na fila inteira. Uma peça gira, vai para o lugar dela, entra no espaço da câmera e é projetada, e há somas e uma divisão no meio do caminho. Quem quer juntar tudo numa conta só, para repeti-la em milhares de cantos, precisa de uma tabela que saiba fazer essas coisas também.

## Um quarto número

A saída é dar a cada ponto um quarto número, w, que vale 1, e à tabela uma quarta coluna. O 1 multiplica essa coluna, e o que estiver nela é somado ao resultado, qualquer que seja o ponto. Isso é um deslocamento.

```ts
const out = m.map(row => row[0] * x + row[1] * y + row[2] * z + row[3] * w);
```

Com 100 na quarta coluna, na linha do x, o ponto `(10, 0, 0, 1)` vai para `(110, 0, 0, 1)`. A quarta linha, `(0, 0, 0, 1)`, só devolve o w, para o resultado poder entrar na tabela seguinte. Os quatro números são as **coordenadas homogêneas** do ponto.

Um vetor leva 0 no lugar do 1, e a quarta coluna não o alcança: `(10, 0, 0, 0)` fica como está. É o certo, porque andar 10 para o lado é o mesmo passo em qualquer lugar da cena. A regra da etapa 2 também sai da conta. Ponto menos ponto tem w = 1 − 1 = 0, um vetor, e ponto mais vetor tem w = 1, um ponto.

## A fila vira uma tabela só

Girar 90° em volta de Z e depois mover 100 em X cabem na mesma tabela. As três primeiras colunas dizem para onde vai cada seta, e a quarta diz para onde vai a origem da peça:

```ts
const m = [
  [0, -1, 0, 100],
  [1,  0, 0,   0],
  [0,  0, 1,   0],
  [0,  0, 0,   1],
];
```

O canto `(10, 0, 0, 1)` sai em `(100, 10, 0, 1)`, o lugar a que **Girar um ponto** chegou em duas contas. Mover antes de girar dá outra tabela, com `(0, 100, 0, 1)` na quarta coluna, e o canto termina em `(0, 110, 0, 1)`.

```figure matrix-chain
As operações viram uma tabela só: as três primeiras colunas dizem para onde vai cada eixo, e a quarta, para onde vai a origem.
```

Para juntar duas tabelas, aplique a segunda a cada coluna da primeira. As colunas são três setas e uma origem, com w = 0 nas setas e w = 1 na origem, e se transformam como qualquer vetor e qualquer ponto. Esse é o **produto de matrizes**. Ele se escreve com a operação que acontece primeiro à direita, junto do ponto: em `mover × girar × ponto`, a peça gira e depois se move.

O ganho está na quantidade. A tabela se monta uma vez por peça a cada quadro. Depois disso, cada canto custa 16 multiplicações, tenha a fila dois passos ou dez.

## A divisão mora no w

Falta a perspectiva, que divide pela profundidade, e uma tabela não divide. O quarto número resolve isso também. Combine que `(x, y, z, w)` quer dizer o ponto `(x / w, y / w, z / w)`. Com w igual a 1 nada muda, e `(2, 4, 6, 2)` e `(1, 2, 3, 1)` passam a ser o mesmo ponto. A tabela da perspectiva então **copia a profundidade para w**, e a divisão fica para o fim.

Com `f = 200`, um desenho de 640 × 400, `near = 10` e `far = 1000`, ela é esta:

```ts
const perspective = [
  [0.625, 0, 0,        0],
  [0,     1, 0,        0],
  [0,     0, 1.0101, -10.101],
  [0,     0, 1,        0],
];
```

O 0,625 é `f` dividido por 320, metade da largura, e o 1 da segunda linha é `f` dividido por 200, metade da altura. Com isso as bordas da tela ficam em −1 e 1, qualquer que seja o tamanho do desenho. A última linha é a que copia z para w.

O ponto da câmera `(80, 20, 100)` sai da tabela em `(50; 20; 90,91; 100)`. Dividido por 100, é `(0,5; 0,2; 0,909)`. O último passo espalha isso pela tela: 320 + 320 × 0,5 = 480, e 200 − 200 × 0,2 = 160. É o mesmo que `projectPerspective([80, 20, 100], 200, [320, 200])` devolve.

```figure clip-to-panel
O mesmo ponto antes e depois de dividir por w: a pirâmide sem ponta vira uma caixa, e o que está longe se espreme no fundo dela.
```

A terceira linha já apareceu no curso com outra cara. Ela dá 1,0101 × z − 10,101, que dividido por z vale 0 em `near` e 1 em `far`. O 0,909 é o que a placa guarda na profundidade 100, em **Um número por pixel**. A profundidade guardada passa pela mesma divisão que x e y, e é por isso que se amontoa no fundo.

## Recortar antes de dividir

Entre a tabela e a divisão, a placa recorta. Depois de dividir, a tela vai de −1 a 1, e x / w fica nesse intervalo quando x está entre −w e w. Dá para perguntar antes: fica o ponto que tem x e y entre −w e w, e z entre 0 e w. São os seis planos de **O que fica à frente da câmera**, cada um reduzido a uma comparação.

Perguntar antes faz diferença atrás do olho. O ponto `(10, 0, −1)` sai da tabela em `(6,25; 0; −11,11; −1)`. Com w igual a −1, x precisaria ser maior que 1 e menor que −1, e o ponto é descartado. Dividido mesmo assim, ele cairia em 320 − 2000 = −1680, do lado errado da tela, e o sinal que o denunciava já teria sumido na divisão.

Uma aresta com uma ponta dentro e outra fora é cortada ali, com a interpolação de sempre feita nos quatro números. No plano próximo o `t` sai de z, que é zero sobre ele. No lado direito sai de w − x. Só depois cada ponto é dividido pelo próprio w.

O motor deste curso chega ao mesmo desenho sem o quarto número. Ele recorta em `clipSegment` e `clipPolygon`, só contra o plano próximo, e divide em `projectPerspective`.

## Convenções que trocam de sinal

Os programas não combinaram todos a mesma coisa. No OpenGL a câmera costuma olhar para −Z, então a última linha da tabela é `(0, 0, −1, 0)`, e w vale −z. A profundidade dividida vai de −1 a 1 no OpenGL e no WebGL, e de 0 a 1 no Direct3D, no Vulkan, no Metal e no WebGPU.

A escrita também varia. Este texto põe o ponto à direita da tabela. Há livros que o põem à esquerda, e neles a mesma tabela aparece com as linhas no lugar das colunas e os produtos na ordem contrária.

A ideia é uma só, e o que muda são sinais e arrumação. Ao copiar uma matriz de um livro, passe por ela um ponto de resposta conhecida antes de confiar. A tabela desta leitura, por exemplo, tem de devolver os números que a sua `projectPerspective` já devolve.
