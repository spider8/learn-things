# Onde um comando termina
summary: Exclusivo, inclusivo e por linha; as exceções que o Vim documenta, como o cw e o dw no fim da linha; e o que o registrador guarda.

## Três tipos de trecho

Um movimento diz aonde o cursor vai. Um operador precisa de mais: quais caracteres levar. A resposta depende do **tipo** do movimento, e todo movimento do Vim tem um de três. Os por linha (`j`, `k`, `G`) andam entre linhas e levam linhas inteiras, e por isso `dj` funciona igual de qualquer coluna. Os exclusivos e os inclusivos levam caracteres, e só discordam sobre uma das pontas:

```figure range-kinds
O que o `d` leva com cada movimento, a partir do `i` de `dois`. A bola vazada é o fim, que fica de fora. Compare os que andam para trás.
```

O `:help exclusive` diz qual ponta é essa: o último caractere na direção do fim do texto. O exclusivo o deixa de fora, e o inclusivo o leva. Quando o movimento anda para a frente, esse caractere é aquele em que ele para: `dw` não toca na palavra seguinte, e `df,` leva a vírgula. Quando anda para trás, é o caractere sob o cursor. Por isso `db` no `i` de `dois` deixa o `i`, `dF,` apaga até a vírgula e deixa o caractere do cursor, e `dge`, que é inclusivo, leva o do cursor junto.

Dentro do editor, os dois viram a mesma coisa: um começo que entra e um fim que fica de fora. Na coluna 5, `dw` é o trecho de 5 a 8. O `de` para na coluna 6 e, como é inclusivo, soma um: de 5 a 7. Quase todo código guarda trechos assim, porque três perguntas saem de graça. O tamanho é o fim menos o começo, dois trechos vizinhos se encostam sem repetir nenhum caractere, e o vazio é o trecho em que o fim é igual ao começo.

Um movimento inclusivo não sabe dizer "nada", e é na linha vazia que isso aparece. O `$` promete levar o último caractere, e ali não há nenhum. Somar um passaria do fim da linha e pegaria a quebra. A peça 12 resolve com um limite: o fim do trecho nunca passa do fim da linha, e `d$` numa linha vazia não apaga nada.

O tipo pertence ao movimento. É esse o truque todo da parte 3: os operadores nunca precisam saber que movimento receberam.

## As exceções

As regras puras dão umas poucas respostas que as pessoas não querem, e o Vim as ajusta. O `:help cw`, o `:help exclusive` e o `:help d` as descrevem, e as peças do curso implementam cada uma:

```figure range-exceptions
Escolha um comando: o trecho que o movimento dá, e o que a regra do Vim faz com ele.
```

Cada uma tem a sua regra. O `cw` e o `dw` são dos movimentos de palavra, na peça 9: com um operador esperando, o `w` para no fim da linha em vez de passar para a de baixo, e assim `dw` nunca come uma quebra. O `db` é a regra do `:help exclusive`: um trecho exclusivo que termina na coluna 0 de uma linha seguinte para no fim da linha de cima, e vira por linha se começou no recuo. O `d3w` é a velha regra do Vi: um `d` entre linhas, do recuo até o fim de uma linha, pega as linhas inteiras. Essas duas moram na peça 12. O `dh` e o `dl` são dos movimentos de cursor, na peça 6.

## Trechos vazios

Alguns comandos não cobrem nada: `dh` na coluna 0, `x` numa linha vazia, `di(` em `()`. O Vim os trata de jeito diferente conforme o operador, e os testes conferem cada caso com ele. O `d` deixa o texto e o registrador em paz. O `c` entra no modo Inserção sem apagar nada, e assim `ci(` em `f()` digita entre os parênteses. O `y` põe um texto vazio no registrador.

## O que o registrador guarda

O registrador guarda o texto e mais um fato: se ele foi levado como linhas. Esse fato decide como o `p` o cola de volta.

```figure register-put
O mesmo `p`, com um registrador de linhas e um de caracteres. Em verde, o que foi colado.
```

Assim `ddp` troca duas linhas e `xp` troca dois caracteres, com o mesmo `p`.

Um texto levado como linhas já termina numa quebra, então o fato parece sobrar. Ele não sobra, porque um trecho de caracteres também pode terminar numa quebra. No Vim, no começo de uma linha `dois` que tem outra embaixo, `v$y` seleciona até o fim com a quebra junto, e guarda `dois` e uma quebra como caracteres. O `yy` guarda o mesmo texto como linha. Colados com `p` no `u` de uma linha `um`, o primeiro parte a palavra em `udois` e `m`, e o segundo põe `dois` inteiro embaixo.

O registrador deste editor é um só, e os três operadores o enchem. Daí vem uma armadilha: em `um dois tres`, copie o `dois` com `yiw`, vá ao `tres` com `w`, apague-o com `diw` e cole com `P`. Volta o `tres`, porque o `d` escreveu por cima do que o `y` tinha guardado. O Vim faz igual, e dá uma saída: o registrador `"0` só guarda o que o `y` copiou, e `"0P` cola o `dois`.

## Onde o cursor cai

Todo operador também decide aonde o cursor vai, e as respostas são as do Vim, conferidas pelos testes:

```figure cursor-landing
Escolha um comando e veja onde o cursor para. Em verde, o que foi colado.
```

## Experimente

No Editor de bolso, ponha o cursor na última palavra de uma linha e aperte `dw`: a quebra fica. Aperte `u`. Depois vá ao começo de uma linha, conte as palavras até o fim da linha seguinte, e apague-as com uma contagem, como `d3w`: as linhas inteiras vão embora.
