# Uma mudança é a unidade
summary: Por que um u desfaz um cwazul<Esc> inteiro, como o editor transforma comandos em mudanças, e como o desfazer e o ponto dividem essa ideia.

## O que um u desfaz

Com o cursor no `v` de `cor = verde`, digite `cwazul<Esc>`. O editor passou por seis estados: a palavra apagada, depois `a`, `az`, `azu`, `azul`, e o cursor voltando um passo. Aperte `u` uma vez, e `verde` volta. Nem `azu`, nem uma palavra vazia: o comando inteiro some, porque para quem digitou foi uma coisa só.

Essa é a ideia desta parte. A unidade do desfazer, e do repetir, é a **mudança**: um comando, da primeira tecla até o fim do que ele digitou.

## De onde vêm as mudanças

O editor não tem código especial de desfazer dentro de cada comando. Ele observa de fora:

```
antes de um comando     lembrar o texto e o cursor
rodar o comando         d, c, p, i...<Esc>, o que for
depois do comando       se o texto mudou, empilhar uma mudança
```

Um comando no modo Inserção só termina no `<Esc>`, então `cwazul<Esc>` faz uma mudança, e não cinco. Um comando que não mudou nada, como `w` ou `y`, não empilha nada, e o `u` nunca para nele. O Vim tem exceções: um `dh` na coluna 0 não apaga nada, e mesmo assim deixa um passo que o `u` gasta sem mudar o texto. O editor do curso não o copia.

Cada mudança é uma fotografia: o texto inteiro antes e depois. Isso torna o `u` e o `<C-r>` triviais de aplicar, trocar o texto por um ou pelo outro, e deixa uma pergunta para o editor: onde pôr o cursor. O Vim responde a partir das linhas que mudaram, com regras que custaram ao curso algumas rodadas contra o Vim de verdade para bater; a camada de referência cuida delas, e a peça do histórico fica pequena.

## O desfazer e o ponto são a mesma ideia

O desfazer precisa saber onde uma mudança começa e termina. O ponto também. Quando uma mudança termina, o editor guarda duas coisas sobre ela:

```
para o u    o texto antes e depois              { before, after, cursor }
para o .    as teclas que a fizeram             { command, typed }
```

A peça do histórico guarda a primeira, em duas pilhas. A peça do repetir guarda a segunda, e a transforma de volta em teclas quando o `.` é apertado. Nenhuma das duas sabe o que o comando fez: uma conhece o texto, a outra as teclas, e isso basta.

## Nem tudo é mudança

O `y` copia sem mudar o texto, então não é mudança: o `.` depois de `yy` repete a mudança de antes dele, como no Vim. O `u` e o `<C-r>` mudam o texto mas também não são mudanças: eles andam pelo histórico, e o ponto não os repete. Mover o cursor nunca é mudança.

## Experimente

No Editor de bolso, mude uma palavra com `cw`, digite uma nova, e `<Esc>`. Vá para outra palavra com `w` e aperte `.`. Depois `u` duas vezes, e olhe o painel: a contagem do desfazer cai e a do refazer sobe. Digite qualquer coisa nova, e a do refazer vai a zero.
