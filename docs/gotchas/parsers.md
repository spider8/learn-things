# Gotchas do curso de Parsers

O que custou tempo no curso de Parsers (parte disso quando ele ainda era um app separado) e a
regra que evita repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## SVG no macOS

- **O CoreSVG (NSImage) ignora `marker-end`.** Texto e tracejado saem certos, as pontas de seta
  somem. Regra: `tools/parsers/extract-guide.mjs` desenha a ponta como um `path` explícito.
- **Classes CSS não chegam ao SVG.** Regra: o extrator resolve as classes `d-*` em atributos
  com as cores do tema escuro. Só figuras estáticas, sem `id`, passam por isso; as que têm
  `id` são diagramas interativos e viram views.

## Visual do macOS

- **O SwiftPM grava a versão mínima do pacote como versão do SDK no executável.** Com
  `.macOS(.v15)`, o binário dizia "sdk 15.0" mesmo compilado com o Xcode novo, e o AppKit rodava
  o app no modo de compatibilidade: sem Liquid Glass, barra lateral colada na borda, seleção
  azul. Regra: o `Package.swift` mira macOS 26, e quem duvidar confere com
  `otool -l "build/Learn Things.app/Contents/MacOS/LearnThings" | grep -A4 LC_BUILD_VERSION`.
- **Item de barra de ferramentas declarado dentro do `.inspector` fica no canto direito mesmo
  com o painel fechado.** Declarar o mesmo botão também na barra principal duplica o botão.
- **`.inspector` aplicado dentro da coluna de detalhe fica embaixo da barra de ferramentas**, que
  vira uma faixa opaca atravessando a janela. Aplicado ao `NavigationSplitView`, o painel ocupa a
  altura toda e ganha a sua parte da barra, como no app de referência.
- **`.toolbarBackgroundVisibility(.hidden)` desliga o efeito de borda da rolagem.** Ele some com a
  linha sob a barra, mas o texto de qualquer tela que rola passa nítido por baixo do caminho e
  dos botões. Regra: não usar; o painel continua de altura total sem ele.
- **`NSRulerView` vertical ganha uma borda rígida (`NSHardPocketView`) que o macOS 26 estica até
  o topo da janela.** Com a barra transparente, isso vira um fio subindo do editor. Recortar a
  régua não adianta, porque quem desenha é o sistema. Regra: a margem dos números de linha é uma
  view comum ao lado da rolagem (`LineNumberGutter`), e para achar quem desenha um traço
  estranho, `[[NSApp windows].firstObject.contentView.superview _subtreeDescription]` pelo lldb.
- **Cor fixa de fundo em trechos de código não serve no vidro.** Um fundo escuro fixo sobre o
  painel translúcido vira um bloco escuro. Regra: fundos dentro do texto são brancos com
  opacidade, que funcionam nos dois fundos.
- **`frame(minWidth:)` na janela menor que a soma das colunas não encolhe nada.** Com 1100
  declarado e 260 + 560 + 340 de colunas, no mínimo a janela inteira saía centralizada e
  cortada dos dois lados. Declare só a altura; a largura mínima sai das colunas (1160).
- **Um campo de figura não corta o texto no `set` do `Binding`.** Se o valor guardado não muda, o SwiftUI pode não redesenhar o
  campo, e o que sobrou continua à vista. Use `DemoInput(keep:)`, que corta num `onChange`.
- **`accessibilityLabel` numa `GridRow` é aplicado a cada filha**, e o VoiceOver repete a linha. Ponha-o na primeira célula.
- **Um diagrama com painéis lado a lado empilha antes de rolar.** `DemoFit` põe a largura do cartão
  em `\.demoRoom`, já descontada a escala do texto, e cada diagrama escolhe por ela (`DuoPanels`,
  `Columns`). Os dois arranjos são um `Layout` só: com um `if` entre `HStack` e `VStack`, a troca
  recriava a view e o passo em que o aluno estava se perdia ao redimensionar.
- Ainda rolam de lado, com a sombra que avisa, `cls-map`, `combinator-run` e `packrat-memo-table`
  quando a caixa ou a célula ficaria menor que o texto dela: são desenhos que empilhados perderiam
  o sentido. As duas últimas passam pelo `least` do `FillWidth` (`TraceKit.swift`).
- O cartão azul-escuro da bancada é escuro nas duas aparências de propósito: é a prancheta do
  curso, com tinta e fios próprios (`Blue` em `BenchView.swift`), e foi conferido legível no
  claro.

## Estado salvo

- **`Codable` sintetizado exige todas as chaves, mesmo as que têm valor padrão.** Um campo novo
  em `SavedState` faria o progresso antigo falhar ao decodificar, e o curso começaria do zero
  (hoje o `ProgressFile` ao menos põe o arquivo de lado). Regra: `SavedState` tem `init(from:)`
  com `decodeIfPresent` em tudo, e todo campo novo entra lá.
- **O `-test` abria o curso com o progresso de verdade** e gravava nele a rota e o que o teste
  fizesse, embora o README prometesse o contrário. O `ProgressStore` (com `SavedState`) mora no
  `ParsersCore`, para o `ParsersCoreTests` alcançá-lo sem depender do `ParsersUI`; com `-test`,
  os dois idiomas gravam numa pasta temporária da execução. `ProgressTests` confere que os
  arquivos do aluno ficam idênticos byte a byte. O teste recebe uma pasta própria no lugar da
  `LearnThings/parsers`: nunca aponte um teste para o progresso real.

## Swift 6

- **`didSet` que chama método não roda no `init`, mas ler outra propriedade armazenada antes
  de todas estarem prontas não compila.** No `BenchModel`, o valor inicial vem de constantes
  estáticas, não de `self.source`.
- **`@retroactive Identifiable` em `String` só para `.sheet(item:)` vaza para o módulo
  inteiro.** Regra: um tipo pequeno com `id`, privado à tela.

## Correção

- **A tolerância de arredondamento do `__eq` aprovava infinito.** `|Infinity - x| <= 1e-9 *
  Infinity` vale para qualquer `x`, e o "Binário" passava devolvendo `Infinity`. Depois da
  igualdade exata e do `NaN`, os dois números precisam ser finitos. A correção vai no HTML do
  playground (`src-shared`) e o `shared.js` é regenerado; `ComparatorTests` cobre os casos.
- **Teste novo também ganha uma resposta errada.** Os 686 casos passavam com a solução, mas
  nenhum reprovava um resultado infinito ou uma chave `__proto__` perdida. Para cada lacuna, um
  `wrong(...)` em `WrongAnswerTests.swift` nos dois idiomas, que precisa falhar antes da correção.
- **Lista com separador tem dois erros, e cada lista precisa dos dois.** Aceitar a vírgula sobrando
  (`(a, b,) => a`, `print 1,;`, `ORDER BY a,`) e tratar a vírgula como opcional (`f(1x)`, `print 1 2;`,
  `SELECT a b FROM t`) passavam em exercícios que só testavam um deles. Lista nova ganha um caso de
  recusa e um `wrong(...)` para cada.
- **Numa busca pelo maior, o maior não pode ser o último.** Em "Recursão", guardar o último grupo dava o
  mesmo número que guardar o mais fundo em todos os testes; `(())()` separa os dois.
- **A EBNF não diz que o `-` é guloso.** Pela gramática da classe de regex, `[a-]` podia ser as faixas `a`
  e `-`, e o teste recusava. Quando o parser decide uma ambiguidade, o enunciado e um comentário na
  gramática dizem como; dica não conta.
- **`obj[k] = v` não cria a chave `"__proto__"`: troca o protótipo.** O gabarito de JSON usa
  `Object.defineProperty`, como o `JSON.parse`. No HTML, um teste com essa chave sai de
  `J('...')` (que passa por `JSON.parse`); num literal `{ "__proto__": 1 }` ela também sumiria.
- **Texto que remete a outro exercício envelhece.** A gramática da mini-linguagem dizia que
  `ident` era "como na calculadora", mas o lexer dela aceita `_` no início. Cada gramática
  escreve a própria regra, e um teste de cada lado (`_x` recusado na calculadora, `let _x=1;`
  aceito na mini-linguagem) mostra a diferença.

## Conteúdo extraído

- **Os textos vieram de duas páginas web e falavam de navegador, de editor que sublinha tipos e
  de botões que o curso não tem.** Regra: `guide.json` e `exercises.json` não se editam à mão; a
  frase é trocada na lista `WEB_WORDING` do extrator (`tools/parsers/extract-*.mjs`), que falha
  se o trecho original sumir da fonte.
- Número citado no guia se confere na página citada. "15% a 20% do tempo do V8 em parsing, em
  2017" não estava no post do pré-parser (que é de 2019) e saiu; a correção vai em
  `tools/parsers/sources/guia-de-parsers.html` e o JSON é regenerado
  (`node tools/parsers/extract-guide.mjs`).
- **O extrator jogava fora o `<br>`** e colava as palavras vizinhas: a seta do par de gramáticas
  saía "elimina arecursãoà esquerda". `textOf` agora troca `<br>` por espaço.
- **Comentário de código tem largura.** A caixa de código não rola de lado; um comentário de fim
  de linha com mais de uns 48 caracteres é cortado. Depois de mexer num, abra o capítulo.
- Leitura completa do guia, da biblioteca e dos enunciados em 10 de dezembro de 2026: números do
  benchmark de generalizados, do levantamento de 2021, do GCC 4.1 e do Go 1.6 conferidos nas
  fontes citadas.
- **Conferência passo a passo dos diagramas (10 de dezembro de 2026).** Rastros da descida
  recursiva, LL(1), SLR, derivações, Earley, packrat e do laço do Pratt tirados do motor e
  conferidos à mão; não havia passo errado. O que apareceu estava em volta dos passos:
  - o código de `factor()` mostrado ao lado do diagrama não tinha o ramo de erro que o rastro
    relata. Código mostrado e rastro precisam contar a mesma história;
  - "N caminhos" no Earley aparecia também em previsões repetidas, onde não quer dizer árvores.
    Só o item completo mostra a contagem;
  - os itens de "Para mexer" no painel tinham ícone de toque e não faziam nada. Agora rolam até
    o diagrama. Ícone que sugere ação sem ação é defeito.

## JSON do guia

- **Número inteiro vem como `2.0` do JavaScript.** Trocar `".0"` por `""` estraga `10.05`.
  Regra: conferir se o `Double` é inteiro antes de formatar.
- **Legenda vazia no `guide.json` é `""`, não `null`.** `DemoView` trata as duas como ausência,
  para o cartão não ganhar uma faixa vazia.

## Motor do guia

- **Duas pontes declaravam a mesma global `__slr` no mesmo `JSContext`.** O motor do guia é um
  só para todos os capítulos, e a ponte instalada por último falhava inteira: depois da Jornada
  ou das derivações, a demo de LR saía vazia, e na ordem inversa quebravam as outras. Regra: o
  autômato SLR mora numa ponte só (`slrBridge`), montada uma vez por motor, e um teste instala as
  pontes nas duas ordens.
- **O `JSContext` só roda na thread principal, então calcular a demo num `onChange` congela do
  mesmo jeito.** O que tira o trabalho do `body` é o cache do motor (`BoundedCache`, chaveado
  por tipo, idioma e expressão): redesenho só consulta. Cada avaliação roda sob o `Watchdog`
  com 1 s, e a entrada das demos passo a passo tem limite (`InputLimit`).

## Atalhos de teclado

- **Atalho sem modificador (setas) num `.keyboardShortcut` rouba as teclas dos campos de
  texto.** Regra: atalhos do curso sempre com ⌘.

## Testar no curso aberto

- Para abrir numa tela: `./build.sh run -route parsers/<rota>` (rotas em
  `Sources/ParsersUI/Navigation.swift`: `welcome` (a Visão geral), `chapter:<id>`,
  `exercise:<id>`, `grammar`, `bench`, `library`); com `-anchor <id>` o capítulo ou a biblioteca rola até uma seção ou um
  diagrama (`-route parsers/chapter:lr -anchor demo-lr`), e `-appearance
  light|dark|light-hc|dark-hc` troca a aparência só daquela execução.
- `-window LxA` abre a janela num tamanho; `-window 100x100` dá o mínimo real.
- `-test solution`, `-test starter` ou `-test <arquivo>` com `-route parsers/exercise:<id>` abre o
  exercício com aquele código e os testes rodando, sem tocar no progresso.
- **`screencapture -l` da janela às vezes traz um retângulo cinza abaixo dela.** O app não tem
  janela a mais (confira com `CGWindowListCopyWindowInfo`); é a captura. Repita a foto.
- Com o app em segundo plano, `TextField` do SwiftUI nem sempre aceita texto por
  acessibilidade, e o texto pode cair na barra lateral, que navega por letra digitada. O
  `NSTextView` do editor aceita. Para conferir um laboratório, prefira os botões.
- Depois de editar o `calc.gram` num teste, volte com "Restaurar o original": ele fica salvo
  no progresso.
- **O Dock guarda o ícone de um app pelo caminho do bundle.** Um app que já rodou sem ícone
  continua genérico no Dock mesmo depois de ganhar um, porque `rm -rf` e recompilar no mesmo
  lugar não avisa o sistema. Regra: o `build.sh` roda `lsregister -f` no `Learn Things.app`
  depois de assinar; para um Dock que já guardou o genérico, `killall Dock` e reabrir o app.
- **O painel fica disponível em toda tela, a Visão geral também.** Com `isPresented` igual a
  `showInspector && !overview`, o SwiftUI devolvia `false` pelo `set` ao entrar na Visão geral, e isso
  gravava a preferência. Uma tela sem painel próprio ganha um; não desligue o painel por rota.
- **O Experimentar se refaz junto com os testes.** O rastro na tela era do código de antes:
  depois de carregar a solução ou recomeçar, continuava mostrando as chamadas antigas, e o
  clique numa caixa apontava para linhas do código novo. `runTests` agora refaz o rastro com
  a mesma entrada (`traceInput`), sem tocar no que está sendo digitado no campo.
- **Caixa estreita do rastro mostra a inicial da regra.** Uma regra que consome um caractere
  tem 17 pt; o sistema punha "…" no lugar do nome inteiro. `CallBox` corta o nome para o que
  cabe (a inicial, ou o prefixo com reticências a partir de quatro letras).
- **Confira também com "Aumentar contraste" do sistema ligado**, não só com `-appearance
  light-hc`: o azul da seleção escurece e a borda suave de rolagem some. Dois defeitos só
  apareceram assim: o ícone colorido da linha selecionada sumia no azul (agora `RowIcon` fica
  branco com `backgroundProminence == .increased`), e a lista passava por baixo do cabeçalho
  `calc.gram`, com o texto de uma linha sobre o do outro (o cabeçalho agora é `safeAreaBar`
  com borda dura, como o rodapé). Na VM o ajuste só liga pelos Ajustes do Sistema; `defaults
  write com.apple.universalaccess` é recusado.
- **No escuro com "Aumentar contraste"**, o sistema deixa texto e ícone da linha selecionada num
  azul-claro apagado. Todo rótulo de linha da barra lateral leva `whiteWhenSelected()`, e o
  ícone também: ele não herda o estilo do `Label`, nem obedece a `.tint`. Fora da seleção o
  modificador não mexe em nada, para a cor do sistema continuar valendo. Só se vê com o
  sistema da VM no escuro; `-appearance dark` sozinho mostra o mesmo defeito.
- **Captura do README é PNG, não JPEG.** JPEG não tem transparência: os cantos arredondados da
  janela saíam com um fundo branco em volta, que aparece no GitHub em tema escuro. As capturas
  são PNG de 1440 px de largura (`sips -Z 1440` sobre a foto Retina): a do curso em inglês é
  `docs/screenshots/parsers.png`, a em português `docs/screenshots/pt-BR/parsers.png`.
- **Ação que só existe no menu do app ninguém acha.** "Zerar o progresso…" ficava só no menu
  do app; agora também está no botão … e no menu de contexto do rodapé de progresso da barra
  lateral, perto do que ela afeta.
- **`DisclosureGroup` só abre pela setinha.** O título não responde ao clique. Nas seções de
  exercícios da barra lateral e no "Ver o rastro" do laboratório de Pratt, o rótulo ocupa a
  largura toda (`frame(maxWidth: .infinity)` + `contentShape`) e alterna o mesmo estado com
  `onTapGesture`. A setinha continua funcionando.

## Dois idiomas

- **O português é extraído, o inglês é mantido à mão.** Os extratores
  (`node tools/parsers/extract-guide.mjs`, `node tools/parsers/extract-playground.mjs`) geram
  `Resources/parsers/pt/*` e o JavaScript de `Resources/parsers/js`; `Resources/parsers/en/*` é
  tradução. Mudou o conteúdo em português, leve a mudança para o inglês: os testes de
  `BilingualTests.swift` falham se os dois perderem a mesma forma (capítulos, blocos,
  exercícios, ids, quantidade de testes e dicas).
- **Depois de mexer em teste de exercício, rode o `extract-playground.mjs`: o `git diff` tem de ficar igual.** O JSON em
  português tinha 211 testes escritos à mão que o HTML não tinha, e a próxima extração os apagaria sem aviso. O mesmo valia
  para o `sucrase.js`, corrigido só em `Resources/shared`. Teste novo entra no HTML e no JSON em inglês, na mesma ordem.
- **`library-page.json` e `demos.json` são mantidos à mão nos dois idiomas**, inclusive o
  português: nenhum extrator os escreve. O primeiro é o texto da página da Biblioteca em volta
  das tabelas do `library.json` (títulos das seções, parágrafos, a tabela de resumo, as notas
  do editor); o segundo, o texto fixo das demos que não sai do motor (classes de gramática,
  "minha situação" do comparativo e as três estratégias de recuperação). O `library.json` continua gerado: não ponha texto novo nele, porque o
  `extract-playground.mjs` o reescreve inteiro. Os ids das classes de gramática são os das
  regiões do mapa em `GrammarClassesDemo.swift`; trocou um, troque o outro. Faltar um dos dois
  arquivos ou um título de seção é erro de leitura: o curso abre a tela de conteúdo faltando.
- **O JavaScript bilíngue é um patch sobre o extraído.** Os extratores escrevem
  `Resources/parsers/js` por `tools/parsers/write-js.mjs`, que aplica
  `tools/parsers/bilingual/<arquivo>.patch` depois. Editou `runtime.js` (ou outro) à mão, rode
  `node tools/parsers/write-js.mjs --diff runtime.js` para refazer o patch; sem isso a próxima
  extração apaga as mensagens em inglês.
- **Nada tem idioma padrão no código.** Com `language: AppLanguage = .en` nos construtores, o
  `RailroadView` chamava `EBNF.parse` sem idioma e as mensagens de erro da gramática saíam em
  inglês com o curso em português, sem nenhum aviso. Todo construtor e toda função que gera
  texto recebe o idioma; o compilador aponta quem esqueceu.
- **A conferência de sobras precisa olhar código e dados de teste.** O teste que lia só o texto
  corrido deixou passar "nome", "soma" e "ola, mundo" nas entradas dos testes em inglês.
  `englishCodeAndTestDataHaveNoPortuguese` olha o JSON inteiro, menos ids e âncoras, que são
  os mesmos nos dois idiomas porque rotas e progresso usam eles.
- **Rótulo maiúsculo em inglês é mais longo.** "HOW IT’S BUILT" cortava na janela mínima; os
  rótulos da ficha do capítulo agora quebram em duas linhas. Conferir a janela mínima em
  inglês, não só em português.
- **O idioma inicial é o primeiro da lista do macOS** (`AppLanguage.resolve`). Neste Mac ela
  começa com `en-BR`, então o Learn Things abre em inglês e o progresso em português
  (`progresso.json`, em `~/Library/Application Support/LearnThings/parsers/`) só aparece depois
  de escolher Português no menu Idioma. O progresso em inglês vai para `progress-en.json`;
  nenhum dos dois apaga o outro.

## Pratt a fundo (13 de dezembro de 2026)

- **Tabela larga cortava a primeira e a última linha.** Dentro do `ScrollView` horizontal, a
  tabela era medida pelo tamanho ideal e desenhada a 760 pt; o `Grid` ficava mais alto que o
  espaço e perdia cabeçalho e rodapé. Regra: o `Grid` de `GuideTableView` leva `.fixedSize()`.
- **`.frame(maxWidth:)` não limita nada sob proposta `nil`.** Com o `fixedSize`, a célula de
  três linhas passou a invadir a de baixo. A largura máxima da célula é o `CappedWidth` de
  `ChapterView.swift`, um `Layout` que propõe `min(proposta, 220)` e deixa a altura livre.
- **Legenda de figura estática tem largura.** Com Menlo 11 a partir de x≈476, cabem uns 30
  caracteres antes da borda do desenho. Medir na VM depois de mexer numa.
- **Âncora do inglês é a do português.** O teste de paridade compara as âncoras; ao trocar o
  capítulo inglês, copie as âncoras dos títulos do `Resources/parsers/pt/guide.json`.
- **Código do capítulo de Pratt roda nos testes.** As sete formas e a implementação completa
  saem do `guide.json` e passam por `JavaScriptCore` em `GuideTests`; mudou um trecho, rode os
  testes antes de abrir o app.
- **`PrattTrace` é a implementação completa do capítulo, em Swift.** A demo "Siga o laço" não roda JavaScript; o
  teste `prattLoopDemoParsesLikeTheChapter` compara as duas versões em 32 entradas, erros
  inclusive. Mexeu numa força ou numa mensagem do capítulo, mexa no `PrattTrace` também.
- **Exercício novo não usa template literal.** O código dos exercícios mora dentro de um
  `` R`…` `` no HTML (`tools/parsers/sources/playground-descida-recursiva.html`); uma crase lá
  dentro fecha a string. Para montar a saída, use o ajudante `node(...partes)`.
- **Módulo novo desloca o `mod` de quem vem depois.** Inserir "Pratt a fundo" no índice 3
  exigiu renumerar `mod` no HTML e no `Resources/parsers/en/exercises.json`, que é mantido à
  mão.
- **O inicial tem que falhar pelo motivo certo.** O código inicial de um exercício deve
  reprovar por `rejected`, `accepted`, `pos` ou `value`, nunca por exceção ou laço infinito.
  No laço de Pratt, use `if (!bp || bp[0] < minBp) break`.
- **A VM pode estar em uso por outra sessão.** Abra o app com `open -g`, capture com
  `screencapture -l <janela>`, faça cópia de `progresso.json` e `progress-en.json` (em
  `LearnThings/parsers`) antes de pôr o progresso de demonstração e devolva depois (confira o
  md5). Não desligue a VM nem troque a tela; feche só o Learn Things.
- **Código do guia que falha de propósito precisa dizer onde.** Os esboços de Earley e de
  shunting-yard têm limites citados no texto, e `GuideTests` roda os dois para provar que falham
  assim. Se consertar um esboço, mude a frase junto.
- **Respostas que só mudam a precedência costumam dar o mesmo número.** `-7 * 2` vale igual nas
  duas leituras. Ao testar um exercício que devolve valor, escolha entradas em que a leitura
  errada dá outro resultado, como `-1 + 2` ou `1 == 2 < 3`.
- **No diagrama de sintaxe, `x { "," x }` é um laço só.** O `Railroad` desenha o `x` uma vez, com o
  separador na volta. Desenhado duas vezes, uma lista opcional dentro de uma alternativa passava da
  largura do painel mesmo quebrada em linhas.
- **Entrada com dois erros não serve para conferir posição.** `foo(` tem nome desconhecido e chamada
  sem fechar; o teste esperava o segundo, e quem confere o nome antes dos argumentos, como o
  enunciado deixa, era recusado. Um caso com `pos` tem um erro só, ou o enunciado diz qual vem antes.
- **A gramática mostrada e o código que a segue são um par.** O `calc.gram` punha o menos unário abaixo da
  potência, `-2^2 = 4`, e as três técnicas da bancada davam −4. A `Descent` do `Workbench` chama as
  funções do `calc.gram`, com os nomes dele no idioma (`theDescentFollowsCalcGram`), e as três técnicas
  têm de montar a mesma árvore com o menos em qualquer lugar (`everyTechniqueAgreesOnTheUnaryMinus`).
- **O aviso de recursão e o laço da descida saem do mesmo lugar**, `GrammarAnalysis.descentLoop`. Com um
  critério em cada, o aviso falava de `termo` e a descida rodava até o fim.
- **O enunciado no topo do exercício (painel fechado) fica num `ViewThatFits` vertical.** Com `fixedSize`
  fora de uma rolagem, a altura mínima dele passava de 4000 pt, e a 800×700 com o texto a 1,5 a coluna
  subia para baixo da barra.
- **As posições do motor contam em UTF-16, e as do Swift em `Character`.** O `^` saía do lugar com emoji ou
  `\r\n`. A conversão mora num lugar só (`InputPlace`).
- **Erro sem posição não ganha marca.** Apontar o fim da entrada inventa um lugar.
- **O que falta se aponta onde faltou, e não onde o leitor percebeu.** Sem o `;`, a leitura só estranha
  o `=` da regra de baixo, e a mensagem culpava a linha errada. O `EBNF` guarda o fim do último símbolo
  (`symbolEnd`), e uma aspa sem par aponta a própria abertura e não passa da linha.
- **Análise que só mostra sinais verdes afirma mais do que conferiu.** "Nada a corrigir" saía para
  gramática vazia, regra repetida e `{ [ "a" ] }`. Todo aviso novo da `GrammarAnalysis` entra em
  `problemCount`, que é de onde sai o resumo. A ambiguidade só é acusada quando é certa (a regra começa
  e termina nela mesma); a ausência do aviso não promete nada, e a tela não diz que promete.
- **Rolagem que abre no centro esconde a raiz de uma árvore torta.** Numa soma comprida ela fica numa
  ponta. A bancada abre em `TreeLayout.scrollAnchor`, que centra a raiz.
- **O resumo conta os avisos que a tela mostra.** O `problemCount` somava nomes de regra, e "2 avisos"
  aparecia em cima de um cartão só. Conta-se um por tipo de problema.
- **O conserto sugerido sai da gramática do aluno.** `GrammarAnalysis.withRepetition` reescreve a regra
  dele com `GrammarExpr.ebnf`; o exemplo fixo só aparece quando a troca simples não resolve (recursão
  indireta, regra ambígua, cauda que pode ser vazia).
- **Toda regra usada na gramática de um exercício está definida nela.** O `panico` usava `nome` e `numero`
  sem dizer o que eram, e o lexer aceitava `_`. `courseGrammarsRaiseNoFalseWarning` confere.
- **`accessibilityLabel` solto em cima de uma árvore não a resume.** O leitor de tela continua lendo nó por
  nó. A `TreeView` é um elemento só: recebe `name` e lê a árvore por `GuideTree.outline`.
- **Título com nome de código não vai em `LabelText`.** Ele sempre põe em caixa alta, e `parseExpr` vira
  `PARSEEXPR`.
- **Um salto animado precisa de um salto seco no fim.** Depois da animação, a primeira rolagem que não vem do
  trackpad voltava à seção, mesmo segundos depois: o SwiftUI refaz a animação até o alvo que o `ReadingTracker`
  já tinha soltado. Ele agora repete o salto sem animação antes de soltar, se o aluno não rolou nesse meio
  tempo. `parsersLibrary` confere. Repetir o movimento no teste até ele ficar esconde o defeito.
- **Rótulo de aresta mora na aresta, e a posição dele depende do desenho.** No autômato de doze estados, o
  mesmo `labelAt` que serve aos cartões cai em cima de outra seta quando os estados viram discos, porque a
  aresta fica mais comprida. `ExpressionAutomaton` tem uma tabela por disposição (`wideLabels`, `discLabels`,
  `tallLabels`); mudou um estado de lugar, fotografe as três.
- **Zero conflitos não prova a precedência.** `%left '+' '*'` numa linha só cala os quatro conflitos e calcula
  `1 + 2 * 3` como 9. Teste de tabela com precedência confere também a árvore, e não só `conflicts.isEmpty`.
- **O símbolo inicial aumentado se chama `S'`.** Com o nome tirado do inicial, ele virava `E'`, que o capítulo
  de LL(1) já usa para o resto da soma.

## Figuras passo a passo (dezembro de 2026)

- **O rastro de uma figura é outro programa, e envelhece longe do texto.** Cada um em `ParsersCore`
  (`EarleyTrace`, `GLRTrace`, `CombinatorTrace`…) tem em `FigureTraceTests` uma segunda opinião: o motor em
  JavaScript, o código do capítulo ou o gabarito de um exercício. Rastro novo entra com a dele.
- **Função local dentro do `Canvas { }` é `nonisolated`** e não alcança o que é da tela. Calcule antes, ou
  use `Path` numa view.
- **`.position()` propõe à peça o tamanho do `ZStack` inteiro.** Um botão com `maxWidth: .infinity` cobre a
  figura. Dê `frame(width:height:)` à peça antes de posicioná-la.
- **`defaultValue` de uma `PreferenceKey` com valor que não é `Sendable` precisa ser `static var` calculada.**
- **`Text("\(numero)")` formata pelo idioma do sistema, não pelo do curso.** Um contador usa
  `formatted(.number.locale(app.language.locale))`, e a mensagem do passo também.
- **Legenda que manda clicar é promessa.** "Clique num ramo" estava na pilha em grafo antes de o ramo
  responder ao clique. Leia cada legenda com a figura aberta e faça o que ela diz.
- **Exemplo de enunciado roda contra a solução.** `f(x, y)` ficou meses no `posfixo`, que recusa espaço. Entrada
  e saída moram em `exemplos`, no exercício, e `solutionReturnsWhatTheExamplesSay` confere cada linha.
- **`<ol>` saía com marcador, e não com número**, até o `RichText` do `LearnCore` ganhar `orderedList`. Bloco novo
  no `RichBlock` entra também no `minimumWidth` do Parsers e na medida das tabelas do SQL.
- **Célula de cabeçalho de tabela perde o `<code>`**, porque passa por `RichText.plain`. Ponha o trecho de código
  na coluna ao lado.
- **Dá para clicar numa figura num teste.** `window.sendEvent` com `leftMouseDown` e `leftMouseUp` só chega ao SwiftUI
  depois de `window.orderBack(nil)`; sem isso nem os botões respondem, e o teste não prova nada. Clique primeiro num botão
  comum, como controle, e não fixe `figureStep` numa figura em que o clique muda o passo. Figura com link pede um
  `OpenURLAction` no ambiente: sem ele, o `parsers://` vai para o sistema, que abre um alerta na tela do Mac.

## Exercícios com código pronto (dezembro de 2026)

- **O `prelude` de um exercício roda no mesmo escopo do `scanner.js` e do corretor.** Uma função chamada `mostra`,
  `descreve` ou `grudenta` toma o lugar da que já existe lá, e o erro aparece longe. Ele também não passa pelo Sucrase:
  é JavaScript puro, e os tipos vão em `dts`.
- **O que o aluno chama e não está no editor aparece no painel**, em "Já vem pronto". Nome novo no `prelude` pede linhas
  curtas: a tabela cabe sem rolar com até 37 caracteres.
- **A saída de `exemplos` é texto, como o playground escreve o valor**, e não a lista ou o objeto em JSON. Com outro tipo,
  o arquivo inteiro deixa de ser lido.
- **O esperado de um exercício que repete uma figura sai do motor da figura.** `TableExerciseTests` refaz cada teste do
  módulo "Tabelas e autômatos" assim, e compara a tabela pronta com a dela. Mudou a numeração ou a notação da figura,
  ele falha.
- **Código inicial sem memória também precisa terminar.** No `packrat`, doze parênteses estouram o limite de 500 mil chamadas
  e a falha vira tempo esgotado, que não ensina nada. O teste mais fundo tem oito.
- **Todo exercício de expressão testa dois operadores do mesmo nível, nas duas ordens.** Sem `8/4*2`, `8/4/2` e `2+8-3`,
  um parser que agrupa à direita ou que dá um nível a cada operador passava. `LevelWrongAnswers.swift` guarda as respostas
  erradas; antes de acrescentar uma, confira que o valor dela muda mesmo: `*` mais forte que `/` só aparece em `2*6/3`.
- **Uma regra que vale para vários operadores tem um teste para cada vizinho.** As comparações que não encadeiam eram
  testadas só com `<` e `<`, e `1 < 2 <= 3` passava; o `%` só aparecia sozinho, e `7 + 5 % 3` dava 0. Antes de dar por
  pronto um exercício novo, gere defeitos na solução (trocar um número da tabela, tirar um operador do conjunto, `while` por
  `if`, apagar uma linha) e veja quais passam. `NeighbourWrongAnswers.swift` guarda um de cada família.
- **Entrada recusada sem `pos` nos testes significa que o enunciado não diz onde o erro fica.** É o caso do JSON e da faixa
  invertida do regex: pôr a posição ali reprovaria uma solução certa.
- **O teste que manda aninhar fundo roda no fio principal.** Os fios dos testes têm 512 KB de pilha, e `CombinatorTrace` com
  um texto cheio de parênteses encerra o processo com o sinal 10. Marque o teste com `@MainActor`.
- **O que se digita pode ter o nome de um terminal.** As tabelas chamam o fim da entrada de `$` e um número de `num`, e
  `1 $ 2` e `num` eram aceitos. `term`, no lexer do guia, põe aspas nos dois antes de consultar a tabela. O teste
  `theTablesGiveTheVerdictOfTheGrammar` compara as tabelas com um parser escrito à mão, com texto sorteado.
- **No JavaScript, `src[i]` é meia letra.** Um emoji virava dois tokens com metade do caractere cada um, e a figura mostrava um
  erro de JSON. O token inválido leva o caractere inteiro, pelo `Intl.Segmenter`.
- **A gramática também diz o que não cabe, e cada ausência pede um teste.** Das 195 respostas erradas tentadas em
  dezembro, 116 passavam, e a maior parte aceitava o que a gramática não tem: espaço, sinal, ponto decimal, zero à
  esquerda recusado, `==`, aspas simples, `=` dentro da expressão, `;` vazio. Leia a gramática linha por linha e pergunte o
  que outra linguagem aceitaria ali. `RequirementWrongAnswers.swift` guarda uma resposta para cada.
- **Todo teste de espaço em branco usa também a quebra de linha e a tabulação, antes do operador.** Com espaço comum, quem
  pula só `' '` passa; com a quebra depois do operador, o `skipWs` do operando esconde o erro.
- **"Até nada mudar" precisa de uma entrada com mais passadas que regras.** Com as gramáticas de sempre, uma passada por
  regra bastava. `S: A; A: B; B: S c |` pede cinco, com quatro alternativas.
