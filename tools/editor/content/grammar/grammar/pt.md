# Leitor de comandos
concept: a gramática de um comando do modo Normal: contagem, operador, contagem, movimento ou objeto de texto
role: o leitor

Um comando do modo Normal é uma frase com uma gramática fixa:

```figure command-grammar
Uma palavra tracejada pode faltar. A segunda contagem só vem depois de um operador.
```

`dw` é um operador e um movimento. `2d3w` tem duas contagens, e elas se **multiplicam**: apaga seis palavras. `dd` repete o operador, o que quer dizer a linha inteira, o movimento que o Vim chama de `_`. `diw` é um operador e um objeto de texto, `i` ou `a` seguido do que o objeto é. `p`, `u`, `i` e as outras ações não levam movimento nenhum. Algumas teclas são atalhos para uma frase inteira: `x` é `dl`, `X` é `dh`, `D` é `d$`, `C` é `c$`, `s` é `cl`, `S` é `cc`, e `Y` é `yy`.

Estas são todas as palavras que o leitor precisa conhecer:

```figure command-words
Todas as teclas que o leitor conhece, por papel. Um atalho vale o comando ao lado dele.
```

O editor junta teclas até elas formarem um comando. Depois de cada tecla ele chama `parseCommand(keys)` com todas as teclas até ali, e você responde uma de quatro coisas: `pending` (falta tecla, como depois de `d` ou `d2` ou `f`), `done` com o comando lido, `cancel` se veio um `<Esc>`, ou `invalid` se as teclas nunca vão formar um comando, como `Q`. Depois de um operador só vêm uma contagem, ele mesmo outra vez, um movimento ou um objeto: `dp`, `dx` e `dc` são `invalid`, embora `p`, `x` e `c` sozinhos sejam comandos. No `invalid` o editor apita e recomeça.

Escreva `parseCommand`. Um comando volta como `{ count, op, motion, arg, action }`: `count` é `null` quando nenhuma contagem foi digitada, `arg` é o caractere depois de `f t F T`, e o movimento de um objeto de texto são as duas teclas dele, `iw` ou `a"`. Os objetos de parênteses têm vários nomes (`i(`, `i)` e `ib` são o mesmo objeto), e o leitor sempre devolve o parêntese de abrir: `i(`, `i[`, `i{`, `i<`.

Uma pegadinha: `0` é um dígito e um movimento. Um `0` começando uma contagem não teria sentido, então um `0` que não continua uma contagem é o movimento `0`, enquanto o `0` de `10j` faz parte da contagem.

O que vem pronto para esta peça:

```ts
type Command = {
  count: number | null;
  op: string | null;
  motion: string | null;
  arg: string | null;
  action: string | null;
};
type Parsed =
  | { status: 'pending' }
  | { status: 'cancel' }
  | { status: 'invalid' }
  | { status: 'done';
      command: Command };
```

- `count` é `null` quando não houve contagem. `op` é `d`, `c` ou `y`. `motion` é o movimento ou o objeto: `w`, `gg`, `_`, `iw`, `a(`. `arg` é o caractere depois de `f t F T`. `action` é um comando que não leva movimento: `i`, `p`, `u`, `.`.

## Hints
- Leia com um índice `i` sobre `keys`. Uma pequena `readCount()` lê dígitos num número e devolve `null` se não havia nenhum, recusando um `0` no começo.
- Depois da primeira contagem: os atalhos e as ações terminam o comando na hora. Um operador lê uma segunda contagem e depois o movimento dele.
- Sempre que você precisar de mais uma tecla e `i === keys.length`, a resposta é `pending`.
- A contagem total é `null` se nenhuma das duas foi digitada, e senão `(primeira ?? 1) * (segunda ?? 1)`.
- Os movimentos de duas teclas começam com `g` (`gg`, `ge`, `gE`) ou com `f t F T` seguido de qualquer caractere. Confira o `<Esc>` antes de tudo.

## Reading: Uma gramática, e não uma lista
A maioria dos editores tem uma lista de comandos: uma combinação de teclas, uma ação. O Vim tem uma gramática, e a diferença é a multiplicação. Com 3 operadores, duas dúzias de movimentos e 20 objetos de texto, uma lista precisaria de mais de cem entradas; a gramática precisa de menos de cinquenta palavras e uma regra, e todo movimento novo funciona com todo operador de uma vez.

O Vim lê os comandos no `normal.c`, uma tecla por vez, guardando a contagem e o operador pendente numa estrutura chamada `cmdarg_T`. O leitor daqui recebe a lista inteira de teclas a cada vez, o que é mais simples de testar: as mesmas teclas dão sempre a mesma resposta.

O Editor de bolso mostra as teclas pendentes na linha de status e no painel, e dá para ver uma frase sendo lida: digite `2`, `d`, `3`, e o editor ainda espera; o `w` termina.

## Rules
- Um comando é `[contagem] [operador [contagem]] movimento`, ou `[contagem] ação`.
- Duas contagens se multiplicam; nenhuma contagem é `null`.
- Um operador digitado duas vezes quer dizer a linha dele: o movimento `_`.
- Depois de um operador, outro operador, uma ação ou um atalho é `invalid`: `dc`, `dp`, `dx`.
- `i` e `a` depois de um operador leem um objeto; os objetos de parênteses têm o nome do parêntese de abrir.
- `0` é movimento, a não ser que continue uma contagem; `<Esc>` cancela.
