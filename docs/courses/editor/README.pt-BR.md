<h1 align="center">Editor do zero</h1>

<p align="center"><em>um editor como o Vim, a partir do buffer de texto</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um editor de texto modal como o Vim, construído peça por peça em TypeScript: três jeitos de guardar o texto na memória,<br>
as teclas, o cursor e a tela, depois a gramática por trás de <code>d2w</code> e <code>ci"</code>, o desfazer e o ponto.<br>
Cada peça é testada contra o que o Vim de verdade faz, e o editor pronto é uma página da web que dá para exportar.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
  <img src="https://img.shields.io/badge/WebKit-WKWebView-0A84FF?logo=safari&logoColor=white" alt="WebKit">
  <img src="https://img.shields.io/badge/conferido%20com-Vim%209.1-019733?logo=vim&logoColor=white" alt="Conferido com o Vim 9.1">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![O Editor de bolso rodando com as peças do aluno, com o modo, o registrador sem nome, a piece table, o desfazer e as últimas teclas no painel ao lado](../../screenshots/pt-BR/editor.png)

## O que tem dentro

- **16 checkpoints em quatro partes**, com 148 testes e 71 dicas. Cada checkpoint é uma peça do editor, 29 funções e classes ao todo, que você escreve em TypeScript dentro do app. As peças que você ainda não escreveu são as de referência: o editor funciona desde o primeiro minuto, e dá para começar por qualquer peça.
- **11 capítulos**, dois ou três no começo de cada parte, que explicam o porquê e o como antes do código; dez deles terminam com algo para experimentar no Editor de bolso.
- **48 figuras**, 45 nos capítulos e 3 nos checkpoints: digite num gap buffer, veja uma lista de pedaços virar árvore, dê a um comando a contagem, o verbo e o objeto, desfaça e perca um ramo.
- **Editor de bolso:** o editor inteiro rodando numa página da web dentro do app, com as peças de referência ou as suas, e o texto guardado num array de linhas, num gap buffer ou numa piece table. O painel ao lado mostra o que muda por dentro a cada tecla.
- **Conferido com o Vim:** o editor de referência bate com o Vim 9.1 em 70.426 casos: cada comando do curso em cada posição do cursor em 17 textos curtos, e 41 escolhidos à mão. Os testes levam 2.247 desses resultados gravados, e por isso você não precisa ter o Vim instalado.
- **Desafio final:** dez perguntas de previsão no Editor de bolso, do `2wcwazul<Esc>` ao ponto com contagem.
- **Exportar página…** grava o editor, com as peças que ele está usando, num arquivo HTML só, que abre em qualquer navegador.
- **Inglês e português do Brasil:** capítulos, enunciados, dicas, os comentários do código inicial e as mensagens dos testes.

Fica de fora de propósito, e o último capítulo trata disso: modo Visual, busca, macros, registradores além do sem nome, mais de uma janela, e Unicode além de um caractere por unidade UTF-16.

## As quatro partes

![Visão geral: as dezesseis peças em quatro camadas, marcadas como suas, começadas ou de referência, com a peça escolhida no painel ao lado](../../screenshots/pt-BR/courses/editor/overview.png)

A **Visão geral** abre com um cartão que leva ao primeiro capítulo por ler ou à próxima peça. Embaixo dele, desenha o editor como quatro camadas de peças e marca cada uma como sua (passa em todos os testes), começada, ou ainda a de referência. Um clique numa peça mostra o capítulo dela, os testes e um botão para abri-la.

**Parte 1 · O texto.** Capítulos: *Um arquivo é uma sequência*, *Três jeitos de guardar texto* e *Quando a lista fica longa* (uma árvore de pedaços, e a rope). As três estruturas seguem o mesmo contrato, e o editor roda em qualquer uma delas.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 1 | `openText`, `saveText`, `LineBuffer` | abrir e gravar sem perder nenhum byte (arquivo vazio, sem `\n` no fim), e o texto como um array de linhas |
| 2 | `GapBuffer` | um array só, com um buraco onde se digita: mover o buraco, e pelo menos dobrar quando ele enche |
| 3 | `PieceTable` | o texto original intocado, um texto de acréscimos que só cresce, e pedaços que apontam para os dois |
| 4 | `LineIndex` | onde cada linha começa, atualizado a cada edição em vez de contado de novo, e achado por busca binária |

**Parte 2 · Teclas e tela.** Capítulos: *O laço do editor* (tecla, estado, tela, e como o Kilo faz isso num terminal), *Do estado à tela* e *Por que modos*.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 5 | `keyName`, `parseKeys` | um `KeyboardEvent` vira o nome de uma tecla (`x`, `<Esc>`, `<C-r>`), e a notação dos testes (`d2w<Esc>`) vira uma lista de teclas |
| 6 | `cursorMotion` | `h j k l 0 ^ $ gg G`, a coluna desejada que sobrevive a linhas curtas, e onde o cursor pode ficar em cada modo |
| 7 | `startInsert`, `insertKey`, `leaveInsert` | `i a I A o O`, digitar, `<CR>` divide a linha, `<BS>` junta duas, `<Esc>` volta um passo |
| 8 | `screenColumn`, `layoutScreen` | a janela sobre o texto: rolar para o cursor caber, cortar as linhas visíveis, `~` depois do fim, tabulação até o próximo múltiplo de 4 |

**Parte 3 · A gramática.** Capítulos: *Verbo e objeto* (N operadores e M movimentos dão N × M comandos), *Andar pelo texto* e *Onde um comando termina*.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 9 | `charClass`, `forwardWord`, `backWord`, `endWord`, `backEndWord`, `wordMotion` | `w b e ge W B E gE`: três classes de caracteres, caminhadas que atravessam linhas, e o `cw` que funciona como `ce` |
| 10 | `findMotion` | `f t F T`, o `;` e a `,` que os repetem, e o `%` para o par do parêntese |
| 11 | `parseCommand` | contagem, operador, contagem, movimento ou objeto de texto; contagens que se multiplicam (`2d3w` é `d6w`); o `0` como movimento; `dd`; o `<Esc>` que cancela |
| 12 | `operatorRange` | do movimento ao trecho: exclusivo, inclusivo, por linha, e os dois ajustes que o Vim documenta |
| 13 | `applyOperator`, `put` | `d c y`, `p P`, o registrador sem nome, cópia por caractere ou por linha |
| 14 | `textObject` | `iw aw iW aW`, `i" a"`, `i( a( i{ i[ i<`, `ip ap`: cada tipo é a tradução de uma função do `textobject.c` do Vim |

**Parte 4 · Desfazer e repetir.** Capítulos: *Uma mudança é a unidade* (por que um `u` desfaz um `cwazul<Esc>` inteiro) e *O que falta para um Vim*.

| # | Peça | O que você escreve |
| --- | --- | --- |
| 15 | `History` | `u` e `<C-r>` sobre duas pilhas de mudanças, e por que uma mudança nova descarta o que dava para refazer |
| 16 | `isChange`, `dotKeys` | o ponto: a última mudança com o que foi digitado nela, repetida com uma contagem nova (`3.`) |

A linha de comando (`:w`, `:q`, `:wq`, `:x`, `:q!`) e o lugar onde o cursor para depois do `u` vêm com a camada de referência e não são peças.

## Checkpoints

Cada checkpoint tem o enunciado (em 10 deles, com a lista do que vem pronto para a peça), dicas que se abrem uma de cada vez, um editor de TypeScript com o seu arquivo e sugestões depois do ponto, e os testes. **Testar** (⌘↩) roda os testes. Cada teste é uma lista de passos, e quando um passo falha o painel mostra o valor esperado, o obtido e a linha do seu arquivo.

![O checkpoint Gap buffer com todos os testes passando e o buraco desenhado célula por célula](../../screenshots/pt-BR/courses/editor/gap.png)

Muitos passos trazem uma figura, a sua ao lado da referência: o gap buffer célula por célula, a piece table com os dois textos e os pedaços, ou a tela do editor com o cursor e o modo. **Ver no laboratório** abre o Editor de bolso com as suas peças.

![O checkpoint Operadores com o código inicial: o primeiro teste falha, e a sua tela ainda mostra "um dois" onde a referência já apagou a palavra](../../screenshots/pt-BR/courses/editor/operators.png)

Em 15 dos 16 checkpoints, um teste roda a sua peça no editor inteiro contra os resultados gravados do Vim: texto, cursor e registrador. Ele para no primeiro caso que difere e o mostra como um passo, com as teclas, o texto inicial e o cursor, para você digitar as mesmas teclas no Editor de bolso e ver onde dá errado.

## Editor de bolso

O editor que você está construindo, numa página do WebKit dentro do app. Clique nele e digite: modo Normal com cursor de bloco, modo Inserção com uma barra, a linha de status embaixo. A página não usa `<textarea>` nem `contenteditable`; ela recebe cada `keydown` e só pinta as linhas que a peça `layoutScreen` devolve.

- **Referência / Minhas peças** põe no lugar cada peça sua que passou em todos os testes, na última versão que passou: mexer numa peça nunca quebra o editor no meio do caminho, e o código novo entra quando passar de novo. Se um arquivo seu não carrega, um aviso acima do editor diz qual, e a página roda com a referência; se uma peça lança exceção numa tecla, o aviso mostra o erro, e um laço que passa de 3 segundos é interrompido, com o nome da peça.
- **Buffer** troca entre Linhas, Gap buffer e Piece table no meio da edição, sem perder o desfazer.
- O botão do teclado lista os comandos que o editor entende. Um comando do Vim que ele não tem, como a busca com `/`, é lido inteiro, não muda o texto e a linha de status diz que ele falta.
- O painel ao lado mostra o modo, o comando pendente, o cursor e a coluna desejada, o registrador sem nome, o trecho do último operador, o buffer por dentro (o buraco com as células livres, ou cada pedaço com a origem), quantas mudanças dá para desfazer e refazer, o que o ponto repete e as últimas 40 teclas. Um clique numa tecla mostra a tela logo depois dela.
- **Abrir arquivo de texto…** abre uma cópia de um arquivo UTF-8 de até 512 KB; o `:w` grava a cópia no curso, nunca o original.

### Desafio final

![O desafio final no passo 6 de 10, perguntando o que diz a linha 4 depois de jjci"nota<Esc>, com três respostas para escolher](../../screenshots/pt-BR/courses/editor/challenge.png)

**Desafio final**, no menu "…", abre um texto curto e faz dez perguntas seguidas: trocar uma palavra com `2wcwazul<Esc>`, contar os pedaços que isso deixa na piece table, desfazer, refazer, duplicar a linha com `yyp`, trocar uma string com `ci"`, repetir isso com `.` noutra linha, apagar a última palavra com `daw`, colá-la de volta com `p`, e desfazer e repetir com `3.`. Você responde antes de as teclas chegarem ao editor, e depois vê o editor fazer.

### Exportar página

**Exportar página…**, no mesmo menu, grava `editor.html`: um arquivo só, com a página, o CSS e o script, com as peças de referência (as suas no lugar delas quando Minhas peças está ligado), o texto que está aberto e o buffer escolhido. Não precisa de rede nem do app: abra no Safari ou em outro navegador, e ele edita do mesmo jeito. Fora do app não há painel, e o `:w` não tem onde gravar.

## Como é conferido

O `swift test` do learn-things confere, em inglês e em português, que:

- a solução de cada checkpoint passa em todos os testes, e o código inicial carrega e falha num valor esperado, não numa exceção nem por tempo;
- 201 respostas erradas plausíveis, pelo menos 3 por checkpoint, falham em algum teste;
- o editor de referência bate com os 2.247 casos gravados do Vim em cada uma das três estruturas;
- um laço infinito numa peça estoura o prazo só nos testes que a chamam, e um arquivo do aluno que lança exceção ou não termina ao carregar deixa a página na referência;
- toda figura que um teste tira tem uma forma que a tela sabe desenhar;
- as respostas do desafio final são o que o editor de referência faz;
- o que as figuras desenham é o que as peças de referência fazem;
- os dois idiomas têm os mesmos checkpoints, testes e seções de capítulo, sem português no texto em inglês nem inglês na prosa em português.

Os scripts de `tools/editor` rodam o mesmo motor no Node, fora do app:

```bash
node tools/editor/conform.mjs
```

roda cada caso no `/usr/bin/vim` e na referência e lista as diferenças (uns 10 segundos). Com `--write`, grava a amostra que os testes usam.

```bash
node tools/editor/check.mjs words -v
```

roda os testes de um checkpoint contra a solução e o código inicial. O `wrong.mjs` aplica as respostas erradas, o `challenge.mjs` confere o desafio final no Vim, e o `page.mjs` monta a página do Editor de bolso com as peças de referência num arquivo HTML.

## Como é construído

- [`Resources/editor/js`](../../../Resources/editor/js): `kernel.ts` (as posições, o documento, a linha de comando e o laço que leva cada tecla às peças), `pieces.ts` (as 16 peças de referência), `vimcases.ts` (os resultados gravados do Vim) e `testkit.ts`.
- [`Resources/editor/web`](../../../Resources/editor/web): a página, o CSS e o `page.ts`, que lê o teclado e pinta.
- [`tools/editor/content`](../../../tools/editor/content): onde os checkpoints e os capítulos são escritos, com os dois idiomas lado a lado; o `split.mjs` gera `Resources/editor/en` e `pt`.
- [`Sources/EditorCore`](../../../Sources/EditorCore) monta a página com as peças do aluno e carrega o desafio final; [`Sources/EditorUI`](../../../Sources/EditorUI) tem a Visão geral, o Editor de bolso e o painel dele. As telas dos checkpoints e o executor vêm do [`PieceCore`](../../../Sources/PieceCore) e do [`PieceUI`](../../../Sources/PieceUI), que o TCP, o Banco de dados, o Navegador e a Projeção 3D também usam.
