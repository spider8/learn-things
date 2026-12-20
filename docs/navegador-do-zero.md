# Um navegador do zero

Estudo de viabilidade para o Learn Things · 19 de dezembro de 2026

As seis recomendações foram aprovadas no mesmo dia. O spec está em `docs/navegador.md`.

**É viável, se o curso for o motor de renderização e não o navegador inteiro.** O aluno escreve,
em TypeScript, o caminho do texto de uma página até os pixels: o tokenizador e a árvore do HTML,
o parser do CSS, os seletores, a cascata, o layout de blocos e de linhas, e a lista de pintura. A
rede fica com o curso de TCP, e o JavaScript da página fica com o JavaScriptCore.

O curso teria o que o Banco de dados tem com o `sqlite3` e o Editor com o Vim: **um juiz de
verdade que já está no Mac.** O WebKit abre a mesma página num `WKWebView`, e as caixas e as quebras
de linha do navegador do aluno são comparadas com as dele. Conferi isso num protótipo antes de
escrever este texto, e a comparação é exata.

## O que conferi no WebKit de verdade

Montei um motor descartável de 188 linhas de JavaScript (`~/Learn/navegador-prova`). Ele faz HTML,
DOM, CSS com seletores descendentes, cascata com especificidade e herança, layout de blocos com
colapso de margens e layout de linhas com negrito e itálico. Rodei o motor num `JSContext`, como o
app roda as peças, e a mesma página num `WKWebView` fora da tela. A largura do texto vem do
CoreText por uma função `measure(texto, fonte)` que o Swift responde.

Comparei **300 páginas aleatórias**, com 32.132 palavras e 3.105 caixas em quatro fontes do sistema
(Helvetica, Georgia, Times e Verdana), de 11 a 24 px, com larguras, margens, bordas e preenchimentos
sorteados. **As 300 batem:** as caixas com diferença máxima de 0,02 px, todas as quebras de linha
iguais e a posição de cada palavra a menos de 1 px. O WebKit arredonda o retângulo de um trecho no
meio de um nó de texto para o pixel inteiro, por isso a tolerância de 1 px. O motor levou 2,4 s
para as 300 páginas, incluindo 940 mil medições de texto que passam do JavaScript para o Swift.

Nenhuma das quatro diferenças que apareceram no caminho era defeito do WebKit. Cada uma é uma
lição do curso:

| O protótipo errava | O que o WebKit faz | Onde entra no curso |
|---|---|---|
| Alturas 0,03 px maiores (`0.67em` do `h1`) | Guarda medidas em múltiplos de 1/64 px (`LayoutUnit`) | Peça `cascade` |
| Linhas 1,3 px mais curtas na Helvetica | Mede cada palavra junto com o espaço seguinte. Aplica o kerning entre a última letra e o espaço, mas não entre o espaço e a próxima palavra | Peça `lines` |
| `yo-yo` ia inteiro para a linha seguinte | Também quebra depois de um hífen seguido de letra ou de outro hífen | Peça `lines` |
| Uma palavra que sobrava por 0,003 px | Arredonda a largura da linha para 1/64 px antes de decidir se cabe | Peça `lines` |

Há uma quinta lição, que conferi à parte. Na Georgia, na Verdana, na Menlo, na Avenir Next e na
fonte do sistema, `line-height: normal` é a soma do ascendente, do descendente e do espaço entre
linhas do CoreText, cada um arredondado. Na Helvetica e na Times, o WebKit soma 15% da altura da
fonte ao ascendente, por compatibilidade antiga. Com essa regra, as 42 combinações testadas batem.

Para repetir a prova:

```bash
cd ~/Learn/navegador-prova && swiftc -O harness.swift -o harness && ./harness "$PWD" 300
```

### O que não foi testado

- Fontes de tamanhos diferentes na mesma linha. Isso envolve a linha de base e o `vertical-align`.
- Blocos e texto misturados no mesmo pai, que exigem caixas anônimas.
- A pintura. Comparar pixels com o WebKit esbarra na suavização das bordas do texto. A proposta é
  comparar a lista de pintura, ou seja, retângulos, bordas e trechos de texto com posição, e não a
  imagem.
- O tokenizador e a árvore do HTML com os casos do html5lib (licença MIT, atualizado em
  novembro de 2026). O algoritmo completo é enorme. O curso usaria um subconjunto filtrado.

## Por que não é o curso de Parsers nem o de TCP de novo

| Aqui se constrói | Outro curso já explica |
|---|---|
| Tokenizador do HTML como máquina de estados | Parsers (lexer, estados) |
| Parser do CSS com recuperação de erro | Parsers (descida recursiva) |
| Buscar a página | TCP e HTTP (o cliente HTTP já é uma peça lá) |
| Teclado e eventos do DOM | Editor (o laboratório já é um `WKWebView`) |

A parte que nenhum curso tem é a mais pedida por quem quer entender a web: como o CSS vira caixas e
como o texto vira linhas.

## O curso

Quatro partes e 12 peças, na família de peças (`PieceCore` e `PieceUI`), como o Banco de dados e o
Editor. Cada peça usa só as anteriores. As que o aluno ainda não fez são as de referência, então o
navegador funciona desde o primeiro minuto. Toda peça começa com uma leitura do porquê.

| Parte | Peças | O juiz |
|---|---|---|
| 1. Do texto à árvore | `tokenizer` (estados, atributos, comentários, `&amp;` e `&#39;`), `tree` (pilha de elementos abertos, `html`/`head`/`body` implícitos, `<p>` que fecha sozinho, elementos vazios) | casos do html5lib filtrados e a serialização do DOM do WebKit |
| 2. Do CSS ao estilo | `cssParser` (regras, declarações, recuperação de erro), `selectors` (combinação e especificidade), `cascade` (origem, ordem, herança, `em` para px, 1/64 px) | `getComputedStyle` do WebKit |
| 3. Caixas e linhas | `boxes` (árvore de layout, `display`, caixas anônimas), `blocks` (largura automática, margens e colapso), `lines` (medida e quebra), `inline` (caixas em linha, `line-height`, linha de base) | `getBoundingClientRect` e intervalos de texto do WebKit |
| 4. Pixels e cliques | `paint` (lista de pintura: fundo, borda, texto, ordem), `hitTest` (ponto para elemento), `navigation` (link, URL relativa, voltar e avançar) | lista de pintura e `elementFromPoint` do WebKit, e os casos de URL do WPT |

Leituras sugeridas, duas por parte: *Da URL ao pixel*, *Por que o HTML nunca dá erro*, *A cascata*,
*Valor especificado, computado e usado*, *Tudo é uma caixa*, *Como o texto vira linhas*, *Uma
lista do que pintar* e *O que falta para um navegador de verdade* (flex, grid, `float`, imagens,
JavaScript, rede, abas). A última aponta os cursos de TCP e de Parsers.

**O subconjunto, dito na tela:** HTML sem formulários e sem tabelas; `display` `block`, `inline` e
`none`; margens, bordas, preenchimento, `width`, cores, `font-*` e `line-height`; texto alinhado à
esquerda. Sem `float`, `position`, flex, grid e imagens.

### O Navegador de bolso

O laboratório tem uma barra de endereço e a página aberta duas vezes, lado a lado. À esquerda, o
navegador do aluno, que o app desenha a partir da lista de pintura. À direita, o WebKit. A
diferença aparece sobreposta, e um painel mostra a etapa escolhida: os tokens, o DOM, as regras que
casaram com o elemento clicado, as caixas e as linhas. Um seletor troca "referência" por "minhas
peças".

As páginas vêm com o curso. Seria um pequeno site em que todos os links funcionam e tudo está
dentro do subconjunto, conferido por uma ferramenta de autoria (`tools/browser/conform.mjs`). Não
abriria URLs da internet: o que sai do Mac é decisão sua, e páginas reais quebrariam no primeiro
`display: flex`.

## Riscos

1. **Escopo.** Um navegador não tem fim. O subconjunto precisa de uma cerca: uma página fora dele
   mostra o que não é suportado, em vez de mostrar uma diferença que o aluno não pode resolver.
2. **O WebKit muda com o macOS.** Os testes das peças usam resultados gravados na autoria, como os
   casos do Vim, e não dependem do WebKit ao vivo. O lado a lado usa o WebKit ao vivo. Se ele
   mudar, a ferramenta de conformidade mostra a diferença quando rodar de novo, no fim de cada
   fase e depois de cada atualização do macOS.
3. **Fontes.** Só fontes do sistema, medidas pelo CoreText, que é o que o WebKit usa no Mac. Num
   Mac sem uma delas, a página cai para a Helvetica.
4. **Linha de base e `vertical-align`** são a parte mais difícil de bater ao centésimo, e não foram
   testadas. Se não baterem, a peça `inline` fica com uma única fonte por linha.
5. **Atalhos.** No `editor-vim`, o Editor é o oitavo curso, e este seria o nono, com ⌃⌘9. O
   décimo curso derruba o app (`Character("10")`) se ninguém mudar os atalhos antes.

## Tamanho

Parecido com o Editor: 12 peças e 8 leituras, contra 16 e 8, mas o laboratório é maior. Ele
desenha a lista de pintura em SwiftUI, mantém um `WKWebView` lado a lado e tem o painel das
etapas. Pelas fases do Banco de dados:

1. Motor de referência das quatro partes e ferramentas de conformidade, conferidos contra o WebKit
   e o html5lib. Curso registrado com `tokenizer` e a primeira leitura.
2. Protótipo do Navegador de bolso no Claude Design (a única pausa).
3. Parte 1 e o laboratório com o painel de tokens e de DOM.
4. Parte 2 e o painel de regras.
5. Parte 3, o lado a lado e a sobreposição das diferenças.
6. Parte 4, links e histórico.
7. Fechamento: READMEs, capturas, `PLANO.md` e textos que contam cursos.

## Decisões em aberto

1. **Escopo:** só o motor de renderização, sem rede e sem motor de JavaScript. *Recomendo assim.*
   Scripts na página, com o aluno escrevendo as ligações do DOM (`getElementById`, `textContent`,
   `addEventListener`) num segundo `JSContext`, podem virar uma quinta parte depois.
2. **Juiz:** casos gravados do WebKit nos testes e o WebKit ao vivo no laboratório. *Recomendo
   assim.*
3. **Páginas:** um site de bolso que vem com o curso, sem internet. *Recomendo assim.*
4. **Linguagem e mecânica:** TypeScript na família de peças. *Recomendo assim.* É o que o Banco e o
   Editor já usam.
5. **Quando:** depois que o `editor-vim` for para a `main`, porque o Editor traz o primeiro
   `WKWebView` e o oitavo lugar no `CourseID`. *Recomendo esperar.*
6. **Tamanho:** as quatro partes, ou só as partes 1 a 3 com uma pintura mínima feita pela
   referência, como no corte do Banco de dados. *Recomendo as quatro.* Sem `paint` e `hitTest`, o
   aluno não vê nem clica no navegador que construiu.

## Para estudar antes

- [Web Browser Engineering](https://browser.engineering/), de Pavel Panchekha e Chris Harrelson,
  é o livro que mais se parece com este curso (em Python). Serve para ordenar os temas. O texto
  dele não seria copiado.
- [Let's build a browser engine](https://limpet.net/mbrubeck/2014/08/08/toy-layout-engine-1.html),
  de Matt Brubeck, mostra o mesmo caminho em Rust, em sete partes curtas.
- [HTML Standard, seção 13.2](https://html.spec.whatwg.org/multipage/parsing.html) traz o
  tokenizador e a árvore. [CSS 2.2, capítulos 8 a 10](https://www.w3.org/TR/CSS22/box.html) tratam
  de caixas, colapso de margens e linhas.
- [html5lib-tests](https://github.com/html5lib/html5lib-tests) (MIT) e os casos de URL do
  [WPT](https://github.com/web-platform-tests/wpt) (BSD de 3 cláusulas). Antes de usar os casos de
  parsing de CSS de Simon Sapin, é preciso conferir a licença, porque o GitHub não informa qual é.
