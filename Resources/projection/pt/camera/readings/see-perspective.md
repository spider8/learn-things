## Duas caixas iguais

A câmera da etapa 10 já mede cada ponto em três números: quanto à direita, quanto acima e quanto à frente. Até agora o terceiro, a profundidade, serviu só para decidir a ordem de pintura. O desenho usava os dois primeiros e pronto.

A cena desta etapa mostra o que isso custa. Duas caixas iguais, uma perto e outra longe, aparecem exatamente do mesmo tamanho. Nenhuma fotografia faria isso. Falta pôr a profundidade na conta.

## A ortográfica ignora a profundidade

O desenho que você tinha chama-se projeção **ortográfica**. Ela multiplica o x e o y da câmera por uma escala e soma o centro da tela:

```figure ortho-depth
A projeção ortográfica vista de cima: o ponto se afasta e chega ao mesmo lugar da tela.
```

Leve o controle de 100 a 900: o ponto fica nove vezes mais longe e chega ao mesmo lugar da tela. O 190 vem de 200 − 2 × 5: o y da câmera cresce para cima e o v da tela cresce para baixo, e o sinal de menos faz a troca.

Isso não é um defeito. É o que se quer numa planta, num desenho técnico ou num diagrama, onde duas peças iguais devem medir o mesmo na folha. A isométrica é uma ortográfica vista de um ângulo combinado. Só não é o que um olho vê.

## Triângulos semelhantes

Feche um olho e estique o braço com o polegar para cima. Ele cobre um prédio inteiro do outro lado da rua. O polegar não é do tamanho do prédio: ele está mais perto, e o que conta é o ângulo que cada coisa ocupa.

Para transformar isso em conta, ponha um vidro em pé a uma distância `f` diante do olho e desenhe cada ponto onde a linha do olho até ele fura o vidro. Olhe a cena de cima. O olho, o eixo da câmera e o furo formam um triângulo, o do vidro. O olho, o eixo e o ponto formam outro, o do ponto. Os dois têm os mesmos ângulos, e triângulos assim, **semelhantes**, têm lados proporcionais:

```figure similar-triangles
O olho, o vidro e o ponto vistos de cima: nos dois triângulos, o lado que sai do eixo dividido pelo lado ao longo dele dá o mesmo número, então afastamento no vidro / f = x / profundidade.
```

Logo o afastamento no vidro é `f × x / profundidade`. Com `f = 200`, um ponto 10 à direita, na profundidade 100, cai a 20 do centro. Na profundidade 200, cai a 10. O dobro da profundidade dá metade do afastamento, e o mesmo vale para a altura. Essa é a projeção em **perspectiva**, e a única novidade dela em relação à ortográfica é uma divisão.

Um ponto bem no eixo da câmera, com x e y iguais a zero, cai no centro da tela em qualquer profundidade. E um ponto na profundidade `f` não muda de tamanho: ele já está no vidro.

O vidro pode ficar antes ou depois do ponto. Com o ponto a 100 e o vidro a 200, a linha passa pelo ponto e continua até furar o vidro, e o desenho sai com o dobro do tamanho. O `f` está em unidades do desenho e só fixa a escala da imagem. Ele não decide o que existe: isso é trabalho do plano próximo, na etapa 12.

## A distância focal

Falta escolher `f`, a **distância focal**. Ninguém pensa nesse número diretamente. O que se escolhe é o **campo de visão**: o ângulo, de cima a baixo, que a câmera enxerga.

A tela tem 400 unidades de altura, então a borda de cima fica 200 acima do centro. A linha do olho até essa borda faz com o eixo metade do campo de visão. No triângulo formado, a tangente desse meio ângulo é o lado oposto, 200, dividido pelo lado junto, `f`:

```figure field-of-view
O campo de visão, de lado: metade dele, os 200 acima do eixo e a distância focal f formam um triângulo retângulo.
```

Campo mais estreito, distância focal maior, tudo maior na tela. É o que faz uma teleobjetiva. O campo chega em radianos, e o controle da etapa 11 do percurso guiado, que mostra graus, converte com a sua `radians`.

Esse ângulo é o vertical. A largura usa o mesmo `f`, e dela sai o campo horizontal: a tangente de metade dele é 320, metade da largura, dividido por `f`. Com 60° na vertical, a horizontal dá 85,5°. Com 90°, dá 116°. Não é 60 × 1,6 = 96, porque a tangente não cresce por igual com o ângulo. A proporção 640 / 400 = 1,6 se chama **razão de aspecto**. Muitos programas fixam o campo vertical, como este, e numa janela mais larga aparece mais dos lados sem que nada mude de tamanho.

Um campo largo estica as bordas. Com `f = 200`, um ângulo de 10° ocupa 35 unidades no centro da tela e 70,5 em volta de 45° do eixo. A imagem está certa para um olho a 200 do vidro, e parece esticada para quem a vê de mais longe. É por isso que o controle da etapa 11 para em 100°.

## Chegar perto ou estreitar o campo

Há dois jeitos de fazer uma caixa crescer na tela, e eles não dão o mesmo desenho. Tome duas caixas de 100 de largura, nas profundidades 400 e 800, com `f = 200`. Na tela elas medem 50 e 25: a de trás tem metade da largura da outra.

Chegue 200 mais perto. As profundidades viram 200 e 600, e as larguras, 100 e 33. A da frente dobrou e a de trás cresceu um terço: agora a relação é de três para um. Chegar perto exagera a diferença entre o que está perto e o que está longe.

Volte e, em vez disso, dobre `f` para 400. As larguras viram 100 e 50. A da frente dobrou igual, mas a relação continua de dois para um. Estreitar o campo é ampliar a imagem inteira, sem mudar a relação entre as partes. Fotógrafos usam essa diferença de propósito, e a etapa 11 tem os dois controles lado a lado para você comparar.

```figure near-or-narrow
Chegar perto muda a razão entre as duas caixas. Estreitar o campo amplia as duas por igual e deixa a razão como estava.
```

Os dois juntos dão um efeito conhecido do cinema, o *dolly zoom*. Chegue 200 e abra o campo até `f = 100`. A caixa da frente continua com 50, e a de trás cai de 25 para 16,7: o fundo se afasta sem que o primeiro plano se mexa.

## O que a divisão não aguenta

Leve a distância ao mínimo no Projetor de bolso, com a perspectiva ligada, e pense no que acontece se um canto da caixa chegar à profundidade zero. A conta divide por zero. Um pouco além, com profundidade negativa, ela devolve um número com o sinal trocado, e o ponto que estava à direita aparece à esquerda. As peças desta etapa não tratam disso de propósito. Elas projetam pontos que estão diante da câmera, e garantir isso é o trabalho da etapa 12.

## O meio que não fica no meio

A perspectiva leva reta em reta, mas não leva o meio ao meio. Veja de cima, com `f = 200`, uma aresta que vai de A, 50 à esquerda e na profundidade 100, até B, 200 à direita e na profundidade 400. Na tela A cai em −100, e B, em +100. O meio da aresta está 75 à direita, na profundidade 250, e cai em 60. No centro da tela, em 0, está o ponto de profundidade 160, a um quinto do caminho.

```figure screen-midpoint
Metade da aresta não cai na metade da tela: a parte de perto ocupa mais, e quem anda por igual na tela é 1 dividido pela profundidade.
```

A metade de perto ocupa 160 das 200 unidades da tela, e a de longe, 40. Isso pesa para quem preenche uma face. Uma cor ou uma textura repartida em passos iguais de tela escorrega sobre a superfície. O primeiro PlayStation fazia essa conta simplificada, e as texturas dele entortavam nas paredes vistas de perto.

O que anda em passos iguais na tela é 1/profundidade. A média de 1/100 e 1/400 é 1/160, e 160 é mesmo a profundidade que aparece no centro. A leitura **Um número por pixel** mostra por quê. Na projeção ortográfica não há divisão, e o meio fica no meio.

## Para onde as paralelas vão

Dois trilhos correm para a frente, 40 à esquerda e 40 à direita do olho, 60 abaixo dele. Com `f = 200` e o centro da tela em (320; 200), eles passam por u = 186,7 e 453,3 na profundidade 60, com v = 400. Na profundidade 240 passam por 286,7 e 353,3, com v = 250. Na 4800, por 318,3 e 321,7, com v = 202,5. Os dois vão para (320; 200).

A conta mostra que não é acaso. Um ponto que sai de `(x0, z0)` e anda s na direção `(dx, dz)` cai a `f × (x0 + s × dx) / (z0 + s × dz)` do centro. Quanto maior o s, menos pesam x0 e z0, e o resultado se aproxima de `f × dx / dz`. O ponto de partida sumiu da conta. Toda reta com a mesma direção vai para o mesmo lugar da tela, o **ponto de fuga** daquela direção.

```figure vanishing-point
As arestas paralelas prolongadas se encontram num ponto por direção: girar a caixa move esses pontos, e mudar a caixa de lugar não.
```

Uma reta paralela ao vidro tem dz igual a zero, e não tem ponto de fuga. Na projeção ortográfica nenhuma reta tem, porque ela não divide. As direções do chão fogem todas para a mesma linha, o **horizonte**, por onde passa tudo o que está na altura do olho. E os desenhos com um, dois ou três pontos de fuga, das aulas de desenho, são a mesma caixa de lados diferentes: o número é o de eixos dela que não estão paralelos ao vidro.

## A direção do olho muda de face para face

Na etapa 8 a direção `(1, 1, 1)` servia para a caixa inteira, porque numa projeção ortográfica o olho está infinitamente longe. Com o olho num lugar da cena, a seta sai de um ponto da face e vai até ele: `subtract(eye, corner)`. Serve qualquer canto da face, porque andar sobre ela não muda o produto com a normal.

Tome a parede x = 2 de `box(2, 3, 5)`, com normal `(15, 0, 0)`. Com o olho em `(3, 1, 2)`, o produto é 15 × (3 − 2) = 15, e a parede está de frente. Com o olho em `(1, 1, 20)`, é 15 × (1 − 2) = −15: de costas, mesmo com o olho lá no alto. O projetor faz essa troca sozinho quando a perspectiva está ligada.

A folga de `1e-9` em `isFacing` é um número fixo, e o produto cresce com o tamanho da face e com a distância. Ela serve para caixas como as nossas. Quem trabalha em quilômetros ou em milímetros normaliza as duas setas antes de comparar.
