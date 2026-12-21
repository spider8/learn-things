# O que falta para um Vim
summary: Modo Visual, busca, macros, mais registradores, janelas, Unicode completo e arquivos grandes: o que cada um acrescentaria ao editor que você construiu, e onde mora no Vim.

## O que você tem

Depois de dezesseis peças, o editor guarda o texto numa piece table com um índice das linhas, lê teclas, anda como o Vim, roda operadores com movimentos e objetos de texto, desfaz e repete. A maior parte do que as pessoas fazem no Vim o dia todo está aí. Este capítulo passa pelo que não está, e para cada coisa, o que ela pediria em cima das peças que você escreveu.

## Modo Visual

O `v` começa a selecionar, os movimentos aumentam a seleção, e um operador age sobre ela. Nos termos da parte 3, uma seleção é um trecho que a pessoa monta à mão em vez de um movimento: o `operatorRange` receberia as duas pontas da seleção, o `V` a faria por linha, e os operadores não mudariam nada. O trabalho de verdade está em desenhar a seleção, que o `layoutScreen` devolveria como mais um tipo de trecho em cada linha. O Vim cuida disso no `normal.c` e no `ops.c`, com a seleção em bloco (`<C-v>`) como a parte difícil.

## Busca

O `/padrão` procura no arquivo inteiro e o `n` repete. É um movimento exclusivo, como o `w`, mas precisa de um motor de expressões regulares e de uma linha de comando para digitar o padrão. O `RegExp` do JavaScript serviria para uma primeira versão, procurando em `doc.text()` a partir da posição do cursor. O Vim tem as próprias expressões regulares, com dois motores, no `regexp.c`; a sintaxe delas é diferente da do JavaScript, e uma tradução fiel é um projeto à parte.

## Mais registradores e macros

Os registradores com nome são um mapa de uma letra para `{ text, linewise }`, e um `"a` antes de um comando escolheria um. Com registradores, as macros vêm quase de graça: `qa` grava teclas no registrador `a` e `@a` as manda de volta para o editor, do mesmo jeito que o ponto faz com a última mudança. O Vim guarda os registradores no `register.c`.

## Janelas, buffers e arquivos

Uma janela sobre um texto é a tela inteira deste curso. Várias janelas são várias vistas (`top`, `left`, um cursor cada) sobre textos compartilhados, e o laço pintando cada uma. Abrir e gravar arquivos de verdade do disco, com codificações e finais de linha diferentes de `\n`, é o `fileio.c` do Vim, e num app pediria também licença para ler o arquivo.

## Unicode, de verdade

O curso conta um caractere por unidade de uma string do JavaScript. Isso quebra em três lugares. Um emoji são duas unidades ou mais, então o cursor pararia no meio dele. Uma letra com acento combinado são duas unidades que aparecem como um caractere só. E muitos caracteres chineses, japoneses e coreanos ocupam duas colunas na tela. Um editor de verdade anda por **grupos de grafemas**, que o `Intl.Segmenter` acha no JavaScript, e mede a largura deles na tela. Cada peça que anda uma coluna (o cursor, as caminhadas, o `layoutScreen`) andaria um grupo. O Vim faz parte disso, no `mbyte.c`: anda por code point, levando junto os acentos combinados, e sabe que caracteres ocupam duas colunas. Um emoji formado de vários, como uma família, ainda são várias paradas para o cursor dele, e um `x` nele apaga uma pessoa.

## Arquivos grandes

A piece table já evita copiar o arquivo, mas o índice das linhas é um array simples atualizado num laço, e `doc.text()` monta a string inteira para cada fotografia do desfazer. Para arquivos de centenas de megabytes, os pedaços morariam numa árvore balanceada com a contagem de linhas nos nós, como no VS Code, e o desfazer guardaria listas antigas de pedaços em vez de textos inteiros.

## Para onde ir daqui

Cada item acima é um projeto que as peças do curso aguentam, e os casos do Vim o tornam testável: rode os comandos novos no `vim -es` sobre textos de exemplo, grave os resultados, e compare. Foi assim que cada peça deste curso foi conferida.

O melhor próximo passo é usar o editor que você construiu. Exporte do Editor de bolso como uma página só, abra no Safari, e escreva alguma coisa nele.
