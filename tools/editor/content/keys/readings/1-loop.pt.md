# O laço do editor
summary: Tecla, estado, tela: o laço que todo editor roda, como o Kilo faz num terminal, e como este curso faz numa página.

## Três passos, para sempre

Tire tudo de qualquer editor e sobra o mesmo laço:

```
para sempre:
  pintar a tela a partir do estado
  esperar uma tecla
  mudar o estado com a tecla
```

O Kilo, o editor de umas mil linhas de C que inspirou este curso, tem exatamente isso no `main`: um `while (1)` que chama `editorRefreshScreen()` e depois `editorProcessKeypress()`. O laço principal do Vim é bem mais longo, mas faz a mesma coisa na mesma ordem.

O laço põe tudo o que importa num lugar só: o **estado**. Com o estado certo, pintar é uma função pura dele, e uma tecla é uma função de um estado para o seguinte. É essa divisão que permite a este curso testar um editor sem tela.

## O que o estado guarda

Para o editor que você está construindo, o estado é:

```
texto         o buffer da parte 1, com o índice das linhas
cursor        linha e coluna
want          a coluna desejada, para j e k
modo          normal ou inserção
pendente      as teclas de um comando ainda não terminado, como d2
registrador   o que o último d, c ou y levou
última busca  o último f, t, F ou T, para o ; e a ,
últ. mudança  o comando e o que ele digitou, para o .
histórico     as mudanças para desfazer e refazer
```

Toda peça deste curso lê uma parte disso e muda outra. `cursorMotion` lê o texto e o cursor e devolve um cursor novo. `insertKey` muda o texto. A parte 3 acrescenta as teclas pendentes, a última busca e o registrador, e a parte 4 o histórico e a última mudança.

## Num terminal

Um terminal normalmente entrega linhas inteiras a um programa: você digita, aperta Return, e o programa lê a linha. Um editor precisa de cada tecla no momento em que ela é apertada, então o Kilo começa pondo o terminal em **modo bruto**, desligando o acúmulo de linhas e o eco com `tcsetattr`. Daí cada `read()` devolve um byte. As setas chegam como vários bytes, `\x1b[A` para cima, que o Kilo precisa juntar de volta.

Para pintar, o Kilo escreve sequências de escape no terminal: `\x1b[H` leva o cursor ao canto de cima à esquerda, depois vem cada linha de texto seguida de `\x1b[0K`, que apaga o resto da linha antiga, e por fim uma sequência que põe o cursor do terminal onde o cursor do editor está. Ele não limpa a tela inteira antes, porque isso a faria piscar a cada tecla.

## Numa página

O navegador já fez o trabalho do modo bruto. Um evento `keydown` chega para cada tecla, com o nome dela em `event.key`, e as setas se chamam `ArrowUp`, e não uma sequência de bytes. A página chama `preventDefault()` para o navegador não rolar nem voltar, e entrega a tecla ao editor.

Pintar é trocar o texto de um `<pre>` pelas linhas que a peça da tela calculou, e pôr um bloco sobre a coluna do cursor. A página não faz mais nada: nenhuma medida, nenhuma rolagem por conta própria.

Os dois laços lado a lado:

```
Kilo                         este curso
read() em modo bruto         keydown, depois keyName
editorProcessKeypress()      Editor.key(nome)
editorRefreshScreen()        layoutScreen, depois a página pinta
write("\x1b[H...")           <pre>.textContent = linhas
```

## Por que a página não pode ser um textarea

Um `<textarea>` ou um elemento com `contenteditable` já edita texto sozinho: insere, apaga, move um cursor e cuida do desfazer. Usar um deles esconderia exatamente as partes do editor que este curso pede para você escrever, e brigaria com o modo Normal, em que `x` não pode digitar um x. Os editores que rodam no navegador, como o CodeMirror e o Monaco, também não entregam a edição ao navegador: guardam o texto num modelo próprio, decidem o que cada tecla faz e desenham a partir do modelo, usando um campo escondido ou editável só para receber a digitação. O Editor de bolso faz o mesmo, em escala menor, e recebe as teclas direto do `keydown`.

## Experimente

No Editor de bolso, o painel da direita mostra o estado depois de cada tecla. Digite `d` e veja as teclas pendentes; digite `2` e depois `w`, e veja as pendentes sumirem quando o comando roda. As últimas teclas aparecem embaixo, da mais nova para a mais antiga.
