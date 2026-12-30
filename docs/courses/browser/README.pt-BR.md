<h1 align="center">Navegador do zero</h1>

<p align="center"><em>da marcação ao pixel, conferido com o WebKit</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso em que você constrói em TypeScript, peça por peça, o motor de renderização de um navegador:<br>
o tokenizador e a árvore do HTML, o parser de CSS, os seletores e a cascata, o layout de blocos e de linhas, a pintura, os cliques e os links.<br>
Cada peça é conferida com o WebKit, o motor do Safari, que abre as mesmas páginas no seu Mac.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
  <img src="https://img.shields.io/badge/WebKit-WKWebView-8E8E93?logo=safari&logoColor=white" alt="WebKit">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![Navegador de bolso: o motor do curso e o WebKit desenham lado a lado a capa do site de bolso, com a aba DOM aberta no painel da direita](../../screenshots/pt-BR/browser.png)

## O que tem dentro

- **12 checkpoints em quatro partes, com 124 testes.** Cada checkpoint é uma etapa do motor, do `tokenize` ao `History`, e você a escreve em TypeScript dentro do app. As peças que você ainda não escreveu são as de referência, então o navegador funciona desde o primeiro minuto e dá para começar por qualquer peça.
- **12 capítulos**, de dois a quatro por parte, que explicam o porquê antes do código, de *Da URL ao pixel* a *O que falta para um navegador de verdade*.
- **31 figuras** nos capítulos: avance o tokenizador um caractere de cada vez, faça margens colapsarem, decida quem ganha uma cascata, mude uma propriedade e veja que etapas rodam de novo.
- **Navegador de bolso:** uma barra de endereço e a mesma página desenhada duas vezes, pelo motor do curso à esquerda e pelo WebKit à direita. O painel mostra os tokens, o DOM, a cascata, as caixas e as linhas da página.
- **O site de bolso:** 11 páginas em cada idioma, todas dentro do subconjunto do curso, com sete textos curtos sobre a história dos navegadores e uma página de tortura com os casos mais difíceis de acertar. Nada vem da internet.
- **O WebKit como juiz:** os testes levam 6 páginas gravadas do WebKit (a árvore, cada estilo computado, as caixas, as palavras, os trechos de texto e o elemento sob 40 pontos de cada página), mais 1.843 casos de tokenizador e 316 de árvore do html5lib e 198 casos de endereço do WPT, filtrados pelo subconjunto.
- **Fontes de bolso:** Helvetica, Georgia, Times, Verdana e Menlo, em quatro estilos cada, numa tabela tirada do CoreText: o avanço de cada caractere, os pares de kerning, as ligaduras e as métricas verticais. O seu layout mede o texto em JavaScript puro e chega às larguras do WebKit.
- **342 respostas erradas:** erros plausíveis, cada um pego por pelo menos um teste, nos dois idiomas.
- **Inglês e português do Brasil:** enunciados, dicas, testes, capítulos e o site de bolso existem nos dois.

## As peças

Cada peça usa só as anteriores. Uma peça que chama outra recebe `P`, as peças em uso, e assim o seu código é o que roda depois que passa. O último teste de cada checkpoint põe a sua peça diante do juiz de fora:

| # | Peça | O que você escreve | Último teste |
| --- | --- | --- | --- |
| 1 | `tokenize` | tags, atributos, comentários, o doctype, referências de caractere, o texto bruto de `style` e `script` | 1.843 casos de tokenizador do html5lib |
| 2 | `buildTree` | a pilha de elementos abertos, os modos de inserção, o `html`, o `head` e o `body` que a página omite, o `p` que um bloco fecha | 316 casos de árvore do html5lib |
| 3 | `tokenizeCSS`, `parseStylesheet` | tokens de CSS, regras e declarações, e a recuperação que descarta o que está quebrado | os estilos computados das páginas do WebKit |
| 4 | `parseSelectors`, `matches` | tipo, classe, id, `*`, os combinadores de descendente e de filho, listas, especificidade | os estilos computados das páginas do WebKit |
| 5 | `cascade`, `computeStyle` | origens, `!important`, especificidade e ordem, herança, `em` e `%` em 1/64 px, cores, atalhos | os estilos computados das páginas do WebKit |
| 6 | `buildBoxes` | a árvore de layout: `display: none`, blocos anônimos, espaços que se juntam | as caixas das páginas do WebKit |
| 7 | `layoutBlock` | largura automática e fixa, margens `auto`, alturas, margens que colapsam | as caixas das páginas do WebKit |
| 8 | `breakLines` | cada palavra medida com o espaço que vem depois, quebra gulosa, hífens, `<br>`, larguras cortadas em 1/64 px | as palavras de cada linha das páginas do WebKit |
| 9 | `layoutInline` | a altura da linha (com a regra da Helvetica e da Times para `normal`), a linha de base com tamanhos misturados, `text-align` | as caixas das páginas do WebKit |
| 10 | `paint` | a lista de pintura: fundos, quatro retângulos por borda, texto na linha de base, na ordem de pintura | a referência, conferida pixel a pixel com o WebKit |
| 11 | `hitTest`, `linkAt` | o elemento mais fundo sob um pixel, na ordem inversa da pintura, e o link acima dele | o elemento sob 40 pontos de cada página do WebKit |
| 12 | `parseURL`, `serializeURL`, `History` | endereços em partes, endereços relativos resolvidos contra a página, voltar e avançar | 198 casos de endereço do WPT |

O subconjunto está dito na tela. HTML sem formulários, tabelas, imagens, scripts ou frames. CSS com `display` (`block`, `inline`, `none`), margens, preenchimento, bordas sólidas, `width`, `height`, `color`, `background-color`, as propriedades `font-*`, `line-height` e `text-align`. Sem `float`, `position`, flexbox, grid nem pseudoclasses.

## Checkpoints

O checkpoint abre com o enunciado e o código inicial num editor de TypeScript com sugestões depois do ponto. O enunciado termina com o que vem pronto para aquela peça (os tipos e as funções de apoio), e as quatro peças maiores (`tokenizer`, `tree`, `cascade` e `navigation`) trazem um plano de ataque na ordem dos testes. **Testar** (⌘↩) roda todos os testes; um teste é uma lista de passos, e o que falha mostra o valor esperado, o obtido e a linha no seu arquivo. Cada checkpoint tem cinco dicas, que aparecem uma de cada vez, e a solução está a um clique, depois de uma confirmação.

![O checkpoint Linhas com o código inicial: o primeiro teste falha e mostra as três linhas que o WebKit faz de uma frase num bloco de 120 pixels de largura](../../screenshots/pt-BR/courses/browser/checkpoint.png)

O painel da direita tem duas abas: **Leitura**, com a ideia por trás da peça e as regras dela em poucas linhas, e **Enunciado**. Quando um teste falha ou o arquivo não compila, **Explicar** pergunta ao modelo do próprio Mac o que deu errado. Quando todos os testes passam, **Ver no laboratório** abre o Navegador de bolso com as suas peças.

## O WebKit como juiz

As entradas dos testes foram abertas no WebKit deste Mac quando foram escritas, e as páginas gravadas trazem as respostas dele, então a suíte roda sem abrir o WebKit. O tokenizador e a árvore terminam com as suítes do html5lib, os casos que quem faz navegador usa para conferir o parser de HTML, reduzidos ao que o curso cobre. As peças do parser de CSS ao teste de clique terminam com as páginas gravadas: o estilo computado de cada elemento, a caixa de cada bloco e de cada elemento em linha, a linha em que cada palavra cai e o elemento sob 40 pontos de cada página. A pintura é comparada ali com o motor de referência, cuja lista de pintura um script à parte confere com os pixels do WebKit.

![O checkpoint Tokenizador com a solução: os 15 testes passam, o último com os 1.843 casos do html5lib](../../screenshots/pt-BR/courses/browser/tokenizer.png)

Parte do que o WebKit faz não está escrito em especificação nenhuma, e os enunciados e os capítulos contam: o layout em unidades de 1/64 de pixel, cortadas e não arredondadas; a palavra medida junto com o espaço que vem depois; as métricas da fonte em float de 32 bits; a Helvetica e a Times somando ao ascendente 15% da altura delas; a quebra depois de cada hífen seguido de letra ou de outro hífen.

## Visão geral

A Visão geral mostra o motor como um mapa das doze peças em quatro camadas, com a situação de cada uma: sua (passa em todos os testes), começada ou a de referência. Escolher uma peça mostra o que você escreve nela, o capítulo dela e quantos testes passam. Acima do mapa, um cartão abre o primeiro capítulo por ler ou a próxima peça a construir.

![Visão geral: o mapa das doze peças em quatro partes, com a peça escolhida no painel da direita](../../screenshots/pt-BR/courses/browser/overview.png)

## Navegador de bolso

O laboratório tem voltar, avançar, recarregar, início e uma barra de endereço, e a mesma página duas vezes, na mesma largura. À esquerda, o motor do curso desenha a lista de pintura num canvas; à direita, o WebKit desenha o mesmo HTML. Em cima do lado esquerdo aparece **Igual ao WebKit** ou o número de diferenças. Um link clicado em qualquer lado é seguido pelas peças: à esquerda, `hitTest` e `linkAt` o acham; `parseURL` e `serializeURL` o resolvem contra a página, e `History` guarda o caminho para voltar e avançar. Um clique em qualquer outra coisa, ou num link com Option, escolhe o elemento e o contorna dos dois lados.

![Navegador de bolso com Minhas peças ligado: todas as peças vêm das soluções, e o lado esquerdo se chama As suas peças](../../screenshots/pt-BR/courses/browser/pocket-mine.png)

O painel da direita tem cinco abas: **Tokens**, **DOM**, **Estilo** (as regras que casam com o elemento escolhido, na ordem da cascata, com a origem e a especificidade, depois os valores declarados e o estilo computado), **Caixas** (cada caixa com x, y, largura e altura) e **Linhas** (as linhas de cada bloco). Quando o motor e o WebKit discordam, as diferenças vêm primeiro, em texto, com o valor de cada lado.

Cada diferença também aparece contornada sobre a página, nos dois lados: a caixa, a linha ou o elemento em que os dois discordam. Um clique numa delas, na página ou na lista, escolhe o elemento, mostra o valor de cada lado e desenha tracejado onde o outro lado pôs a mesma coisa. O botão no fim da barra de endereço desliga os contornos quando atrapalham a leitura; com **Igual ao WebKit** não há o que contornar.

![As diferenças sobre a página: uma cascata que não lê text-align deixa à esquerda o texto centrado e o alinhado à direita da página de tortura; cada diferença está contornada nos dois lados, e a escolhida mostra no painel o valor de cada lado](../../screenshots/pt-BR/courses/browser/differences.png)

![A aba Estilo com o h1 da página inicial escolhido e contornado nos dois lados: as três regras que casam com ele, com a origem e a especificidade, depois os valores declarados e o estilo computado](../../screenshots/pt-BR/courses/browser/style.png)

![A aba Caixas: a árvore de layout da página inicial, cada caixa com x, y, largura e altura](../../screenshots/pt-BR/courses/browser/boxes.png)

![A aba Linhas: cada bloco da página inicial e as linhas dele, com a posição, o tamanho e o texto de cada uma](../../screenshots/pt-BR/courses/browser/lines.png)

**Referência** e **Minhas peças** trocam o motor. Com **Minhas peças**, cada peça sua que passou em todos os testes entra no lugar da de referência, na última versão que passou: mexer numa peça nunca quebra a página no meio do caminho, e o código novo entra quando passar de novo. Um aviso diz quais estão em uso. Se uma delas não compila, o navegador volta para as peças de referência e diz qual arquivo falhou; uma exceção lançada por uma peça sua aparece acima da página, e um laço que passa de 3 segundos é interrompido, com o nome da peça.

### O site de bolso

O site mora em `http://pocket.test/`. A capa leva a sete textos curtos: o WorldWideWeb, o Mosaic, a proposta do CSS, o KHTML que virou WebKit, o Acid2, o WHATWG escrevendo como os navegadores de fato leem o HTML, e o Blink. A página de tortura põe lado a lado os casos que pediram, cada um, uma correção no motor de referência: margens que colapsam através do pai, hífens e palavras longas, kerning antes do espaço, Helvetica com altura de linha normal, tamanhos diferentes na mesma linha, e bordas, preenchimento e margens `auto`. Uma página que não existe abre **Página não encontrada**, e qualquer endereço fora do site abre uma página que diz que o navegador não tem rede.

## Capítulos

| Parte | Capítulos |
| --- | --- |
| 1. Do texto à árvore | *Da URL ao pixel*, *Uma máquina que lê tags*, *Por que o HTML nunca dá erro* |
| 2. Do CSS ao estilo | *Ler uma folha de estilo*, *A cascata*, *Valor especificado, computado e usado* |
| 3. Caixas e linhas | *Tudo é uma caixa*, *Como o texto vira linhas* |
| 4. Pixels e cliques | *Uma lista do que pintar*, *Quanto custa uma mudança*, *O que um endereço diz*, *O que falta para um navegador de verdade* |

O último capítulo lista o que um navegador de verdade acrescenta (floats, flexbox e grid, imagens e fontes da web, a rede, o JavaScript, processos e sandboxes) e onde ler depois, a começar por [Web Browser Engineering](https://browser.engineering/), de Pavel Panchekha e Chris Harrelson.

## Como é conferido

O `swift test` confere, em inglês e em português, que:

- a solução de cada checkpoint passa em todos os testes, e o código inicial falha numa conferência, não numa exceção nem por tempo;
- cada uma das 337 respostas erradas falha em pelo menos um teste;
- o motor de referência bate com as 6 páginas gravadas do WebKit, e o juiz pega um tokenizador que muda o texto;
- a referência passa nos 1.843 casos de tokenizador, nos 316 de árvore e nos 198 de endereço, e os enunciados do tokenizador e da árvore citam esses números;
- os dois idiomas têm os mesmos checkpoints, testes e capítulos, sem português no texto em inglês e sem inglês na prosa em português;
- a página do Navegador de bolso monta com a referência e com as peças do aluno, recusa uma peça que não compila, e todo link do site de bolso leva a uma página que existe.

```bash
swift test --filter BrowserCoreTests
```

Os mesmos testes rodam no Node, contra a solução e o código inicial de cada checkpoint, e as respostas erradas também:

```bash
node tools/browser/check.mjs lines -v
```

```bash
node tools/browser/wrong.mjs
```

Três scripts em Swift comparam o motor de referência com o próprio WebKit, num `WKWebView` fora da tela. O `conform.swift` compara a árvore, os estilos, as caixas, as linhas e o elemento sob 40 pontos em 300 páginas aleatórias; com `--site`, faz o mesmo com todas as páginas do site de bolso, nos dois idiomas, e `--write` grava as páginas que os testes usam:

```bash
swift tools/browser/conform.swift --site
```

O `paint.swift` desenha a lista de pintura da referência num canvas e a compara com os pixels do WebKit:

```bash
swift tools/browser/paint.swift
```

O `fonts.swift` gera as fontes de bolso a partir do CoreText, e `--check` mede um corpus de 51.358 palavras em vários tamanhos e compara cada largura com a do CoreText (uns dois minutos e meio):

```bash
swift tools/browser/fonts.swift --check
```

O `tools/browser/suites.mjs` filtra as suítes do html5lib e do WPT, a partir de clones guardados fora do projeto, e grava os casos que os testes usam.

## Como é construído

- [`Resources/browser`](../../../Resources/browser): os enunciados, os códigos iniciais e os testes em `en/` e `pt/`, o site de bolso em `site/`, a página do laboratório em `web/`, e em `js/` as peças de referência, o núcleo comum, as fontes de bolso e os casos gravados.
- [`Sources/BrowserCore`](../../../Sources/BrowserCore) carrega esses arquivos e monta a página do laboratório; [`Sources/BrowserUI`](../../../Sources/BrowserUI) tem a Visão geral, o Navegador de bolso e o painel dele.
- [`Sources/PieceCore`](../../../Sources/PieceCore) e [`Sources/PieceUI`](../../../Sources/PieceUI) são divididos com os cursos de TCP, Banco de dados, Editor de texto e Projeção 3D: o TypeScript sem os tipos rodando no JavaScriptCore, com um segundo de prazo por teste, e a tela do checkpoint.
- [`tools/browser`](../../../tools/browser): os scripts em Node e em Swift acima.
