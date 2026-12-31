## Uma folha escrita para o navegador de amanhã

Uma folha de estilo é uma lista de **regras**. Cada regra tem um **seletor**, que diz quais elementos ela estiliza, e um bloco de **declarações**, cada uma com o nome de uma propriedade, `:` e um valor. Ler a folha são duas passadas: a primeira corta o texto em tokens, e a segunda agrupa os tokens em regras.

O que decide a forma desse parser é o tempo. Uma folha publicada hoje é aberta por navegadores de cinco anos atrás e pelos de daqui a cinco. Se o parser parasse na primeira palavra que não conhece, ninguém poderia usar uma propriedade nova antes de todos os leitores trocarem de navegador. O CSS1, de 1996, já trazia a regra que evita isso: o que não se entende é jogado fora, e o resto vale.

## Tokens que não são os do HTML

O CSS não tem tags. Os tokens dele parecem os de uma linguagem de programação: nomes, números, textos entre aspas e pontuação. Alguns juntam o que parece ser duas coisas, e a fronteira entre eles importa:

| Texto | Tokens |
|---|---|
| `12px` | um: a dimensão 12, com a unidade `px` |
| `50%` | um: a porcentagem 50 |
| `-3px` | um: a dimensão −3, porque o sinal encostado faz parte do número |
| `- x` | três: um `-` solto, um espaço e um nome |
| `#main` | um hash que é id |
| `#1a` | um hash que não é id, porque um nome não começa com algarismo |
| `rgb(` | um: o nome de uma função com o parêntese dela |

O `-3px` explica um erro clássico. Em `calc(10px -3px)` não há subtração nenhuma: são dois comprimentos, um ao lado do outro, e o navegador recusa a declaração. Com espaço dos dois lados do sinal, `calc(10px - 3px)` dá 7px.

O espaço também é um token, o que é raro numa linguagem. Aqui ele quer dizer alguma coisa: `div p` e `divp` são seletores diferentes, e em `div p` é o espaço que liga os dois nomes.

## Um erro leva só o pedaço em que está

Jogar fora o que não se entende só funciona com uma resposta exata para "onde isso acaba?". A especificação escolheu fronteiras que não dependem de conhecer a propriedade, só a pontuação:

| O que não se entende | O que cai |
|---|---|
| uma declaração sem `:` ou sem valor | ela, até o `;` ou o `}` |
| um valor que a propriedade não aceita | a declaração |
| um seletor | a regra inteira, com o bloco |
| uma regra com `@` desconhecida | até o `;` dela, ou até o fim do bloco |
| um bloco que não fecha | nada: o fim da folha o fecha |

A folha abaixo tem um erro de quase cada tipo:

```figure css-recovery
Um erro leva só o pedaço em que está. Clique num ponto e vírgula, numa chave ou no fim do comentário para apagá-lo e veja até onde o estrago vai.
```

Repare em quem joga fora o quê. O parser não sabe quais propriedades existem. Para ele, `colr: red` é um nome, dois pontos e um valor, uma declaração perfeita. Quem a recusa é a cascata, que conhece as propriedades e o que cada uma aceita. Já `color navy` não tem `:`, e o parser a descarta sem saber o que `color` quer dizer.

O tamanho do estrago depende do sinal que falta. Sem um `;`, duas declarações viram uma só, e as duas caem. Sem o `}` da linha 7, as regras de baixo viram parte da última declaração do bloco, e caem junto com ela. Sem o fim do comentário, o resto da folha é comentário.

Quem escreve CSS usa essa regra de propósito:

```css
p { color: teal; color: oklch(60% 0.12 200) }
```

Um navegador antigo não conhece `oklch`, descarta a segunda declaração e fica com a primeira. Um novo aceita as duas, e vale a que vem depois. Nenhum dos dois precisou saber do outro.

## O seletor se lê de trás para a frente

Com a regra lida, falta saber a quem ela se aplica. A pergunta natural seria "quais elementos este seletor pega?". O navegador faz a contrária. Ele tem um elemento na mão, que acabou de entrar na árvore, e pergunta de cada regra: "este elemento casa?".

Um seletor é uma cadeia de **compostos**, e cada composto descreve um elemento só: `p`, `.note`, `div.a`. Entre dois compostos há um **combinador**. O espaço pede um ancestral, em qualquer altura; o `>` pede o pai. O composto da ponta direita fala do próprio elemento, e os outros, do que está em volta dele. Por isso a leitura começa pela direita:

```figure selector-match
O navegador lê o seletor de trás para a frente e sobe a árvore. O `.b` mais próximo não tem um `.a` como pai, e ele volta para tentar o seguinte.
```

A ponta direita responde quase sempre com um não, e o não é barato: só o elemento é olhado. A busca só sobe quando ele serve.

O primeiro exemplo mostra por que a busca precisa saber voltar atrás. Em `.a > .b .c`, o `span` serve para `.c`, e o `.b` mais próximo está logo acima. O `>` pede que o pai desse `.b` seja o `.a`, e não é. Desistir aí daria a resposta errada, porque existe outro `.b` mais acima, e o pai desse é o `.a`. Quando o que está à esquerda falha, o espaço tenta o ancestral seguinte. O `>` não tem outra tentativa, porque pai só existe um.

## A conta, e o atalho que a diminui

A página inicial do site de bolso tem 44 elementos, e as folhas dela, contando a do navegador, têm 56 seletores. Perguntar tudo a todos são 44 × 56 = 2.464 perguntas, numa página pequena. Num site com 2.000 elementos e 5.000 seletores seriam dez milhões, a cada vez que o estilo inteiro fosse calculado.

O atalho é não perguntar o que já se sabe. Se o último composto de uma regra é `.note`, só um elemento com a classe `note` pode casar. O WebKit arquiva cada regra pelo id, pela classe ou pela tag do último composto, e um elemento só olha as que estão arquivadas no id, nas classes e na tag dele. Na página inicial do site sobram 110 perguntas, e 102 delas dão sim.

O motor do curso faz as 2.464. As páginas dele são pequenas, e a peça fica com a parte que importa: responder a uma pergunta direito.

## O que o curso não lê, e o preço disso

O curso trata como inválido tudo o que não lê, e isso o afasta de um navegador em três lugares:

- **Seletores válidos que ficaram de fora.** Em `p, p:hover { color: red }`, um navegador conhece o `:hover`, e o parágrafo fica vermelho. O curso não o lê, e a lista inteira cai. Num navegador, só cai a lista que tem um seletor inválido de verdade, como `h1::nothing`.
- **Regras aninhadas.** Desde 2023 os navegadores leem uma regra dentro de outra. Em `p { color: red; h1 { color: blue } color: green }`, o parágrafo fica verde. O curso junta o `h1 { … }` com o que vem até o próximo `;`, descarta tudo, e o parágrafo fica vermelho.
- **Regras com `@`.** O curso pula um `@media` com o bloco inteiro, mesmo quando a condição dele seria verdadeira.

Lida a folha, cada elemento fica com as declarações de todas as regras que casam com ele, e muitas vezes duas delas dizem coisas diferentes da mesma propriedade. Escolher uma é o assunto do próximo capítulo.
