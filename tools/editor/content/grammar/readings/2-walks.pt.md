# Andar pelo texto
summary: As classes de caracteres, o lugar depois do fim da linha, as quatro caminhadas das palavras, e como o % e os objetos de texto acham as duas pontas de um trecho.

## Uma palavra é uma sequência da mesma classe

O `w` leva o cursor à próxima palavra, então a primeira pergunta é o que é uma palavra. Separar só nos espaços não serve para código: em `foo.bar = "olá"`, o nome `bar` ficaria grudado no ponto, e nenhuma tecla pararia nele. O Vim dá uma **classe** a cada caractere: 0 para os brancos (espaço e tabulação), 2 para letras, dígitos e `_`, 1 para o resto, que é a pontuação. Uma palavra é uma sequência de vizinhos da mesma classe, desde que não seja a 0. Em `foo.bar` há três: `foo`, `.` e `bar`.

O `W` conhece só duas classes, branco e não branco, e para ele `foo.bar` é uma **PALAVRA** só. Nada mais muda. A caminhada do `W` é a do `w`, com outra resposta para "estes dois caracteres são da mesma classe?", e por isso a peça 9 escreve cada caminhada uma vez, com um parâmetro `big`.

## O fim da linha também é um lugar

Quem anda por palavras atravessa linhas, e precisa saber quando uma acabou. A linha `um` tem caracteres nas colunas 0 e 1. A coluna 2 é um lugar sem caractere, o fim da linha, e o `Walker`, que anda um passo por vez, para ali também. O número que o `inc()` devolve conta o que aconteceu no passo:

```figure walker-steps
O `Walker` andando um caractere por vez, com o número que o `inc()` devolve. A casa tracejada é o fim da linha.
```

O fim da linha conta como branco. Com `um` numa linha e `oi` na de baixo, não há espaço entre os dois, e é esse branco que impede o `w` de ler `umoi`. A linha vazia é um caso à parte: ela só tem o lugar do fim, e o Vim a conta como palavra (`:help word`), então o `w` e o `b` param nela. Sem essa regra, eles passariam direto pela linha que separa dois parágrafos.

## Quatro caminhadas sobre as mesmas classes

Com as classes e o `Walker`, cada movimento de palavra é uma ordem de pulos:

- `w` pula o que resta da sequência em que está e depois os brancos. Para no começo da seguinte.
- `b` dá um passo para trás, volta pelos brancos, volta pela sequência, e então anda um para a frente: só dá para saber que a sequência acabou depois de sair dela.
- `e` dá um passo para a frente, pula os brancos, vai até o fim da sequência, e volta um, pelo mesmo motivo.
- `ge` volta pela sequência em que está e depois pelos brancos. Para no fim da anterior.

```figure word-stops
As classes dos caracteres e as paradas de cada movimento, marcadas embaixo. Aperte `w` até o fim, volte ao começo e aperte `W`.
```

O primeiro passo do `e` parece sobrar, e é ele que faz o `e` andar. No último `o` de `foo` o cursor já está no fim de uma palavra; uma busca que começasse ali acharia esse mesmo lugar, e o `e` nunca sairia dele. O `b` tem o mesmo problema no começo de uma palavra, e a mesma saída.

Um movimento falha quando não há para onde ir, e a borda é fina. No `f` de `fim`, a última palavra do texto, o `w` leva ao `m` e dá certo. No `m`, outro `w` falha, porque o primeiro `inc()` já devolve 2 na última linha. Quanto ao custo, uma caminhada lê uma vez cada caractere por onde passa: ele depende da distância, e não do tamanho do arquivo.

## Contar para achar o par

O `%` num `(` vai até o `)` que o fecha. Em `f(a, (b), c)`, o primeiro `)` depois da coluna 1 está na 7, mas ele fecha o `(` de dentro. Procurar o próximo `)` erra assim que há um par dentro do outro. O que funciona é contar quantos estão abertos: um `(` soma um, um `)` tira um, e o par é o lugar em que a conta volta a zero.

```figure bracket-depth
O `%` conta os parênteses que abrem e fecham até a conta voltar a zero. Clique noutro parêntese para partir dele.
```

A cada passo, a conta é o número de parênteses abertos desde a partida e ainda sem par. O de partida é o primeiro a entrar na conta e o último a sair, e por isso o zero só aparece no par dele. De um `)` para trás a conta é a mesma, com os papéis trocados.

A segunda linha da figura mostra o limite. Em `f(")", x)` há um `)` dentro de um texto entre aspas, e para a peça 10 ele é um parêntese como os outros. O Vim ignora os que estão entre aspas duplas e acerta esse caso. Nenhum dos dois entende a linguagem do arquivo: um parêntese dentro de um comentário ainda engana os dois, e resolver isso pede um analisador, como os do curso de Parsers.

## Achar em volta, e não daqui para lá

Um movimento só precisa achar uma ponta, porque a outra é o cursor. Um **objeto de texto** precisa achar duas, e o cursor pode não ser nenhuma. O `iw` procura para trás o começo da palavra e para a frente o fim dela, com as mesmas classes do `w`. O `i"` procura uma aspa de cada lado. O `i(` anda para trás até um `(` que ninguém fechou, com a conta da seção anterior, e de lá até o par dele.

```figure text-object-lab
O que cada objeto acha em volta do cursor. Clique em outra letra e veja o que muda, e o que não.
```

Cada objeto vem em dois tamanhos: o `i` pega a coisa, e o `a` pega também o que a cerca, que são os parênteses, as aspas ou os espaços. O espaço do `aw` está ali para a frase continuar certa. Em `um dois tres`, `diw` no `dois` deixa dois espaços seguidos, e `daw` deixa `um tres`. Ele prefere o espaço de depois. Quando não há, como no fim de uma linha ou antes de uma vírgula, leva o de antes, e `daw` em `dois` de `um dois` deixa `um`, sem um espaço solto no fim.

Como o objeto não depende da letra em que o cursor está, o mesmo comando serve em qualquer ponto da palavra. A parte 4 usa isso: um `ciw` repetido com o ponto dá certo onde um `cw` repetido estraga a palavra.

## Experimente

No Editor de bolso, vá à primeira linha com `gg` e aperte `w` até sair dela, contando as paradas. Volte com `gg` e faça o mesmo com `W`. Depois volte outra vez e, da coluna 0, aperte `ci"`: o cursor não estava nem perto das aspas, e o texto entre elas some.
