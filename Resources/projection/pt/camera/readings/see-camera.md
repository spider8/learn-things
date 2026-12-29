## Uma vista só não basta

A projeção isométrica da etapa 5 tem os pesos escritos dentro dela. O √3/2 e o 1/2 dizem para onde cada eixo aponta na tela, e não há como pedir outra vista sem reescrever a fórmula. Uma cena que dá para rodear precisa de outra ideia: em vez de decorar para onde os eixos vão, descrever **quem olha** e calcular o resto.

A matemática já está toda nas suas mãos. Uma câmera são um ponto e três setas, e medir uma cena com ela usa só `subtract` e `dot`.

## Três direções

Fique de pé diante da cena. Você tem um lugar, o **olho**, e três direções que são suas: a sua direita, o seu alto e a sua frente. As três têm comprimento 1 e formam ângulos retos entre si. Esse trio é a **base** da câmera, e ele é escrito em coordenadas do mundo.

De frente para o eixo Y, com o olho na altura do chão, a base é fácil de ler: a direita é `(1, 0, 0)`, ao longo de X; o alto é `(0, 0, 1)`, ao longo de Z; e a frente é `(0, −1, 0)`, contra o eixo Y, porque você está olhando para a origem a partir do lado dos Y positivos.

## Medir com o produto escalar

Onde está um ponto, do jeito que a câmera vê? Primeiro tire o olho do ponto: o resultado é o passo do olho até ele. Depois pergunte quanto desse passo corre ao longo de cada direção da base. O produto escalar com uma seta de comprimento 1 responde exatamente isso.

```figure camera-axes
O passo do olho até o ponto, medido ao longo da direita, do alto e da frente. Mova o olho: o ponto fica parado no mundo e desliza na imagem.
```

O passo é `(3, −6, 5)`. Ao longo da direita ele vale 3. Ao longo do alto, 5. Ao longo da frente, (−6) × (−1) = 6. O ponto está 3 à direita, 5 acima e 6 adiante. Esses três números são as coordenadas no **espaço da câmera**, e o terceiro tem nome próprio, **profundidade**: positiva à frente, zero no olho, negativa atrás.

A resposta à pergunta da etapa sai daqui. Se o olho anda 2 para a direita, o passo até o ponto perde 2 nessa direção, e o ponto aparece 2 mais à esquerda. A cena não se mexeu. Mudou o lugar de onde ela é medida.

A mesma imagem sai pelo caminho contrário, com o olho parado e a cena andando 2 para a esquerda. Com giros também: dar uma volta com a câmera para um lado ou girar a cena o mesmo tanto para o outro desenha a mesma coisa. Por isso muitos motores juntam o lugar da peça e o da câmera numa conta só, a **matriz modelo-vista**.

## Órbita e elevação

Dois ângulos bastam para apontar a câmera. O **azimute** diz em que ponto da volta em torno da cena ela está: zero é de frente para o eixo Y, e o ângulo cresce em direção ao eixo X. A **elevação** diz quanto ela subiu: zero é na altura do chão, 90° é bem em cima.

As três direções saem de dois giros, um para cada ângulo. Comece com a câmera de frente para o eixo Y: direita `(1, 0, 0)`, alto `(0, 0, 1)`, frente `(0, −1, 0)`.

Primeiro suba. A câmera se inclina em torno da própria direita, que por isso não muda. O alto e a frente giram no plano YZ: o alto vira `(0, −sen e, cos e)`, e a frente, `(0, −cos e, −sen e)`. Confira com 90°: alto `(0, −1, 0)` e frente `(0, 0, −1)`, olhando para o chão.

Agora dê a volta em torno do eixo Z, que não mexe no terceiro número. É o giro de **Girar um ponto** com o sinal do ângulo trocado, porque o azimute cresce de Y para X: `(x, y)` vai para `(x · cos a + y · sen a, −x · sen a + y · cos a)`. A direita vira `(cos a, −sen a, 0)`. No alto e na frente, que só tinham y, esse número se reparte entre x e y. Com a peça `direction` da etapa 4, o resultado é este:

```ts
const [cosA, sinA] = direction(azimuth);
const [cosE, sinE] = direction(elevation);
const right = [cosA, -sinA, 0];
const up = [-sinA * sinE, -cosA * sinE, cosE];
const forward = [-sinA * cosE, -cosA * cosE, -sinE];
```

```figure camera-orbit
A câmera vista de fora e o que ela vê. Girar o trio muda as três medidas do ponto, e elas têm sempre o comprimento do passo até ele.
```

A direita nunca sai do chão: o terceiro número dela é sempre zero, e é isso que mantém o horizonte reto. Quem garante o zero é a ordem dos giros, com a volta em torno do Z do mundo por último. Com a ordem trocada, na vista isométrica, o horizonte entortaria 26,6°.

A frente desce conforme a elevação sobe. E como nenhuma conta divide nada, olhar bem de cima não é caso especial: com elevação 90° a frente vira `(0, 0, −1)`, o alto deita no chão e a tela mostra a planta.

Um giro não estica nem entorta nada, e as três setas continuam com comprimento 1 e em ângulo reto para qualquer par de ângulos. Duas coisas vêm daí. A primeira é que medir não muda tamanhos. Com azimute 30° e elevação 20°, o passo do olho `(94; 162,8; 68,4)` até `(40, 0, 30)` mede 175,72 no mundo, e as medidas `(34,64; 21,35; 170,95)`, tomadas como uma seta, também medem 175,72.

A segunda é que dá para voltar sem conta nova: o olho + 34,64 × direita + 21,35 × alto + 170,95 × frente devolve o ponto. Escritas em três linhas, como na tabela da figura, as setas são o giro da **matriz de vista**. A tabela que o desfaz é a mesma, com linhas e colunas trocadas.

## Onde fica o olho

A etapa 10 do percurso guiado não pede o olho diretamente. Ela pede um **alvo**, o ponto para onde a câmera olha, uma distância e um deslocamento lateral, e monta o olho com a sua base: alvo − frente × distância + direita × deslocamento. Recuar ao longo da frente afasta a câmera do alvo. Somar um pouco da direita desliza a câmera de lado sem girá-la. A miniatura vista de cima mostra essas três coisas: o alvo, o olho e as setas da base.

Muitos programas fazem o contrário: recebem o olho e o alvo e tiram a base deles, numa função que costuma se chamar `lookAt(olho, alvo, cima)`. A frente é o passo até o alvo, normalizado. A direita é o produto vetorial entre o alto do mundo, `(0, 0, 1)`, e a frente, também normalizado. O alto da câmera é o produto entre a frente e a direita. A ordem dentro de cada produto depende da mão dos eixos, assunto do fim desta leitura.

Esse caminho tem um buraco. Olhando direto para baixo, a frente e o alto do mundo ficam na mesma linha, o produto vetorial dá `(0, 0, 0)` e não sobra direita nenhuma. Os dois ângulos deste curso evitam o caso.

## A isométrica, de novo

Procure na etapa 10 a vista em que a caixa encaixa no contorno tracejado. Ela aparece com azimute 45° e elevação de cerca de 35,264°. O azimute é o esperado: a câmera fica na diagonal entre X e Y. A elevação surpreende, porque o desenho isométrico é conhecido pelos seus 30°.

São ângulos de coisas diferentes. Os 30° medem, **na tela**, a inclinação das setas dos eixos do chão. Os 35,264° medem, **no mundo**, quanto a câmera subiu. Ela olha ao longo da diagonal `(1, 1, 1)`, que sobe 1 a cada √3 de comprimento, e o ângulo cujo seno é 1/√3 é esse.

Falta um detalhe. Vista por essa câmera, uma unidade ao longo de X ocupa na tela cos 45° × 1 ≈ 0,707 para o lado, e a fórmula da etapa 5 dava √3/2 ≈ 0,866. A razão entre os dois é √1,5, cerca de 1,2247. O desenho isométrico é a imagem dessa câmera ampliada por esse fator, para que cada eixo meça exatamente 1.

## Mão esquerda

Um último aviso sobre o mundo deste curso. Aponte o polegar ao longo de X e o indicador ao longo de Y, como eles foram desenhados desde a parte 2: X descendo para a direita, Y descendo para a esquerda. O dedo médio só aponta para cima, como Z, na mão **esquerda**. Muitos livros e programas usam um trio de mão direita, e isso muda alguns sinais. Aqui tudo é coerente com o desenho que você fez. A diferença aparece ao comparar com outros sistemas, como já aconteceu com o sentido dos cantos no OpenGL, e volta em **Do mapa ao globo**, onde as coordenadas geográficas seguem a outra mão.
