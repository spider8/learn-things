# Um arquivo é uma sequência
summary: Bytes, caracteres e linhas; a quebra final; o que o JavaScript chama de caractere; e a regra que todo buffer segue.

## Primeiro, bytes

Um arquivo de texto é uma sequência de bytes e mais nada. Não há linha nele, nem cursor, nem página: um arquivo com duas linhas de texto é os bytes da primeira linha, o byte 10, os bytes da segunda linha, e em geral o byte 10 de novo.

```
u  m  \n d  o  i  s  \n
75 6d 0a 64 6f 69 73 0a
```

A linha de baixo mostra cada byte em hexadecimal, dois dígitos de `0` a `f`, em que o primeiro vale 16 vezes mais: `0a` é o 10, a quebra de linha, e `75` é 7 × 16 + 5 = 117, o código do `u`.

Que bytes formam que caracteres é assunto da codificação. Quase todo arquivo que você edita hoje é UTF-8: as letras sem acento ocupam um byte cada, e uma letra como `ç` ocupa dois (`c3 a7`). Um editor que grava um arquivo que não mudou precisa escrever de volta os mesmos bytes, e por isso a primeira peça do curso é a ida do arquivo ao texto e a volta.

## Linhas são uma convenção

Uma linha é o que fica entre duas quebras. O editor desenha linhas, o cursor anda por linhas, e `dd` apaga uma linha, mas no arquivo uma linha é só uma sequência de bytes que por acaso termina num 10.

Essa convenção tem dois casos de borda que todo editor precisa decidir. Um arquivo vazio tem uma linha vazia: o Vim a mostra, e o cursor fica nela. E um arquivo cujo último byte é uma quebra não tem uma linha vazia depois dela. O POSIX define uma linha como caracteres seguidos de uma quebra, então a quebra do fim pertence à última linha, e o Vim a esconde: guarda um indicador de que o arquivo tinha uma, e nunca mostra uma linha para ela.

Este curso guarda o mesmo indicador. `openText` tira a quebra final e se lembra dela, e o texto que o buffer guarda é o que fica entre as quebras:

```
arquivo   'um\ndois\n'     texto 'um\ndois'   finalNewline true
arquivo   'um\ndois'       texto 'um\ndois'   finalNewline false
arquivo   ''               texto ''           finalNewline false
```

Ao gravar, os dois diferem. Este curso escreve de volta o que leu, então o arquivo do meio continua sem a quebra. O Vim, com a opção `fixendofline` ligada por padrão, acrescenta a que falta.

## O que o JavaScript chama de caractere

Uma string do JavaScript não é uma sequência de bytes, e também não é bem uma sequência de caracteres: é uma sequência de unidades de 16 bits, o UTF-16. `'ç'.length` é 1, mas `'😀'.length` é 2 (alguns emojis são ainda mais longos), e um `e` seguido de um acento combinado também é 2, mesmo que a tela mostre um caractere só.

O curso vai pelo caminho simples e diz isso: um caractere é uma unidade da string. Os acentos do português digitados num teclado brasileiro chegam como uma unidade cada, então `ação` funciona. Um emoji faria o cursor parar no meio dele, e o último capítulo diz o que um editor de verdade faz a respeito.

## Um contrato para todo buffer

As três estruturas desta parte não se parecem nada por dentro, mas respondem às mesmas perguntas, e o editor só faz essas:

```
length              quantos caracteres o texto tem
slice(from, to)     o texto entre duas posições
insert(at, text)    põe texto numa posição
delete(from, to)    tira o texto entre duas posições
```

As posições contam o texto do jeito que o `slice` conta uma string, com cada quebra valendo um caractere. Linhas não fazem parte do contrato: vêm do índice das linhas da quarta peça, que funciona igual sobre qualquer uma das três.

É por isso que o Editor de bolso pode trocar a estrutura no meio de uma edição, e que os testes de cada peça podem rodar o editor inteiro na sua estrutura e comparar com o Vim.

## Experimente

Abra o Editor de bolso, troque o buffer para Linhas, aperte `i` e digite algumas palavras. O painel da direita conta as strings do array. Aperte `<Esc>`, depois `o` para abrir uma linha, e então `<Esc>` e `u`: a linha some, e o array volta a ser o que era.
