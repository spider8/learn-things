# Modo Inserção
concept: i a I A o O, digitar, <CR> e <BS>, e o passo para trás do <Esc>
role: digitar texto

No modo Inserção o cursor fica **entre** caracteres, e por isso pode ficar depois do último: em `um`, a coluna 2 é o fim da linha. Seis teclas entram no modo, e cada uma escolhe onde a digitação começa. `i` começa no cursor, `a` uma coluna depois dele, `I` no primeiro não branco (depois dos brancos, quando a linha não tem mais nada), `A` no fim da linha. `o` abre uma linha nova embaixo e `O` uma em cima, e a digitação começa nela.

Escreva `startInsert(doc, cursor, key)`, que devolve onde a digitação começa (e, para `o` e `O`, abre a linha com `doc.insert`). Depois `insertKey(doc, cursor, key)`, que cuida de uma tecla digitada no modo e devolve o cursor novo. Um caractere entra antes do cursor, e o cursor passa por ele; `<Tab>` digita um caractere de tabulação. `<CR>` divide a linha no cursor, e o cursor vai para o começo da linha nova. `<BS>` apaga o caractere antes do cursor; na coluna 0 esse caractere é a quebra, então a linha se junta à de cima e o cursor cai onde elas se encontraram. No começo do texto ele não faz nada. Qualquer outra tecla com nome, como `<Del>` ou `<Left>`, também não. Essa última é uma escolha do curso, para a peça ficar pequena: no Vim, o `<Del>` apaga o caractere depois do cursor e as setas o movem.

Por último, `leaveInsert(doc, cursor)`: o `<Esc>` leva o cursor uma coluna para trás, para ele ficar sobre o último caractere digitado, como o Vim faz. Na coluna 0 ele fica.

O `doc` tem as mesmas posições dos buffers da parte 1: `doc.offset(pos)` dá a posição de uma linha e coluna, e `doc.pos(offset)` faz a volta.

O que vem pronto para esta peça:

- `doc.lineLength(row)` e `doc.firstNonBlank(row)`, como na peça 6.
- `doc.lineStart(row)`: a posição no texto onde a linha começa. `doc.lineEnd(row)`: a posição depois do último caractere dela, onde está a quebra.
- `doc.insert(at, text)`: insere `text` na posição `at`.
- `doc.delete(from, to)`: apaga da posição `from` até antes de `to`.

## Hints
- `a` numa linha vazia começa na coluna 0, e não na 1: não há caractere para passar.
- `o` insere `'\n'` em `doc.lineEnd(row)`, e `O` insere em `doc.lineStart(row)`. A linha que você devolve é a da linha nova.
- Para o `<BS>`, calcule a posição antes do cursor com `doc.offset(cursor) - 1`, apague um caractere ali, e devolva o `doc.pos` dela: isso funciona na coluna 0 também.
- Toda tecla com nome é escrita com mais de um caractere, e uma digitada com exatamente um: isso separa as duas depois de `<CR>`, `<BS>` e `<Tab>`.
- `leaveInsert` é uma linha: `Math.max(0, cursor.col - 1)`.

## Reading: Por que o <Esc> volta um passo
No modo Inserção o cursor é uma barra entre dois caracteres; no modo Normal é um bloco sobre um. Sair do modo Inserção precisa pôr o bloco em algum lugar, e o Vi escolheu o caractere à esquerda da barra, o último digitado. É por isso que o `a`, que começa uma coluna à direita, é o jeito comum de acrescentar texto depois de uma palavra, e que `<Esc>` e depois `a` voltam ao mesmo lugar.

Cada uma das seis teclas de entrada funciona como um movimento mais um `i`: `a` é `li` (menos no último caractere, onde o `l` não anda), `A` é `$a`, `I` é `^i`, `o` é `A<CR>`. Uma tecla para cada uma poupa o movimento, e faz da entrada no modo um comando só, que o ponto da parte 4 repete inteiro.

Até onde o `<BS>` pode ir é uma opção do Vim, `backspace`. Esta peça faz o que `backspace=indent,eol,start` faz, o padrão do Vim. A regra antiga do Vi, que ainda vale quando a opção está vazia, só deixa apagar o que foi digitado desde a entrada no modo.

No Editor de bolso, a linha de status mostra o modo, e o cursor muda de forma quando ele muda: experimente `A` numa linha, digite, e aperte `<Esc>`.

## Rules
- No modo Inserção o cursor fica entre caracteres, e pode ficar no fim da linha.
- `i a I A` movem o cursor; `o O` também abrem uma linha.
- Um caractere entra antes do cursor; `<CR>` divide a linha; `<BS>` na coluna 0 junta duas linhas.
- O `<Esc>` leva o cursor uma coluna para trás, nunca antes da coluna 0.
