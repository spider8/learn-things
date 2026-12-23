## Quatro nomes para um valor

Pergunte qual é a largura de um parágrafo e o CSS tem quatro respostas, cada uma um passo mais longe da folha e mais perto da tela. O CSS 2.1 dá nome a elas:

- O **valor especificado** é o que a cascata escolheu, ou o que a herança ou o valor inicial deu quando nada foi escolhido. Para `width: 50%`, ele é `50%`.
- O **valor computado** é até onde o valor se resolve sem montar o layout. `2em` vira pixels, porque o tamanho da fonte já se sabe; `50%` de uma largura continua `50%`, porque a largura do pai ainda não se sabe.
- O **valor usado** é o que o layout acaba usando: `50%` de um pai de 784px dá `392px`.
- O **valor real** é o que a tela consegue fazer com ele, depois de arredondar para pixels inteiros do aparelho.

A sua `cascade` devolve só o que as folhas escolheram, como tokens; as especificações mais novas também dão nome a isso, o **valor em cascata**. A sua `computeStyle` completa com a herança e os valores iniciais, o que dá os valores especificados, e devolve os computados. O layout, na próxima parte, os transforma em valores usados.

```figure value-stages
A `width`, a `margin-left` e o `font-size` de um parágrafo em cada etapa, com destaque onde o valor muda: a herança preenche o `font-size` no valor especificado, `2em` vira `32px` no computado, e `50%` só vira `392px` no usado.
```

A diferença pesa mais na herança, porque **um filho herda o valor computado**, e não o especificado. Essa regra sozinha explica a maior parte das surpresas abaixo.

## em e porcentagens

`em` é o tamanho da fonte do próprio elemento. No próprio `font-size` isso seria circular, então ali o `em` é o tamanho da fonte do pai, e o `%` também. Por isso o `font-size` precisa ser computado antes de tudo:

```css
div { font-size: 20px }
p   { font-size: 1.5em; margin-left: 1em }
```

A fonte do parágrafo fica 1,5 × 20 = 30px, e a margem dele 1 × 30 = 30px, e não 20. Os filhos herdam `font-size: 30px`, um número de pixels: um `1.5em` dentro dele só multiplica de novo se for declarado de novo.

`line-height` é onde a regra de herdar valores computados aparece melhor. Estas duas parecem iguais:

```css
div { font-size: 10px; line-height: 150% }
div { font-size: 10px; line-height: 1.5 }
```

Com `150%`, o valor computado é 15px, e todo descendente herda 15px, até um título com letra de 32px, cujas linhas então se sobrepõem. Com o número puro `1.5`, o valor computado é o próprio número, e cada descendente o multiplica pela própria fonte. Por isso o `line-height` sem unidade é o mais seguro de escrever.

```figure inherited-line-height
Um título de 32px dentro de um `div` com letra de 10px. Com `150%`, as linhas dele têm 15px de altura e se sobrepõem; com `1.5`, têm 48px e cabem.
```

## Cores

Uma cor computa em quatro números, vermelho, verde, azul e alfa. O curso lê as formas que cobrem a maioria das páginas: os nomes da tabela `NAMED_COLORS` do núcleo (algumas dezenas das quase 150 que o CSS define), mais `transparent`, que é preto com alfa 0; `#rrggbb`; e `#rgb`, em que cada dígito se repete, e assim `#36c` é `#3366cc`. O CSS também tem `rgb()` e hashes de 4 ou 8 dígitos, com o alfa no fim, e o curso não os lê. Um hash de 5 dígitos não é cor em navegador nenhum, e por isso `color: #12345` é pulado e o valor de antes fica.

`currentcolor` é a `color` do próprio elemento. Ela é o valor inicial das cores de borda, e por isso uma borda sem cor pega a cor do texto, e por isso quase não se vê `border-color` numa folha.

## O 1/64 de pixel

O WebKit guarda posições e tamanhos num tipo chamado `LayoutUnit`, um número inteiro de 1/64 de pixel. O código dele escreve o 64 como `1 << 6`, um 1 empurrado seis casas binárias para a esquerda, o mesmo que multiplicá-lo por 2 seis vezes. O layout soma larguras e alturas o tempo todo, e números inteiros somam exato, em qualquer ordem. Os de ponto flutuante não: some 0,1 dez vezes no JavaScript e o resultado é 0,9999999999999999.

Todo comprimento que a sua `computeStyle` produz passa por `layoutUnit`, que o corta para o 1/64 de baixo. `0.3em` de uma fonte de 9,75px dá 2,925px, e `layoutUnit` o transforma em 187/64, 2,921875px. A diferença some na tela, mas decide se uma palavra cabe no fim de uma linha, e a próxima parte do curso depende de acertar isso igual ao WebKit.

Os tamanhos de fonte e o `line-height` são as exceções: o WebKit os guarda como floats de 32 bits, números com fração e uns 7 dígitos de precisão. No curso, o `font-size` computado fica com o valor exato da conta, e o arredondamento só acontece quando a fonte é medida. Um `line-height` em pixels passa pelo `f32` do curso, que arredonda para o mesmo float.

## O que o getComputedStyle devolve de fato

O juiz desta parte é o `getComputedStyle`, e o nome dele não está bem certo. Para a maioria das propriedades ele devolve o valor computado, mas para algumas, `width` e `height` entre elas, devolve o valor usado em pixels quando o elemento está na tela. O CSS Object Model chama isso de **valor resolvido**, e por isso o curso compara as suas larguras na próxima parte, com as caixas que o WebKit montou, e não aqui.
