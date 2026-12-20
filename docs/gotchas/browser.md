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
  um hífen.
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
- **O kerning entre o espaço e uma maiúscula nem sempre vale no WebKit.** `A ` e ` A` têm kerning
  na Times, e o CoreText às vezes aplica e às vezes não, conforme o contexto da linha: os retângulos
  de texto de uma linha em maiúsculas podem diferir em 0,875 px. As quebras não mudam. Os testes
  usam palavras que terminam em Y, P, V ou W seguidas de minúsculas, que batem.
- **Um teste que a resposta errada não pega pede uma página que mostre a diferença**: linhas com
  altura fora dos múltiplos de 1/64 (fontes misturadas com `line-height: 1.3`) e um bloco de fonte
  grande com uma palavra pequena (o strut).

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
