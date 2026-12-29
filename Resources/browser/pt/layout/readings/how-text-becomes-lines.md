## Medir uma palavra

Antes de partir um parágrafo em linhas, o navegador precisa saber a largura de cada pedaço de texto, e essa pergunta é para a fonte. Uma fonte é desenhada num quadrado dividido em unidades, 2048 de lado na Times, e dá a cada caractere um **avanço**: quantas unidades a caneta anda depois de desenhá-lo. O `font-size` diz quantos pixels o quadrado tem, e assim pixels = unidades × tamanho ÷ 2048.

A soma dos avanços não basta. Alguns pares chegam mais perto ou se afastam, e esse ajuste se chama **kerning**. Na Times, `A` e `V` avançam 1479 unidades cada um, e o par `AV` recua 264. A 16 pixels, (1479 + 1479 − 264) × 16 ÷ 2048 dá 21,05 pixels, contra 23,11 sem o kerning. Outros pares são desenhados como uma forma só, uma **ligadura**: o `fi` tem 1139 unidades, contra 682 + 569 das duas letras lado a lado.

```figure advances-and-kerning
A caneta anda o avanço de cada letra e volta o kerning do par. `AV` a 16 pixels mede 21,05; sem o kerning, 23,11.
```

O curso traz as medidas das suas cinco fontes em `fonts.ts`, tiradas das fontes do Mac, e `measureText` as soma do jeito que o WebKit soma. Acertar isso até a última fração de pixel importa, porque uma quebra de linha depende disso.

Há um detalhe que o curso achou comparando com o WebKit: uma palavra é medida **junto com o espaço que vem depois dela**. O kerning entre a última letra e o espaço entra na largura da palavra, e o kerning entre o espaço e a palavra seguinte não entra. Medir as palavras sozinhas e somar a largura de um espaço dá uma soma um pouco diferente, e de vez em quando uma quebra diferente.

## Onde uma linha pode quebrar

O Unicode responde com o algoritmo do UAX #14. Ele dá a cada caractere uma **classe**, como espaço, hífen, parêntese que abre ou ideograma, e tem regras que dizem entre quais classes se pode quebrar. É por isso que um `(` nunca fica sozinho no fim de uma linha, e que o japonês quebra entre quase quaisquer dois caracteres.

O curso fica com duas dessas oportunidades: depois de um espaço, e depois de um hífen quando vem em seguida uma letra ou outro hífen, como em `bem-vindo`. O WebKit conhece mais, como depois do hífen antes de um dígito em `2026-12-20`, e os testes ficam longe delas. Uma palavra feita de vários elementos, como `in<b>quebr</b>ável`, continua sendo uma palavra só: elementos não criam oportunidades de quebra.

## Quebrar com gula

Os navegadores quebram linhas de modo **guloso**: pegue a próxima palavra; se ela cabe na linha atual, acrescente; se não, comece uma linha nova com ela. Uma palavra mais larga que a linha vai sozinha para uma linha e transborda; o texto normal nunca é cortado no meio de uma palavra. A quebra gulosa olha cada palavra uma vez e nunca volta atrás.

A pergunta "a próxima palavra cabe" tem dois detalhes que decidem quebras na prática. O primeiro é que o espaço no fim de uma linha fica **pendurado**: não conta na largura e não é desenhado. O que sai da conta é só a largura do espaço, e o kerning entre ele e a última letra continua na linha. Na Times de 16 pixels, `TA` sozinho mede 20,05, e no fim de uma linha o WebKit conta 19,18, porque o `A` e o espaço se aproximam 0,87. Por isso dois `TA` cabem numa coluna de 43 pixels: 23,18 + 23,18 − 4 = 42,36.

O segundo é o corte. A largura da linha até ali é cortada para um múltiplo de 1/64 de pixel antes de ser comparada com o espaço que há, como todo comprimento do layout. Uma linha que teria 120,01 pixels cabe em 120, porque é medida como 120.

```figure greedy-lines
Arraste a borda da coluna. Cada palavra entra na linha se cabe e desce se não cabe, sem olhar para trás; o espaço do fim fica pendurado para fora e não conta.
```

Um `<br>` força uma quebra, caiba o que couber, e dois seguidos fazem uma linha vazia.

## O melhor conjunto de linhas

A gula resolve a linha atual e deixa o problema para a seguinte. No texto da figura, numa coluna de 202 pixels, a quarta linha leva `inteira, e o buraco que fica para` e sobra só 0,8 pixel. A quinta fica com `trás ninguém volta para` e um buraco de 51,4. Se o `para` descesse, as sobras seriam 32,3 e 19,9, e nenhuma chamaria a atenção.

Para dizer que a segunda divisão é melhor falta um preço. Donald Knuth e Michael Plass, no algoritmo que fizeram para o TeX e publicaram em 1981, cobram de cada linha um valor que cresce bem mais depressa que a sobra dela, e procuram o conjunto de linhas mais barato do parágrafo inteiro. Com o quadrado da sobra como preço, e a última linha de graça, a divisão gulosa custa 3292 e a melhor, 2089.

Experimentar todas as divisões não dá, porque cada oportunidade de quebra dobra o número delas. A saída é a **programação dinâmica**, que se apoia num fato: o melhor jeito de quebrar o texto de uma palavra em diante não depende de como se chegou até ela. Calcula-se esse melhor jeito de trás para a frente, uma vez por palavra, experimentando só os fins de linha que cabem na coluna. O custo é o número de palavras vezes o de palavras por linha.

```figure greedy-vs-optimal
O mesmo parágrafo quebrado com gula e pelo melhor conjunto. O preço de uma linha é o quadrado da sobra: um buraco grande custa mais que dois pequenos.
```

Um navegador refaz todos os parágrafos quando a janela muda de largura, e a gula continua sendo o padrão. O CSS deixa pedir mais. `text-wrap: balance` iguala o comprimento das linhas e serve a títulos: o Chrome só o aplica até seis linhas, e o Firefox, até dez. `text-wrap: pretty` procura quebras melhores num texto corrido: o Safari avalia o parágrafo inteiro, e o Chrome, as quatro últimas linhas.

## A altura de uma linha

As palavras de cada linha ficam numa **caixa de linha**, e a pilha dessas caixas dá a altura do bloco. Dentro dela, todo texto se apoia na **linha de base**, a linha invisível debaixo das letras. Toda fonte tem um **ascendente**, quanto ela sobe acima da linha de base, e um **descendente**, quanto desce abaixo: a Times de 16 pixels sobe 14 e desce 4.

`line-height` é a altura que o CSS pede para o texto, e a diferença entre ela e o ascendente mais o descendente é a **entrelinha**, dividida meio a meio em cima e embaixo. Com `line-height: 24px` sobram 6, e a Times de 16 passa a ocupar 17 acima e 7 abaixo. A entrelinha também pode ser negativa: com `line-height: 10px` ela é −8, o texto ocupa 10 acima e nada abaixo, e as letras de uma linha invadem a seguinte.

A caixa de linha vai do ponto mais alto ao mais fundo de tudo o que está nela. A conta começa pelo **strut**, a fonte e o `line-height` do próprio bloco, que valem mesmo que nenhum texto os use, e segue por cada pedaço de texto. Uma palavra de 32 pixels no meio de um texto de 16 deixa a linha com 37 pixels, 29 acima e 8 abaixo. Com `line-height: 20px` para todos, seria de esperar uma linha de 20, e ela tem 26,75: cada pedaço ocupa 20, mas em alturas diferentes em relação à linha de base.

```figure line-anatomy
Todos os pedaços se apoiam na mesma linha de base, e a linha vai do mais alto acima dela ao mais fundo abaixo. O `line-height` de cada um cresce ou encolhe metade para cada lado.
```

Num navegador entra mais coisa nessa conta. O CSS 2.1 (§10.8.1) inclui todo elemento em linha que passa pela linha, mesmo sem texto direto. Em `<p><span style="font-size: 40px"><b style="font-size: 10px">x</b></span> y</p>` só há letras de 10 e de 16 pixels, mas o `span` põe os 40 dele na conta, e no WebKit a linha tem 46 pixels. O curso olha só o strut e os pedaços de texto, e dá 18.

`line-height: normal` pergunta à fonte. O WebKit pega o ascendente, o descendente e o espaço entre linhas da fonte, cada um arredondado para pixels inteiros. Na Times e na Helvetica, antes, ele soma ao ascendente 15% da altura delas, uma regra que o código dele explica como forma de bater com as métricas verticais das equivalentes da Microsoft. Por isso o mesmo `normal` dá alturas diferentes em fontes diferentes.

`text-align` vem por último: a sobra de uma linha vai para a direita do texto, para a esquerda, ou metade para cada lado.

## O que o curso deixa de fora

O texto bidirecional, em que árabe ou hebraico correm da direita para a esquerda dentro de uma linha da esquerda para a direita. As escritas sem espaço entre palavras, como o tailandês, em que achar uma quebra pede um dicionário. Hífens opcionais, hifenização automática, `white-space: pre`, `vertical-align`, espaçamento entre letras e palavras, a justificação, e a altura dos elementos em linha que não têm texto próprio. Cada um acrescenta regras, mas o laço continua o que você vai escrever: medir, tentar, quebrar.
