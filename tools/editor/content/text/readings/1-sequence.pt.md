# Um arquivo é uma sequência
summary: Bytes, caracteres e linhas; como o UTF-8 guarda um acento; a quebra final; o que o JavaScript chama de caractere; e a regra que todo buffer segue.

## Primeiro, bytes

Um arquivo de texto é uma sequência de bytes e mais nada. Não há linha nele, nem cursor, nem página: um arquivo com duas linhas de texto é os bytes da primeira linha, o byte 10, os bytes da segunda linha, e em geral o byte 10 de novo.

```figure bytes
Os bytes de `um↵ação↵`. Clique num deles: o `ç` e o `ã` ocupam dois cada um.
```

A linha de baixo mostra cada byte em hexadecimal, dois dígitos de `0` a `f`, em que o primeiro vale 16 vezes mais: `0a` é o 10, a quebra de linha, e `75` é 7 × 16 + 5 = 117, o código do `u`.

Um editor que grava um arquivo que não mudou precisa escrever de volta os mesmos bytes, e por isso a primeira peça do curso é a ida do arquivo ao texto e a volta.

## De bytes a caracteres

Um byte vai de 0 a 255, e os caracteres são muito mais do que isso. O Unicode dá um número a cada um, o **code point**, escrito em hexadecimal depois de `U+`: o `u` é U+0075, o `ç` é U+00E7, e o último número possível passa de 1 milhão. A **codificação** é a regra que transforma esses números em bytes, e quase todo arquivo que você edita hoje usa a mesma, o UTF-8.

O UTF-8 corta o número em bits e os distribui em 1 a 4 bytes. O começo do primeiro byte diz quantos são: `0` é um byte só, `110` são dois, `1110` são três e `11110` são quatro. Cada byte seguinte começa por `10`, e o que sobra de cada um carrega o número. O `ç` é 231, que em 11 bits é `00011 100111`: os cinco primeiros vão atrás de `110`, os seis últimos atrás de `10`, e saem `11000011` e `10100111`, ou `c3 a7`.

```figure utf8-bits
O número do caractere cortado em bits, e os bits postos nos bytes. O prefixo do primeiro diz quantos bytes vêm.
```

Duas propriedades disso valem muito para um editor. A primeira: um byte que continua um caractere nunca se parece com um que começa. De qualquer ponto do arquivo, basta andar no máximo 3 bytes para trás para achar um começo. A segunda: todo byte de um caractere comprido é 128 ou mais, então procurar o byte 10 acha só quebras de linha de verdade. Dá para cortar um arquivo em linhas sem decodificar nada.

Nem todo arquivo é UTF-8. Em Latin-1, uma codificação mais antiga, `ação` são 4 bytes, `61 e7 e3 6f`, e o `e7` seguido de `e3` não obedece à regra dos prefixos. Quem lê isso como UTF-8 põe no lugar de cada byte ruim o caractere `�`, que ocupa 3 bytes, e ao gravar escreve 8: `61 ef bf bd ef bf bd 6f`. O arquivo foi estragado sem ninguém digitar nada. Por isso o Editor de bolso recusa um arquivo que não é UTF-8, em vez de abri-lo assim.

## Linhas são uma convenção

Uma linha é o que fica entre duas quebras. O editor desenha linhas, o cursor anda por linhas, e `dd` apaga uma linha, mas no arquivo uma linha é só uma sequência de bytes que por acaso termina num 10.

Essa convenção tem dois casos de borda que todo editor precisa decidir. Um arquivo vazio tem uma linha vazia: o Vim a mostra, e o cursor fica nela. E um arquivo cujo último byte é uma quebra não tem uma linha vazia depois dela. O POSIX, a norma dos sistemas Unix, define uma linha como caracteres seguidos de uma quebra, então a quebra do fim pertence à última linha, e o Vim a esconde: guarda na opção `endofline` se o arquivo tinha uma, e nunca mostra uma linha para ela.

Quando ela falta, o POSIX chama o que sobrou de **linha incompleta**, e outras ferramentas se confundem com ela. O `wc -l` conta quebras, então responde 1 para `um↵dois`. O `cat` cola um arquivo no outro: se o primeiro acaba em `um` sem quebra e o segundo começa por `dois`, sai `umdois`. É por isso que o Vim avisa `[noeol]` ao abrir um arquivo assim.

Este curso guarda o mesmo indicador. `openText` tira a quebra final e se lembra dela, e o texto que o buffer guarda é o que fica entre as quebras:

```figure open-text
O que o `openText` faz com três arquivos: a quebra final sai do texto e vira um indicador.
```

Ao gravar, os dois diferem. Este curso escreve de volta o que leu, então o arquivo do meio continua sem a quebra. O Vim, com a opção `fixendofline` ligada por padrão, acrescenta a que falta.

O Windows complica mais um pouco: lá uma linha termina em dois bytes, `0d 0a`. Se o editor cortasse só no 10, cada linha guardaria no fim um caractere invisível, e o `$` cairia nele. O Vim percebe isso ao abrir, guarda na opção `fileformat` que o arquivo era do tipo `dos`, e grava igual. O Editor de bolso é mais simples: trabalha numa cópia do arquivo, e troca `0d 0a` por `0a` nela antes de entregar o texto ao `openText`.

## O que o JavaScript chama de caractere

Uma string do JavaScript não é uma sequência de bytes, e também não é bem uma sequência de caracteres: é uma sequência de unidades de 16 bits, o **UTF-16**. A escolha vem do começo dos anos 1990, quando se achava que 65.536 números bastariam para todas as escritas. Não bastaram, e os code points acima de U+FFFF passaram a ocupar duas unidades, um **par substituto**.

A conta do `😀`, que é U+1F600: tirando 10000, também em hexadecimal, sobra F600, que se escreve em 20 bits. Os 10 de cima somados a D800 dão `d83d`, e os 10 de baixo somados a DC00 dão `de00`. Por isso `'😀'.length` é 2, e `'ç'.length` é 1.

Há ainda uma terceira medida, a de quem lê. Um **grafema** é o que uma pessoa chama de um caractere, e pode ser feito de vários code points: um `c` seguido de uma cedilha combinante, um polegar seguido de um tom de pele, uma família de três pessoas coladas por caracteres invisíveis.

```figure one-character-counts
O mesmo caractere contado de quatro jeitos. O curso conta as unidades do UTF-16.
```

O curso vai pelo caminho simples: um caractere é uma unidade da string. Os acentos do português digitados num teclado brasileiro chegam como uma unidade cada, então `ação` funciona. Já em `a😀b` o `l` para nas colunas 0, 1, 2 e 3, e um `x` na coluna 1 apaga metade do par e deixa um texto que não é mais Unicode válido. O último capítulo diz o que um editor de verdade faz a respeito.

## Um contrato para todo buffer

As três estruturas desta parte não se parecem nada por dentro, mas respondem às mesmas perguntas, e o editor só faz essas:

```figure buffer-contract
O contrato inteiro, sobre o texto `um dois`.
```

O contrato é o menor que basta: com ler um trecho, inserir, apagar e saber o tamanho, dá para fazer tudo o que vem depois. As posições contam o texto do jeito que o `slice` conta uma string, com cada quebra valendo um caractere, e não em linha e coluna. Assim nenhuma das três estruturas precisa saber o que é uma linha, e a conversão mora num lugar só, o índice das linhas da quarta peça.

Isso tem um preço, e ele cai sobre a primeira das três. Quem guarda o texto num array de linhas recebe uma posição como 48.213 e precisa descobrir de que linha ela é, andando desde a primeira. O próximo capítulo conta esse custo.

É por isso que o Editor de bolso pode trocar a estrutura no meio de uma edição, e que os testes de cada peça podem rodar o editor inteiro na sua estrutura e comparar com o Vim.

## Experimente

Abra o Editor de bolso, troque o buffer para Linhas, aperte `i` e digite algumas palavras. O painel da direita conta as strings do array. Aperte `<Esc>`, depois `o` para abrir uma linha, e então `<Esc>` e `u`: a linha some, e o array volta a ser o que era.
