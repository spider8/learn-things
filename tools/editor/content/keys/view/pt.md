# Tela
concept: a janela sobre o texto: rolar para o cursor caber, cortar as linhas visíveis, ~ depois do fim
role: o que a página pinta

O texto pode ter mil linhas e linhas de qualquer tamanho; a tela mostra uma janela de `height` linhas e `width` colunas sobre ele. `view` diz onde essa janela está: `top` é a primeira linha que ela mostra e `left` a primeira coluna da tela. Depois de cada tecla, o editor faz uma pergunta: dada a janela e o cursor, o que vai na tela?

Escreva `layoutScreen(doc, view, cursor)`. Primeiro role, **só o que o cursor precisa**: se o cursor está acima da janela, a janela começa na linha dele; se está abaixo, a janela termina na linha dele; o mesmo de lado com `left` e `width`. Uma janela que já contém o cursor fica onde está. Depois monte `rows`: para cada linha da janela, a parte da linha entre `left` e `left + width`, e `'~'` nas linhas depois do fim do texto, como o Vim desenha. Devolva a janela depois de rolar, as linhas, e onde o cursor está nelas, contado do canto de cima à esquerda da janela.

As tabulações fazem a tela e a linha discordarem. Uma tabulação ocupa a tela até o próximo múltiplo de 4, então em `a\tb` o `b` fica na coluna 4 da tela, e não na 2. Escreva primeiro `screenColumn(line, col)`, que dá a coluna da tela de uma coluna da linha, e use para o cursor; em `rows`, cada tabulação vira tantos espaços quantos forem precisos. A coluna logo depois do último caractere, que o modo Inserção permite, é a coluna de tela seguinte.

A página pinta exatamente o que isto devolve, e não rola por conta própria. A única medida dela é a de uma letra, para saber quantas linhas e colunas cabem, e o resultado chega aqui pronto, em `view`. É por isso que dá para testar a tela sem navegador.

O que vem pronto para esta peça:

- `doc.lineCount()`: quantas linhas o texto tem.
- `doc.line(row)`: o texto da linha, sem a quebra.

## Hints
- Em `screenColumn`, guarde `x`, a coluna da tela até ali. Uma tabulação leva para `x + 4 - (x % 4)`, qualquer outra coisa para `x + 1`.
- Role pela coluna do cursor na tela, e não pela coluna na linha: `left` e `width` são colunas da tela.
- Para expandir as tabulações de uma linha, monte a string caractere por caractere, com a mesma regra: o número de espaços depende do tamanho até ali.
- O cursor na tela é `{ row: cursor.row - top, col: x - left }`, com o `top` e o `left` depois de rolar.

## Reading: Pintar o que foi calculado
O laço principal do Kilo tem duas chamadas: redesenhar a tela e tratar uma tecla, e é dentro da segunda que ele espera. Todo editor tem esse laço, e a parte da tela é sempre a mesma ideia: calcular o que a janela mostra a partir do estado, e depois pintar tudo.

Num terminal, pintar é escrever sequências de escape: `\x1b[H` leva o cursor ao topo, e cada linha é escrita por cima da anterior. Aqui é trocar o texto de um `<pre>` na página. O cálculo no meio é o mesmo, e é esta peça.

O Vim tem uma opção para o quanto antes ele rola, `scrolloff`, que mantém algumas linhas de contexto em volta do cursor; com ela em zero, um passo para fora da janela a rola só o necessário, como esta peça. Zero é o padrão de fábrica, e o que o Vim do macOS usa; nos outros sistemas, o `defaults.vim`, que o Vim carrega quando você não tem um `vimrc`, põe 5. As diferenças estão nos pulos: depois de um salto para longe, como `500G`, o Vim põe a linha do cursor no meio da janela, e de lado ele anda meia tela por vez. As tabulações também diferem: as do Vim ocupam 8 colunas por padrão, e no modo Normal ele mostra o cursor na última coluna da tabulação, e não na primeira. Quebrar linhas longas é a outra grande decisão, e este curso deixa de fora: uma linha longa rola de lado.

## Rules
- Role só o necessário para o cursor caber; senão a janela fica.
- `rows` tem `height` linhas: a parte visível de cada linha, e `~` depois do fim do texto.
- Uma tabulação vai até a próxima coluna da tela que é múltiplo de 4.
- O cursor volta em coordenadas da janela, depois de rolar.
