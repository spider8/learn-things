# Gotchas do curso do navegador

O que custou tempo no curso "Navegador" (um motor de renderização do zero) e a regra que evita
repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos. O spec é
`docs/navegador.md`.

## O juiz

- **Toda afirmação sobre o WebKit se confere no WebKit deste Mac.** `swift tools/browser/conform.swift
  500` compara 500 páginas aleatórias (árvore, estilos, caixas, quebras, trechos de texto e 40
  cliques por página); `--page x.html` mostra todas as diferenças de uma página; `--trees x.json`
  compara só a árvore de uma lista de trechos, que é como se conferem as entradas dos testes do
  tokenizador e da árvore. `swift tools/browser/paint.swift 200` compara os pixels da lista de
  pintura com os do WebKit, e `swift tools/browser/fonts.swift --check` a tabela de fontes com o
  CoreText.
- **O juiz mora em `testkit.ts` (`webkitDifferences`), não no script.** O `conform.swift` e os
  testes do repositório usam a mesma função; os testes julgam as páginas gravadas em
  `webkitcases.ts` sem abrir o WebKit. Mudou o motor de um jeito que muda a saída: rode o conform,
  e regrave com `--write 6` só se as 500 páginas baterem.
- **A lista de propriedades da foto é `WEBKIT_PROPS`, em `testkit.ts`.** O `conform.swift` a lê de
  lá ao montar o script que roda no WebKit; os elementos gravados são arrays nessa ordem. Com
  objetos, 16 páginas davam 1,5 MB.
- **Uma entrada de teste que o WebKit trata fora do subconjunto não serve.** `<td>` fora de uma
  tabela some da árvore do WebKit; `&not` está na tabela de nomes de verdade e não na do curso.
  Troque a entrada, não o motor.

## O que o WebKit faz e não está escrito em lugar nenhum

- **Layout em LayoutUnit: 1/64 de pixel, cortado para baixo** (`layoutUnit` em `kernel.ts`). Uma
  palavra cabe quando `layoutUnit(usado + largura - espaço final) <= largura`: corte, não
  arredondamento. As palavras se medem com o espaço que vem depois delas, e a linha quebra depois de
  cada hífen seguido de letra ou de outro hífen.
- **As métricas da fonte são float32.** `ascent = f32(unidades * f32(tamanho) / upem)`, e a Times e
  a Helvetica ganham `floor((ascent + descent) * 0.15 + 0.5)` no ascent. O meio-entrelinha também é
  float32, as linhas se empilham em posições exatas, e só a altura do bloco vai para LayoutUnit.
- **`line-height` numérico multiplica o tamanho já cortado**: `layoutUnit(layoutUnit(fs) * fator)`.
  Em px, em ou % o valor fica exato, sem corte.
- **O kerning é entre glifos, e uma ligadura é um glifo.** "f" + "fi" usa o par "f"/"fi", e não o
  "f"/"f". A tabela grava o kerning em volta das ligaduras.
- **`b` e `strong` são `bolder`**: 400 vira 700 e 700 vira 900. A face em negrito vale de 600 para
  cima.
- **O clique é o quadrado do pixel**, e o texto vem antes das caixas, na área da fonte (da linha de
  base menos o ascent até mais o descent). Caixa vazia nunca é clicada; nada embaixo devolve o
  `html`. Sobra uma diferença em uns 40 mil cliques numa borda abaixo de 1/64, que o juiz perdoa
  quando o WebKit 0,03 px ao lado responde o mesmo que o motor.
- **Ao desenhar, as bordas dos retângulos e a linha de base vão para o pixel inteiro**; o x do texto
  não.
- **Um `<style>` antes do doctype liga o modo quirks.** Para tirar o sublinhado dos links na
  comparação de pixels, a regra vai no fim da página.

## O tokenizador

- **Um nome antigo sem `;` vale como prefixo**: `&copyx` é `©x`. Num atributo, não quando vem letra,
  dígito ou `=`.
- **`<!-->` e `<!--->` são comentários vazios**, `--!>` fecha um comentário como `-->`, e um
  comentário sem fim termina com a página, sem os traços do `-->` ou `--!>` que começava.
- **Uma tag que a página corta antes do `>` some**, e um `</` no fim fica como texto.
- **Os espaços do HTML são espaço, tab, `\n` e `\f`.** `\s` e `trim()` pegam também `\v` e outros,
  e o nome do doctype saía errado.
- **O fim da página fecha um `style` ou `title` aberto** antes de criar o `body`; sem isso o `body`
  ia parar dentro do `head`.

## A árvore e as URLs

- **Um segundo `<html>` ou `<body>` não cria elemento:** os atributos que faltam vão para o que já
  existe.
- **Depois de `</html>`, um comentário é do documento**, ao lado do `<html>` (o modo "after after
  body"); depois de `</body>`, é do `<html>`.
- **`http:pagina.html` numa base http é relativa.** Só `//` depois do esquema começa um host novo.

## As suítes oficiais

`node tools/browser/suites.mjs <html5lib-tests> <wpt>` filtra as suítes pelo subconjunto e confere
a referência; com `--write` grava `js/html5lib.ts` e `js/urlcases.ts`. Os dois repositórios ficam
fora do projeto (clone raso; do WPT, só `url/` e `html/syntax/parsing/`), e baixá-los de novo pede a
licença dele. Depois de gravar, o número de casos do enunciado do tokenizador precisa acompanhar: um
teste cobra.

- **Os testes de árvore saíram do html5lib-tests** e hoje vivem no WPT, em
  `html/syntax/parsing/resources/*.dat`, no mesmo formato.
- **A especificação ganhou instruções de processamento** (`<?x ...?>`) em 2026, e o html5lib já as
  espera. O WebKit ainda faz delas um comentário falso, e o curso segue o WebKit: todo caso com `<?`
  fica de fora.
- **O `JSON.parse` põe as chaves numéricas na frente**, e a ordem dos atributos de `<a a 0>` se
  perde. Esses casos ficam de fora.
- **O mesmo caso aparece em vários arquivos e estados**: o filtro tira os repetidos, e o número que
  o enunciado cita é o do arquivo gravado.
- **A ordem do arquivo é a do primeiro erro que o aluno vê**: ASCII legível antes, do menor para o
  maior.

## O Navegador de bolso

O laboratório é uma página do WebKit (`web/page.ts`) com o motor do curso num canvas, à esquerda, e
o mesmo HTML num iframe, à direita, na mesma largura. A foto do WebKit que o juiz usa
(`webkitTruth`, em `testkit.ts`) é a mesma no `conform.swift` e na página.

- **`sandbox` no iframe, mesmo com `allow-same-origin`, cala os ouvintes que a página pai põe no
  documento dele**: o clique num link do lado do WebKit não chegava. O site é só do curso e não tem
  script, e o app ainda cancela qualquer navegação que não seja a carga da página.
- **Uma palavra partida no hífen tem um retângulo por linha.** A foto compara a palavra seguinte com
  o último deles, senão acusa uma quebra que não houve. A folga de 1px cobre o arredondamento dos
  trechos de um nó de texto.
- **`text-decoration` está fora do subconjunto**: o site põe `a { text-decoration: none }`, que o
  motor ignora e o WebKit segue, para os dois lados ficarem iguais à vista.
- **Página nova do site passa pelo juiz**: `swift tools/browser/conform.swift --site` julga todas,
  nos dois idiomas, e um teste confere que todo link leva a uma página que existe.
- **A sobreposição das diferenças sai do juiz, não de reler o texto dele.** `webkitDifferences`
  devolve `found` ao lado de `errs`, com o caminho do elemento e os retângulos de cada lado; o texto
  de cada diferença não mudou, porque os testes dos checkpoints e o `conform.swift` o leem com
  expressões regulares. Uma diferença nova no juiz passa por `note(texto, lugar)`, senão aparece na
  lista e não na página.
- **Com a sobreposição desligada, a diferença escolhida não pode esconder a marca azul.** A
  primeira versão escondia a seleção sempre que havia uma diferença escolhida; com os contornos
  desligados, um clique na lista não mostrava nada na página. A marca azul só sai quando o contorno
  laranja da escolhida está desenhado no lugar dela.
- **A foto da sobreposição usa `-test mistake`**: as soluções, com a cascata sem a linha do
  `text-align` (`CourseModel.launchMistake`), na página de tortura. O defeito desloca só o texto
  centrado e o da direita; um defeito de margem ou de linha empurra a página inteira, e tudo dali
  para baixo vira diferença. Um teste confere que a linha ainda existe na solução dos dois idiomas.
- **A aba DOM escapa as quebras do texto**: o formato do html5lib põe um nó de espaço em várias
  linhas, e o painel o mostraria partido.

## Do CSS ao estilo

- **Uma peça que chama outra peça recebe `P`.** O código do aluno roda dentro de uma função, e o
  nome solto (`parseSelectors`) é sempre o da referência. `cascade(el, sheets, P)` e
  `computeStyle(el, sheets, parent, P)` chamam `P.parseSelectors`, `P.matches`, `P.parseStylesheet`
  e `P.cascade`, como `layoutBlock` já fazia. Sem isso, o último teste dos seletores passava com o
  código inicial, e o laboratório mostrava os seletores da referência.
- **O atributo `style` vence as folhas do autor também no `!important`.** A referência dava o mesmo
  peso aos dois e desempatava pela especificidade, onde o atributo tem `[0,0,0]`; as 300 páginas
  aleatórias nunca tinham o caso. A ordem é navegador, autor, atributo, e depois as importantes do
  autor, do atributo e do navegador.
- **Trecho que vai ao WebKit leva `<!DOCTYPE html>`.** Sem ele a página abre em modo de
  compatibilidade, o `body` ocupa a janela inteira e toda caixa difere. `conform.swift --pages`
  recebe trechos e julga tudo, não só a árvore.
- **`display: flex` é válido no WebKit**, só está fora do curso: exemplo de valor inválido é um
  que nenhum navegador aceita, como `blok`.
- **Os seletores dos testes passam pelo `querySelectorAll`**, e os elementos dos exemplos têm id
  para que dois `p` iguais não se confundam na lista.

## Caixas e linhas

- **Depois de um hífen que começa uma palavra também se quebra.** O WebKit parte `x-ray -minus` em
  `x-ray -` e `minus` (UAX #14: depois de um hífen seguido de letra), e a referência só quebrava
  depois de um hífen precedido de letra. As 300 páginas aleatórias nunca tinham o caso.
- **Do espaço pendurado sai só o avanço do espaço; o kerning com a letra de antes fica.** `TA ` na
  Times tem -0,875 px de kerning entre o `A` e o espaço. No fim da linha o WebKit conta `TA` com
  19,18 px, e não os 20,05 de `TA` medido sozinho: `TA TA TA` cabe em duas linhas numa caixa de
  43px, e a referência antiga, que media a palavra com e sem o espaço, quebrava em três. Este
  arquivo dizia que o CoreText "às vezes aplica" esse kerning e que as quebras não mudavam; as duas
  coisas estavam erradas. `space` é `measureText(' ', fonte)`, na peça `lines` e na `inline`.
- **Uma sequência de hifens quebra depois de cada um.** `a--b` vira `a-`, `-` e `b`: a
  oportunidade vem depois de um hífen seguido de letra ou de outro hífen. O WebKit também quebra
  depois de um hífen antes de um dígito quando há letra ou dígito antes (`2026-12-20`, `1-2`) e em
  volta de outras pontuações; o curso não faz isso, a leitura diz, e o gerador de páginas e os
  testes ficam longe (`-5` e `a-.b` inteiros são os casos que entram).
- **A quebra de página (`\f`) não é espaço para o CSS.** No HTML ela separa atributos, mas no texto
  é um caractere como outro: o WebKit desenha `a\fb` com 26,66 px e `a b` com 19,10. A peça `boxes`
  junta só espaço, tab e `\n`.
- **Margem `auto` só divide a sobra quando a caixa da borda é mais estreita que o contêiner.** Numa
  caixa da largura dele ou maior, toda margem `auto` vale 0 (`computeInlineDirectionMargins`, casos
  um a quatro). O WebKit não soma a outra margem na conta, como manda o CSS 2.1: 700px com
  `margin-right: 200px` em 784px dá `margin-left: -116px`. A referência dava a sobra negativa a um
  `margin-left: auto` sozinho, e um bloco de 900px começava em x -108.
- **`LineBox.x` é onde o texto começa, depois do `text-align`**, e `width` é a largura que
  `breakLines` deu. Antes o `x` era sempre o do bloco, e nenhum teste olhava.
- **Um teste que a resposta errada não pega pede uma página que mostre a diferença**: linhas com
  altura fora dos múltiplos de 1/64 (fontes misturadas com `line-height: 1.3`) e um bloco de fonte
  grande com uma palavra pequena (o strut). Quando a diferença está na última casa de um float,
  procure a página com um script: gere candidatas, rode a referência e a referência mutada, e fique
  com a primeira em que as saídas diferem.

## Pixels e cliques

- **O parser de cores do curso só lê hexadecimal e nomes.** `rgb()` e `rgba()` viram cor inválida, e
  o fundo some; o WebKit os lê. Página de teste usa `#008000` ou `pink`.
- **Cantos de bordas de cores diferentes não batem pixel a pixel.** O WebKit corta o canto na
  diagonal, e a referência deixa os lados de cima e de baixo cobrirem o canto. A diferença cabe na
  folga do `tools/browser/paint.swift` (menos de 0,2% dos pixels, menos de 40 muito diferentes); a
  leitura diz isso ao aluno.
- **A lista de pintura não tem juiz direto do WebKit nos testes.** O último teste do checkpoint
  compara com a referência, e a referência é conferida pixel a pixel pelo `paint.swift`. Rode-o
  depois de mexer em layout ou pintura.
- **Pontos de clique escolhidos à mão passam pelo `elementFromPoint`.** O `conform.swift` só clica
  40 pontos fixos por página; os pontos dos testes do teste de clique foram conferidos um por um
  num WKWebView antes de entrar.
- **`wrong.mjs` aceita um filtro só**: `wrong.mjs paint hitTest` confere só o `paint` e diz que
  todas foram pegas. Rode sem filtro antes de confiar no resumo.
- **Uma resposta errada pode ser equivalente à certa.** "`a` sem `href` devolve `null` na hora" só
  difere com `a` dentro de `a`, que o HTML não deixa existir. Toda resposta errada precisa de um
  teste que a separe, e o `swift test` acusa quando não há.
- **`ftp://` é um endereço válido no padrão de URL.** O curso só aceita `http` e `https`, e o teste
  diz isso no nome ("o que o curso não aceita como endereço").
- **`back()` e `forward()` devolvem o endereço atual mesmo sem andar**, e o `historyAfter` do
  `testkit.ts` mostra `(returned X)` quando o que voltou não é o atual. Sem isso, devolver `null` no
  começo do histórico passava.

## A revisão de conteúdo (20 de dezembro)

- **As páginas aleatórias do `conform.swift` não substituem o teste direto.** A revisão mutou a
  referência regra por regra (um find/replace pequeno em cada uma), e 136 dessas respostas erradas
  passavam na suíte inteira, com as 300 páginas verdes. Cada regra do enunciado tem uma linha de
  teste que a mostra e uma entrada em `WrongAnswers.json` (eram 93, são 229).
- **O `find` de uma resposta errada não leva linha de comentário.** A solução de cada idioma perde
  os comentários do outro, e um `find` com `// en:` não casa em português. Mexeu na referência:
  rode `wrong.mjs`, que acusa o `find` que deixou de aparecer uma vez só.
- **Ramo que nenhuma entrada alcança sai da referência.** `IMPLIED_END` na árvore, o
  `out.length ? out : ['']` do `resolvePath` e um desvio da cascata não mudavam saída nenhuma, e
  nenhum teste pode cobrar do aluno o que a referência não faz.
- **O código inicial falha em todos os testes.** Um teste só de "devolve `null`" passa com o
  `return null` inicial: junte a ele um caso válido (a porta 65535 ao lado da 99999).
- **Ajudante que vem pronto tem o mesmo nome e o mesmo texto no código inicial e na referência**
  (`utf8Bytes`), e um comentário que explica a conta de bits: o aluno lê o código inicial, não o
  núcleo.
- **`shownTree` mostra um nó de texto por linha.** Juntar textos vizinhos na saída escondia a
  resposta errada que criava dois nós de texto seguidos.
- **Teste de seletor que compara maiúsculas leva `<!DOCTYPE html>`.** No modo quirks o WebKit
  compara classes e ids sem diferenciar maiúsculas, e o teste gravava o comportamento errado.
- **O enunciado lista o que vem pronto.** O aluno não abre o `kernel.ts` no app: os tipos vão num
  bloco de código com linhas de até 40 colunas, e cada função pronta ganha uma linha, debaixo de "O
  que vem pronto para esta peça:" e antes das dicas.
- **Nome de classe do WebKit se confere no código dele**, em
  `raw.githubusercontent.com/WebKit/WebKit/main/Source/WebCore/...`. O `HTMLTreeBuilder` tem um
  método por tipo de token, e não por modo; não existe um "style sharing resolver" para citar; o
  `PaintPhase` mora em `rendering/paint`; a cascata está em `style`, e não em `css`; o `LayoutUnit`
  escreve o 64 como `1 << 6`. O que não deu para conferir saiu do texto.
- **Exemplo de leitura também passa pelo WebKit.** `<b><p>x</b>y` não deixa o `y` em negrito (a
  árvore é `<b></b><p><b>x</b>y</p>`); o exemplo certo de elemento de formatação reaberto é
  `<p><b>x<p>y`. O japonês não precisa de dicionário para quebrar linha (UAX #14), o tailandês sim.
- **A "tela amarela" do XHTML no Firefox não tem fonte que eu alcance.** A leitura conta o que o
  WebKit deste Mac faz com um XHTML malformado: uma caixa de erro e a página até o erro.
- **"Caixa" é a caixa do layout.** Para letras, o texto em português diz "em maiúsculas ou
  minúsculas", e o laboratório é o Navegador de bolso, não o Pocket Browser.
- **A pasta de rascunho é dividida entre agentes da mesma sessão.** Dois revisores com um `m1.json`
  cada um se atropelam: cada um trabalha numa subpasta própria.

## A segunda revisão (21 de dezembro)

- **Uma linha só existe com texto ou `<br>`.** `<p><b></b></p>` é um bloco vazio, e as margens
  passam por ele (`hasLines`). As 500 páginas aleatórias nunca têm um elemento em linha vazio.
- **`inherit` numa propriedade que tem valor derivado se confere à parte.** A largura e a cor da
  borda caíam no valor de quem não declarou nada (3px, a `color`), e `font-size: 0` é um token
  `number`, não uma dimensão.
- **O atalho vale inteiro ou não vale.** `margin: 5px blue` não muda lado nenhum, e
  `border: inherit` herda os três valores dos quatro lados.
- **A margem do `html` desloca a caixa dele.** Quem a aplica é o `render` do `kernel.ts`, porque a
  peça `blocks` recebe em `at.y` onde a caixa da borda começa.
- **O padrão de URL codifica o `^` no caminho** (`%5E`), e o WebKit também; os casos do WPT que
  cabem no curso não têm um `^` no caminho.
- **As regras do painel Estilo saem ordenadas pela cascata**, e não na ordem das folhas: é o que o
  texto debaixo da lista diz.
- **O juiz escreve em inglês; a tela traduz pelo começo da frase** (`PageState.Difference.title`).
  Um `note` novo no `testkit.ts` precisa do seu começo em `kinds`, senão aparece cru em português.
- **Os dois cabeçalhos do laboratório têm a mesma altura em toda largura.** Um deles quebrando
  linha sozinho desce a página daquele lado, e a comparação parece errada.
- **Candidata da cascata é só a declaração cujo seletor casa.** O texto contava quatro e excluía uma.
- **As árvores das abas DOM e Caixas saem estruturadas de `page.ts`.** O que vem de uma peça do aluno vai como
  texto (`String(...)`): um `NaN` vira `null` no JSON, e o painel inteiro deixa de atualizar.
- **O lado escondido na janela estreita usa `visibility: hidden`, não `display: none`.** A foto do WebKit mede os
  retângulos do iframe, e sem layout todos dariam zero. A largura do corte (520px) está no `browser.css` e no
  `page.ts`, e as duas mudam juntas.
- **A barra chama `__page.open`, e os links `go`.** Só na barra `exemplo.com` é um site; num link é uma página ao lado.
- **As linhas das árvores do painel têm id próprio (`TreeRowID`).** O painel rola até o elemento escolhido
  pelo id, e um `Int` solto se confundiria com o índice das diferenças, que estão na mesma rolagem.
- **O testkit mostra o objeto quando a resposta não tem a forma esperada.** Um `shown…` que lê o campo de um
  token errado escreve `undefined`, e o painel não diz o que veio. `shownToken` e `shownCSSToken` devolvem o
  objeto; listas de textos chegam ao painel uma linha por item (`lines`, em `harness.ts`).

## As figuras e as leituras do HTML e do CSS (29 de dezembro)

- **Uma figura que roda uma máquina tem um motor próprio em Swift, e o teste o compara com o de
  referência.** `TokenizerSketch`, `TreeSketch`, `SelectorSketch`, `CssSketch` e os dos valores passam
  por todos os casos do html5lib do curso e por milhares de páginas embaralhadas
  (`MachineFigureTests`, `StyleFigureTests`). Mudou a referência, rode os dois.
- **A pilha de abertos não é um caminho da árvore.** Um `<title>` depois do `</head>` entra no `head`,
  que já saiu da pilha. O que vale sempre é que cada elemento da pilha está dentro do de baixo.
- **Margens de cima não servem para mostrar o que aconteceria se `margin` se herdasse**: elas colapsam,
  e o resultado é o mesmo. A figura usa `margin-left`.
- **Uma aspa que falta não é um bom exemplo de recuperação no curso**: a `valid` aceita uma
  `font-family` estranha, e o estrago não aparece. A figura usa o comentário que não fecha.
- **`currentcolor` herdado difere do WebKit de propósito.** A `computeStyle` o resolve na hora, e num
  navegador ele se herda como palavra. A leitura diz isso; não grave página de teste com
  `border: inherit` sobre um `currentcolor`.
- **As cores de borda estavam na foto do WebKit e ninguém as comparava**: usar a cor de cima nos quatro
  lados passava em tudo. Hoje `webkitDifferences` compara a de cima e a da esquerda.
- **Os números da página inicial citados nas leituras vêm de um teste**
  (`readingsCountTheHomePageRight`). Mexeu em `site/*/index.html` ou no que a pintura gera, o teste diz
  qual número da tabela mudou.

## As figuras e as leituras do layout e da pintura (29 de dezembro)

- **O fundo do `html` ou do `body` pinta a tela, e não a caixa.** Quem faz isso é quem desenha a lista (`canvasColor`, no
  `kernel.ts`, chamada por `page.ts` e por `paint.swift`). Um item a mais em `paint` derrubaria a peça de quem já a resolveu.
- **A foto do WebKit sai na escala da tela.** O `paint.swift` comparava uma foto 2x com um canvas 1x e acusava páginas
  certas; o canvas dele agora segue o `devicePixelRatio`.
- **O bloco de código das leituras é `ts`, nunca `js`.** A `CodePalette` não conhece `js`, e o `everyCodeFenceHasColor` falha.
- **`ChangeData.swift` sai do motor.** Mudar `worldwideweb.html`, a cascata, o layout ou a pintura muda os dados da figura
  `change-cost`; o teste `changeCostFigureCountsWhatTheEngineChanges` roda o mesmo script e diz o que mudou.

## O Navegador de bolso e os laços do aluno (29 de dezembro)

- **Numa página do WebKit não há `Watchdog`.** Um laço sem fim numa peça prendia a página, e o botão da Referência, que
  roda na mesma página, prendia junto. O `LoopGuard` (`Sources/PieceCore`) põe um relógio em cada laço do aluno e vale
  para os dois laboratórios que usam `pageScript`, este e o Editor de bolso. Fora dele ficam a expressão regular que
  retrocede sem fim e a recursão exponencial; por isso o `PocketView` abre um `WKWebView` novo a cada montagem.
- **O teste de laço sem fim troca a peça inteira.** Achar o corpo de uma função da solução pela primeira `{` cai na
  anotação de tipo de um parâmetro (`at: { x: number }`), que o sucrase apaga, e o teste passa a rodar a solução intacta.
- **A coluna da leitura é mais estreita que a figura inteira das etapas.** A 1440 pontos de janela, `url-to-pixel` cai
  para as catorze etapas empilhadas, com mais de mil pontos. O modo de seguir um pedaço tem desenho próprio, com cerca de
  300. Meça a altura da foto de 780 e a de 388 antes de pôr passos numa figura alta.
- **A solução também se confere contra o próprio enunciado.** O `paint` dizia que texto transparente não vira item, e a
  solução o pintava. Só apareceu ao escrever uma resposta errada para cada frase. `conform.swift` não pega: o pixel é igual.
- **A soma de pixels do WebKit corta, e o `layoutUnit` arredonda para baixo.** Diferem em -0,3 px, e só para posição
  negativa. Não crie teste nessa faixa: ele prenderia a divergência.
- **"Transparente não pinta nada" vale para o fundo, para cada lado da borda e para o texto.** O teste só tinha os dois
  primeiros, e nenhuma página gravada tem `color: transparent`.
