# Onde um comando termina
summary: Exclusivo, inclusivo e por linha; as exceções que o Vim documenta, como o cw e o dw no fim da linha; e o que o registrador guarda.

## Três tipos de trecho

Um movimento diz aonde o cursor vai. Um operador precisa de mais: quais caracteres levar. A resposta depende do **tipo** do movimento, e todo movimento do Vim tem um de três:

```figure range-kinds
Três movimentos a partir do mesmo cursor, no `d` de `dois`. Colorido, o que o `d` leva; embaixo, o registrador.
```

Os movimentos exclusivos são os que vão para o começo de alguma coisa (`w`, `b`, `0`, `h`), e deixar o fim de fora é o que faz `dw` levar a palavra e o espaço dela sem tocar na palavra seguinte. Os inclusivos vão para o último caractere de alguma coisa (`e`, `$`, `f`), e pegar o fim é o que faz `df,` levar a vírgula. Os por linha andam entre linhas (`j`, `k`, `G`), e pegar linhas inteiras é o que faz `dj` funcionar igual de qualquer coluna.

O tipo pertence ao movimento. É esse o truque todo da parte 3: os operadores nunca precisam saber que movimento receberam.

## As exceções

As regras puras dão umas poucas respostas que as pessoas não querem, e o Vim as ajusta. O `:help cw`, o `:help exclusive` e o `:help d` as descrevem, e as peças do curso implementam cada uma:

```figure range-exceptions
O antes e o depois de cada exceção. Colorido, o que o comando levou.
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

## Onde o cursor cai

Todo operador também decide aonde o cursor vai, e as respostas são as do Vim, conferidas pelos testes:

```figure cursor-landing
O cursor antes e depois de cada comando. Em verde, o que foi colado.
```

## Experimente

No Editor de bolso, ponha o cursor na última palavra de uma linha e aperte `dw`: a quebra fica. Aperte `u`. Depois vá ao começo de uma linha, conte as palavras até o fim da linha seguinte, e apague-as com uma contagem, como `d3w`: as linhas inteiras vão embora.
