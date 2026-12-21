# Teclas
concept: um evento do teclado vira o nome de uma tecla, e a notação de um teste vira uma lista de teclas
role: a porta de entrada

Tudo o que um editor faz começa numa tecla. O navegador descreve cada tecla apertada com um `KeyboardEvent`, e o campo `key` dele já diz o que a tecla digitou: `'x'`, `'X'` com Shift, `'ç'`, ou um nome como `'Escape'` e `'ArrowLeft'` para as teclas que não digitam nada. O editor quer um nome curto por tecla, na notação do Vim: `x`, `<Esc>`, `<CR>`, `<C-r>`.

Escreva `keyName`. Uma tecla que digita um caractere é o próprio nome. `Escape`, `Enter`, `Backspace`, `Tab`, `Delete` e as quatro setas viram `<Esc>`, `<CR>`, `<BS>`, `<Tab>`, `<Del>`, `<Left>`, `<Right>`, `<Up>` e `<Down>`. Com Control apertado, um caractere vira `<C-` mais a letra minúscula e `>`, e Ctrl-`[` é `<Esc>`, como em todo terminal. O Option (`altKey`) não pede nada de você: no Mac ele faz a tecla digitar outro caractere, e `key` já diz qual. Todo o resto devolve `null` e o editor ignora: qualquer tecla apertada com Command, até as setas, que são dos menus do app; a tecla `Dead` que um teclado brasileiro manda para um acento, e que espera a letra seguinte; uma tecla com nome apertada com Control, como Ctrl-`←`; e as teclas modificadoras e de função sozinhas.

Os testes escrevem as teclas do jeito inverso, como texto: `d2w`, `cwazul<Esc>`. Escreva `parseKeys`, que transforma essa notação na lista de nomes de teclas. Um nome entre `<` e `>` é uma tecla só, sem importar maiúsculas (`<esc>` é `<Esc>`). Os nomes são os que o `keyName` devolve, e mais `<lt>`, que é a própria tecla `<`. Um `<` que não começa um nome conhecido é só a tecla `<`, do jeito que `f<` procura uma.

## Hints
- Uma tabela dos nomes do navegador para os do Vim cobre as teclas com nome: `{ Escape: '<Esc>', Enter: '<CR>', ... }`, e `e.key in tabela` confere.
- Teste na ordem: Command primeiro (ele sempre ganha), depois `Dead`, depois Control, depois a tabela, e por fim `e.key.length === 1`.
- Em `parseKeys`, num `<` procure o próximo `>`, pegue o nome do meio com `toLowerCase()`, e confira numa tabela de nomes; `/^c-(.)$/` reconhece os de Control.
- Quando o nome não é conhecido, ponha o `<` sozinho e ande um caractere: o resto do texto é lido como teclas comuns.

## Reading: Nomes para teclas
O Vim escreve teclas assim desde as primeiras versões, e a ajuda, os mapeamentos e os testes dele usam a mesma notação: `:help key-notation` lista todos os nomes. Escrever teclas como texto é o que deixa um teste como `d2w` legível, e o que permite a este curso guardar os casos que o Vim rodou como strings comuns.

Na página, as teclas chegam pelo `keydown`. Um `<textarea>` cuidaria da digitação sozinho e esconderia justamente o que este curso quer que você escreva, então a página deixa o foco num elemento que não faz nada por conta própria, e toda tecla passa pelo seu `keyName`.

Os acentos são o caso difícil. Num teclado brasileiro, `´` e depois `a` mandam primeiro uma tecla `Dead` e depois `á`. Devolver `null` para `Dead` basta para `ação` chegar como quatro teclas.

## Rules
- Uma tecla que digita um caractere é o próprio nome.
- Teclas com nome usam a notação do Vim: `<Esc>`, `<CR>`, `<BS>`, `<Tab>`, `<Del>`, as setas.
- Control dá `<C-x>` com a letra minúscula; Ctrl-`[` é `<Esc>`.
- Command, `Dead`, modificadoras e teclas de função dão `null`.
- Na notação, os nomes ignoram maiúsculas, `<lt>` é `<`, e um `<` desconhecido é uma tecla.
