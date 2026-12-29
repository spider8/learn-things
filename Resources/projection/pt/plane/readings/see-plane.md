## Uma folha em branco

O curso termina com uma placa de computador vista de qualquer ângulo, com um sinal correndo entre a CPU e a RAM. Tudo isso vai ser feito de pontos, e todo ponto vai acabar no mesmo lugar: uma área de desenho plana. Por isso a primeira etapa não tem nada de 3D. Ela começa com a área vazia e uma pergunta só: como dizer onde um ponto está?

A resposta são dois números. Escolha um canto para ser o começo de tudo, a **origem**, e diga quanto andar a partir dele em duas direções. Com a grade ligada na etapa 1 do percurso guiado, cada linha fica a 40 unidades da vizinha, e dá para contar: um ponto três linhas para a direita e duas para baixo é `(120, 80)`.

## A origem e as duas direções

Na tela, a origem é o canto de cima à esquerda. O primeiro número, x, cresce para a direita. O segundo, y, cresce **para baixo**. Quem vem dos gráficos da escola estranha, porque lá o y sobe. Telas herdaram a direção da escrita: a primeira linha de um texto fica no alto e as seguintes vêm embaixo dela.

Essa escolha vai acompanhar o curso inteiro. Quando a altura do mundo aparecer, na parte 2, subir no mundo vai significar diminuir o segundo número da tela, e haverá um sinal de menos para lembrar disso em cada projeção.

## As unidades do desenho

A janela do app muda de tamanho. Se os pontos fossem guardados em pixels do painel, um desenho feito numa janela pequena ficaria espremido num canto de uma janela grande. A saída é desenhar numa área de tamanho fixo e só depois encaixá-la no painel. No SVG essa área se chama `viewBox`:

```svg
<svg viewBox="0 0 640 400">
  <circle cx="320" cy="200" r="6" />
</svg>
```

O círculo está no centro, em `(320, 200)`, seja o painel do tamanho que for. Neste curso o desenho tem sempre 640 por 400 unidades, e a constante `VIEW` guarda esses dois números.

O SVG recebe os cantos em números com vírgula. Quem decide quais pixels da tela ficam dentro de cada contorno é o programa que abre o arquivo, e esse trabalho se chama **rasterização**. O nosso motor para antes dela, e a leitura **Um número por pixel**, na parte da câmera, mostra o que acontece depois.

## Do desenho ao painel

Encaixar o desenho no painel pede uma escala e duas margens. A escala é quantas unidades do painel cada unidade do desenho ocupa. Há uma candidata para a largura e outra para a altura, e vale a **menor**: com a maior, o desenho passaria do painel na outra direção.

Um painel de 1000 × 400 dá as razões 1000 / 640 = 1,5625 e 400 / 400 = 1. Vale 1. O desenho ocupa 640 unidades de largura e sobram 360, que são repartidas: 180 de cada lado. Na altura não sobra nada.

```figure fit-viewbox
O desenho de 640 × 400 dentro de um painel: a menor das duas razões é a escala, e a sobra vira duas margens iguais. Mude o tamanho do painel.
```

Um ponto do desenho vai para a margem mais a coordenada vezes a escala. O centro `(320, 200)` cai em `(180 + 320, 0 + 200)`, que é `(500, 200)`: o centro do painel. Num painel alto, de 320 × 600, a escala é 0,5, a sobra fica em cima e embaixo, e `(100, 100)` cai em `(50, 250)`. Usar uma escala única nas duas direções é o que impede um círculo de virar uma elipse.

## Do painel ao desenho

Um clique chega em unidades do painel. Para saber em que ponto do desenho ele caiu, desfaça os dois passos na ordem inversa: primeiro tire a margem, depois divida pela escala. No painel de 1000 × 400, um clique em `(500, 200)` vira `((500 − 180) / 1, (200 − 0) / 1)`, de novo `(320, 200)`.

A ordem importa. Dividir antes de tirar a margem dá outro número sempre que a escala não é 1. E um clique na margem dá uma coordenada fora do desenho: em `(90, 200)` o resultado é `(−90, 200)`. Isso não é um erro, é a resposta certa para um clique que não acertou o desenho.

Ir e voltar tem de chegar ao mesmo ponto. A etapa 1 mostra essa conferência o tempo todo: o anel em volta de P é o ponto depois de passar por `toPanel` e voltar por `toDrawing`.

## O que vem depois

As próximas doze etapas produzem pontos em unidades do desenho, e nenhuma delas volta a pensar no tamanho da janela. Quando você exportar um quadro como SVG, no fim do curso, o arquivo vai trazer o mesmo `viewBox` de 640 por 400 e os mesmos números que você vê nas contas.

Com um ponto no lugar, a próxima pergunta é o que existe entre dois pontos.
