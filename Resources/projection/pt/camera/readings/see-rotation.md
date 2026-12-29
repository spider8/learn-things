## Um ponto é uma receita

O ponto `(40, 20)` diz onde ele está, e diz também como chegar lá: ande 40 passos ao longo da seta X e 20 ao longo da seta Y, cada passo de comprimento 1. Foi assim que a etapa 5 montou a isométrica, com três setas no lugar de duas.

Essa leitura resolve o giro quase sozinha. Se você gira a folha, as duas setas giram com ela, e a receita não muda: 40 passos na seta X, para onde quer que ela aponte agora, e 20 na seta Y. Girar um ponto é girar as setas e seguir a mesma receita.

## Para onde vai cada seta

Chame o ângulo do giro de θ, a letra grega teta. A seta X apontava para a direita, então agora aponta para `direction(θ)`, a peça da etapa 4: cosseno para o lado, seno para baixo. A seta Y estava 90° adiante da X e continua 90° adiante dela. Ela vai para `direction(θ + 90)`.

Com θ = 30°, a seta X vai para (0,866; 0,5) e a seta Y vai para (−0,5; 0,866). São os mesmos dois números, trocados de lugar e com um sinal de menos. O sinal vem do tombo da seta Y: ela apontava para baixo, sem nada na horizontal, e ao girar se inclina para o lado dos x negativos. Vale para qualquer ângulo, e a seta Y vai sempre para (−sen θ; cos θ).

Falta seguir a receita, x passos na primeira seta e y na segunda, e juntar por coordenada:

```ts
const [cos, sin] = direction(angle);
const turned = [x * cos - y * sin, x * sin + y * cos];
```

O ponto `(40, 20)` girado de 30° é 40 × (0,866; 0,5) + 20 × (−0,5; 0,866), que dá (24,64; 37,32).

```figure turn-point
Girar o ponto é girar as duas setas e seguir a mesma receita: cada coluna da tabela diz para onde uma seta foi.
```

Duas conferências saem de graça. A distância até a origem é 44,72 antes e depois, porque um giro não estica nada. E há ângulos que você prevê sem fazer conta: com 90° o ponto vai para `(−20, 40)`, com 180° vai para `(−40, −20)`.

O erro mais comum aqui é gravar o x novo por cima do antigo e usá-lo na conta do y. Com 90°, x vira −20, e o y sai −20 em vez de 40. As duas contas precisam do x e do y de antes do giro.

## O sentido do giro

Um ângulo positivo leva a seta X na direção da seta Y. No caderno da escola, com Y para cima, isso é o sentido anti-horário. Na tela o segundo número cresce para baixo, e o mesmo giro sai horário. A conta é igual nos dois casos.

Para desfazer um giro, gire de −θ. O cosseno não muda, e o seno troca de sinal. A tabela da volta é então a da ida com o sinal de menos na outra ponta, que é o mesmo que trocar as linhas pelas colunas.

## Em volta de um eixo

No espaço, um giro acontece em volta de um eixo, e o que está sobre o eixo não sai do lugar. Girar em volta de Z é o giro da folha, feito com x e y, e a altura não participa: com 90°, `(40, 20, 7)` vai para `(−20, 40, 7)`.

Girar em volta de X deixa x parado e faz a mesma conta com y e z, levando a seta Y na direção da Z. A fórmula é uma só. O que muda é o par de números que entra nela.

## A ordem importa

Na folha, girar 30° e depois 50° dá 80°, e na ordem contrária também, porque os ângulos se somam. Com eixos diferentes isso acaba. Tome `(1, 0, 0)`. Um giro de 90° em volta de Z o leva a `(0, 1, 0)`, e outro de 90° em volta de X leva este a `(0, 0, 1)`. Na ordem contrária, o giro em X não faz nada, porque o ponto está sobre o próprio eixo, e o giro em Z o deixa em `(0, 1, 0)`.

A câmera da próxima leitura é feita de dois giros, e a ordem deles aparece na imagem. Primeiro ela se inclina em torno da própria direita, e depois dá a volta em torno do Z do mundo. A volta não levanta nenhum lado da câmera, e o horizonte fica reto. Na ordem trocada ela dá a volta antes, e o X do mundo já não é a direita dela quando chega a hora de inclinar: um lado sobe mais que o outro.

```figure rotation-order
Os mesmos dois ângulos nas duas ordens: inclinar antes de dar a volta mantém o horizonte reto, e na ordem contrária ele entorta.
```

## Girar e mover

Todas essas contas giram em volta da origem. Com a peça ainda na origem, é o que se espera. Com a peça já no lugar dela na cena, o giro a carrega junto.

Pegue o canto `(10, 0, 0)` de uma peça, um giro de 90° em volta de Z e um deslocamento de 100 em X. Girando e depois movendo, ele vai para `(0, 10, 0)` e termina em `(100, 10, 0)`. Movendo e depois girando, ele vai para `(110, 0, 0)` e termina em `(0, 110, 0)`, do outro lado da cena.

```figure turn-or-move
As mesmas duas operações em ordem trocada: girar e depois mover deixa a peça girada no lugar novo, e mover e depois girar a faz dar a volta na origem.
```

Por isso uma cena se monta nesta ordem: a peça nasce em volta da origem, nas coordenadas locais da etapa 7, gira ali mesmo e só então recebe a posição. Para girar em volta de outro ponto, tire esse ponto, gire e some-o de volta. É o arranjo de **Centro, escala e origem**, na etapa 5, com o giro no meio.

## Guarde o ângulo, não o resultado

Uma peça que gira na tela pode ser calculada de dois jeitos. Um gira 1° a cada quadro o ponto que o quadro anterior deixou. O outro guarda o ponto original e o gira pelo ângulo que o relógio manda. É a escolha da etapa 3 outra vez, e o primeiro jeito tem os mesmos dois defeitos.

Ele ganha um terceiro, porque cada giro arredonda um pouco e o seguinte parte do valor arredondado. Com números de 4 bytes, comuns em jogos, e 60 quadros por segundo, uma hora disso leva a distância de `(40, 20)` até a origem de 44,72 a 44,86. A peça cresce sem que ninguém tenha pedido.

Com três giros em sequência dá para virar uma peça para qualquer lado, e muitos programas pedem três ângulos. Há um limite conhecido: quando o giro do meio chega a 90°, o primeiro e o último passam a girar em volta da mesma reta, e um dos três movimentos se perde. Motores de jogo fogem disso guardando o giro em quatro números, um **quatérnio**. A câmera deste curso tem dois ângulos só, e não precisa dele.
