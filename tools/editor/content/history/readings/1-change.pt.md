# Uma mudança é a unidade
summary: Por que um u desfaz um cwazul<Esc> inteiro, como o editor transforma comandos em mudanças, o que a pilha perde e a árvore do Vim guarda, e quando o ponto repete o que você queria.

## O que um u desfaz

Com o cursor no `v` de `cor = verde`, digite `cwazul<Esc>`. O editor passou por seis estados: a palavra apagada, depois `a`, `az`, `azu`, `azul`, e o cursor voltando um passo. Aperte `u` uma vez, e `verde` volta. Nem `azu`, nem uma palavra vazia: o comando inteiro some, porque para quem digitou foi uma coisa só.

Essa é a ideia desta parte. A unidade do desfazer, e do repetir, é a **mudança**: um comando, da primeira tecla até o fim do que ele digitou.

Quem diz que a digitação acabou é o `<Esc>`, e isso é um ganho dos modos que passa despercebido. Num editor sem modos ninguém avisa, e ele tem de adivinhar onde uma mudança termina. O CodeMirror, usado em muitas páginas da web, junta o que foi digitado em lugares vizinhos com menos de meio segundo entre uma tecla e outra (a opção `newGroupDelay`, de 500 ms). O Emacs junta até 20 letras digitadas em seguida. São bons palpites, mas quem para no meio de uma palavra para pensar desfaz a palavra em duas vezes.

## De onde vêm as mudanças

O editor não tem código especial de desfazer dentro de cada comando. Ele observa de fora:

```figure change-recorder
`cwazul<Esc>`, tecla a tecla. O texto muda em quase todas, e a pilha só no fim.
```

Um comando no modo Inserção só termina no `<Esc>`, então `cwazul<Esc>` faz uma mudança, e não cinco. Um comando que não mudou nada, como `w` ou `y`, não empilha nada, e o `u` nunca para nele. O `d` e o `c` são a exceção, no Vim e aqui: um `dh` na coluna 0 não apaga nada, um `cw` que digita a mesma palavra deixa tudo igual, e os dois empilham uma mudança com o mesmo texto antes e depois. O `u` seguinte a gasta sem que nada mude na tela, e só o outro desfaz o que veio antes.

As mudanças vão para uma pilha, `done`, e o `u` tira a do topo. Ela não é jogada fora: passa para uma segunda pilha, `undone`, de onde o `<C-r>` a traz de volta. As duas juntas são a história inteira, com o texto de agora no lugar em que elas se encontram.

```figure undo-stacks
As duas pilhas do desfazer a cada tecla. O `D` do fim é uma mudança nova: veja o que acontece com a da direita.
```

## Pilha ou árvore

A figura termina com uma perda. Você desfaz duas mudanças para olhar o texto antigo, digita uma letra sem querer, e o que estava em `undone` some para sempre. A regra não é um capricho: `undone` guarda textos que vieram depois de um texto que não é mais o de agora, e refazer dali jogaria fora a letra nova. Uma pilha só tem um passado e um futuro, e a mudança nova troca o futuro.

O Vim guarda uma árvore. Cada texto por que o arquivo passou é um nó, e cada mudança liga um nó ao que saiu dele. O `u` sobe, o `<C-r>` desce, e uma mudança feita depois de um `u` abre outro ramo no mesmo nó. Nada é apagado:

```figure undo-tree
As mesmas teclas numa pilha e numa árvore. Depois da segunda mudança, só a árvore ainda chega a `azul`. Os números são a ordem em que os textos nasceram.
```

Uma árvore pede duas ordens de andar. O `u` e o `<C-r>` seguem o ramo, e por isso o `u` sai de `rosa` direto para `verde`. O `g-` e o `g+` seguem o tempo, qualquer que seja o ramo, e são eles que chegam a `azul`. O `:undolist` mostra a ponta de cada ramo, e `:earlier 5m` volta ao texto de cinco minutos atrás.

O Emacs chega ao mesmo lugar sem árvore. Nele, desfazer é uma mudança como as outras e entra no fim da lista. Para refazer, você faz qualquer outra coisa e desfaz o desfazer. Nada se perde, e o preço é uma lista que às vezes confunde quem a percorre. Este editor fica com as duas pilhas, como a maioria dos programas, porque elas cabem numa peça e bastam para o caso comum, desfazer e refazer em seguida.

## O que guardar de cada mudança

Neste editor cada mudança é uma fotografia: o texto inteiro antes e o texto inteiro depois. Desfazer é trocar o texto de agora por um dos dois, o que é difícil de errar. A conta aparece no tamanho. Pegue 1.000 mudanças, que é quanto o Vim guarda por padrão no Mac e no Linux (`undolevels`), cada uma numa linha de 80 letras de um texto de 1 milhão:

- **O texto inteiro, duas vezes**: 2 × 1 milhão × 1.000 são 2 bilhões de letras.
- **As linhas que mudaram**, como eram antes: 80 × 1.000 são 80 mil letras. É o que o `undo.c` do Vim faz, e ao desfazer ele troca as linhas guardadas pelas de agora, que ficam no lugar delas para o refazer.
- **A operação inversa**, como "na posição 6, tire 4 letras e ponha `verde`": dois números e uma palavra por mudança, na ordem de 20 mil letras. É a escolha do CodeMirror.
- **A lista de pedaços** da piece table: as duas strings nunca perdem letras, então a lista antiga descreve o texto antigo. Isso só vale se nenhum pedaço de uma lista guardada for alterado no lugar, e a sua piece table altera: quando você continua digitando, ela estica o último pedaço. Guardar a lista pediria copiar os pedaços antes.

Os quatro têm de cumprir a mesma promessa: desfazer devolve o texto de antes letra por letra, e refazer devolve o de depois. O primeiro ganha aqui porque a promessa é óbvia nele e os textos do Editor de bolso são pequenos. Com 2 mil letras, as mesmas 1.000 mudanças ocupam 4 milhões.

Falta uma pergunta que nenhum dos quatro responde: onde pôr o cursor. O Vim a responde a partir das linhas que mudaram, com regras que custaram ao curso algumas rodadas contra o Vim de verdade para bater. A camada de referência cuida delas, e a peça do histórico fica pequena.

## O desfazer e o ponto são a mesma ideia

O desfazer precisa saber onde uma mudança começa e termina. O ponto também. Quando uma mudança termina, o editor guarda duas coisas sobre ela:

```figure undo-dot
O que fica guardado da mudança `cwazul<Esc>`, para cada um dos dois comandos.
```

A peça do histórico guarda a primeira, em duas pilhas. A peça do repetir guarda a segunda, e a transforma de volta em teclas quando o `.` é apertado. Nenhuma das duas sabe o que o comando fez: uma conhece o texto, a outra as teclas, e isso basta.

## O ponto repete teclas, não o resultado

Guardar as teclas decide quando o ponto serve. Em `verde verde verde`, com o cursor no `r` da primeira palavra, `cwazul<Esc>` dá `veazul`, porque o `cw` vai do cursor até o fim. Na palavra seguinte, o ponto aperta as mesmas teclas a partir de onde o cursor estiver, e o que sobra na frente é outra coisa:

```figure dot-repeats
O mesmo ponto depois de `cw` e de `ciw`. Clique onde o cursor cai em cada palavra e aperte `.`.
```

Com `ciw` as três saem iguais. O objeto é a palavra inteira a partir de qualquer letra, e as mesmas teclas querem dizer a mesma coisa em todo lugar. Daí o conselho para quem vai repetir uma mudança: escreva-a com um objeto, e não com uma distância. O `cw` também serve quando o cursor chega sempre na primeira letra, que é onde o `w` o deixa.

## Nem tudo é mudança

O `y` copia sem mudar o texto, então não é mudança: o `.` depois de `yy` repete a mudança de antes dele, como no Vim. O `u` e o `<C-r>` mudam o texto mas também não são mudanças: eles andam pelo histórico, e o ponto não os repete. Mover o cursor nunca é mudança.

## Experimente

No Editor de bolso, mude uma palavra com `ciw`, digite uma nova, e `<Esc>`. Vá para o meio de outra palavra e aperte `.`. Depois `u` duas vezes, e olhe o painel: a contagem do desfazer cai e a do refazer sobe. Apague uma letra com `x`, e a do refazer vai a zero.
