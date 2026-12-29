## Nem todo valor se resolve na mesma hora

Uma folha diz `width: 50%` e `margin-left: 2em`. As duas querem virar pixels, e cada uma espera por uma coisa. O `2em` só precisa da fonte do elemento, que se sabe assim que a cascata termina. O `50%` precisa da largura do pai, e essa só existe depois de o layout montar a página, de cima para baixo.

Resolver tudo cedo obrigaria o navegador a montar o layout no meio do cálculo de um estilo. Resolver tudo tarde faria cada filho refazer a conta do pai ao herdar um valor. O CSS corta no meio, com uma pergunta só: **isto precisa do layout?** O que não precisa se resolve já, e é o que os filhos herdam. O que precisa espera.

## Quatro nomes para um valor

Por isso, pergunte qual é a largura de um parágrafo e o CSS tem quatro respostas, cada uma um passo mais longe da folha e mais perto da tela. O CSS 2.1 dá nome a elas:

- O **valor especificado** é o que a cascata escolheu, ou o que a herança ou o valor inicial deu quando nada foi escolhido. Para `width: 50%`, ele é `50%`.
- O **valor computado** é até onde o valor se resolve sem montar o layout. `2em` vira pixels, porque o tamanho da fonte já se sabe; `50%` de uma largura continua `50%`, porque a largura do pai ainda não se sabe.
- O **valor usado** é o que o layout acaba usando: `50%` de um pai de 784px dá `392px`.
- O **valor real** é o que a tela consegue fazer com ele, depois de arredondar para pixels inteiros do aparelho. Uma largura usada de `277,5px` vira 278 ou 277 numa tela comum. Numa tela de densidade 2, em que cada px do CSS são dois pixels do aparelho, ela cabe exata em 555.

A sua `cascade` devolve só o que as folhas escolheram, como tokens; as especificações mais novas também dão nome a isso, o **valor em cascata**. A sua `computeStyle` completa com a herança e os valores iniciais, o que dá os valores especificados, e devolve os computados. O layout, na próxima parte, os transforma em valores usados.

```figure value-stages
Mude a largura do pai e só o valor usado se mexe; mude a fonte do pai e o computado se mexe também. A diferença entre os dois é precisar ou não do layout.
```

A diferença pesa mais na herança, porque **um filho herda o valor computado**, e não o especificado. Essa regra sozinha explica a maior parte das surpresas abaixo.

## em e porcentagens

`em` é o tamanho da fonte do próprio elemento. No próprio `font-size` isso seria circular, então ali o `em` é o tamanho da fonte do pai, e o `%` também. Por isso o `font-size` precisa ser computado antes de tudo:

```css
div { font-size: 20px }
p   { font-size: 1.5em; margin-left: 1em }
```

A fonte do parágrafo fica 1,5 × 20 = 30px, e a margem dele 1 × 30 = 30px, e não 20. Os filhos herdam `font-size: 30px`, um número de pixels: um `1.5em` dentro dele só multiplica de novo se for declarado de novo.

E declarar de novo sem querer é fácil. Com `li { font-size: 0.8em }`, um item de uma lista tem 12,8px, um item de uma lista dentro dele tem 10,24, e um do terceiro nível, 8,19. A regra é uma só, mas ela casa em cada nível, e cada nível parte do anterior. O CSS tem uma unidade para fugir disso, o `rem`, que é sempre relativo à fonte do `html`; o curso não a lê.

```figure em-compounds
O mesmo `1.5` em três níveis. Declarado em cada um, o `em` multiplica o que já foi multiplicado; herdado, chega como pixels e para.
```

A porcentagem parece mais simples, e a pergunta é sempre **de quê**. A resposta muda com a propriedade:

| Propriedade | A porcentagem é |
|---|---|
| `font-size` | da fonte do pai |
| `line-height` | da fonte do próprio elemento |
| `width` | da largura do bloco que o contém |
| `margin` e `padding`, os de cima e de baixo inclusive | da **largura** do bloco que o contém |
| `height` | da altura do bloco que o contém, se ela foi declarada; senão, vira `auto` |

As duas últimas linhas surpreendem. Um `margin-top: 50%` num pai de 784px de largura dá 392px, seja qual for a altura dele. E `height: 100%` num pai sem altura declarada não faz nada, porque a altura do pai sairia da dos filhos, e a do filho, da do pai. O curso lê a porcentagem só nas três primeiras; nas outras, a declaração cai.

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

Quase toda cor computa em quatro números, vermelho, verde, azul e alfa. O curso lê as formas que cobrem a maioria das páginas: os nomes da tabela `NAMED_COLORS` do núcleo (algumas dezenas das quase 150 que o CSS define), mais `transparent`, que é preto com alfa 0; `#rrggbb`; e `#rgb`, em que cada dígito se repete, e assim `#36c` é `#3366cc`. O CSS também tem `rgb()` e hashes de 4 ou 8 dígitos, com o alfa no fim, e o curso não os lê. Um hash de 5 dígitos não é cor em navegador nenhum, e por isso `color: #12345` é pulado e o valor de antes fica.

`currentcolor` é a `color` do próprio elemento. Ela é o valor inicial das cores de borda, e por isso uma borda sem cor pega a cor do texto, e por isso quase não se vê `border-color` numa folha.

Ela é a exceção à regra dos quatro números. Ela computa **nela mesma**, na palavra, e só vira números no valor usado. A diferença aparece quando alguém a herda:

```html
<div style="color: red;
            border: 1px solid currentcolor">
  <p style="color: blue; border: inherit">
    texto
  </p>
</div>
```

O `p` herda a palavra, e a palavra quer dizer a `color` de quem a tem. No WebKit, a borda dele é azul. O curso simplifica: a `computeStyle` resolve o `currentcolor` na hora, o `p` herda o vermelho já resolvido, e a borda dele sai vermelha.

## O 1/64 de pixel

O WebKit guarda posições e tamanhos num tipo chamado `LayoutUnit`, um número inteiro de 1/64 de pixel. O código dele escreve o 64 como `1 << 6`, um 1 empurrado seis casas binárias para a esquerda, o mesmo que multiplicá-lo por 2 seis vezes. O layout soma larguras e alturas o tempo todo, e números inteiros somam exato, em qualquer ordem. Os de ponto flutuante não: some 0,1 dez vezes no JavaScript e o resultado é 0,9999999999999999.

Todo comprimento que a sua `computeStyle` produz passa por `layoutUnit`, que o corta para o 1/64 de baixo. `0.3em` de uma fonte de 9,75px dá 2,925px, e `layoutUnit` o transforma em 187/64, ou 2 + 59/64, que são 2,921875px. A diferença some na tela, mas decide se uma palavra cabe no fim de uma linha, e a próxima parte do curso depende de acertar isso igual ao WebKit.

```figure sixty-fourths
Todo comprimento cai no 1/64 de baixo. Arraste o valor. No segundo exemplo, 120,01 vira 120 e cabe; 120,02 passa de 120 por um 1/64 e não cabe.
```

Os tamanhos de fonte e o `line-height` são as exceções: o WebKit os guarda como floats de 32 bits, números com fração e uns 7 dígitos de precisão. No curso, o `font-size` computado fica com o valor exato da conta, e o arredondamento só acontece quando a fonte é medida. Um `line-height` em pixels passa pelo `f32` do curso, que arredonda para o mesmo float.

## O que o getComputedStyle devolve de fato

O juiz desta parte é o `getComputedStyle`, e o nome dele não está bem certo. Para a maioria das propriedades ele devolve o valor computado, mas para algumas, `width` e `height` entre elas, devolve o valor usado em pixels quando o elemento está na tela. O CSS Object Model chama isso de **valor resolvido**, e por isso o curso compara as suas larguras na próxima parte, com as caixas que o WebKit montou, e não aqui.
