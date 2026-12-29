# Repetir
concept: o ponto: lembrar a última mudança com o que foi digitado, e repeti-la com uma contagem nova
role: o multiplicador

O `.` repete a última mudança. Mude uma palavra com `cwazul<Esc>`, vá para outra palavra, aperte `.`, e ela vira `azul` também. Isso funciona porque uma mudança no Vim é uma frase completa: o comando e, quando ele entrou no modo Inserção, toda tecla digitada até o `<Esc>`. Para repetir, o editor manda as mesmas teclas para si mesmo.

Duas peças. `isChange(command)` diz que comandos o `.` lembra: todo operador menos o `y` (copiar não muda nada), e as ações que mudam o texto ou começam a digitação: `i a I A o O` e `p P`. Movimentos, `u`, `<C-r>`, o próprio `.` e o `:` não são mudanças. O editor guarda a última mudança como `{ command, typed }`, com `typed` guardando as teclas do modo Inserção, `<Esc>` inclusive.

`dotKeys(change, count)` a transforma de volta em teclas. O comando volta na notação em que foi digitado: a contagem como dígitos, depois a ação, ou o operador seguido do movimento dele e do caractere depois de `f t F T`. Um movimento de linha `_` foi digitado como o operador duas vezes, então `dd` volta como `d d`. As teclas digitadas vão no fim, num array novo: a mudança guardada fica como estava, para o ponto poder ser apertado de novo. Uma contagem digitada antes do ponto **troca** a contagem da mudança, e não a multiplica: depois de `2dw`, `3.` apaga três palavras, e não seis, e `1.` apaga uma.

O que vem pronto para esta peça:

```ts
type Command = {
  count: number | null;
  op: string | null;
  motion: string | null;
  arg: string | null;
  action: string | null;
};
```

- É o `Command` da peça 11: `count` é `null` sem contagem, `motion` é `_` para `dd`, `cc` e `yy`, e `action` é o comando sem movimento.

## Hints
- Em `isChange`, confira `command.op` primeiro: se houver um, a resposta é se ele não é `'y'`. Senão, olhe `command.action`.
- A contagem a usar é `count ?? change.command.count`; `String(n).split('')` dá os dígitos dela.
- Um movimento como `iw` ou `gE` são duas teclas: divida em caracteres.
- Não mude `change.typed`: devolva um array novo, com `concat`.

## Reading: A tecla mais útil
O ponto é o que faz valer a pena montar os comandos do Vim com cuidado. Uma mudança escrita como frase, `ciw` em vez de `bcw` ou `xxxxi`, se repete certo em qualquer ponto da palavra seguinte em que o cursor estiver. O livro de Drew Neil sobre o Vim chama isso de fórmula do ponto: uma tecla para andar, uma tecla para repetir.

O Vim guarda as teclas da última mudança num buffer chamado buffer de refazer, preenchido enquanto o comando é digitado e repetido pelo `.` como se fosse digitado de novo. É a mesma coisa que esta peça faz, e é por isso que o ponto não sabe nada do que o comando queria dizer: só conhece as teclas.

A regra da contagem vem do Vi. Uma contagem nova troca a antiga para o `.` com contagem querer dizer "faça isto de novo, tantas vezes", que é a pergunta que as pessoas fazem.

## Rules
- Operadores menos o `y`, `i a I A o O` e `p P` são mudanças; movimentos, `u`, `<C-r>`, `.` e `:` não.
- As teclas de uma mudança são a contagem, o comando, e depois o que foi digitado no modo Inserção.
- `_` volta como o operador digitado duas vezes.
- Uma contagem antes do `.` troca a contagem da mudança.
