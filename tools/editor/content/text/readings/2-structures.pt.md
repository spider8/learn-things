# Três jeitos de guardar texto
summary: Por que uma string não basta, e quanto custam um array de linhas, um gap buffer e uma piece table, com o índice das linhas por cima.

## O problema de uma string só

O buffer óbvio é uma string com o texto inteiro. Para ler, é perfeito: o `slice` é uma chamada só. O problema é mudar. Strings no JavaScript não mudam no lugar, então inserir uma letra no meio monta uma string nova e copia todos os caracteres para ela. Num arquivo de um megabyte, é um megabyte copiado por tecla.

Toda estrutura desta parte responde a uma pergunta: como inserir no meio de um texto longo sem copiar o resto dele?

## Um array de linhas

Corte o texto nas quebras e guarde uma string por linha. Digitar uma letra agora copia uma linha, e não o arquivo. O Kilo faz assim, e a maioria dos editores pequenos também, porque a tela também é feita de linhas e desenhá-la é um laço sobre o array.

Os custos vão para as pontas. Uma linha de um megabyte, como um arquivo de JavaScript minificado, é tão lenta quanto a string única. Juntar ou dividir linhas move todas as linhas seguintes no array. E uma edição que atravessa muitas linhas, como `d10j`, precisa desmontar o array e colar de volta.

## Um gap buffer

Guarde o texto inteiro num array só, com um trecho vazio, o buraco, onde a última edição aconteceu:

```
u m _ _ _ _ d o i s
    ^       ^ gapEnd
    gapStart
```

Digitar escreve no buraco e anda o `gapStart` uma célula: nada mais se move. Levar o ponto de edição para outro lugar move o buraco, o que copia os caracteres entre o lugar antigo e o novo. Quando o buraco enche, o array dobra, e na média cada caractere é copiado só umas poucas vezes, por mais que você digite.

O Emacs funciona assim. A aposta é que as pessoas editam onde editaram por último, e para quem está digitando ela quase sempre compensa.

## Uma piece table

Nunca mude o texto. Guarde o arquivo como foi lido, acrescente tudo o que for digitado numa segunda string, e descreva o texto atual como uma lista de pedaços das duas:

```
original  "um dois tres"
added     " e"
pedaços   original 0..2 | added 0..2 | original 2..12   →  "um e dois tres"
```

Uma inserção acrescenta em `added` e divide um pedaço em no máximo três. Uma remoção só corta pedaços. As duas strings nunca diminuem, e é isso que torna a estrutura barata de desfazer e segura para arquivos enormes: o original pode até ficar no disco. O Bravo, no Xerox PARC, fazia isso nos anos 1970, o Word depois dele, e o VS Code desde 2018, com os pedaços numa árvore balanceada.

## O índice das linhas

O gap buffer e a piece table conhecem posições, e não linhas. O índice das linhas devolve as linhas: um array ordenado com a posição onde cada linha começa. Em que linha está uma posição é uma busca binária nele, e uma edição só empurra os começos depois dela e acrescenta ou tira os começos das quebras que tocou.

## Quanto cada um custa

Digitar no cursor, num texto de `n` caracteres com `L` linhas:

```
                  digitar letra    mover o ponto          onde começa a linha k
uma string        n                0                      contar quebras
array de linhas   tamanho da linha 0                      ler o array
gap buffer        1 (na média)     a distância            contar quebras
piece table       achar o pedaço   0                      contar quebras
+ índice          + linhas depois  + 0                    ler o array
```

Achar o pedaço é a parte que a tabela esconde. A piece table desta parte guarda os pedaços num array, e achar o de uma posição é percorrê-lo desde o começo: barato enquanto os pedaços são poucos, mais caro a cada edição num lugar novo, que acrescenta um ou dois. É por isso que o VS Code os guarda numa árvore balanceada, onde a busca custa o logaritmo do número de pedaços.

As três primeiras peças desta parte constroem todas estas menos a string única, e a quarta acrescenta o índice. O editor do curso roda na piece table com o índice das linhas por cima, e você pode trocar pelas outras no Editor de bolso enquanto digita.

## Experimente

No Editor de bolso, escolha Piece table e digite uma palavra no meio do texto de exemplo. O painel mostra um pedaço virando três. Continue digitando: o pedaço do meio cresce, e nenhum pedaço novo aparece. Depois dê `dw` numa palavra que começa num pedaço e termina noutro, e veja os dois serem cortados.
