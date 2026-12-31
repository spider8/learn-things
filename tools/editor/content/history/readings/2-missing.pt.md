# O que falta para um Vim
summary: Modo Visual, busca, macros, janelas, quebra de linha e cores, gravar sem perder o arquivo, Unicode e arquivos grandes: o que cada um pediria ao editor que você constrói, e onde mora no Vim.

## O que você tem

Com as quatorze peças até aqui, o editor guarda o texto numa piece table com um índice das linhas, lê teclas, anda como o Vim e roda operadores com movimentos e objetos de texto. Faltam as duas últimas, Desfazer e Repetir, que vêm logo depois deste capítulo. Com as dezesseis, a maior parte do que as pessoas fazem no Vim o dia todo está aí. Este capítulo passa pelo que o curso deixa de fora, e para cada coisa, o que ela pediria em cima das peças que você escreve.

## Modo Visual

O `v` começa a selecionar, os movimentos aumentam a seleção, e um operador age sobre ela. Nos termos da parte 3, uma seleção é um trecho que a pessoa monta à mão em vez de um movimento: o `operatorRange` receberia as duas pontas da seleção, o `V` a faria por linha, e os operadores não mudariam nada. O trabalho de verdade está em desenhar a seleção, que o `layoutScreen` devolveria como mais um tipo de trecho em cada linha. O Vim cuida disso no `normal.c` e no `ops.c`, com a seleção em bloco (`<C-v>`) como a parte difícil.

## Busca

O `/pattern` procura no arquivo inteiro e o `n` repete. É um movimento exclusivo, como o `w`, mas precisa de um motor de expressões regulares e de uma linha de comando para digitar o padrão. O `RegExp` do JavaScript serviria para uma primeira versão, procurando em `doc.text()` a partir da posição do cursor. O Vim tem as próprias expressões regulares, com dois motores, no `regexp.c`; a sintaxe delas é diferente da do JavaScript, e uma tradução fiel é um projeto à parte.

## Mais registradores e macros

Os registradores com nome são um mapa de uma letra para `{ text, linewise }`, e um `"a` antes de um comando escolheria um. Com registradores, as macros vêm quase de graça: `qa` grava teclas no registrador `a` e `@a` as manda de volta para o editor, do mesmo jeito que o ponto faz com a última mudança. O Vim guarda os registradores no `register.c`.

## Janelas e buffers

Uma janela sobre um texto é a tela inteira deste curso. Várias janelas são várias vistas (`top`, `left`, um cursor cada) sobre textos compartilhados, e o laço pintando cada uma. O cuidado novo é que uma edição numa janela muda as linhas embaixo do cursor da outra, e cada vista precisa ser corrigida.

## Quebra de linha e cores

Duas coisas mudariam o `layoutScreen` mais do que todas as outras. A **quebra visual** dobra uma linha comprida em várias linhas da tela, e uma linha do texto deixa de ser uma linha da tela. O `top` passa a precisar de mais um número, o pedaço da linha em que a janela começa. No Vim o `j` continua indo à próxima linha do texto, e quem desce uma linha da tela é o `gj`.

O **realce de sintaxe** devolveria trechos com cor em cada linha da tela, como a seleção do modo Visual. O difícil é saber a cor de uma linha sem ler o arquivo desde o começo, porque um comentário aberto mil linhas acima muda tudo o que vem depois. O Vim recua algumas linhas e procura um ponto seguro (`:help :syn-sync`). O Tree-sitter, que o Neovim, o Helix e o Zed usam, guarda uma árvore do arquivo e refaz só a parte que a edição tocou.

## Gravar sem perder nada

O Editor de bolso abre uma cópia de um arquivo do disco (**Abrir arquivo de texto…**, no menu): até 512 KB, só em UTF-8, com cada `\r\n` trocado por `\n`. O `:w` dele guarda o texto dentro do app. Falta a outra metade, gravar no arquivo original, com a codificação e os finais de linha que ele tinha. No Vim isso é o `fileio.c` e o `bufwrite.c`, e é o ponto em que um editor pode perder o trabalho de alguém.

O jeito direto abre o arquivo para escrita, o que o corta para zero, e escreve o texto novo. Entre um passo e outro o velho já não existe e o novo ainda não chegou. Se a luz cai ali, ou se o disco enche, sobra um arquivo vazio ou um pedaço:

```figure safe-save
Dois jeitos de gravar, e o que sobra no disco se a luz cai. Arraste a queda pela linha do tempo.
```

Depois do `write` também não dá para ter certeza: ele volta com o texto ainda na memória do sistema, que o leva ao disco quando achar melhor.

O jeito seguro usa três chamadas. O `write` põe o texto num arquivo ao lado, na mesma pasta. O `fsync` só volta depois de mandar o conteúdo para o disco. O `rename` dá a ele o nome do original, e essa troca é uma coisa só: quem abre o arquivo encontra o velho inteiro ou o novo inteiro. A ordem importa. Sem o `fsync`, o sistema pode gravar o nome antes do conteúdo, e o nome apontaria para um arquivo que não chegou. No macOS, o próprio manual avisa que o disco ainda pode segurar os dados depois do `fsync`, e que a garantia completa é o `F_FULLFSYNC`.

O Kilo escreve por cima, mas ajusta o tamanho do arquivo e manda tudo num `write` só, o que encurta o instante ruim sem acabar com ele. O Vim guarda uma cópia do original antes de escrever (`writebackup`) e a apaga quando dá certo. Ele também anota as mudanças ainda não gravadas num arquivo de recuperação, o `.swp`, que o `vim -r` lê depois de uma queda. É a mesma ideia do diário do curso de banco de dados: escrever num segundo lugar antes de mexer no primeiro.

## Unicode e arquivos grandes

O curso conta um caractere por unidade de uma string do JavaScript, e o primeiro capítulo mostra onde isso quebra. Um editor de verdade anda por **grupos de grafemas**, que o `Intl.Segmenter` acha, e mede quantas colunas cada um ocupa. O Vim vai até a metade, no `mbyte.c`: leva junto os acentos combinados, mas o emoji de uma família de três pessoas são cinco paradas para o cursor dele, e um `x` apaga uma pessoa e deixa o ligador invisível que a prendia às outras.

Para centenas de megabytes, a lista de pedaços e o índice das linhas virariam a árvore do capítulo Quando a lista fica longa, que responde "onde está esta posição?" e "onde começa esta linha?" sem andar por tudo. O desfazer guardaria listas de pedaços em vez de textos inteiros, com a condição do capítulo anterior: um pedaço guardado não pode mais ser alterado no lugar.

## Para onde ir daqui

Cada item acima é um projeto que as peças do curso aguentam, e os casos do Vim o tornam testável: rode os comandos novos no `vim -es` sobre textos de exemplo, grave os resultados, e compare. Foi assim que cada peça deste curso foi conferida.

Antes disso, faltam as duas peças que fecham o editor. Depois delas, o melhor passo é usar o que você construiu: exporte do Editor de bolso como uma página só, abra no Safari, e escreva alguma coisa nele.
