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

## Órbita e elevação

Dois ângulos bastam para apontar a câmera. O **azimute** diz em que ponto da volta em torno da cena ela está: zero é de frente para o eixo Y, e o ângulo cresce em direção ao eixo X. A **elevação** diz quanto ela subiu: zero é na altura do chão, 90° é bem em cima.

As três direções saem dos senos e cossenos desses ângulos, com a peça `direction` da etapa 4:

```ts
const [cosA, sinA] = direction(azimuth);
const [cosE, sinE] = direction(elevation);
const right = [cosA, -sinA, 0];
const up = [-sinA * sinE, -cosA * sinE, cosE];
const forward = [-sinA * cosE, -cosA * cosE, -sinE];
```

A direita nunca sai do chão: o terceiro número dela é sempre zero, e é isso que mantém o horizonte reto. A frente desce conforme a elevação sobe. E como nenhuma conta divide nada, olhar bem de cima não é caso especial: com elevação 90° a frente vira `(0, 0, −1)`, o alto deita no chão e a tela mostra a planta.

## Onde fica o olho

O laboratório não pede o olho diretamente. Ele pede um **alvo**, o ponto para onde a câmera olha, uma distância e um deslocamento lateral, e monta o olho com a sua base: alvo − frente × distância + direita × deslocamento. Recuar ao longo da frente afasta a câmera do alvo. Somar um pouco da direita desliza a câmera de lado sem girá-la. A miniatura vista de cima mostra essas três coisas: o alvo, o olho e as setas da base.

## A isométrica, de novo

Procure no laboratório a vista em que a caixa encaixa no contorno tracejado. Ela aparece com azimute 45° e elevação de cerca de 35,264°. O azimute é o esperado: a câmera fica na diagonal entre X e Y. A elevação surpreende, porque o desenho isométrico é conhecido pelos seus 30°.

São ângulos de coisas diferentes. Os 30° medem, **na tela**, a inclinação das setas dos eixos do chão. Os 35,264° medem, **no mundo**, quanto a câmera subiu. Ela olha ao longo da diagonal `(1, 1, 1)`, que sobe 1 a cada √3 de comprimento, e o ângulo cujo seno é 1/√3 é esse.

Falta um detalhe. Vista por essa câmera, uma unidade ao longo de X ocupa na tela cos 45° × 1 ≈ 0,707 para o lado, e a fórmula da etapa 5 dava √3/2 ≈ 0,866. A razão entre os dois é √1,5, cerca de 1,2247. O desenho isométrico é a imagem dessa câmera ampliada por esse fator, para que cada eixo meça exatamente 1.

## Mão esquerda

Um último aviso sobre o mundo deste curso. Aponte o polegar ao longo de X e o indicador ao longo de Y, como eles foram desenhados desde a parte 2: X descendo para a direita, Y descendo para a esquerda. O dedo médio só aponta para cima, como Z, na mão **esquerda**. Muitos livros e programas usam um trio de mão direita, e isso muda alguns sinais. Aqui tudo é coerente com o desenho que você fez, e a diferença só vai aparecer uma vez: ao abrir **Do mapa ao globo**, onde as coordenadas geográficas seguem a outra mão.
