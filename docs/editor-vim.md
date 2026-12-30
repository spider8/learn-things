# Um editor no estilo do Vim, do zero

Proposta de 19 de dezembro de 2026. Aprovada no mesmo dia com as recomendações abaixo; o trabalho fica num branch local (`editor-vim`) até ele testar e pedir o envio. Parte do estudo de viabilidade de 17 de
dezembro (`docs/editor-do-zero.md`), que provou a gramática do Vim num protótipo descartável
conferido em 394 execuções contra o Vim 9.1 deste Mac.

Um curso novo, o oitavo, em que o aluno constrói um editor de texto modal peça por peça, em
TypeScript: da estrutura que guarda o texto na memória até `d2w`, `ci"` e `.`. É o irmão do Banco
de dados: cada peça tem enunciado, código inicial e testes, e a peça pronta troca a de referência
num laboratório onde o editor inteiro roda.

**O editor não é de terminal: é uma página.** A interface é HTML e CSS, a lógica é JavaScript, e
o laboratório mostra essa página dentro do app, num `WKWebView`. O aluno digita no editor que ele
mesmo escreveu. No fim, **Exportar página…** grava um `editor.html` só, com as peças dele dentro,
que abre no Safari sem o app.

O que o curso tem de próprio: **o juiz é o Vim de verdade.** Os casos de teste de movimentos,
operadores e objetos de texto são gerados rodando o `/usr/bin/vim` deste Mac na autoria, e a
referência só entra no curso se bater com ele em todos. O aluno não precisa do Vim instalado: os
resultados vão gravados no curso.

## Por que web e não terminal

O estudo de 17/12 seguia o Kilo, que é de terminal. Na web, o modo bruto do terminal e as
sequências de escape somem, e o tempo vai para o que interessa aqui: o buffer, os modos e a
gramática. O que o Kilo ensina sobre o laço do editor (ler uma tecla, mudar o estado, redesenhar)
continua igual, e uma leitura mostra a correspondência: `read()` vira `keydown`, `write("\x1b[H")`
vira trocar o conteúdo de um `<div>`.

Uma tela de editor em HTML tem duas armadilhas que o curso evita e explica:

- **Não usar `<textarea>` nem `contenteditable`.** Os dois já editam sozinhos, e esconderiam
  justamente a inserção, o Backspace e o cursor que o aluno vai escrever. O CodeMirror e o Monaco
  desenham o texto em elementos comuns e recebem as teclas por um campo escondido. Aqui o foco
  fica num elemento com `tabindex` e as teclas chegam pelo `keydown`.
- **Acentos por tecla morta e IME** chegam por eventos de composição, não por `keydown`. O curso
  aceita os acentos do teclado brasileiro (`´` + `a` → `á`) por uma camada pronta e diz na tela
  que composição de outras línguas fica de fora.

## O que o código tem hoje

Conferido na revisão `bd08d40`:

- **A mecânica de peças é comum.** `PieceCore` e `PieceUI` (perto de 2.700 linhas) servem TCP e
  Banco de dados: checkpoint com `checkpoint.json`, `starter.ts` e `tests.ts`; referência cortada
  por marcadores `Checkpoint N` num `pieces.ts`; o `PieceRunner` tira os tipos com o sucrase e roda
  no JavaScriptCore, com prazo. O Banco de dados mostra como um curso novo se apoia nisso
  (`DatabaseSources`, `DatabaseCourse.swift`, `PocketView`): é o molde.
- **Sete cursos** em `CourseID`; `legacySupportFolder` já aceita `nil`. O oitavo ganha ⌃⌘8.
- **Nenhuma tela usa WebKit.** O laboratório é o primeiro `WKWebView` do app.
- **Ferramentas de autoria:** `node` (v24) e `/usr/bin/vim` 9.1 neste Mac. O Banco de dados tem
  `tools/database/{check,wrong,conform}.mjs`; este curso ganha os mesmos três, com o `conform`
  comparando com o Vim.

## O curso

Quatro partes, 16 peças e 11 leituras. Cada peça usa só as anteriores, e as que o aluno ainda não
fez são as de referência: o editor funciona desde o primeiro minuto, e dá para começar por
qualquer peça.

Toda peça abre com a leitura do porquê e do como, com algo para mexer no laboratório, antes do
código. Nenhum exercício supõe uma habilidade que o curso não ensinou.

### Parte 1: O texto na memória

Leituras: *Um arquivo é uma sequência* (bytes, UTF-8, `\n` e o `\n` final; o que o JavaScript
chama de caractere) e *Três jeitos de guardar texto* (o artigo de Crowley, o Emacs com gap buffer,
o VS Code trocando vetor de linhas por piece table, com a medida de cada um).

Todas as estruturas obedecem ao mesmo contrato `TextBuffer`: `length`, `insert(at, text)`,
`delete(from, to)`, `slice(from, to)`, `lineCount`, `lineStart(row)`, `lineLength(row)`. Por isso o
laboratório troca a estrutura no meio da edição e mostra as entranhas de cada uma.

| # | Peça | O que o aluno escreve |
|---|---|---|
| 1 | `lines` | o vetor de linhas: abrir e salvar sem perder nenhum byte (arquivo vazio, sem `\n` final, linhas vazias), inserir e apagar atravessando linhas |
| 2 | `gap` | o gap buffer: inserir e apagar no buraco, mover o buraco, crescer quando enche |
| 3 | `pieces` | a piece table: o original intocado, o buffer de acréscimos, dividir e remover pedaços |
| 4 | `lineIndex` | o índice das linhas em cima da piece table: posição ↔ linha e coluna, atualizado a cada edição em vez de recontado |

Depois da peça 4, o editor usa a piece table com o índice. O laboratório mede as três estruturas
inserindo no começo de um arquivo de 100 mil linhas.

### Parte 2: Da tecla à tela

Leituras: *O laço do editor* (tecla → estado → desenho; o paralelo com o Kilo) e *Por que modos*
(o vi num terminal de 300 baud, e o que um modo Normal compra).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 5 | `keys` | o `KeyboardEvent` vira um nome de tecla (`x`, `<Esc>`, `<CR>`, `<C-r>`), e a notação dos testes (`d2w<Esc>`) vira a lista de teclas |
| 6 | `cursor` | `h j k l 0 ^ $ gg G`, a coluna desejada que sobrevive a linhas curtas, e onde o cursor pode ficar em cada modo |
| 7 | `insert` | `i a I A o O`, digitar, `<CR>` divide a linha, `<BS>` junta duas, `<Esc>` volta um passo |
| 8 | `view` | a janela sobre o texto: rolar para o cursor caber, cortar as linhas visíveis, `~` depois do fim, a linha de status. Devolve linhas de trechos (`{ text, kind }`); a página só pinta |

### Parte 3: A gramática do Vim

Leituras: *Verbo e objeto* (`d` + `w`, por que N operadores e M movimentos dão N × M comandos) e
*Onde um comando termina* (exclusivo, inclusivo e por linha; as exceções que o Vim documenta, como
`cw` e o `dw` no fim da linha).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 9 | `words` | `w b e ge W B E`: as três classes de caractere, atravessando linhas e linhas vazias; o `cw` que vira `ce` |
| 10 | `find` | `f t F T ; ,` e `%`, o par do parêntese |
| 11 | `grammar` | o leitor de comandos: contagem, operador, contagem, movimento ou objeto; contagens que se multiplicam (`2d3w` = `d6w`); `0` como movimento; operador repetido (`dd`); `<Esc>` cancela |
| 12 | `ranges` | do movimento ao trecho: exclusivo, inclusivo, por linha; a regra que encolhe um trecho exclusivo que termina na coluna 0; a regra do Vi que torna por linha um `d` de várias linhas |
| 13 | `operators` | `d c y`, `p P`, `x X D C Y`, o registrador sem nome, cópia por caractere ou por linha |
| 14 | `textobjects` | `iw aw iW aW`, `i" a" i' a'`, `i( a( i[ a[ i{ a{ i< a<` (e `ib`, `iB`), `ip ap`: o espaço que `a` leva junto, aninhamento, e o que acontece quando o cursor não está dentro |

A peça 14 é o fecho da parte: um objeto de texto escrito uma vez funciona com os três operadores,
como os movimentos da peça 9.

### Parte 4: Desfazer e repetir

Leituras: *Uma mudança é a unidade* (por que um `u` desfaz um `cwazul<Esc>` inteiro) e *O que
falta para um Vim* (modo Visual, busca, macros, várias janelas, Unicode completo: o que cada um
acrescentaria, e onde está no código do Vim).

| # | Peça | O que o aluno escreve |
|---|---|---|
| 15 | `undo` | `u` e `<C-r>`: agrupar as edições de um comando numa mudança, as duas pilhas, e por que uma mudança nova apaga o que dava para refazer. Cada mudança guarda o texto inteiro de antes e de depois; onde o cursor volta (a regra do `u_undoredo` do Vim) fica com a camada de referência |
| 16 | `repeat` | `.`: lembrar a última mudança com o texto digitado, e trocar a contagem (`3.`) |

**Desafio final**, no laboratório: abrir `cor = verde`, fazer `2wcwazul<Esc>`, desfazer, refazer,
`yyp`, `ci"` numa string, `.` noutra, e gravar. Cada passo tem uma pergunta de previsão.

**Simplificações, ditas na tela onde aparecem:** uma janela, um arquivo; sem quebra de linha
visual (rola de lado); só ASCII e acentos do português pré-compostos, um caractere por unidade
UTF-16 (a leitura da parte 4 mostra o que emoji e acentos decompostos quebrariam); tabulação
desenhada como `→` e espaços até a próxima coluna múltipla de 4; sem modo Visual, busca, marcas,
macros, `:s`; só o registrador sem nome. De comandos de linha, só `:w`, `:q`, `:wq` e
`:q!`, por uma camada de referência que não é peça.

## O Editor de bolso

O laboratório. À esquerda, a página do editor, com o texto, o cursor (bloco no Normal, barra no
Inserção) e a linha de status. Abaixo dela, a fita das teclas: cada tecla digitada e o que o editor
sabia depois dela (modo, comando pendente, contagem). No painel da direita, nativo:

- o **trecho** do último comando, destacado no texto, com o tipo (exclusivo, inclusivo, por linha);
- o **registrador**, com o tipo da cópia;
- as **entranhas do buffer**: o vetor de linhas, o gap buffer com o buraco, ou a tabela de pedaços
  com as cores do original e dos acréscimos, conforme a estrutura escolhida;
- a pilha do **desfazer**.

Um seletor troca "referência" por "minhas peças", como no Banco de bolso. Voltar e avançar na fita
mostra o estado em cada tecla; nada é animado à mão, tudo é o registro do motor.

- **Conferir com o Vim** aparece nos testes, não no laboratório: num teste que falha, a tela mostra
  a sequência de teclas até a primeira divergência entre a peça do aluno e o resultado gravado do
  Vim, com o texto, o cursor e o registrador dos dois.
- **Abrir arquivo** usa uma cópia de trabalho na pasta do curso; `:w` grava a cópia, nunca o
  original. Começa com uns poucos textos de exemplo.
- **Exportar página…** grava `editor.html` com a página, o CSS e as peças (as do aluno onde
  existem, as de referência no resto).

## Como é construído

- `EditorCore` e `EditorUI`, curso `editor` no fim do `CourseID` (⌃⌘8), título "Editor" e "Editor
  de texto", selo `vi`.
- O motor fica em `Resources/editor/js`: as 16 peças de referência, a camada de comandos de linha,
  o laço (`step(state, key) → state`) e o registro de cada passo. A página fica em
  `Resources/editor/web` (`editor.html`, `editor.css`, `paint.js`): ela só pinta o que a peça
  `view` devolve.
- **Os testes rodam no JavaScriptCore**, como os do Banco de dados: as peças são funções puras,
  sem DOM. Só o laboratório usa o `WKWebView`. O Swift entrega o JavaScript já sem tipos à página
  por `evaluateJavaScript`, e a página devolve o estado por `WKScriptMessageHandler` para o painel
  nativo.
- No `WKWebView`, ⌘ e as teclas do menu do app passam para o app; o resto fica com o editor. O
  `keydown` chega mesmo com o foco no campo, sem textarea.
- `tools/editor/conform.mjs` roda cada caso no Vim (`vim -Nu NONE -i NONE -n -es`, com `normal!`) e
  na referência, e grava `Resources/editor/data/vim-cases.json`: texto inicial, cursor, teclas,
  texto final, cursor final, registrador e tipo. Os testes do repositório cobram que a referência
  bate com todos os casos; os testes das peças 9 a 16 usam esses casos.
- Os checkpoints não voltam na revisão espaçada (`.never`), como no TCP e no Banco de dados. As
  previsões das leituras voltam.
- Busca, marcadores, anotações, histórico, Explicar e os dois idiomas entram pelo contrato do
  `CourseHost`, como no Banco de dados.

## Fases

Cada uma fecha com a suíte verde, conferência na VM, commit e push.

1. **Motor e peça 1.** As 16 peças de referência e o laço, conferidos contra o Vim em pelo menos
   mil casos (todos os movimentos, operadores e objetos de texto em todas as posições de uns dez
   textos curtos, mais casos dirigidos). O curso registrado no app, com `lines`, as duas leituras
   da parte 1 e o Editor de bolso mínimo (página, fita, seletor). É o molde de tom dos outros.
2. **Parte 1** (`gap`, `pieces`, `lineIndex`) e as entranhas do buffer no painel.
3. **Parte 2** (`keys`, `cursor`, `insert`, `view`).
4. **Parte 3** (`words`, `find`, `grammar`, `ranges`, `operators`, `textobjects`), o trecho
   destacado e a divergência com o Vim na tela de testes.
5. **Parte 4** (`undo`, `repeat`), o desafio final e Exportar página.
6. **Fechamento.** READMEs, capturas, `PLANO.md`, gotchas e os textos que dizem "sete cursos".

## Fora do escopo

Modo Visual, busca com `/` e `n`, marcas, macros, `:s` e o resto dos comandos de linha, várias
janelas e buffers, quebra visual de linha, realce de sintaxe, Unicode completo (grafemas, largura
dupla, acentos decompostos), IME, arquivos grandes de verdade abertos do disco, configuração
(`.vimrc`). Podem virar uma continuação. Terminal de verdade (modo bruto, sequências de escape)
também fica fora: é o caminho do Kilo, que a leitura do laço indica para quem quiser.

## Fontes

Para o enunciado e as leituras, sem copiar texto:

- [Build Your Own Text Editor](https://viewsourcecode.org/snaptoken/kilo/), o Kilo em C, e o
  [hecto](https://flenker.bearblog.dev/hecto/), o mesmo caminho em Rust: o laço do editor.
- Charles Crowley, [Data Structures for Text Sequences](https://cs.unm.edu/~crowley/papers/sds.pdf)
  (1998): vetor, gap, linhas e piece table medidos lado a lado.
- [Text Buffer Reimplementation](https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation),
  da equipe do VS Code, e [The Piece Table](https://darrenburns.net/posts/piece-table/), de
  Darren Burns.
- [Rope Science](https://xi-editor.github.io/docs.html), de Raph Levien, e o
  [rope do Zed](https://zed.dev/blog/zed-decoded-rope-sumtree): a terceira resposta, citada e não
  construída.
- Craig Finseth, [The Craft of Text Editing](https://www.finseth.com/craft): modelos de edição e
  redesenho, de 1991 e ainda certo.
- O manual do Vim: [motion.txt](https://vimhelp.org/motion.txt.html) (movimentos, exclusivo e
  inclusivo, objetos de texto), [change.txt](https://vimhelp.org/change.txt.html) e
  [undo.txt](https://vimhelp.org/undo.txt.html); no código,
  [`normal.c`](https://github.com/vim/vim/blob/master/src/normal.c) e
  [`textobject.c`](https://github.com/vim/vim/blob/master/src/textobject.c).
- Como outros emuladores dividem o trabalho: o [CONTRIBUTING do VSCodeVim](https://github.com/VSCodeVim/Vim/blob/master/.github/CONTRIBUTING.md)
  (estado, ações, movimentos e operadores separados) e o
  [vim do CodeMirror](https://github.com/replit/codemirror-vim) (`defineMotion`,
  `defineOperator`).
- A gramática contada para quem usa: [Mastering Vim Grammar](https://dev.to/iggredible/mastering-vim-grammar-1dfi)
  e [Intro to Vim's Grammar](https://takac.github.io/2013/01/30/vim-grammar).
- A tela de um editor no navegador: [Browser input reading](https://marijnhaverbeke.nl/blog/browser-input-reading.html),
  de Marijn Haverbeke, e o [guia do EditContext](https://developer.mozilla.org/en-US/docs/Web/API/EditContext_API/Guide)
  na MDN.

## Decisões em aberto

Cada uma com a minha recomendação.

1. **Onde o editor roda.** Recomendo o laboratório no app, num `WKWebView`, com Exportar página.
   A alternativa, um projeto web numa pasta aberta no Safari, perde o painel, a fita e os testes
   ao lado.
2. **Estruturas do buffer.** Recomendo as três (linhas, gap, piece table), com o índice de linhas:
   é a parte que você pediu, e comparar ensina mais que uma só. Cortar para só a piece table tira
   duas peças.
3. **Tamanho.** Recomendo as quatro partes (16 peças). O corte natural, se for grande demais, é
   deixar a parte 4 (`undo`, `repeat`) para depois; desfazer então fica com a referência.
4. **Protótipo do Editor de bolso.** Recomendo não pausar: desenho a tela no app e confiro na VM,
   como você pediu no Banco de dados.
5. **Nome.** "Editor" e "Editor de texto", selo `vi`. Alternativa: "Vim do zero".

## Conferência com o Vim (19 de dezembro)

`tools/editor/conform.mjs` roda cada comando em cada posição de 16 textos no Vim 9.1 deste Mac
(`vim -Nu NONE -es`, um `:normal!` por comando, com o desfazer quebrado entre eles) e no motor de
referência, nos três buffers. São 61 mil casos, todos iguais: texto, cursor, registrador e modo.
`--write` grava uma amostra de 1.935 em `Resources/editor/js/vimcases.ts`, que os testes das peças
usam. O que a conferência ensinou e o spec não previa:

- um `d` ou `x` que não apaga nada (numa linha vazia) ainda deixa um passo no desfazer;
- `dd` e `cc` levam o cursor ao primeiro não branco antes de apagar, e é dali que o `u` volta;
- um `.` sem mudança antes repete, no Vim, a mudança de outra sessão: esses casos ficam de fora.

## Estado em 19 de dezembro, à noite

As quatro partes estão escritas: 16 checkpoints e 11 leituras, nos dois idiomas, com 66 respostas
erradas. O que mudou em relação ao spec:

- A tabulação é desenhada como espaços até a próxima coluna múltipla de 4, sem `→`.
- Os casos do Vim moram em `Resources/editor/js/vimcases.ts`, não em `data/vim-cases.json`.
- O conteúdo é escrito em `tools/editor/content` e gerado por `split.mjs` (ver
  `docs/gotchas/editor.md`).
- O painel do Editor de bolso mostra modo, comando pendente, cursor, registrador, o último trecho
  de um operador, as entranhas do buffer, desfazer e refazer, o que o ponto repete e a fita das
  últimas teclas. Clicar numa tecla da fita mostra no editor a tela logo depois dela (a página
  guarda o texto das últimas 40); qualquer tecla volta para agora. O trecho acende no texto só
  depois de um `y`, que não muda o texto; depois de `d` e `c` ele fica descrito no painel.
- O menu "…" tem Desafio final, Abrir arquivo de texto… (uma cópia de até 512 KB em UTF-8, que o
  `:w` grava no curso), Exportar página… e Voltar ao texto de exemplo.
- O desafio final está em `Resources/editor/lab/challenge.json`: dez passos, sem o `:w` do
  spec, para não gravar por cima do texto do aluno. Cada resposta refaz o desafio do começo com
  as teclas até ali, e o que o aluno digitou no meio não muda a pergunta seguinte.
  `tools/editor/challenge.mjs` confere as respostas no Vim; um teste, na referência.
  `-scenario challenge -step N` abre no passo N.

## Revisão de conteúdo (20 de dezembro)

Uma revisão do curso inteiro, com cada afirmação conferida no Vim e cada regra testada por uma
resposta errada, mudou isto:

- O movimento `_` de `dd`, `cc` e `yy` saiu da peça 6 e vem pronto no `kernel.ts` (`lineMotion`).
- `backWord` e `backEndWord` têm três parâmetros: o `stop` e o `eol` do Vim não eram usados.
- Dez enunciados ganharam o bloco "O que vem pronto para esta peça", com os tipos e métodos do
  editor que a peça usa.
- As regras de trecho da peça 12 e a leitura "Onde um movimento termina" foram reescritas: a regra
  da coluna 0 é a do `:help exclusive`, a que vira por linha é a do `:help d`, e o `dw` na última
  palavra é da peça 9.
- Onze respostas erradas novas (77 no total), cada uma com o teste direto que a pega, e `d3w` na
  conferência: 61.535 casos iguais, 1.943 na amostra dos testes.
- Fatos corrigidos nas leituras: como o Kilo pinta, como o Vim rola, o que o CodeMirror e o Monaco
  fazem com as teclas, o custo de achar um pedaço na piece table, as aspas fora de um par.


## Depois

Os números acima são os de cada data. Os de hoje estão na página do curso
(`docs/courses/editor/README.pt-BR.md`), e o que a revisão de dezembro mudou, em
`docs/revisao-2026-12.md`.
