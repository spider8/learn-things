## Três opiniões sobre uma página

Quando Håkon Wium Lie propôs folhas de estilo para a web, em 1994, a novidade não estava nas propriedades. Outros sistemas já tinham cores e margens. A novidade era que **mais de uma parte** opina sobre a mesma página: o navegador tem padrões, o autor tem um projeto, e o leitor pode ter necessidades próprias, como um texto maior. O estilo de uma página é o que sai quando essas folhas são derramadas umas sobre as outras, e a ordem em que se derramam deu nome à linguagem: Cascading Style Sheets, folhas de estilo em cascata.

Este curso tem a folha do navegador, a `AGENT_CSS` do núcleo, os elementos `<style>` do autor e o atributo `style` de cada elemento. Ele deixa de fora a folha do leitor, mas as regras abaixo são as que abrem espaço para ela.

## O caminho de uma propriedade

Pegue um parágrafo e acompanhe a `color` e a `margin-top` dele:

```figure cascade-winner
As folhas de estilo em três camadas, navegador, autor e atributo style, e a fila que elas formam para um parágrafo. Para `color`, `gray` perde de `navy` na especificidade e `navy` perde do `green` do atributo; dentro de um `div`, vence o `!important` do `red`. Para `margin-top`, o `4px` do autor vence o `1em` do navegador.
```

A cascata primeiro junta todas as declarações cujo seletor casa, depois de os atalhos virarem propriedades longas. `margin: 1em 0` vira quatro declarações, e assim `margin-top: 1em` concorre com o `4px` do autor. Para `color` há quatro declarações e três candidatas: a de `div p` não conta, porque este parágrafo não está dentro de um `div`.

Depois ela as ordena. A primeira chave é **origem e importância**: a folha do navegador é a mais fraca, depois vem a do autor, depois o atributo `style`. Então `margin-top` fica `4px`: a regra do autor vence a do navegador, sejam quais forem os seletores. Para `color`, o `green` do atributo vence as duas regras do autor. Se o parágrafo estivesse dentro de um `div`, o `red !important` venceria tudo, inclusive o atributo.

Quando duas declarações têm a mesma origem e importância, a segunda chave é a **especificidade**, e a última é a **ordem**: vence a declaração que vem depois. A ordem explica por que `p { color: red } p { color: blue }` dá azul, e por que um `<style>` no fim do body ainda vale para os parágrafos de cima. A cascata olha todas as folhas que a página tem até ali, e quando chega outra o navegador a roda de novo.

## Especificidade são três números

A especificidade de um seletor conta os ids, as classes e as tags dele, e as contagens são comparadas como colunas, sem somar. `#main` é `(1,0,0)` e `.a.b.c.d.e.f.g.h.i.j.k` é `(0,11,0)`, e o id vence, porque a primeira coluna decide antes de a segunda ser lida. O seletor universal `*` e os combinadores não contam nada: `div > p` é `(0,0,2)`, igual a `div p`.

Numa lista, cada seletor tem a própria especificidade. `h1, #title { color: red }` são duas regras que por acaso dividem um bloco, e quando um elemento casa com as duas, conta a mais específica.

A ideia por trás dos números é que uma regra sobre um elemento em particular vença uma regra sobre um tipo de elemento, sem que ninguém precise arrumar a folha na ordem certa.

## O important inverte a ordem

`!important` põe uma declaração acima de todas as normais, e entre as importantes a ordem das origens se inverte, e assim as declarações importantes do navegador vencem as de todos. Dentro da origem do autor nada muda: um atributo `style` importante ainda vence uma regra importante de uma folha. O CSS1, em 1996, deixava as regras importantes do autor vencerem as do leitor. O CSS2 inverteu isso em 1998, para que um leitor que precisa de letra grande ou de alto contraste possa insistir nisso, e a página não possa desfazer.

A mesma inversão protege o navegador: o que a folha dele marca como importante, uma página não consegue sobrescrever. No WebKit, uma declaração importante da folha do navegador vence até um atributo `style` importante.

## A herança vem depois

A cascata responde "qual declaração vence". Ela não diz nada quando nenhuma declaração cita uma propriedade, e a maior parte das propriedades da maior parte dos elementos nunca é citada. Aí acontece uma de duas coisas. Uma propriedade **herdada** pega o valor que o pai computou: a cor, a fonte, `line-height` e `text-align` descem pela árvore, e por isso uma `color` no `body` colore todo o texto. Qualquer outra propriedade pega o valor **inicial**: `margin` não é herdada, senão cada bloco aninhado somaria de novo a margem do pai.

Qualquer propriedade pode pedir uma ou outra de propósito. `inherit` pega o valor do pai mesmo numa propriedade que não se herda, e `initial` joga fora um valor herdado.

## O que o curso deixa de fora

Os navegadores de verdade põem mais chaves na ordenação: as camadas da cascata (`@layer`), o isolamento das árvores de sombra e os valores das animações e transições em curso. Seletores como `:where()` têm especificidade zero, e `:is()` fica com a do argumento mais forte. Nada disso muda a forma do algoritmo, que é o que você vai escrever: juntar, ordenar, ficar com o último válido.
