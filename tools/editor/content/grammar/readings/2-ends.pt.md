# Onde um comando termina
summary: Exclusivo, inclusivo e por linha; as exceções que o Vim documenta, como o cw e o dw no fim da linha; e o que o registrador guarda.

## Três tipos de trecho

Um movimento diz aonde o cursor vai. Um operador precisa de mais: quais caracteres levar. A resposta depende do **tipo** do movimento, e todo movimento do Vim tem um de três:

```
texto: um dois tres, cursor no d de dois

dw   exclusivo   até o t, sem incluí-lo             "dois "
de   inclusivo   até o s, incluindo                 "dois"
dj   por linha   esta linha e a próxima, inteiras   "um dois tres\n..."
```

Os movimentos exclusivos são os que vão para o começo de alguma coisa (`w`, `b`, `0`, `h`), e deixar o fim de fora é o que faz `dw` levar a palavra e o espaço dela sem tocar na palavra seguinte. Os inclusivos vão para o último caractere de alguma coisa (`e`, `$`, `f`), e pegar o fim é o que faz `df,` levar a vírgula. Os por linha andam entre linhas (`j`, `k`, `G`), e pegar linhas inteiras é o que faz `dj` funcionar igual de qualquer coluna.

O tipo pertence ao movimento. É esse o truque todo da parte 3: os operadores nunca precisam saber que movimento receberam.

## As exceções

As regras puras dão umas poucas respostas que as pessoas não querem, e o Vim as ajusta. O `:help cw`, o `:help exclusive` e o `:help d` as descrevem, e as peças do curso implementam cada uma:

```
cw       numa palavra muda até o fim dela, como ce: o espaço fica
dw       na última palavra de uma linha para no fim da linha
db       na coluna 0 apaga a palavra de cima e deixa a quebra
d3w      do recuo até o fim de outra linha pega as linhas inteiras
dh       na coluna 0 não faz nada, sem erro
dl       no último caractere ainda o pega
```

Cada linha tem a sua regra. As duas primeiras são dos movimentos de palavra, na peça 9: com um operador esperando, o `w` para no fim da linha em vez de passar para a de baixo, e assim `dw` nunca come uma quebra. O `db` é a regra do `:help exclusive`: um trecho exclusivo que termina na coluna 0 de uma linha seguinte para no fim da linha de cima, e vira por linha se começou no recuo. O `d3w` é a velha regra do Vi: um `d` entre linhas, do recuo até o fim de uma linha, pega as linhas inteiras. Essas duas moram na peça 12. As duas últimas são dos movimentos de cursor, na peça 6.

## Trechos vazios

Alguns comandos não cobrem nada: `dh` na coluna 0, `x` numa linha vazia, `di(` em `()`. O Vim os trata de jeito diferente conforme o operador, e os testes conferem cada caso com ele. O `d` deixa o texto e o registrador em paz. O `c` entra no modo Inserção sem apagar nada, e assim `ci(` em `f()` digita entre os parênteses. O `y` põe um texto vazio no registrador.

## O que o registrador guarda

O registrador guarda o texto e mais um fato: se ele foi levado como linhas. Esse fato decide como o `p` o cola de volta.

```
yy e depois p    a linha vai para baixo da linha do cursor, inteira
yw e depois p    a palavra vai depois do cursor, dentro da linha
```

Assim `ddp` troca duas linhas e `xp` troca dois caracteres, com o mesmo `p`.

## Onde o cursor cai

Todo operador também decide aonde o cursor vai, e as respostas são as do Vim, conferidas pelos testes:

```
d, c sobre caracteres    o começo do trecho
dd                       o primeiro não branco da linha que subiu
y                        o começo do trecho (yy mantém a coluna)
p de caracteres          o último caractere colado
                         (o primeiro, se passam de uma linha)
p de linhas              o primeiro não branco da primeira linha colada
```

## Experimente

No Editor de bolso, ponha o cursor na última palavra de uma linha e aperte `dw`: a quebra fica. Aperte `u`. Depois vá ao começo de uma linha, conte as palavras até o fim da linha seguinte, e apague-as com uma contagem, como `d3w`: as linhas inteiras vão embora.
