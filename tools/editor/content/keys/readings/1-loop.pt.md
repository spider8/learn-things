# O laço do editor
summary: Tecla, estado, tela: o laço que todo editor roda, como o Kilo faz num terminal, e como este curso faz numa página.

## Três passos, para sempre

Tire tudo de qualquer editor e sobra o mesmo laço:

```figure editor-loop
O laço, um passo de cada vez. As teclas são `l`, que anda com o cursor, e `x`, que apaga um caractere.
```

O Kilo, o editor de umas mil linhas de C que inspirou este curso, tem exatamente isso no `main`: um `while (1)` que chama `editorRefreshScreen()` e depois `editorProcessKeypress()`, e é dentro da segunda chamada que ele espera a tecla. O laço principal do Vim é bem mais longo, mas faz a mesma coisa na mesma ordem.

O laço põe tudo o que importa num lugar só: o **estado**. Com o estado certo, pintar é uma função pura dele, e uma tecla é uma função de um estado para o seguinte. É essa divisão que permite a este curso testar um editor sem tela.

## O que o estado guarda

Para o editor que você está construindo, o estado é:

```figure editor-state
O estado do editor a cada tecla de `f:wcwazul<Esc>u<C-r>`. Aceso, o que a tecla mudou.
```

Avance tecla a tecla e repare em duas coisas. Quase toda tecla muda uma ou duas partes do estado, e as outras ficam como estavam. E nem tudo volta com o `u`: o texto e o cursor voltam, mas o registrador continua com o que foi apagado e o ponto continua sabendo repetir a mudança.

Toda peça deste curso lê uma parte disso e muda outra. `cursorMotion` lê o texto e o cursor e devolve um cursor novo. `insertKey` muda o texto. A parte 3 acrescenta as teclas pendentes, a última busca e o registrador, e a parte 4 o histórico e a última mudança.

Um aviso sobre os números. O código, os testes e as figuras contam linhas e colunas a partir de 0, como os arrays; o painel do Editor de bolso conta a partir de 1, como o Vim mostra na linha de baixo. O cursor em `{ row: 0, col: 3 }` aparece lá como linha 1, coluna 4.

## Num terminal

Um terminal normalmente entrega linhas inteiras a um programa: você digita, aperta Return, e o programa lê a linha. Um editor precisa de cada tecla no momento em que ela é apertada, então o Kilo começa pondo o terminal em **modo bruto**, desligando o acúmulo de linhas e o eco com `tcsetattr`. Daí cada `read()` devolve um byte. As setas chegam como vários bytes, `\x1b[A` para cima, que o Kilo precisa juntar de volta.

Isso cria uma dúvida que só o tempo resolve. A tecla `<Esc>` manda um byte, `1b`, e a seta para cima manda três que começam por esse mesmo `1b`. Ao receber o primeiro, o editor não sabe qual das duas foi apertada. O Kilo espera até 100 ms pelo resto: se nada chega, era um `<Esc>`. O Vim faz o mesmo, com o tempo na opção `ttimeoutlen`. É daí que vem a demora que se sente às vezes ao sair do modo Inserção num terminal.

A tecla Control também não chega como tecla. O terminal manda um byte só, o código da letra com os dois bits de cima apagados. O código do `[` é `1011011` em 7 bits; sem os dois de cima sobra `0011011`, que é 27, o mesmo byte do `<Esc>`. Por isso `<C-[>` sai do modo Inserção em qualquer terminal: para o programa, as duas teclas são uma só.

```figure control-bits
O que a tecla Control faz com o código de uma letra. Escolha `[` e veja o `<Esc>` aparecer.
```

Para pintar, o Kilo escreve sequências de escape no terminal: `\x1b[H` leva o cursor ao canto de cima à esquerda, depois vem cada linha de texto seguida de `\x1b[0K`, que apaga o resto da linha antiga, e por fim uma sequência que põe o cursor do terminal onde o cursor do editor está. Ele não limpa a tela inteira antes, porque isso a faria piscar a cada tecla.

## Numa página

Este app é um programa de Mac, mas o Editor de bolso dentro dele é uma página da web, mostrada pelo WebKit, o motor do Safari. Por isso o que segue vale para ele e para um editor aberto no navegador.

O navegador já fez o trabalho do modo bruto. Um evento `keydown` chega para cada tecla, com o nome dela em `event.key`, e as setas se chamam `ArrowUp`, e não uma sequência de bytes. A página chama `preventDefault()` para o navegador não rolar nem voltar, e entrega a tecla ao editor.

Pintar é trocar o conteúdo de um `<pre>` pelas linhas que a peça da tela calculou, e pôr um bloco sobre a coluna do cursor. A página mede uma letra, para saber quantas linhas e colunas cabem na janela, e daí só pinta o que a peça devolveu: nunca rola por conta própria. O próximo capítulo é sobre esse cálculo.

Os dois laços, passo a passo:

```figure kilo-loop
Os mesmos quatro passos, em C no terminal e em TypeScript na página.
```

## Por que a página não pode ser um textarea

Um `<textarea>` ou um elemento com `contenteditable` já edita texto sozinho: insere, apaga, move um cursor e cuida do desfazer. Usar um deles esconderia exatamente as partes do editor que este curso pede para você escrever, e brigaria com o modo Normal, em que `x` não pode digitar um x. Os editores que rodam no navegador, como o CodeMirror e o Monaco, também não entregam a edição ao navegador: guardam o texto num modelo próprio, decidem o que cada tecla faz e desenham a partir do modelo, usando um campo escondido ou editável só para receber a digitação. O Editor de bolso faz o mesmo, em escala menor, e recebe as teclas direto do `keydown`. O campo escondido dele é só de leitura: guarda uma cópia do texto e do cursor, que é o que o VoiceOver lê.

## Experimente

No Editor de bolso, o painel da direita mostra o estado depois de cada tecla. Digite `d` e veja as teclas pendentes; digite `2` e depois `w`, e veja as pendentes sumirem quando o comando roda. As últimas teclas aparecem embaixo, da mais nova para a mais antiga.
