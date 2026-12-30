# Gotchas do curso de TCP

O que custou tempo no curso de TCP (parte disso quando ele ainda era um app separado) e a regra
que evita repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## JavaScriptCore

- **`const` e `let` no topo de um script não viram propriedade do objeto global.** O
  `context.objectForKeyedSubscript("__net")` devolvia `undefined` e toda simulação falhava com
  "undefined is not an object", embora o Node (`vm.runInContext`) achasse o nome. Regra: o que
  o Swift lê pelo objeto global é declarado com `var` (veja `Resources/tcp/js/net.ts`).
- **O formato da pilha de exceção muda entre motores.** O JavaScriptCore escreve
  `route@user/router.ts:6:27`; o V8 escreve `at Router.route (user/router.ts:6:27)`. O
  `describeCrash` aceita os dois, porque o motor também roda no Node para testes rápidos
  (`node tools/tcp/check.mjs <checkpoint>`, `node tools/tcp/sim.mjs`).

## TCP e IP

- **`x >>> 32` em JavaScript não zera o número**: o deslocamento é tomado módulo 32. A rota
  `/0` precisa de caso à parte, tanto no roteador de referência quanto no do motor.
- **Quem escreve tudo e fecha antes do handshake manda o FIN junto com o último segmento.** No
  cenário de perda, ana já está em FIN_WAIT quando retransmite o 1001. Não é defeito.
- **O receptor do CS 144 não manda atualização de janela quando a aplicação lê.** Com a janela
  em zero, quem descobre que ela abriu é a sondagem de 1 byte do emissor, a cada RTO e sem
  recuo exponencial. O cenário "Janela cheia" mostra isso de propósito.

## SwiftUI

- **Uma tela que não rola define a altura mínima da janela, e o SwiftUI mede essa altura na
  largura mínima da coluna.** Na Rede de bolso, o subtítulo do cabeçalho tinha `fixedSize`
  vertical. A 560 pt, com o seletor de cenário ao lado, ele quebrava em muitas linhas, a altura
  mínima passava da janela, e a janela inteira era centralizada: a barra lateral e o inspetor
  subiam para baixo da barra de ferramentas junto com a tela. Para achar a causa, troque a tela
  do meio por um `Color` e veja se as outras colunas voltam ao lugar. Texto em tela fixa leva
  `lineLimit`, nunca `fixedSize` vertical: o `ScreenHeader` limita o subtítulo a 3 linhas, empilha
  os controles quando ele não cabe nelas, e mostra o texto inteiro na dica.
- **`scrollTo` não enxerga `.offset`.** O `ScrollViewReader.scrollTo` rola até a posição de
  layout da view com o id. `.offset` só desenha a view em outro lugar, sem mudar o layout: um
  marcador "agora" posicionado com `offset` deixava o diagrama de sequência sempre no topo. Para
  marcar um ponto dentro de um conteúdo rolável, use um espaçador de verdade
  (`Color.clear.frame(height:)`) antes do marcador.
- **Legendas com `fixedSize` alargam a tela inteira.** Quatro rótulos com `fixedSize()` numa
  `HStack` passaram da largura da coluna, e a tela do Emissor ficou mais larga que a janela, com
  o título cortado à esquerda. Legenda com mais de dois itens vai numa `Grid` de duas colunas.
- **`toolbarBackgroundVisibility(.hidden)` desliga o efeito de borda da rolagem.** No macOS 26 o
  "fundo" da barra de ferramentas é o próprio efeito de borda. Escondido, o texto de qualquer
  tela que rola passa por baixo do caminho na barra, sem desfoque nenhum. O painel da direita
  continua de altura total e translúcido sem esse modificador: basta o `.inspector` no
  `NavigationSplitView`. O `measuresPane` põe a borda `.hard`.
- **`WindowGroup` sem `id` abre o app sem janela depois de uma atualização.** Sem `id`, o
  identificador que o macOS guarda para restaurar a janela vem do tipo da view, com todos os
  modificadores da cena. Um modificador novo muda o tipo; no lançamento seguinte o macOS
  "restaura" uma janela com o nome velho, o SwiftUI não a reconhece, e nenhuma janela abre (o
  registro mostra `has no restoredWindow, skipping ordering`). O Learn Things tem
  `WindowGroup("Learn Things", id: "main")` e ainda registra `ApplePersistenceIgnoreState`
  (`LearnThingsApp.swift`); não tire nenhum dos dois.
- **A margem de números do editor fica fora da rolagem.** Como `NSRulerView`, com rolagem
  horizontal, o texto do `NSTextView` era desenhado também por baixo dela, e uma margem
  transparente deixava o código aparecer por cima dos números. Agora ela é uma view ao lado da
  rolagem (`LineNumberGutter`, no `LearnUI`); o fundo `Theme.panel` e o fio à direita vêm da
  paleta do curso (`Sources/TCPUI/CodePalette.swift`).
- **Cores.** Toda cor de texto sai do `Theme`, com versão clara, escura e de alto contraste
  (`Color.adaptive`, no `LearnUI`). Os pares foram medidos contra os fundos reais da janela
  (#2E2E2E) e dos cartões (#3C3C3C) no escuro, e contra o branco no claro: 4,5:1 no mínimo.
  `Theme.tertiary` não passa sobre cartões: texto que informa algo vai em `Theme.secondary`.

## Motor da rede

- **Um mapa de "quem ouve na porta" guarda uma lista, não um fluxo.** Com `listeners.set(port,
  this)`, o segundo fluxo para a porta 80 tomava o lugar do primeiro e os dois SYNs caíam no
  mesmo servidor; os dados de ana nunca chegavam. Só apareceu quando um cenário (Hora do rush)
  pôs dois clientes na mesma porta. Cada SYN vai para o fluxo do cliente que o mandou.
- **A conexão desiste quando passa de `MAX_RETX`, ou seja, depois da 9ª retransmissão.** A
  mensagem dizia "8 retransmissões"; agora ela conta as que de fato saíram.
- **Perda "aleatória" precisa ser a mesma em toda execução.** Os desafios sorteiam a perda por
  um hash do número do quadro (`chance(v.id)` em `net.ts`), nunca por `Math.random`: assim o
  resultado do aluno e o da referência são comparáveis, e o teste de prazo não pisca.
- **Resposta a HEAD não tem corpo, mas tem o Content-Length do GET.** O `webApp` escrevia o
  corpo para qualquer método, e ninguém notou porque o leitor do cliente só olha a resposta. Agora
  o `webApp` para depois dos cabeçalhos em HEAD (inclusive na rota chunked), e o
  `HTTPMessage.parse(_:answering:)` precisa saber o método do pedido: sem ele, um
  `Content-Length: 231` sem nenhum byte depois vira "corpo incompleto". Rota nova no `webApp`
  passa pelo `respond` ou confere `head` antes de escrever o corpo.
- **A rede, os desafios e o Cliente HTTP rodam só as peças que passaram (`NetworkLab.mine`).**
  Rodavam toda peça começada (`started`), com o código do editor: uma edição pela metade derrubava
  a rede, e um desafio contava como vencido com uma peça que não passava nos testes. "Em
  construção" no mapa continua sendo a peça começada que ainda não passou; o que roda é a
  regra do `gotchas.md` (Progresso).

## Testando o curso por fora

- **Clicar numa linha da barra lateral com o app em segundo plano não a seleciona** (o
  AXPress cai na célula, e o `List` ignora). Para abrir uma tela num teste, use
  `./build.sh run -route tcp/sender` (ou `tcp/network`, `tcp/challenges`, `tcp/http-client`,
  `tcp/checkpoint:<id>`, `tcp/reading:<id>`). `-scenario <nome>` e `-step <n>` abrem a Rede e
  o Emissor num cenário e num passo; no Cliente HTTP, `-scenario` escolhe o pedido.
- Para conferir uma aparência sem mexer nos Ajustes do Sistema, some `-appearance light`
  (ou `dark`, `light-hc`, `dark-hc`) aos argumentos. `-AppleInterfaceStyle` não funciona.
- O progresso fica em `~/Library/Application Support/LearnThings/tcp/`, um arquivo por idioma
  (`progresso.json` em português, `progress-en.json` em inglês), e é de quem usa o app: não
  apague nem escreva nele para testar. `-test starter|solution|<arquivo.ts>` roda os testes do
  checkpoint aberto (ou os desafios, ou "Minhas peças" na rede) com o progresso num arquivo
  temporário em `$TMPDIR/LearnThings`. É o jeito de ver o painel de testes, a fita e os desafios
  vencidos sem clicar em nada.
- `-window LxA` abre a janela num tamanho, nunca abaixo do mínimo dela. Redimensionar por
  AppleScript pede permissão de acessibilidade, e `-"NSWindow Frame …"` não é lido. O tamanho
  é aplicado em `NSWindow.didUpdateNotification` (`LaunchWindow`): com `open -g` (app em segundo
  plano) a janela nunca vira a principal e `didBecomeMain` não chega.
- Uma captura feita enquanto o JavaScriptCore ainda roda (`-test` com espera curta) pode sair
  sem os ícones da barra lateral. Espere uns segundos a mais antes de fotografar.

## Janela mínima

- **Um `.frame(minWidth:minHeight:)` menor que o mínimo real do conteúdo não encolhe nada: o
  conteúdo fica do tamanho que precisa, centrado, e a janela corta os dois lados.** Era assim
  que o título da Rede de bolso ia para baixo da barra de ferramentas. Para descobrir o mínimo
  real, tire o `frame` e abra com `-window 100x100`: a janela para no mínimo que o SwiftUI
  calculou. A largura mínima do curso sai das três colunas (270 + 560 + 330).
- **A barra lateral abre na largura mínima dela, não na ideal.** Com mínimo de 230 pt, "O que
  um TCP real tem a mais" (182 pt de texto) saía cortado em português. O mínimo é 270 pt
  (ideal 288, a medida do app de referência): dá folga para o título mais longo dos dois
  idiomas. Título novo mais longo que esse pede conferir de novo.
- **`ScreenHeader` empilha título e controles quando os dois não cabem lado a lado**, além do
  `stacksBelow` fixo, que foi calibrado no português: em inglês "Sender & Retransmission" é
  mais longo e saía cortado com a barra lateral mais larga. A conta usa a largura do título
  inteiro (medida num `Text` escondido com `fixedSize`) mais 16 mais a dos controles. O
  `HStack` não pode ter `Spacer` no meio: são dois espaços de 16, e a conta errava por 16 pt.
- **`ViewThatFits` numa tela que não rola mede a altura mínima com uma variante e desenha
  outra.** O mesmo vale para `layoutPriority` com `frame(minHeight:idealHeight:)`: o vizinho
  é subestimado e a tela estoura. Nas telas fixas (Rede, Emissor) a altura do palco é uma
  conta sobre a altura da janela, lida num `GeometryReader` na raiz. Dentro de um `ScrollView`
  o `ViewThatFits` é seguro.
- **Para escolher entre duas arrumações pela largura, meça com `onGeometryChange` e compare com
  um número.** `ViewThatFits` decide pelo tamanho ideal, e um subtítulo longo ou outro
  `ViewThatFits` aninhado fazem o ideal passar de qualquer janela (cabeçalho das telas, mapa da
  Visão geral).
- **Um desenho com posições fixas não encolhe: abaixo da largura de projeto ele é reduzido
  inteiro** (`ShrinkToFit`), em vez de deixar os cartões saírem do palco.
- **Rodapé da barra lateral em `safeAreaInset` deixa a última linha da lista aparecer por baixo
  dele quando a janela é baixa.** Lista e rodapé num `VStack`, com um fio entre os dois.
- **`backgroundProminence` não chegava às linhas de um `List` com seleção, e no claro as cores
  das etiquetas ficavam ilegíveis sobre o azul do sistema.** A lista de eventos desenha a
  própria seleção com um véu (`Theme.selection`) em `listRowBackground`. Na barra lateral, os
  contadores levam `rowTint`, que fica branco na linha selecionada.

## Verificando os exercícios

- **Solução que passa não prova que o teste presta.** `WrongAnswerTests` troca um trecho da
  solução por um erro plausível e exige que algum teste falhe. Ao mudar a solução, o teste
  avisa que o trecho sumiu; ao criar um teste novo no curso, acrescente a resposta errada que
  ele pega.
- **`navigationSplitViewColumnWidth` só vale na raiz da coluna.** Estava na `List`, dentro de
  uma `VStack` com o rodapé, e era ignorado: numa primeira abertura a barra lateral saía com
  144 pt e os nomes cortados. Em máquina com estado salvo o defeito não aparece; foi visto na
  VM, com o app aberto pela primeira vez.
- **Zerar o progresso também esquece o que está em memória.** As sessões abertas e os
  resultados dos Desafios com as peças do aluno (`ChallengeBoard.forgetMine`), senão a tela
  continua mostrando o veredito de um código que não existe mais.
- **Capturas são PNG, não JPEG.** JPEG não tem transparência, e os cantos arredondados da
  janela saem com um fundo branco em volta. As do README têm 1440 px de largura (`sips -Z
  1440` sobre a foto Retina de 2880 px, que passava de 1 MB). Argumentos que já serviram para
  fotografar o curso: `-route tcp/sender -scenario perda -step 64`, `-route tcp/network
  -scenario perda -step 30`, `-route tcp/challenges -test solution`, `-route
  tcp/reading:conexao`, `-route tcp/http-client -scenario http-binary` (ou `http-chunked`).
  Tire a pasta de progresso da VM do caminho antes, senão o português aparece com contadores
  que o inglês não tem. Com a tela da VM dormindo, a janela não aparece: mexa o mouse antes e
  deixe um `caffeinate -d` rodando.
- **Na VM, a captura em sequência falha a cada duas vezes** ("could not create image from
  window"): o `winid` acha a janela do app que acabou de fechar. Tente de novo até umas seis
  vezes, com um segundo de intervalo.
- **Confira também com "Aumentar contraste" do sistema ligado**, não só com `-appearance
  light-hc`: o azul da seleção escurece e a borda suave de rolagem some. Ícones e selos com
  cor na barra lateral usam `rowTint`, que fica branco na linha selecionada
  (`backgroundProminence == .increased`). Um cabeçalho fixo acima da lista é `safeAreaBar` com
  borda dura: como `safeAreaInset`, a lista rolava por baixo dele e os textos se sobrepunham.
- **No escuro com "Aumentar contraste"**, o sistema deixa texto e ícone da linha selecionada num
  azul-claro apagado. Todo rótulo de linha da barra lateral leva `whiteWhenSelected()`, e o
  ícone também: ele não herda o estilo do `Label`, nem obedece a `.tint`. Fora da seleção o
  modificador não mexe em nada, para a cor do sistema continuar valendo. Só se vê com o
  sistema da VM no escuro; `-appearance dark` sozinho mostra o mesmo defeito.

- **Antes de fortalecer um teste, veja se a variação não é equivalente à solução.** No `TCPSender`,
  calcular a borda da janela a partir de `next` quando nada está pendente passa em tudo porque, sem
  pendentes, `next` e `acked` são iguais. Na `NetworkInterface`, não apagar o pedido respondido
  também não muda nada: ele vence bem antes da entrada do cache.
- **Uma janela que encolhe só pega erro se sobrar dado o bastante.** `slice(0, -5)` sobre 4 bytes
  dá vazio e o erro passa; o teste escreve 20 bytes para o espaço negativo mandar alguma coisa.

## Dois idiomas

- **O idioma inicial sai de `Locale.preferredLanguages` (`AppLanguage.resolve`), e dá para
  testar sem mexer nos Ajustes:** `-AppleLanguages '(pt-BR)'` nos argumentos muda os idiomas
  preferidos só daquela execução. Sem `appLanguage` gravado e sem `-lang`, com o português
  primeiro na lista, o app tem que abrir em português.
- **O mesmo texto em inglês é mais comprido e empurra a barra de ferramentas.** Na janela
  mínima, "Run Tests ⌘↩" ia para o menu de excesso (`»`); em português era o caminho
  "Construa sua pilha › …". Confira a janela mínima nos dois idiomas, e quando a coluna do
  meio é estreita o caminho mostra só o título, até um teto de largura (`PathBar`). A
  barra de ferramentas guarda a largura que o item tinha: quando a janela cresce de novo, o
  caminho voltava cortado ("Cons… › 3 ·…"). O `.id` muda com o teto, para o item ser medido de
  novo. Para ver, abra na janela mínima e depois sem `-window 100x100`, ou clique no botão
  verde.
- **`\b` do Regex do Swift usa limites de palavra do Unicode, e `app.t(` não tem limite entre o
  ponto e o `t`** (como em "e.g"). O teste que lê os pares `t("inglês", "português")` do
  código achava zero pares. Use uma classe explícita (`[.\s(]t\(`, em `ContentParityTests`).
- **`Regex` não é `Sendable`:** uma `let` global com regex não compila nos testes em Swift 6.
  Use uma propriedade computada.
- **O texto fixo das telas não está no Swift.** Desafios em `<lang>/challenges.json`, nome e
  resumo dos cenários da Rede e do Cliente HTTP em `<lang>/scenarios.json`, os parágrafos da
  Visão geral, dos Desafios e do Cliente HTTP em `<lang>/screens.json`, e o papel de cada peça no
  mapa da pilha (`role`) e o capítulo que a explica (`chapter`) no `checkpoint.json`. O prazo de
  cada desafio está nos dois `challenges.json` e o `Challenge.verdict` o usa:
  `screenTextsMatchAcrossLanguages` exige o mesmo número nos dois. Cenário novo no `net.ts` pede
  texto num dos dois arquivos, senão `everyEngineScenarioHasItsText` falha. No Swift fica o que
  depende do estado (contadores, vereditos, o "Desafio: " antes do resumo) e os rótulos da
  interface.
- **A solução vem de `Resources/tcp/js/stack.ts`, que é um só para os dois idiomas.** Os
  comentários dentro de um checkpoint vão em pares `// en:` e `// pt:`; `CheckpointBook.section`
  deixa só a linha do idioma. Comentário sem etiqueta aparece igual nos dois.
- **As leituras desenham tabelas de Markdown**, com `|`. Um `|` dentro de uma célula quebra a linha:
  escreva a conta de outro jeito. O tópico em "HTTP do zero" que diz o contrário é mais velho que elas.
- **A nota de uma figura também é uma afirmação.** O texto de `window-fills` dizia que, com o aviso de
  janela, o maior silêncio caía para 145 ms. O modelo dá 834: ana manda o byte 2501 como sonda, web o
  descarta porque a fila está cheia, e os 499 bytes seguintes esperam atrás desse buraco até o RTO. O
  Linux escapa porque a sonda dele não leva byte novo (vai com seq `SND.UNA − 1`). Todo número que um
  capítulo ou uma nota cita tem uma linha em `ExchangeTests`, `RealModelTests` ou `RealFigureTests`.
- **`isClosed()` não é `isFinished()`.** O emissor que punha o FIN no primeiro segmento só porque o fluxo
  já estava fechado, com bytes ainda por mandar, passava em todos os testes do `sender`: em nenhum deles
  um fluxo fechado precisava de mais de um segmento. O teste "FIN só depois do último byte" fecha antes do
  primeiro `push` e manda 2.500 bytes.
- **`x >>> 32` é `x >>> 0`.** Só os 5 bits de baixo do deslocamento contam, então a rota /0 compararia o
  endereço inteiro. A figura `prefix-match` mostra isso, e o `PrefixCheck` é conferido contra o motor.
- **Uma figura com `.animation(value:)` sai na foto no meio do caminho** quando o estado muda no
  `onAppear`. Com `\.figureStep` presente, passe `nil` como animação.
- **Os casos de um seletor não aparecem na foto**, só o inicial. Troque o valor do `@State`, fotografe e
  volte com `git checkout`. Fotografe também o último passo: só nele o relógio de `time-wait` chega a
  60.042 ms, e saía cortado a 388 pt.
- **O arrasto de um ponto se mede no gráfico, e não no ponto**, que anda junto com o dedo. `PlotArea` já dá
  nome ao espaço de coordenadas (`PlotScale.space`).
- **Peça a mais entra em `Part.beyond`, e não no livro do TCP.** O "n de 6 peças são suas", a barra de
  progresso e o "A pilha está completa" contam o livro inteiro: três peças opcionais nele fariam um
  curso acabado voltar a 6 de 9. `requiredPieces` é o que conta, e `networkBooks` diz quais peças
  rodam na rede. Sem ele, a rede anunciaria como "Suas" um checksum que ninguém chama.
- **O quadro que espera na fila só vira evento quando sai dela.** A tela anima do `send` até o `arrive`:
  com o `send` na hora em que ele entrou na fila, 11 quadros atravessariam a wan juntos e cada vez mais
  devagar. O descartado registra os dois eventos na hora.
- **Repetir a perda com o mesmo `inFlight` não prova que o segundo corte não houve**, porque a metade dá o
  mesmo número. O teste "Os repetidos seguintes são da mesma perda" muda o valor no meio.

## HTTP do zero

- **As peças do HTTP se chamam pelo nome global** (`RequestParser` usa `Headers` e
  `parseRequestLine`, `HTTPConnection` usa `RequestParser` e `ResponseWriter`). Exportar a
  peça do aluno não basta: sem `__useHTTP(mine)`, que reatribui esses nomes em `http.ts` antes
  da execução, só a peça mais de fora seria dele e o resto continuaria a referência. Os testes
  nunca chamam `__useHTTP`: lá cada peça roda isolada, contra as de referência.
- **O `MarkdownText` do curso não desenha tabela nem lista numerada.** Só parágrafo, `## `,
  `- ` e bloco de código. Uma tabela comparando TCP e UDP virou bloco de código alinhado à mão,
  e as listas numeradas viraram tópicos. O renderizador de leitura é o mesmo nos capítulos e
  nas leituras dos checkpoints.
- **`Headers` guarda o nome em minúsculas**, então a resposta sai com `content-length:` e o
  trailer com `x-content-length:`. É válido (nome de campo não diferencia maiúsculas), mas
  um teste que compare o nome do trailer com `X-Content-Length` falha. Compare em minúsculas.
- **Uma string é um byte por caractere.** A página em português tem acentos, então o servidor
  converte para UTF-8 (`utf8()` em `net.ts`) antes de medir o `Content-Length`. O cliente mostra
  os bytes fora do ASCII como `\xC3\xA1` na resposta crua, e o corpo decodificado embaixo.
- **Resposta errada que só muda a mensagem de erro não é resposta errada.** "Aceitar dados depois
  do fim" no `RequestParser` passava em todos os testes porque o teste de corpo maior que o
  `Content-Length` já lança o erro. Antes de incluir uma variação em `WrongAnswerTests`, veja se
  ela muda algum comportamento observável; se não muda, troque a variação, não o teste.
- **"Partes de mais" na linha de pedido precisa de uma quarta parte depois da versão.**
  `GET /a /b HTTP/1.1` já falha pela versão (`/b`), então quem só olha as três primeiras partes
  passava. O teste ganhou `GET / HTTP/1.1 extra`.
- **O Cliente HTTP não percebia peça editada.** O `NetworkLab` relança pelo `currentKey`, mas o
  `HTTPLab` só mandava o pedido quando não havia nada na tela: depois de editar uma peça, a troca
  velha (da referência) continuava lá enquanto "Quem atendeu" já dizia "sua". O `HTTPLab` guarda
  as peças que geraram a troca (`sentFiles`) e reenvia ao voltar quando elas mudaram (`isStale`).
- **O número relativo precisa da conexão inteira na chave.** O `net.ts` guardava o ISN por `ip:porta`,
  e na "Hora do rush" o servidor atende vários clientes na mesma porta: cada conexão nova trocava o
  ISN das outras e o desenho mostrava seq e ack em bilhões. A chave tem as duas pontas, com direção.
- **Teste que espera um erro não pode aceitar qualquer exceção.** O `attempt` dos testes do HTTP
  tinha um `catch` vazio: uma variável com o nome errado contava como recusa do pedido malformado, o
  teste passava e a mensagem nunca aparecia. O `catch` relança o que `__tests.isMistake(e)` aponta
  (o que o motor lança por um engano no código), e o harness reprova o passo que chamou uma peça que
  o arquivo não define, mesmo que o teste engula o erro.
- **Resultado gravado sem dizer de qual código ele é envelhece calado.** O selo "vencido" dos Desafios
  continuava depois de a peça mudar, e o contador da barra lateral junto. A vitória grava a versão das
  peças (`challengePieces`, um resumo do código); com outra versão ela deixa de contar, e a tela roda o
  desafio de novo ao abrir.
- **"Em voo" do emissor inclui o que ainda não saiu para o fio.** O SYN espera o ARP na interface com o
  temporizador já correndo. O `SenderTrace` contava só os quadros enviados e a tela dizia "nada em voo"
  com o temporizador a 1.000 ms. O `next` agora sai também do `inFlight` do registro, e `unsent` diz
  quanto falta sair.
- **Destino que não responde não é quadro perdido.** No cenário do roteamento o r1 recebe o SYN e nenhum
  descarte aparece. Antes de desenhar o × de perda, procure o evento `drop`; sem ele, escreva "sem resposta".
- **Um laço infinito não deixa pilha.** O Watchdog encerra o contexto e não há exceção para ler. O `net.ts` anota a
  peça do aluno que está rodando (`running`), e a mensagem de prazo a nomeia.
- **Os desafios de rede só usam as peças do TCP.** `NetworkLab.mineInTCP` deixa as do HTTP de fora: elas
  apareciam na lista e mudavam o resumo que invalida uma vitória.
- **O autocomplete explica as peças prontas com os pares `// en:` e `// pt:`.** Um par logo acima de um método
  em `Resources/<curso>/js` vira a documentação dele, e aparece também na solução. Os outros comentários não saem.
- **`"\r\n"` é um `Character` só em Swift.** Contar posições de um pedido com `for c in texto` perde um byte por linha,
  e o corte da figura cai no lugar errado. As figuras do HTTP andam por `unicodeScalars` e contam com `utf8.count`.
- **`(lista, pergunta() ? a : b)` copia a lista antes da pergunta.** Swift avalia a tupla da esquerda para a direita:
  o caminho de `BodyLength` saía sem a última pergunta, com o veredito certo. Chame antes, guarde numa constante, e
  teste o caminho inteiro, e não só o fim dele.
- **Quem finge ser o servidor lê o que é cifrado para ele.** No aperto de mãos com r1 no lugar de web, "cifrada" não
  quer dizer "r1 não vê": a chave foi combinada com ele. `Message.sealed` é "r1 não tem a chave", e não "vai cifrada".
- **O detector de português acusa `é`, `ã` e afins em qualquer texto em inglês**, até em "café" e "brûlée" num exemplo
  de UTF-8. Nos textos em inglês, use outra língua com letras fora do ASCII (`Grüße`).
- **Dois pedidos num pedaço só passam pelo checkpoint `server` sem erro.** Ele fecha depois do primeiro, e a sobra some.
  Isso fica dito na leitura do `request`; quem trata a sobra é o `persistent`. Um teste novo ali desfaria peças resolvidas.
- **Um segmento passa por um quadro novo em cada enlace, e a marca de repetido vai junto.** Contar quadros com
  `retransmit` dobrava as retransmissões dos Desafios. `Simulation.retransmissions` só conta o quadro que saiu da placa
  que tem o IP de origem do datagrama; faça o mesmo em qualquer conta feita sobre `frames`.
- **Uma figura que não cabe alargava o capítulo inteiro.** Um `fixedSize` numa linha de rótulos, com a letra a 150% na
  janela mínima, cortava as duas pontas de todo o texto. Agora o `FigureCard` encolhe a letra do desenho até ele caber,
  sem passar de 100% para baixo. `everyFigureFitsTheNarrowestColumn` mede: as do TCP cabem a 150%, as dos outros
  cursos a 100%. Ele só vê a primeira escolha de cada controle: numa régua, o texto mais comprido vai em `widest`.
- **O RST vem antes do ack.** Na RFC 9293 (3.10.7.4) a ordem é seq, RST, SYN, ack, e um RST encerra ali. O CS 144 só marca o
  erro e segue mandando com RST: o enunciado do `sender` diz onde os dois se separam. Em SYN_SENT, desistir não manda RST (3.10.5).
- **O teste de um valor recusado não pode ter outro motivo para falhar.** `Content-Length: 5abc` vinha com corpo, e o erro
  era o das sobras: quem lia 5 passava. Agora a recusa é cobrada também antes de o corpo chegar.
- **Com menos de quatro segmentos no ar, a perda é timeout.** Não sobram três para repetir o ack. No dente de serra, "perder
  um aqui" com a janela em 1 dizia que ela "cai à metade" e a levava a 2.
- **O enunciado que não diz o que continua funcionando deixa passar quem trava tudo.** `setError` só levanta a bandeira, e
  a fila segue aceitando e entregando bytes: a frase entrou no enunciado, e o teste "Error flag" escreve e lê depois do
  erro. O `infiniteLoopTimesOutOneTestOnly` precisa de um teste que nunca chame `pop`.
- **`Content-Length` vazio é erro, e não zero.** `Number('')` é 0, e `parseInt` lê `5.0` e `5abc`. Os testes cobram `''`,
  `0x5` e `5.0`, sem corpo na sequência.
