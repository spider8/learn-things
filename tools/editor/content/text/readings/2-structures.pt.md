# Três jeitos de guardar texto
summary: Por que uma string não basta, como funcionam um array de linhas, um gap buffer e uma piece table, quanto cada um custa e quando escolher cada um.

## O problema de uma string só

O buffer óbvio é uma string com o texto inteiro. Para ler, é perfeito: o `slice` é uma chamada só. O problema é mudar. Strings no JavaScript não mudam no lugar, então inserir uma letra no meio monta uma string nova e copia para ela todos os caracteres da velha: num arquivo de 1 MB, um milhão de caracteres por tecla.

Medida, essa cópia parece inofensiva. No motor de JavaScript que roda este app ela leva cerca de 0,06 ms em 1 MB e 6 ms em 100 MB, e um quadro da tela dura 16,7 ms: ninguém sente uma tecla. O que se sente é a conta repetida. Acrescentar uma vírgula em 10.000 lugares de um arquivo de 1 MB copia 10.000 × 1.000.000 = 10 bilhões de caracteres, mais de meio segundo com o editor parado. E o desfazer precisa das versões antigas, que com uma string só são cópias do texto inteiro.

Por isso a pergunta a fazer a uma estrutura não é "quanto demora?", e sim **o trabalho cresce com o texto ou com a edição?** Digitar uma letra é uma edição do mesmo tamanho num arquivo de 1 KB e num de 1 GB. As estruturas desta parte são três jeitos de fazer o custo acompanhar a edição.

## Um array de linhas

Corte o texto nas quebras e guarde uma string por linha. Digitar uma letra agora copia uma linha, de umas 40 letras, e não o arquivo. O Kilo faz assim, e a maioria dos editores pequenos também, porque a tela também é feita de linhas e desenhá-la é um laço sobre o array.

```figure line-array
As linhas são elementos de um array: mexer numa deixa as outras em paz, até o número de linhas mudar.
```

Os custos vão para as pontas. Uma linha de um megabyte, como um arquivo de JavaScript minificado, é tão lenta quanto a string única. Juntar ou dividir linhas move todas as linhas seguintes no array. E o array sabe qual é a linha 300, mas não em que posição do texto ela começa: para achar a posição 500.000, é preciso andar desde a primeira somando os tamanhos.

O custo que mais pesou na prática foi a memória. O VS Code usava um array de linhas até 2018, quando alguém relatou que não conseguia abrir um arquivo de 35 MB. O arquivo tinha 13,7 milhões de linhas curtas, cada linha era um objeto de 40 a 60 bytes, e só o array passava de 600 MB. A equipe trocou de estrutura por causa disso, e não pela velocidade das teclas.

## Um gap buffer

Guarde o texto inteiro num array só, com um trecho vazio, o **buraco**, onde a última edição aconteceu. O texto é o que vem antes do buraco e o que vem depois dele, e dois números dizem onde ele está: `gapStart`, a primeira célula vazia, e `gapEnd`, a primeira célula cheia que vem depois.

```figure gap-buffer
Clique no texto para levar o buraco até lá, e veja quantos caracteres a viagem copia.
```

Digitar escreve no buraco e anda o `gapStart` uma célula. Apagar volta o `gapStart` uma célula: a da letra passa a fazer parte do buraco. Nos dois casos, nenhum outro caractere se move, por maior que seja o arquivo.

O preço está na viagem. Para editar noutro lugar o buraco precisa ir até lá, e cada letra do caminho é copiada para o outro lado dele: da posição 3 à 12, nove cópias; do começo ao fim de um arquivo de 1 MB, um milhão. A aposta é que as pessoas editam onde editaram por último, e para quem está digitando ela quase sempre compensa.

## Dobrar, e não somar

O buraco enche. Quando isso acontece é preciso um array maior, e o texto inteiro muda para ele: uma tecla que custa o tamanho do texto. De quanto o array cresce decide se essa tecla é rara ou frequente.

Faça a conta para 1.000 letras digitadas num array que começa com 16 células. Se ele **dobra** a cada vez que enche, cresce 6 vezes e copia 16 + 32 + 64 + 128 + 256 + 512 = 1.008 caracteres, cerca de um por letra digitada. Se ganha **mais 16 células** a cada vez, cresce 62 vezes e copia 16 + 32 + 48 + … + 992 = 31.248. Com um milhão de letras, são 1.048.560 contra 31.249.500.000.

```figure growth-cost
O mesmo texto digitado em dois arrays que crescem de jeitos diferentes, e o total de caracteres copiados em cada um.
```

A razão é que cada cópia tem o tamanho de tudo o que já foi digitado. Dobrando, a soma de todas as cópias é menor que duas vezes a última, então o total acompanha o texto. Somando um tanto fixo, o total cresce com o quadrado do texto.

Esse é o **custo amortizado**: uma operação cara de vez em quando, paga pelas muitas baratas que vieram antes dela. Na média, cada letra digitada custa uma ou duas cópias; mas a média não vale para cada tecla, e a que enche o buraco paga a cópia inteira sozinha. O outro preço é a memória: logo depois de dobrar, quase metade do array está vazia.

O Emacs usa um gap buffer e não dobra: quando o buraco enche, pede o que falta e mais uns 2.000 bytes. Gasta menos memória e aceita copiar mais vezes um texto que cresce muito, porque uma pessoa leva um bom tempo para digitar 2.000 letras.

## Uma piece table

Nunca mude o texto. Guarde o arquivo como foi lido, em `original`; acrescente tudo o que for digitado numa segunda string, `added`; e descreva o texto atual como uma lista de pedaços das duas. Um **pedaço** não contém texto: ele diz de que string vem, onde começa e quantos caracteres tem.

```figure piece-table
O texto e os pedaços que o formam. Escolha um lugar, digite ou apague, e veja os pedaços se dividirem.
```

Três regras bastam para inserir. No meio de um pedaço, ele vira dois e o novo entra entre eles. Na divisa entre dois pedaços, o novo só entra na lista. E logo depois do último texto digitado, o pedaço que já está lá fica mais comprido: por isso uma palavra digitada de uma vez é um pedaço só, e não um por letra. Uma remoção corta as pontas dos pedaços ou os tira da lista, e não apaga caractere nenhum.

As duas strings nunca diminuem, e isso explica as vantagens e o limite. O original pode ficar no disco, sem cópia. Guardar a lista antiga de pedaços é guardar o texto antigo, desde que ninguém mude um pedaço depois de criado. E o que foi digitado e apagado continua ocupando memória em `added` até o arquivo fechar. O Bravo, no Xerox PARC, fazia isso nos anos 1970, o Word depois dele, e o VS Code desde 2018, com os pedaços numa árvore balanceada.

Falta uma dúvida justa: se uma string é copiada a cada mudança, `added += text` não copia `added` inteira a cada tecla? O motor de JavaScript adia essa cópia. A soma cria um nó que aponta para as duas partes, e só as junta quando alguém lê o resultado. O V8 chama esse nó de *cons string*; o JavaScriptCore, que roda este curso, de *rope string*. Aqui, um milhão de `+=` de uma letra leva uns 9 ms ao todo, e a leitura que vem depois copia o que foi digitado, e não o arquivo. O próximo capítulo usa a mesma ideia de propósito.

## O índice das linhas

O gap buffer e a piece table conhecem posições, e não linhas. O índice das linhas devolve as linhas: um array, `starts`, com a posição onde cada uma começa. Ele obedece a duas regras: `starts[0]` é 0, e cada número é maior que o anterior.

Por estarem em ordem, os números não precisam ser lidos um a um para achar a linha de uma posição. A **busca binária** olha o do meio: se ele não passa da posição, a linha é aquela ou uma de baixo; se passa, é uma de cima. Cada comparação joga fora metade do que sobrou, então 16 linhas pedem 4 comparações e 100.000 linhas pedem 17. Andando desde o começo, seriam 50.000 em média.

```figure row-search
A busca do `rowOf` num índice de 16 linhas: cada comparação descarta metade do que sobrou.
```

O meio arredonda para cima de propósito. Quando sobram duas linhas, `lo = 8` e `hi = 9`, o meio arredondado para baixo é 8, e `lo = 8` deixa tudo como estava: a busca nunca termina. Troque o arredondamento na figura para ver.

Uma edição corrige o índice sem reler o texto. Cada quebra inserida faz nascer um começo, cada quebra apagada leva o dela, e os começos que vêm depois só são somados ou subtraídos.

```figure line-index
Onde cada linha começa, antes e depois de cada edição: o que nasce, o que some e o que só é somado.
```

Essa soma é o ponto fraco. Uma letra na primeira linha de um arquivo de 100.000 linhas soma 1 em 99.999 números. São contas simples, e aqui todas levam cerca de 0,4 ms; com 10 milhões de linhas são uns 5 ms por tecla, um terço de um quadro, só para manter o índice certo.

## Quanto cada um custa

Conte as células da memória que cada estrutura lê para achar o lugar e as que escreve para mudar o texto. No exemplo as linhas têm 40 caracteres e a piece table já tem 1.000 pedaços, o que sobra de umas 500 edições em lugares diferentes:

```figure costs
Quantas células cada estrutura lê e escreve, em escala logarítmica. Troque a ação e o tamanho do arquivo.
```

Nenhuma ganha sempre. O array de linhas escreve pouco, mas anda por metade das linhas para achar a posição, e um Enter empurra a outra metade. O gap buffer é imbatível onde está e paga a viagem quando sai. A piece table anda pela lista de pedaços, e a lista cresce em um ou dois a cada edição num lugar novo: em 10.000 edições espalhadas ela lê 100 milhões de pedaços, contra 1 milhão de caracteres copiados pelo gap buffer. E o índice acha depressa, mas soma um número por linha de baixo a cada tecla.

O editor deste curso não colhe todo esse ganho. Antes de cada comando do modo Normal, até de um `j`, ele chama `doc.text()` e monta o texto inteiro, para ter aonde voltar se o comando for desfeito. É uma escolha pela simplicidade: o desfazer cabe em poucas linhas, e o custo volta a crescer com o texto.

As três primeiras peças desta parte constroem todas estas estruturas menos a string única, e a quarta acrescenta o índice. O editor do curso roda na piece table com o índice das linhas por cima, e você pode trocar pelas outras no Editor de bolso enquanto digita.

## Que estrutura escolher

A escolha sai de como o texto vai ser usado:

- **Array de linhas**: um editor pequeno, com arquivos comuns. É a mais simples de escrever e de desenhar na tela.
- **Gap buffer**: um cursor só, e um texto que cabe folgado na memória. Digitar custa quase nada, e a estrutura é um array.
- **Piece table**: arquivos grandes, que não vale a pena copiar, e um desfazer barato.
- **Uma árvore**: milhares de pedaços ou milhões de linhas, edições espalhadas, e outras partes do programa lendo o texto enquanto a pessoa digita.

Para uma nota de 100 KB e uma pessoa digitando, qualquer uma serve, e a mais simples é a certa. A árvore entra quando percorrer uma lista desde o começo passa a doer, e é o assunto do próximo capítulo.

## Experimente

No Editor de bolso, escolha Piece table e digite uma palavra no meio do texto de exemplo. O painel mostra um pedaço virando três. Continue digitando: o pedaço do meio cresce, e nenhum pedaço novo aparece. Depois dê `dw` numa palavra que começa num pedaço e termina noutro, e veja os dois serem cortados.
