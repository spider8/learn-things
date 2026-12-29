# Por que modos
summary: Do ed ao vi numa linha de 300 baud, o que o modo Normal compra, a máquina de estados por trás dos modos, e as regras de onde o cursor fica.

## Editar por comandos

Antes das telas, os editores eram comandos. O `ed`, escrito por Ken Thompson para o primeiro Unix por volta de 1970, não mostra nada se não pedirem: `3p` imprime a linha 3, `s/velho/novo/` a muda, e `a` começa a acrescentar linhas até uma linha só com um ponto. O teclado ou dá comandos ou digita texto, nunca as duas coisas ao mesmo tempo. Isso já são dois modos.

Em 1976 George Coulouris, professor em Londres, fez do `ed` o `em`, um editor para terminais de vídeo. Em Berkeley, os alunos de pós-graduação Bill Joy e Chuck Haley partiram do `em` para fazer o `en`, que virou o `ex`. Joy deu depois ao `ex` um modo visual que mostrava uma tela cheia do arquivo e deixava andar por ela. Esse modo visual é o `vi`, e até hoje `:` no Vim abre uma linha de comando do `ex`.

## 300 baud

Joy escreveu boa parte do `vi` de casa, num terminal Lear Siegler ADM-3A ligado por um modem de 300 baud, que aqui são 300 bits por segundo. Cada caractere custa 10 bits, porque vai com um bit de começo e um de fim, e sobram 30 caracteres por segundo. Uma tela cheia, de 24 linhas de 80 colunas, tem 1.920 caracteres: **64 segundos** para pintar. Uma linha de 80 leva 2,7.

```figure repaint-budget
O tempo para pintar a tela do `vi` pelo modem. Troque a velocidade.
```

Essa conta explica muito do que o `vi` é. Um bom comando dizia muito com poucas teclas e fazia o editor mandar pouco de volta: `dw` são duas teclas para uma palavra inteira, e só o resto daquela linha precisa ser escrito de novo. Repintar só o que mudou, que no capítulo anterior era uma economia, aqui era a diferença entre usar o editor e esperar por ele.

O ADM-3A também explica as teclas. Ele não tinha setas separadas: as setas vinham impressas em `H`, `J`, `K` e `L`. E a tecla Escape ficava onde o Tab fica nos teclados de hoje, embaixo do dedo mínimo esquerdo, o que fazia sair do modo Inserção ficar perto.

## O que o modo Normal compra

Num editor sem modos cada letra digita a si mesma, e os comandos precisam de teclas modificadoras: Ctrl, Alt, Command. No modo Normal as letras estão livres para serem comandos, e há muitas letras. É isso que torna possível a gramática da parte 3: `d` é um operador e `w` um movimento, e `d2w`, `c$`, `yiw` são frases feitas deles.

Também torna os comandos combináveis e repetíveis. Uma mudança é uma unidade, então o `.` pode repeti-la e o `u` pode desfazê-la inteira, o que a parte 4 constrói.

## Um modo é um estado

Um **modo** é a parte do estado que decide o que uma tecla quer dizer. No modo Normal, `d` começa a apagar; no modo Inserção, `d` é a letra d; e depois de um primeiro `d`, o segundo quer dizer a linha toda. A tecla é a mesma, e o que mudou foi o estado em que ela caiu.

O editor deste curso tem três modos: Normal, Inserção e a linha de comando que o `:` abre. Dentro do Normal há um quarto estado, que não aparece no nome do modo: depois de um operador, o editor espera o movimento. O Vim o chama de Operator-pending, e na conta dele são sete modos básicos e mais sete derivados deles.

```figure mode-machine
Os estados do editor e as teclas que levam de um a outro. Aperte a mesma tecla em estados diferentes.
```

Repare nos caminhos do Esperando. O mesmo `w` leva de volta ao Normal depois de um `d`, e à Inserção depois de um `c`: quem decide é o operador que estava guardado. É por isso que as teclas pendentes fazem parte do estado, e não são só um detalhe de quem lê o teclado.

E repare que o `<Esc>` leva ao Normal a partir de qualquer estado. Um editor com modos precisa de uma tecla assim, que funciona sem você saber onde está.

## O argumento contra

Larry Tesler, que trabalhou no editor Gypsy no Xerox PARC e depois no Lisa e no Macintosh, passou boa parte da carreira contra os modos; a placa do carro dele dizia NO MODES. O argumento dele é real: o significado das teclas depende de um estado que você precisa ter na cabeça, e digitar no modo errado estraga coisas. Todo usuário de Vim já digitou uma frase no modo Normal e a viu rodar como comandos.

A resposta do Vim é mostrar o modo e deixar a volta barata. `<Esc>` no modo Normal não faz nada de mal, então apertá-lo na dúvida vira hábito, e `u` desfaz o que tiver acontecido. O Editor de bolso mostra o modo na linha de status e muda a forma do cursor, o que o Vim também sabe fazer nos terminais que permitem, quando configurado.

## Onde o cursor fica

O Normal e a Inserção discordam sobre o que é o cursor:

```figure cursor-modes
A mesma coluna nos dois modos, na palavra `dois`. Leve-a até o fim e veja onde os dois se separam.
```

Disso vêm as regras das peças desta parte. No modo Normal o cursor pode estar no último caractere mas não depois dele, então em `dois` a maior coluna é 3, e numa linha vazia a única coluna é 0. No modo Inserção a coluna 4 vale, o fim da linha. Entrar no modo Inserção com `a` põe a barra à direita do bloco; sair com `<Esc>` põe o bloco à esquerda da barra.

São seis as teclas que entram na Inserção, e cada uma escolhe um lugar para começar:

```figure insert-entries
Onde a digitação começa com cada uma das seis teclas, e onde o `<Esc>` deixa o cursor.
```

O `<Esc>` sempre recua uma coluna, a não ser que já esteja na 0. Por isso `i<Esc>` anda para a esquerda cada vez que você o repete, e `a<Esc>` fica no lugar.

## A coluna que o cursor deseja

O cursor está na coluna 4 de uma linha e desce para uma linha vazia. Ali só existe a coluna 0, e é nela que ele para. Se o editor guardasse só essa posição, o próximo `j` continuaria na coluna 0, e passar por uma linha vazia faria perder o lugar.

Por isso o editor guarda duas colunas: a do cursor e a **coluna desejada**, que o código chama de `want`. O `j` e o `k` vão à coluna desejada, ou à última da linha se ela for curta, e não mexem no `want`. Toda tecla que anda de lado faz o contrário: põe o cursor onde quer e copia a coluna dele para o `want`. O Vim mede essa coluna na tela, e este curso conta caracteres do texto. As duas contas só se separam quando uma das linhas tem uma tabulação ou um caractere largo, como um emoji: ali o `j` do Vim cai embaixo de onde o cursor estava, e o daqui, no caractere de mesmo número.

```figure wanted-column
Onde o cursor está e a coluna que ele deseja. Desça pela linha curta e pela vazia.
```

O `$` tem um caso à parte. Ele não deseja a coluna 5, e sim o fim, seja qual for: o `want` vira infinito, e daí `j` e `k` vão ao fim de cada linha. A seta para baixo de quase todo editor usa essa mesma ideia, e é por isso que o cursor volta à coluna de antes depois de uma linha curta.

## Experimente

No Editor de bolso, ponha o cursor no fim de uma linha e aperte `a`: a barra vai depois do último caractere. Digite uma palavra e aperte `<Esc>`: o bloco cai na última letra. Aperte `j` e `k` passando por uma linha curta, e veja a coluna voltar. Depois aperte `$` e faça o mesmo caminho.
