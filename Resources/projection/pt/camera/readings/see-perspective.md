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

Para transformar isso em conta, ponha um vidro em pé a uma distância `f` diante do olho e desenhe cada ponto onde a linha do olho até ele fura o vidro. Olhe a cena de cima. O olho, o eixo da câmera e o furo formam um triângulo pequeno. O olho, o eixo e o ponto formam um triângulo grande. Os dois têm os mesmos ângulos, e triângulos assim, **semelhantes**, têm lados proporcionais:

```figure similar-triangles
O olho, o vidro e o ponto vistos de cima: nos dois triângulos, o lado que sai do eixo dividido pelo lado ao longo dele dá o mesmo número, então afastamento no vidro / f = x / profundidade.
```

Logo o afastamento no vidro é `f × x / profundidade`. Com `f = 200`, um ponto 10 à direita, na profundidade 100, cai a 20 do centro. Na profundidade 200, cai a 10. O dobro da profundidade dá metade do afastamento, e o mesmo vale para a altura. Essa é a projeção em **perspectiva**, e a única novidade dela em relação à ortográfica é uma divisão.

Um ponto bem no eixo da câmera, com x e y iguais a zero, cai no centro da tela em qualquer profundidade. E um ponto na profundidade `f` não muda de tamanho: ele já está no vidro.

## A distância focal

Falta escolher `f`, a **distância focal**. Ninguém pensa nesse número diretamente. O que se escolhe é o **campo de visão**: o ângulo, de cima a baixo, que a câmera enxerga.

A tela tem 400 unidades de altura, então a borda de cima fica 200 acima do centro. A linha do olho até essa borda faz com o eixo metade do campo de visão. No triângulo formado, a tangente desse meio ângulo é o lado oposto, 200, dividido pelo lado junto, `f`:

```figure field-of-view
O campo de visão, de lado: metade dele, os 200 acima do eixo e a distância focal f formam um triângulo retângulo.
```

Campo mais estreito, distância focal maior, tudo maior na tela. É o que faz uma teleobjetiva. O campo chega em radianos, e o controle do laboratório, que mostra graus, converte com a sua `radians`.

## Chegar perto ou estreitar o campo

Há dois jeitos de fazer uma caixa crescer na tela, e eles não dão o mesmo desenho. Tome duas caixas de 100 de largura, nas profundidades 400 e 800, com `f = 200`. Na tela elas medem 50 e 25: a de trás tem metade da largura da outra.

Chegue 200 mais perto. As profundidades viram 200 e 600, e as larguras, 100 e 33. A da frente dobrou e a de trás cresceu um terço: agora a relação é de três para um. Chegar perto exagera a diferença entre o que está perto e o que está longe.

Volte e, em vez disso, dobre `f` para 400. As larguras viram 100 e 50. A da frente dobrou igual, mas a relação continua de dois para um. Estreitar o campo é ampliar a imagem inteira, sem mudar a relação entre as partes. Fotógrafos usam essa diferença de propósito, e o laboratório tem os dois controles lado a lado para você comparar.

## O que a divisão não aguenta

Leve a distância ao mínimo no laboratório e pense no que acontece se um canto da caixa chegar à profundidade zero. A conta divide por zero. Um pouco além, com profundidade negativa, ela devolve um número com o sinal trocado, e o ponto que estava à direita aparece à esquerda. As peças desta etapa não tratam disso de propósito. Elas projetam pontos que estão diante da câmera, e garantir isso é o trabalho da etapa 12.
