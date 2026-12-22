# Por que modos
summary: Do ed ao vi numa linha de 300 baud, o que o modo Normal compra, o argumento contra os modos, e as regras de onde o cursor fica.

## Editar por comandos

Antes das telas, os editores eram comandos. O `ed`, escrito por Ken Thompson para o primeiro Unix por volta de 1970, não mostra nada se não pedirem: `3p` imprime a linha 3, `s/velho/novo/` a muda, e `a` começa a acrescentar linhas até uma linha só com um ponto. O teclado ou dá comandos ou digita texto, nunca as duas coisas ao mesmo tempo. Isso já são dois modos.

Em 1976 George Coulouris, professor em Londres, fez do `ed` o `em`, um editor para terminais de vídeo. Em Berkeley, os alunos de pós-graduação Bill Joy e Chuck Haley partiram do `em` para fazer o `en`, que virou o `ex`. Joy deu depois ao `ex` um modo visual que mostrava uma tela cheia do arquivo e deixava andar por ela. Esse modo visual é o `vi`, e até hoje `:` no Vim abre uma linha de comando do `ex`.

## 300 baud

Joy escreveu boa parte do `vi` por um modem que levava uns 30 caracteres por segundo, num terminal Lear Siegler ADM-3A. Redesenhar a tela levava segundos, então um bom comando era um que dizia muito com poucas teclas e fazia o editor mandar pouco de volta. `dw` são duas teclas para uma palavra inteira, e o terminal só precisa repintar uma linha.

O ADM-3A também explica as teclas. Ele não tinha setas separadas: as setas vinham impressas em `H`, `J`, `K` e `L`. E a tecla Escape ficava onde o Tab fica nos teclados de hoje, embaixo do dedo mínimo esquerdo, o que fazia sair do modo Inserção ficar perto.

## O que o modo Normal compra

Num editor sem modos cada letra digita a si mesma, e os comandos precisam de teclas modificadoras: Ctrl, Alt, Command. No modo Normal as letras estão livres para serem comandos, e há muitas letras. É isso que torna possível a gramática da parte 3: `d` é um operador e `w` um movimento, e `d2w`, `c$`, `yiw` são frases feitas deles.

Também torna os comandos combináveis e repetíveis. Uma mudança é uma unidade, então o `.` pode repeti-la e o `u` pode desfazê-la inteira, o que a parte 4 constrói.

## O argumento contra

Larry Tesler, que trabalhou no editor Gypsy no Xerox PARC e depois no Lisa e no Macintosh, passou boa parte da carreira contra os modos; a placa do carro dele dizia NO MODES. O argumento dele é real: um modo é estado invisível, e digitar no modo errado estraga coisas. Todo usuário de Vim já digitou uma frase no modo Normal e a viu rodar como comandos.

A resposta do Vim é mostrar o modo e deixar a volta barata. `<Esc>` no modo Normal não faz nada de mal, então apertá-lo na dúvida vira hábito, e `u` desfaz o que tiver acontecido. O Editor de bolso mostra o modo na linha de status e muda a forma do cursor, o que o Vim também sabe fazer nos terminais que permitem, quando configurado.

## Onde o cursor fica

Os dois modos discordam sobre o que é o cursor:

```
Normal    sobre um caractere    u m [d] o i s      a coluna 2 é o d
Inserção  entre caracteres      u m | d o i s      a coluna 2 é antes do d
```

Disso vêm as regras das peças desta parte. No modo Normal o cursor pode estar no último caractere mas não depois dele, então em `dois` a maior coluna é 3, e numa linha vazia a única coluna é 0. No modo Inserção a coluna 4 vale, o fim da linha. Entrar no modo Inserção com `a` põe a barra à direita do bloco; sair com `<Esc>` põe o bloco à esquerda da barra.

## Experimente

No Editor de bolso, ponha o cursor no fim de uma linha e aperte `a`: a barra vai depois do último caractere. Digite uma palavra e aperte `<Esc>`: o bloco cai na última letra. Aperte `j` e `k` passando por uma linha curta, e veja a coluna voltar.
