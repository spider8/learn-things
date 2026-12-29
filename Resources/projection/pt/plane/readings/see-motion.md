## Um ponto no meio do caminho

O segmento de A até B tem duas pontas e uma infinidade de pontos entre elas. Para escolher um deles basta um número: que fração do caminho já foi andada. Zero é a partida, um é a chegada, meio é o meio. Esse número costuma se chamar `t`.

Na etapa 3 do percurso guiado, a barra de `t` move o ponto P sobre o segmento. As três marcas pequenas ficam em um quarto, metade e três quartos do caminho, para você conferir a conta contra o desenho.

## Uma coordenada por vez

Comece com um número só. De 10 até 30 o passo é 30 − 10 = 20. Em `t = 0,25` foi andado um quarto do passo, 5, e o valor é 10 + 5 = 15. Em `t = 0,5` é 10 + 10 = 20.

```ts
function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}
```

A leitura da fórmula é a mesma da etapa 2: o começo mais uma fração do passo. Ela não precisa saber se o caminho sobe ou desce. De 30 até 10 o passo é −20, e em `t = 0,25` o valor é 30 − 5 = 25.

Esse cálculo é a **interpolação linear**. "Linear" porque andar o dobro de `t` anda o dobro do caminho. O nome curto, `lerp`, vem de *linear interpolation* e aparece em quase todo motor gráfico.

## O ponto inteiro

Um ponto tem duas coordenadas, e a etapa 2 mostrou que elas são independentes. Então interpolar um ponto é interpolar cada coordenada com o **mesmo** `t`. De A em `(60, 90)` até B em `(300, 160)`:

```figure lerp-point
P entre A e B: o mesmo t dá a fração já andada em x e em y.
```

Se cada coordenada usasse um `t` diferente, o ponto sairia do segmento. Com o mesmo `t`, ele anda em linha reta e em passo constante. A conta funciona igual com três coordenadas, e é assim que ela vai ser usada da parte 2 em diante.

## Além das pontas

A fórmula não para em 0 nem em 1. `lerp(10, 30, 1.5)` é 40 e `lerp(10, 30, -0.5)` é 0: o ponto continua na mesma reta, depois de B ou antes de A. A sua peça não deve cortar `t`. Quem decide se um valor fora do intervalo faz sentido é quem chama.

Na ponta há um detalhe dos números com vírgula. `lerp(0.2, 0.9, 1)` devolve 0,8999999999999999 em vez de 0,9, porque `0.9 - 0.2` já saiu arredondado. Os testes comparam com folga por causa disso, e quem precisa do valor exato na chegada usa `b` direto.

## O relógio

Até aqui é você quem escolhe `t`. Para o ponto andar sozinho, troque a mão por um relógio: se a viagem dura 4 segundos e já passaram 1,5, então `t` vale 1,5 / 4 = 0,375. O app faz essa divisão e chama a sua peça a cada quadro.

Existe outro jeito de animar, que parece mais simples: a cada quadro, some um pouquinho à posição. Ele tem dois defeitos. O primeiro é que a velocidade passa a depender de quantos quadros a tela desenha por segundo. O segundo é que a posição vira uma memória: para voltar dois segundos seria preciso desfazer cada soma, ou ter guardado o caminho.

Um exemplo com números: somando 2 unidades por quadro, uma tela de 60 quadros por segundo anda 120 unidades em um segundo, e uma de 120 quadros anda 240. Com o relógio, as duas perguntam onde o ponto está no segundo 1 e recebem a mesma resposta; a tela mais rápida só pergunta mais vezes.

O primeiro defeito tem conserto: em vez de somar um número fixo, multiplique a velocidade pela duração do quadro, que costuma se chamar `dt`. Com `x = x + 120 * dt`, um quadro de 1/60 de segundo soma 2, um de 1/120 soma 1, e as duas telas andam 120 por segundo. O segundo defeito continua, porque a posição ainda depende de todas as somas anteriores.

```figure frame-or-clock
O mesmo segundo em duas telas: somar por quadro anda distâncias diferentes, e só a posição tirada do relógio volta no tempo sem guardar nada.
```

Jogos usam `dt` e aceitam a memória, porque o jogador muda a velocidade a cada instante e não existe fórmula para o que ele ainda vai fazer. Aqui o trajeto é conhecido do começo ao fim, e dá para perguntar por qualquer instante dele.

Calcular a posição a partir do instante não tem nenhum dos dois defeitos. Pausar é parar o relógio. Voltar é pedir um `t` menor. Pular para o fim é pedir `t = 1`. A mesma pergunta dá sempre a mesma resposta, e por isso as peças desta etapa não guardam nada entre uma chamada e outra.

## Onde isso volta

A interpolação aparece mais três vezes. No recorte da etapa 12, ela acha o ponto em que uma aresta atravessa o limite da câmera. Na passagem do mapa ao globo, cada lugar anda da posição plana até a posição na esfera com um `lerp`. E o sinal da última etapa é esta ideia levada até o fim: a posição dele em qualquer segundo, para a frente ou para trás, sai de uma conta que depende só do relógio.
