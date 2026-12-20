## Medir uma palavra

Antes de partir um parágrafo em linhas, o navegador precisa saber a largura de cada pedaço de texto, e essa pergunta é para a fonte. Uma fonte dá a cada caractere um **avanço**, quanto a caneta anda depois de desenhá-lo, em unidades do quadrado da fonte. Alguns pares chegam mais perto ou se afastam: em muitas fontes `AV` é mais estreito que `A` mais `V`, e esse ajuste se chama **kerning**. Alguns pares são desenhados como uma forma só, uma **ligadura**, como `fi`. A largura de uma palavra em pixels é a soma dos avanços e dos kernings, na escala do tamanho da fonte.

O curso traz as medidas das suas cinco fontes em `fonts.ts`, tiradas das fontes do Mac, e `measureText` as soma do jeito que o WebKit soma. Acertar isso até a última fração de pixel importa, porque uma quebra de linha depende disso.

Há um detalhe que o curso achou comparando com o WebKit: uma palavra é medida **junto com o espaço que vem depois dela**. O kerning entre a última letra e o espaço entra na largura da palavra, e o kerning entre o espaço e a palavra seguinte não entra. Medir as palavras sozinhas e somar a largura de um espaço dá uma soma um pouco diferente, e de vez em quando uma quebra diferente.

## Quebrar com gula

Onde uma linha pode quebrar? O Unicode tem uma resposta longa, o algoritmo de quebra de linha do UAX #14, com regras para cada escrita e cada sinal de pontuação. O curso fica com duas das oportunidades: depois de um espaço, e depois de um hífen quando vem em seguida uma letra ou outro hífen, como em `bem-vindo`. O WebKit conhece mais, como depois do hífen antes de um dígito em `2026-12-20`, e os testes ficam longe delas. Uma palavra feita de vários elementos, como `in<b>quebr</b>ável`, continua sendo uma palavra só: elementos não criam oportunidades de quebra.

Os navegadores quebram linhas de modo **guloso**: pegue a próxima palavra; se ela cabe na linha atual, acrescente; se não, comece uma linha nova com ela. Uma palavra mais larga que a linha vai sozinha para uma linha e transborda; o texto normal nunca é cortado no meio de uma palavra. A quebra gulosa é rápida e previsível, e nunca olha para trás.

O TeX, o sistema de composição de Donald Knuth, faz melhor. O algoritmo dele, escrito com Michael Plass em 1981, olha o parágrafo inteiro e escolhe as quebras que deixam todas as linhas mais parelhas juntas. Isso dá mais trabalho por parágrafo que a quebra gulosa, e um navegador monta um parágrafo de novo toda vez que a janela muda de tamanho. O CSS agora tem `text-wrap: balance` e `text-wrap: pretty`, que deixam o navegador olhar mais adiante.

## Cabe?

A pergunta "a próxima palavra cabe" tem dois detalhes que decidem quebras na prática.

O espaço no fim de uma linha fica **pendurado**: não conta na largura e não é desenhado. Então `aaa bbb ` cabe exatamente na largura de `aaa bbb`. O espaço continua fazendo parte da palavra, e se a linha segue, ele empurra a palavra seguinte.

O que fica pendurado é só a largura do espaço. O kerning entre a última letra e o espaço, quando a fonte tem um, continua na linha. Na Times de 16px, `TA` sozinho tem 20,05 pixels de largura, mas no fim de uma linha, com o espaço pendurado, o WebKit conta 19,18: o `A` e o espaço se aproximam 0,87, e isso fica.

A largura da linha até ali é cortada para um múltiplo de 1/64 de pixel antes de ser comparada com o espaço que há, como todo comprimento do layout. Uma linha que teria 120,01 pixels cabe em 120, porque é medida como 120.

Um `<br>` força uma quebra, caiba o que couber, e dois seguidos fazem uma linha vazia.

## Qual a altura de uma linha

Com as palavras nas linhas, cada linha precisa de uma altura e de uma **linha de base**, a linha invisível onde as letras se apoiam. Toda fonte tem um **ascendente**, quanto ela sobe acima da linha de base, e um **descendente**, quanto desce abaixo. `line-height` é a altura que o CSS pede, e a diferença entre ela e o ascendente mais o descendente da fonte é a **entrelinha**, dividida meio a meio em cima e embaixo. Uma linha tem a altura necessária para caber, na mesma linha de base, a fonte do próprio bloco (o **strut**) e cada pedaço de texto dela: uma palavra grande no meio de uma linha deixa a linha inteira mais alta.

`line-height: normal` pergunta à fonte. O WebKit pega o ascendente, o descendente e o espaço entre linhas da fonte, cada um arredondado para pixels inteiros. Na Times e na Helvetica, antes, ele soma ao ascendente 15% da altura delas, uma regra que o código dele explica como forma de bater com as métricas verticais das equivalentes da Microsoft. Por isso o mesmo `normal` dá alturas diferentes em fontes diferentes.

`text-align` vem por último: a sobra de uma linha vai para a direita do texto, para a esquerda, ou metade para cada lado.

## O que o curso deixa de fora

O texto bidirecional, em que árabe ou hebraico correm da direita para a esquerda dentro de uma linha da esquerda para a direita. As escritas sem espaço entre palavras: o tailandês, em que achar uma quebra pede um dicionário, e o japonês, em que uma linha pode quebrar entre quase quaisquer dois caracteres. Hífens opcionais, hifenização automática, `white-space: pre`, `vertical-align`, espaçamento entre letras e palavras, e a justificação. Cada um acrescenta regras, mas o laço continua o que você vai escrever: medir, tentar, quebrar.
