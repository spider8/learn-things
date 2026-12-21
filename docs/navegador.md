# Um navegador do zero

Proposta de 19 de dezembro de 2026, aprovada no mesmo dia com as seis recomendações do estudo de
viabilidade (`docs/navegador-do-zero.md`). Pelo que foi aprovado, o trabalho só começa depois que
o branch `editor-vim` entrar na `main`.

**Estado em 20 de dezembro de 2026:** as fases 1 e 3 a 7 estão na `main`; a 2, o protótipo, foi
pulada a pedido ("faça tudo"). As quatro partes têm os doze checkpoints, as oito leituras e o
Navegador de bolso com tokens, DOM, estilo, caixas e linhas. A sobreposição das diferenças da fase 5,
que tinha ficado de fora, entrou no mesmo dia: cada diferença do juiz vem com o lugar dela, e a
página a contorna nos dois lados (veja "O Navegador de bolso").

Este é o nono curso. Nele, o aluno constrói em TypeScript o motor de renderização de um navegador,
peça por peça, do texto de uma página até os pixels. São eles: tokenizador e árvore do HTML, parser
do CSS, seletores, cascata, layout de blocos e de linhas, lista de pintura, clique e navegação. O
curso segue o modelo do Banco de dados e do Editor: cada peça tem enunciado, código inicial e
testes, e uma peça pronta substitui a de referência num laboratório onde o navegador inteiro roda.

A marca do curso é ter **o WebKit como juiz.** O navegador do aluno e o WebKit abrem a mesma página,
e as caixas, as quebras de linha e o elemento sob o cursor dos dois são comparados. O protótipo do
estudo bateu com o WebKit em 300 páginas aleatórias, com 32.132 palavras e 3.105 caixas.

## Por que só o motor de renderização

A rede já tem seu curso: o de TCP, que vai do byte a um servidor HTTP. Escrever um motor de JavaScript seria
outro curso inteiro. O que nenhum curso do app ensina é como o CSS vira caixas e o texto vira
linhas, e é esse o assunto. A leitura final aponta o que falta para um navegador de verdade e em
que curso cada parte já aparece.

| Aqui se constrói | Outro curso já explica |
|---|---|
| tokenizador do HTML como máquina de estados | Parsers (lexer, estados) |
| parser do CSS com recuperação de erro | Parsers (descida recursiva) |
| buscar a página | TCP e HTTP |
| teclado, eventos e uma página num `WKWebView` | Editor |

## O que o código tem hoje

Conferido no branch `editor-vim`, 8 commits à frente da `main` (`bd08d40`):

- **A mecânica de peças é comum.** `PieceCore` e `PieceUI` somam 2.902 linhas e servem TCP, Banco
  de dados e Editor. Cada checkpoint tem `checkpoint.json`, `starter.ts` e `tests.ts`. A referência
  é cortada pelos marcadores `Checkpoint N` de um `pieces.ts`. O `PieceRunner` remove os tipos com o
  sucrase e roda o código no JavaScriptCore, com prazo de 1 s por teste.
- **O `PieceRunner` não oferece funções do app às peças.** O contexto recebe só o sucrase, as
  referências e o harness. A medida de texto (ver "Fontes de bolso") não depende disso, e só o
  plano B exigiria um gancho.
- **O Editor é o molde mais próximo.** `EditorSources` carrega `kernel.ts`, `pieces.ts`,
  `testkit.ts`, `reference.ts` e a página do laboratório (`web/editor.html`, `editor.css`,
  `page.ts`). O `PocketView` mostra essa página num `WKWebView`, que conversa com o app por
  `webkit.messageHandlers` e `evaluateJavaScript`. Os casos conferidos com o Vim ficam gravados em
  `vimcases.ts`, gerados por `tools/editor/conform.mjs`.
- **As ferramentas de autoria rodam no Node** (`tools/database/{check,wrong,conform}.mjs`, e no
  Editor também `challenge`, `suite` e `vim`). O Node não alcança o WebKit. Por isso o
  `conform` deste curso é um script Swift.
- **Registros.** `CourseID` tem oito casos e `legacySupportFolder` aceita `nil`. O atalho sai de
  `Character("\(index + 1)")` em `LearnThingsApp.swift:100`: o nono curso fica com ⌃⌘9, e o décimo
  derrubaria o app. `LibraryView.cardColumns` chega a 4 colunas, e nove cartões deixam um sozinho
  na última linha.
- **A prova do estudo** está fora do repositório, em `~/Learn/navegador-prova`. São 188 linhas de
  motor e um harness Swift que compara o motor com o WebKit.

## O curso

São quatro partes, 12 peças e 8 leituras. Cada peça usa só as anteriores. As que o aluno ainda não
fez são as de referência, então o navegador funciona desde o primeiro minuto e dá para começar por
qualquer peça. Toda peça abre com uma leitura do porquê e do como, com algo para mexer no
laboratório antes do código.

### Parte 1: Do texto à árvore

Leituras: *Da URL ao pixel* (as etapas e o que cada uma entrega à seguinte) e *Por que o HTML nunca
dá erro* (o tokenizador e a árvore da especificação, o fim do XHTML e o que o navegador faz com
`<p><div>`).

| # | Peça | O que o aluno escreve | Juiz |
|---|---|---|---|
| 1 | `tokenizer` | estados de dados, tag, atributos (com aspas duplas, simples e sem aspas), fim de tag, comentário e doctype; texto bruto em `<style>`; referências `&amp;` `&lt;` `&gt;` `&quot;` `&nbsp;` `&#NN;` `&#xNN;` | testes de tokenizador do html5lib filtrados pelo subconjunto |
| 2 | `tree` | pilha de elementos abertos; `html`, `head` e `body` implícitos; `<p>` que fecha sozinho antes de um bloco; `<li>` que fecha o anterior; elementos vazios; fim de tag sem par ignorado | testes de árvore do html5lib filtrados, mais o DOM do WebKit serializado para cada página do site de bolso |

### Parte 2: Do CSS ao estilo

Leituras: *A cascata* (origem, especificidade, ordem e herança, com o caminho de uma propriedade
até o valor final) e *Valor especificado, computado e usado* (`em`, `%`, as cores e o 1/64 px).

| # | Peça | O que o aluno escreve | Juiz |
|---|---|---|---|
| 3 | `cssParser` | tokens (identificador, hash, string, número, dimensão, porcentagem, delimitadores), regras e declarações, comentários, recuperação de erro (declaração inválida descartada, regra com seletor inválido descartada) | `cssRules` e `cssText` do WebKit |
| 4 | `selectors` | tipo, classe, id, universal, descendente, filho (`>`), lista com vírgula; especificidade | `querySelectorAll` do WebKit |
| 5 | `cascade` | origens (agente do usuário, autor e `style=""`), `!important`, especificidade e ordem; herança; `em` e `%` em px múltiplos de 1/64; cores nomeadas, `#rgb` e `#rrggbb`; atalhos `margin`, `padding`, `border` e `font` | `getComputedStyle` do WebKit |

### Parte 3: Caixas e linhas

Leituras: *Tudo é uma caixa* (modelo de caixa, fluxo normal, por que as margens colapsam) e *Como o
texto vira linhas* (medir, quebrar e por que o WebKit mede a palavra junto com o espaço que vem
depois).

| # | Peça | O que o aluno escreve | Juiz |
|---|---|---|---|
| 6 | `boxes` | árvore de layout: `display: none` sai, blocos e linhas, caixas anônimas quando bloco e texto se misturam, espaço em branco que some | caixas do WebKit, por meio das peças seguintes |
| 7 | `blocks` | largura automática e fixa, `margin: auto` que centraliza, altura, colapso de margens entre irmãos e com o pai | `getBoundingClientRect` |
| 8 | `lines` | medir palavras com o espaço seguinte, quebra gulosa, quebra depois do hífen, `<br>`, largura arredondada a 1/64 antes de decidir se cabe | retângulos de `Range` |
| 9 | `inline` | caixas em linha com sua fonte e cor, `line-height` (inclusive `normal`, com a regra da Helvetica e da Times), linha de base com tamanhos diferentes na mesma linha, `text-align` | `getBoundingClientRect` e retângulos de `Range` |

### Parte 4: Pixels e cliques

Leituras: *Uma lista do que pintar* (por que o layout não desenha, e a ordem de pintura) e *O que
falta para um navegador de verdade* (flex, grid, `float`, posição, imagens, JavaScript, rede, abas,
composição em camadas, cada um com o curso ou a fonte onde aparece).

| # | Peça | O que o aluno escreve | Juiz |
|---|---|---|---|
| 10 | `paint` | lista de pintura: retângulo de fundo, quatro lados da borda, trecho de texto com posição da linha de base, fonte e cor, na ordem fundo, borda, filhos | retângulos e cores conferidos com as caixas, linhas e `getComputedStyle` do WebKit |
| 11 | `hitTest` | do ponto ao elemento mais fundo, na ordem inversa da pintura; o link mais próximo acima dele | `elementFromPoint` do WebKit |
| 12 | `navigation` | a URL em partes e a resolução de uma URL relativa (`../`, `?`, `#`); histórico com voltar e avançar, em que uma navegação nova apaga o futuro; `#id` que rola até o elemento | casos de URL do WPT filtrados pelo subconjunto e testes de comportamento |

### O subconjunto

O laboratório mostra este limite. Uma página fora dele mostra o que não é suportado, em vez de uma
diferença que o aluno não teria como resolver.

- **HTML:** sem formulários, tabelas, imagens, `<script>` e `<iframe>`.
- **CSS:** `display` (`block`, `inline` e `none`), `margin`, `padding`, `border` (largura, estilo
  `solid` e cor), `width`, `height`, `color`, `background-color`, `font-family`, `font-size`,
  `font-weight`, `font-style`, `line-height` e `text-align`.
- **Fora:** `float`, `position`, flex, grid, `overflow`, transformações e seletores de
  pseudoclasse.
- **Fontes:** Helvetica, Georgia, Times, Verdana e Menlo, e os nomes genéricos `serif` e
  `sans-serif`. `monospace` fica de fora porque, no WebKit, ele também muda o tamanho padrão para
  13 px. Isso vira nota na leitura, não regra para o aluno implementar.

## As fontes de bolso

O layout precisa medir texto. No app, o CoreText mede exatamente como o WebKit, como o estudo
mostrou. Nos testes do Node e na página do laboratório, porém, não há CoreText. A decisão é que
**a medida seja JavaScript puro, a partir de uma tabela tirada do CoreText**, e não uma função do
app.

A tabela traz, para cada uma das cinco fontes e seus quatro estilos, o avanço de cada caractere do
Latin-1 e das pontuações comuns, os pares de kerning e as ligaduras. Ela é gerada por
`tools/browser/fonts.swift`. A mesma função `measure(texto, fonte)` roda nos testes, no Node e na
página, e o aluno ganha uma leitura curta sobre avanço, kerning e ligadura.

A fase 1 confere a tabela contra o CoreText num corpus grande, em todos os tamanhos inteiros de 9 a
48 px. Duas perguntas precisam de resposta. A largura cresce na proporção exata do tamanho? Algum
kerning depende de contexto e escapa de uma tabela de pares? **Plano B,** se alguma resposta
falhar: a medida vira função do app, por um gancho novo no `PieceRunner` (que hoje não existe), e as
ferramentas `check` e `wrong` deste curso passam do Node para scripts Swift que rodam o mesmo
`JSContext`.

## O Navegador de bolso

O laboratório tem uma barra de endereço e a mesma página aberta duas vezes, lado a lado:

- **À esquerda, o navegador do aluno.** O motor roda dentro de uma página num `WKWebView`, como no
  Editor, e um pintor fixo, que não é peça, desenha a lista de pintura num `<canvas>`. Os dois lados
  saem do mesmo WebKit e da mesma suavização das letras, por isso uma diferença de pixel aponta
  para o layout e não para o desenho.
- **À direita, o WebKit.** A diferença entre os dois aparece sobreposta, com as caixas que não
  batem contornadas. O juiz (`webkitDifferences`) devolve, além do texto, o caminho do elemento,
  os retângulos de cada lado ou o ponto do clique e o valor de cada lado. A página desenha cada
  região uma vez, em laranja sobre o papel; um clique numa diferença, na página ou na lista do
  painel, escolhe o elemento, mostra os dois valores e desenha tracejado o lugar que o outro lado
  deu à mesma coisa. Um botão no fim da barra de endereço desliga os contornos, e o laboratório
  lembra a escolha. `-test mistake` abre a página de tortura com uma cascata que não lê
  `text-align`, para ver e fotografar a sobreposição sem clicar.
- **Embaixo, ou no painel da direita, a etapa escolhida.** O painel mostra os tokens, o DOM, as
  regras que casaram com o elemento clicado (em ordem, com a especificidade e o vencedor de cada
  propriedade), a árvore de caixas e as linhas.
- **Um seletor troca "referência" por "minhas peças"**, peça por peça, como no Banco de dados.
- **Clicar num link do lado esquerdo** passa por `hitTest` e `navigation`. Voltar e avançar usam o
  histórico do aluno.

### O site de bolso

As páginas vêm com o curso: um pequeno site com uns oito artigos curtos sobre a história do
navegador (o WorldWideWeb, o Mosaic, o KHTML que virou WebKit, o tokenizador da especificação),
em inglês e em português. Todos os links funcionam e tudo cabe no subconjunto. Uma página de
"tortura" põe lado a lado os casos difíceis: margens que colapsam através do pai, hífens, kerning
antes do espaço e Helvetica com `line-height: normal`. O laboratório não abre URLs da internet.

## Como é construído

- **Curso e nomes.** `BrowserCore` e `BrowserUI`, curso `browser` no fim do `CourseID` (⌃⌘9),
  título "Browser" e "Navegador", selo `WEB`, subtítulo "from markup to pixels" e "da marcação ao
  pixel".
- **`Resources/browser`.**
  - `js/kernel.ts`: o que liga as peças e não é de nenhuma (carregar página, rolar, o pintor).
  - `js/fonts.ts`: as fontes de bolso.
  - `js/pieces.ts`, `reference.ts` e `testkit.ts`.
  - `js/webkitcases.ts`: os casos gravados do WebKit.
  - `js/html5lib.ts` e `urlcases.ts`: os casos filtrados, com a licença e a origem no topo.
  - `web/`: a página do laboratório.
  - `site/{en,pt}/`: o site de bolso.
  - `{en,pt}/checkpoints` e `readings`.
- **Ferramentas.**
  - `tools/browser/check.mjs` e `wrong.mjs`, como as do Banco.
  - `tools/browser/conform.swift`: abre cada caso e cada página do site num `WKWebView` fora da
    tela, compara com a referência e, com `--write`, grava `webkitcases.ts`.
  - `tools/browser/fonts.swift`: gera e confere as fontes de bolso.
  - `tools/browser/suites.mjs`: filtra o html5lib e o WPT.
- **Os testes do repositório não abrem o WebKit**, porque usam os casos gravados, como o Editor usa
  os do Vim. O `conform.swift` roda no fim de cada fase e depois de cada atualização do macOS. Se
  o WebKit mudar, ele mostra a diferença antes que um aluno a veja.
- **`BrowserCoreTests` confere:**
  - o que o Banco já cobra: soluções, códigos iniciais, respostas erradas e paridade de idiomas;
  - a referência contra todos os casos gravados;
  - cada página do site de bolso dentro do subconjunto;
  - as fontes de bolso contra o CoreText, numa amostra.
- **Revisão espaçada.** Os checkpoints não voltam (`.never`), como no TCP e no Banco.
- **Funções do app.** Busca, marcadores, anotações, histórico, Explicar e os dois idiomas entram
  pelo contrato do `CourseHost`.
- **Nove cartões.** `LibraryView.cardColumns` passa a escolher 3 colunas quando 4 deixariam um
  cartão sozinho.

## Fases

Começam depois que o `editor-vim` entrar na `main`. Cada fase fecha com a suíte verde, conferência
na VM, commit e push.

1. **Motor e provas.** Primeiro, o motor de referência das quatro partes e as fontes de bolso,
   conferidas contra o CoreText. Depois, as três perguntas que o estudo deixou abertas: tamanhos
   diferentes na mesma linha (linha de base), caixas anônimas e a lista de pintura contra os pixels
   do WebKit. Em seguida, `conform.swift` e os casos filtrados do html5lib e do WPT; peço licença
   antes de baixar os dois repositórios. Por fim, o curso registrado no app com `tokenizer` e
   *Da URL ao pixel*, que servem de molde de tom.
2. **Protótipo do Navegador de bolso** no Claude Design. É a única pausa: você vê antes da tela ser
   construída.
3. **Parte 1**, `tree` e *Por que o HTML nunca dá erro*. O laboratório entra com barra de endereço,
   site de bolso, os dois lados e o painel de tokens e de DOM.
4. **Parte 2** e o painel de regras.
5. **Parte 3**, a sobreposição das diferenças e o painel de caixas e linhas.
6. **Parte 4**, links, histórico e a página de tortura.
7. **Fechamento:** READMEs, capturas, `PLANO.md`, gotchas (`docs/gotchas/browser.md`) e os textos
   que contam cursos.

Se a fase 1 mostrar que a linha de base não bate ao centésimo, a peça `inline` fica com um só
tamanho de fonte por linha, e a leitura explica por quê. O Banco de dados fez o mesmo com as páginas
de overflow.

## Revisão de conteúdo (20 de dezembro)

Uma revisão do curso inteiro, com cada afirmação conferida no WebKit deste Mac, no código do WebKit
ou na especificação, e cada regra testada por uma resposta errada, mudou isto:

- **Quatro defeitos da referência contra o WebKit**, que as páginas aleatórias nunca mostraram: a
  quebra de página juntada como espaço na peça `boxes`; o kerning tirado junto com o espaço
  pendurado em `lines` e `inline` (das 40 páginas cheias de kerning batiam 15, agora batem 40); a
  sequência de hifens que não quebrava depois de cada um; e a margem `auto` com sobra negativa num
  bloco que não cabe. O `x` do `LineBox` passou a seguir o `text-align`.
- **As respostas erradas foram de 93 para 229**, cada uma com a linha de teste que a pega. Os testes
  novos foram conferidos no WebKit um por um. Saíram da referência os ramos que nenhuma entrada
  alcança (`IMPLIED_END`, um desvio da cascata, o fim do `resolvePath`).
- **Os doze enunciados** ganharam o bloco "O que vem pronto para esta peça", as regras que os testes
  novos cobram, uma frase de explicação onde a peça usa float de 32 bits, 1/64 de pixel,
  hexadecimal ou bytes de UTF-8, e um plano de ataque nas quatro peças maiores (`tokenizer`, `tree`,
  `cascade` e `navigation`). A primeira dica de cada peça aponta o caminho sem entregar o código.
- **Fatos corrigidos:** o `HTMLTreeBuilder` (um método por tipo de token), o exemplo
  `<b><p>x</b>y`, o compartilhamento de estilo, o `LineBreaker`, o japonês com dicionário, a pasta
  da cascata no WebCore, a regra das margens `auto`. Saíram a tela amarela do Firefox, o que o
  Chrome e o Firefox fazem com listas de pintura e as frases de "todo navegador" e "todo motor".
- **A peça `lines` quebra depois de cada hífen seguido de letra ou de outro hífen.** O WebKit tem
  mais oportunidades (o hífen antes de um dígito, outras pontuações), a leitura diz isso, e os
  testes não chegam perto.

O que ficou como estava, de propósito: o `tokenizer` continua uma peça só, a maior do curso, agora
com plano de ataque; um esquema que não é `http` nem `https` dá `null` mesmo com base; e a lista de
pintura segue sem juiz direto do WebKit nos testes.

## Fora do escopo

Ficam de fora:

- **Rede:** buscar pela internet, TLS, cookies e cache.
- **JavaScript e DOM vivo.** Scripts na página, com o aluno escrevendo as ligações do DOM num
  segundo `JSContext`, podem virar uma quinta parte se você pedir.
- **Layout além do fluxo normal:** `float`, `position`, flex, grid, tabelas e `overflow`.
- **Conteúdo:** imagens, formulários, fontes baixadas, `@media` e seletores de pseudoclasse.
- **Desenho e renderização:** composição em camadas, animação e rolagem suave.
- **Texto:** escrita da direita para a esquerda, hifenização automática e quebra de linha fora do
  Latin-1.
- **Navegador:** abas e acessibilidade da página desenhada.

## Decisões

Aprovadas em 19 de dezembro de 2026:

1. **Escopo:** só o motor de renderização, sem rede e sem motor de JavaScript.
2. **Juiz:** casos do WebKit gravados nos testes e o WebKit ao vivo no laboratório.
3. **Páginas:** um site de bolso que vem com o curso, sem internet.
4. **Linguagem e mecânica:** TypeScript na família de peças.
5. **Quando:** depois que o `editor-vim` entrar na `main`.
6. **Tamanho:** as quatro partes.

Tomadas ao escrever este spec, a conferir na fase 1 ou no protótipo:

- A medida de texto é JavaScript puro, a partir de uma tabela do CoreText. Se a tabela falhar, há
  um plano B.
- O lado do aluno é desenhado num `<canvas>`, no mesmo WebKit do outro lado.
- `monospace` fica fora do subconjunto.
- Com nove cursos, a grade de Todos os cursos usa 3 colunas.
