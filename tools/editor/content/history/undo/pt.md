# Desfazer
concept: u e <C-r> sobre duas pilhas de mudanças, e por que uma mudança nova descarta o que dava para refazer
role: a rede de segurança

Um comando pode fazer muitas edições: `cwazul<Esc>` apaga uma palavra e insere quatro letras uma por vez, e `3dd` apaga três linhas. Para quem digita, cada comando é **uma mudança**, e o `u` precisa desfazer tudo de uma vez. Então o editor não registra edições; registra mudanças. Quando um comando termina, o editor compara o texto com o que ele era antes do comando e, se mudou, empilha um `Edit` no histórico: o texto inteiro de antes, o texto inteiro de depois, e onde o cursor estava quando o comando começou. O `d` é a exceção: um que não apagou nada, como `dh` na coluna 0, também empilha, com `before` igual a `after`, porque no Vim ele também gasta um `u`. Por isso o `push` guarda o que recebe, sem comparar.

Escreva a classe `History`. Ela guarda duas pilhas. `done` guarda as mudanças que o `u` pode desfazer, a mais recente no fim, e `undone` guarda as que o `<C-r>` pode refazer. `undo()` passa a mudança mais recente de `done` para `undone` e a devolve, para o editor pôr o texto de volta em `before`; `redo()` passa de volta e a devolve, para o editor pôr o texto em `after`. Sem nada para passar, as duas devolvem `null`, e o editor apita.

`push` tem uma regra que importa: uma mudança nova **esvazia `undone`**. Depois de desfazer duas mudanças e digitar algo novo, as duas mudanças desfeitas pertencem a uma história que não aconteceu mais, e refazê-las as aplicaria a um texto para o qual não foram feitas. Fora isso nada sai do histórico: ele não tem limite, e o `u` chega até o texto como foi aberto.

Onde o cursor cai depois do `u` é uma regra à parte no Vim, calculada a partir das linhas que mudaram, e fica com a camada de referência: você cuida só das pilhas.

## Hints
- As duas pilhas são arrays: `push` põe no fim, `pop` tira do fim, e a mudança mais recente é sempre a última.
- `Array.prototype.pop` devolve `undefined` num array vazio: transforme isso em `null`.
- `undo` tira de `done`; se pegou alguma coisa, empilhe em `undone` antes de devolver. `redo` é o espelho, e o `push` da classe, além de empilhar em `done`, troca `undone` por um array vazio.

## Reading: Fotografias, e não inversos
Há dois jeitos de desfazer. Um guarda, para cada mudança, a operação que a desfaz: apagar estes 4 caracteres nesta posição. O outro guarda o texto de antes e de depois. O Vim faz algo no meio: cada passo do desfazer guarda as linhas que mudaram, como eram, o que é barato para mudanças pequenas em arquivos grandes.

Este curso guarda o texto inteiro, a coisa mais simples que é claramente correta e rápida o bastante para os arquivos do Editor de bolso. Uma piece table pode deixar a mesma ideia barata até para arquivos grandes: a lista antiga de pedaços é o texto antigo, já que as strings para onde ela aponta nunca perdem letras. A condição é copiar os pedaços ao guardar a lista, porque a peça 3 estica o último deles enquanto você digita. O capítulo desta parte faz a conta dos quatro jeitos.

O desfazer do Vim não é uma pilha, e sim uma árvore, que o mesmo capítulo desenha: quando você desfaz e depois faz uma mudança nova, o ramo antigo fica guardado. Aqui, a mudança nova o descarta, como na maioria dos editores.

## Rules
- Um comando é uma mudança, por mais edições que tenha feito.
- `undo` passa a mudança mais recente de `done` para `undone`; `redo` passa de volta.
- As duas devolvem a mudança que passaram, ou `null` quando não há.
- Uma mudança nova esvazia `undone`, e nada mais sai do histórico.
