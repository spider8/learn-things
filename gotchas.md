# Gotchas

O que custou tempo no app e a regra que evita repetir. O que é de um curso só está em
`docs/gotchas/<curso>.md`: leia o do curso em que vai mexer.

## Módulos

- **TCP, SQL e Parsers têm cada um o seu `CourseModel`, `ContentView`, `Route`.** Não
  colidem porque são `internal`. Nos quatro `Route` (os três e o do `CodeUI`) a Visão geral do
  curso é `.overview`, com a chave `"welcome"` de antes: é a gravada no progresso e a do
  `-route`. As Boas-vindas são só as do app (`library`). O que for `public` no `LearnUI` ou no
  `LearnCore` não pode ter o nome de algo que um curso declara: um `Color(hex:)` interno no `LearnUI` e outro em cada curso compilava, até o do
  `LearnUI` virar público. Antes de tornar algo público, `grep` o nome nos seis módulos.
- **O `Theme` e a `TokenPalette` são do `LearnUI`; cada curso os estende com o que tem de seu.**
  No `LearnUI` fica só o valor igual em todos os cursos que o usam; `accent`, `track` e
  `screenTitle` ficam nas extensões. Um membro com o mesmo nome no `LearnUI` e numa extensão
  compila e o do curso vence sem aviso. Para mudar um valor num curso só, tire-o do `LearnUI` e
  ponha-o na extensão de cada curso que o usa.
- **O que o `RustUI`, o `GoUI` e o `ShellUI` usam do `CodeUI` é `package`, não `public`.** Uma
  tela, um tipo ou um `init` novo do `CodeUI` que um curso precisa chamar pede `package` no tipo,
  no `init` e no `body`; sem isso o erro aparece só no módulo do curso. `package` não é
  `public`: nada disso vaza para fora do pacote.
- **O `PieceUI` tem as telas de checkpoint e de leitura dos cursos de peças, e o curso entra por
  `PieceCourse`.** O `CourseModel` do curso dá as partes (`PiecePart`: livro, leituras e os
  textos do fim de cada uma), a ação a mais do checkpoint ("Ver na rede"), o desenho acima dos
  passos (a fita do Reassembler) e o que guarda além do comum, nos `extras` do progresso. O
  `PieceUI` já declara `Theme.accent`, `screenTitle(_:)`, `Pill`, `EmptyState`, `CodeBox` e
  `RulesBox` como `package`: o curso que o importa não os declara de novo.
- **Um módulo que declara um tipo com o nome de um do `CodeCore` não pode importá-lo inteiro.**
  Durante a migração o `GoCore` ainda tinha `Course` e `Diagnostic` próprios: dentro dele os
  dele valiam, mas no `GoUI` os dois nomes colidiam. Importe só o que precisa
  (`import struct CodeCore.ProcessResult`) até o tipo antigo sumir.
- **Texto que muda de um curso de programação para outro vai no `CourseSpec`, e não num `if`.**
  Os padrões são os de uma linguagem compilada (Rust e Go); o Shell troca quase todos. Antes de
  escrever "rustc", "go" ou "bash" numa tela do `CodeUI`, procure o campo do `CourseSpec`.
- **`HighlightKind` é a soma dos papéis das seis linguagens.** O `switch` da paleta de cada curso
  tem `default: text` para os papéis que a linguagem dele não produz. Um papel novo num realce
  precisa de cor na paleta daquele curso, senão sai na cor do texto sem aviso do compilador.
- **Testes que leem o código-fonte dependem do nome da pasta.** O teste de frases da interface do
  TCP procurava `Sources/BuildYourTCP`. Renomeou a pasta, procure o nome antigo nos testes.

## Linha de comando, idioma e ajustes

- **Um curso não lê argumentos do `UserDefaults`.** Os apps avulsos liam `-test`, `-anchor`,
  `-scenario`… cada um por conta própria. Agora o app lê a linha de comando uma vez
  (`LaunchOptions`, no LearnCore) e a passa a `CourseEntry.open`. Um argumento novo vira um campo
  ali, com um caso em `LaunchOptionsTests`, e o curso o lê do `launch` que recebeu.
- **O idioma, a escala do texto e o `locale` são postos no ambiente pelo app, uma vez.** Um curso
  que os injeta de novo na raiz dele cria uma segunda fonte, que pode divergir da do app. O curso
  guarda o idioma no modelo, que muda em `setLanguage`.
- **Idioma não vai num `@State`.** O laboratório do cursor do Parsers guardava o idioma no
  `@State` e escrevia as mensagens de erro já traduzidas: depois de trocar o idioma no menu, a
  linha do registro ficava metade num idioma, metade no outro. O que já está na tela e depende
  do idioma é guardado como dado (`CursorLab.Failure`) e traduzido ao desenhar.
- **O `.id` de uma tela não leva o idioma.** A tela era refeita a cada troca, e iam junto o passo de cada figura, o
  deslizante e o que o aluno tinha digitado. A leitura é a mesma nos dois idiomas, com os mesmos blocos na mesma
  ordem; o editor de código, que tem um texto por idioma, recebe `document:`. O `LanguageTests` abre cada leitura
  num idioma, troca, e compara com a tela aberta no outro.
- **O `id` de um grupo da barra lateral não é o título.** O título muda com o idioma, a lista inteira era refeita, e a
  `NSOutlineView` lançava uma exceção no meio do layout: trocar de idioma fechava o Parsers. O id é a primeira tela.
- **O exemplo escolhido numa figura é a posição dele, e o digitado é um `String?`.** O texto do exemplo num `@State` fica
  no idioma de antes, e um `.id(lang)` para consertar isso apaga o que o aluno digitou.
- **O que não tem idioma passa de um progresso para o outro na troca** (`switchFile(to:keeping:)`): a cena do Projetor, a
  página do navegador, as peças em uso. O que o aluno marcou e não respondeu vai pela sessão (`takeOver(from:)`).
- **`AppLanguage.current` é só para quem não tem a quem perguntar** (o SQLCore, nas mensagens do
  PostgreSQL). É o app que o escreve. Antes ele relia o `UserDefaults`, onde o `-lang` vence a
  escolha gravada: com `-lang en`, trocar para português no menu não o mudava.
- **As chaves dos ajustes gravados são as dos apps avulsos.** `textScale` e `showInspector`
  estão em `SettingsKey`; trocar o nome faz o aluno perder o que escolheu.

## Menus

- **A barra de menus não aceita uma lista de menus de tamanho variável.** `CommandMenu` dentro de
  `ForEach` não compila em `Commands`. Os menus próprios de um curso (`courseMenus`) têm dois
  lugares fixos no app; um terceiro pede um terceiro `if`.
- **Os menus de um curso saem do estado dele, e não do foco.** O app lê `CourseHost.screenMenu` e
  `courseMenus` dentro de um `Commands`. Um `focusedSceneValue` só chega à barra com o app na frente: em
  segundo plano o menu Exercício ficava apagado. Fora da tela do exercício o menu tem um item desligado,
  para o ⌘↩ passar ao editor ou ao botão da tela. Um menu desligado nunca deve ganhar um item ligado com
  o mesmo atalho de outra tela.
- **O `NSMenu` do SwiftUI só refaz os itens quando o menu abre, e com o app em segundo plano o atalho
  dispara o item velho.** Medido num app de teste: o item do ⌘] guardava a página em que o menu tinha
  sido montado. Por isso a ação de um item procura o item de agora (`MenuContent.current`).
- **⌘[ e ⌘] têm um dono só: dois itens fixos do menu da tela, sempre ligados, que perguntam a vizinha ao
  curso na hora da tecla** (`CourseHost.step`). O atalho já morou também no botão da barra, e a barra demora
  a trocar o botão: medido num app de teste, logo depois de mudar de tela a tecla caía no botão da tela
  anterior (abria a vizinha dela, ou a própria tela aberta, e parecia morta) ou em nenhum. Um item que
  desliga na última página, muda de atalho ou só existe em algumas telas fica velho do mesmo jeito.
- **Um bloco de `Commands` aceita dez itens.** O décimo primeiro dá "extra argument in call", que não
  fala em limite. Agrupe os novos num `Commands` próprio (`EditorCommands`).

## Editor de código

- **Dois `NSTextView` na mesma janela dividem o desfazer.** Sem `undoManager(for:)` no delegate vale
  o `UndoManager` da janela, e o ⌘Z num cartão do SQL desfazia o que foi digitado em outro. Cada
  `CodeEditor` tem o seu, no `Coordinator` (teste: `undoStaysInItsOwnEditor`). Um editor novo em
  AppKit precisa do mesmo.
- **O `NSTextView` junta num passo só do ⌘Z toda digitação contígua**, com linha nova, pausa e Executar no meio:
  um ⌘Z levava tudo o que o aluno escreveu desde que abriu o arquivo. Quem fecha o passo é o `EditorTextView`
  (`closeUndoStep`), e um comando novo que mude o texto o chama antes. O teste precisa apertar tecla por tecla com
  uma volta do laço de eventos entre elas (`UndoStepTests`): `insertText` seguido de `breakUndoCoalescing` no
  próprio teste, como os antigos faziam, não vê o defeito.
- **O modo vim está em `docs/modo-vim.md`.** Toda mudança do texto feita por ele passa por
  `shouldChangeText` e `didChangeText`, como uma digitação: escrever direto no `textStorage` perde o
  ⌘Z e o realce.
- **Mudar a seleção dentro do aviso de seleção chama o aviso de novo.** O `VimController` tirava a
  seleção que o ⌘Z deixa fora do `apply`, a trava contra a volta, e a pilha estourava: ⌘Z no modo
  Normal fechava o app. Tudo o que o controlador muda no editor vai dentro do `apply` (teste:
  `commandZInNormalModeLeavesNoSelection`).
- **Uma rodada de testes sem a linha "Test run with…" caiu, e não passou.** O `swift test` pode sair
  sem dizer "crash". Procure o relatório em `~/Library/Logs/DiagnosticReports`.
- **`Grid` com texto que quebra linha, dentro de colunas lado a lado, mede a altura errada** e passa
  por cima do que vem embaixo. Na folha do modo vim as linhas são `HStack` com a primeira coluna de
  largura fixa.
- **Um editor com altura calculada soma `CodeEditor.vimBarHeight`** quando o modo vim está ligado,
  senão a faixa come uma linha do código.
- **O autocomplete se mede pelo gabarito.** `CompletionCoverageTests` apaga o que vem depois de cada
  ponto das soluções e cobra o nome na lista. Um curso novo em TypeScript entra ali. Com
  `COMPLETION_REPORT=<pasta>`, o teste grava os pontos que falharam, com a linha de cada um. Sem
  saber o tipo, a lista não abre: um palpite errado ensina errado.
- **O que se perde numa migração tem de ficar escrito.** O playground web dos Parsers sugeria os
  métodos; a extração para o app tirou a frase do texto e ninguém anotou a falta, que só apareceu
  quando ele digitou `s.` meses depois. Ao portar algo, liste no spec o que ficou de fora.
- **`updateNSView` reaplica o modo vim a cada atualização.** Um teste que liga `editor.vim` à mão o
  perde na volta seguinte: use `.defaultAppStorage` com uma suíte própria, como em
  `CompletionTests`.

- **Saída de programa do aluno só vai para a tela pelo `OutputText` (ou pelo `OutputHead`).** O
  teto de 64 KB do `ProcessRunner` não protege a tela: `while true; do echo oi; done` cabe nele com
  21 mil linhas, e um `Text` por linha prendia a thread principal 12 s. Uma rodada cortada pelo teto
  (`truncated`) vira `.printedTooMuch`, e não `.failed`: não há o que comparar. O
  `EndlessOutputTests` mede a CPU que o painel e o Rascunho gastam para desenhar.

## Rodar e fotografar

- **`pkill LearnThings` não para o PostgreSQL do SQL.** O SIGTERM pula o
  `applicationShouldTerminate`. Para fechar o app e o servidor: `osascript -e 'quit app "Learn
  Things"'`. O `build.sh run` usa `pkill`; o servidor que sobra é reaproveitado na abertura
  seguinte.
- **Com o Mac bloqueado, nada fotografa.** O `captura.sh` falha com "could not create image from
  window" e a VM do VMPal não retoma uma sessão suspensa. Confira com
  `ioreg -n Root -d1 -a | grep -A1 IOConsoleLocked`.
- **Fotos na VM:** a tela da VM tem 1600×1000 pt em Retina e o `vmpal_screenshot` reduz para
  1280; não confunda a janela reduzida com uma janela menor que o mínimo. Para fotos de
  verdade, rode `captura.sh` dentro da VM (ela tem as ferramentas de linha de comando) e traga
  com `vmpal_copy_out`. O `osascript` com System Events não tem permissão lá.
- **Muitas fotos de uma vez:** rodar o executável direto por `vmpal_exec` não dá foto ("could not
  create image from window"). Abra com `open -n` e um argumento próprio (`-shotid <n>`) para achar
  o processo e fechar só ele. Passe sempre `-showInspector`: o valor gravado por uma cópia vale
  para a seguinte. Duas cópias do SQL abertas juntas disputam o PostgreSQL e uma falha: uma por vez.
- **Com `-showInspector` na linha de comando, o botão do painel e o ⌥⌘0 não fazem nada.** O
  argumento fica no domínio de argumentos do `UserDefaults`, que vence o que o `@AppStorage` grava.
  Não é defeito do app. Para encolher a janela sem o painel, abra com `-showInspector NO`. Pelo mesmo
  motivo, a primeira foto depois de encolher a janela pode sair sem o painel: a janela abre no
  tamanho gravado, estreita, o painel fecha e o argumento não o reabre. Tire uma foto avulsa antes.
- **`pkill -x "Learn Things"` não acha nada:** o executável é `LearnThings`. As cópias abertas
  por `open -n` se acumulam e o `captura.sh` fotografa a janela de uma delas, a tela errada, sem
  erro. Na VM, feche com `pkill -f 'Learn Things.app/Contents/MacOS'` e confira que a foto tem o
  idioma e o tamanho pedidos.
- **A VM é uma só para todas as sessões.** Quem vai usá-la cria `~/Learn/.vm-lock` (`mkdir`, com um
  arquivo `owner`) e apaga no fim. Sem isso, o `pkill` de uma sessão fechou as janelas da outra.
- **Fotos do README com progresso (Revisão, Histórico, Marcadores, Busca):** nenhum argumento cria
  o estado. Grave na VM `history.json`, `study-log.json` (com `seededAt`, senão o diário semeia de
  novo), `notes.json` (um por idioma: a anotação é texto do aluno) e os `progress-en.json` /
  `progresso.json` dos cursos, com ids tirados de `entry.items` e `entry.places`, e copie de novo
  antes de cada foto. Tire o ponteiro de cima da janela (`vmpal_mouse_move` para a borda da tela):
  a linha sob ele sai realçada. O `-search` abre com o texto selecionado; uma seta para a direita
  pelo `vmpal_act` deixa só o cursor.
- **Foto de laboratório sem `-test starter` mostra o estado da VM.** O Navegador de bolso reabriu
  na última página visitada lá (`worldwideweb.html`) e o en saiu diferente do pt. Os `-view` dos
  laboratórios em `course.json` levam `-test starter`, que grava o progresso num arquivo
  temporário e começa do zero. A primeira foto depois de a tela da VM dormir falha ("could not
  create image"): rode uma captura avulsa antes do lote, com `caffeinate -u -t 2`.
- **Para o lote de fotos, use uma pasta pessoal à parte:** `open --env CFFIXED_USER_HOME=<pasta>` deixa o progresso
  da VM em paz e começa do zero. O Rust não acha o `rustc` ali: ligue `.cargo` e `.rustup` na pasta. A tela
  precisa de folga para o Dock (1760x1100@2x), senão a janela de 900 pontos sai mais baixa. Os Desafios do TCP e
  do Banco de dados levam até 90 s; os outros, 8.
- **As capas dos cursos** (`docs/screenshots/<curso>.png`): `tcp/network -step 1`, `sql/chapter:c05`,
  `parsers/chapter:lr`, `rust/exercise:acesso-ocupado -test starter`, `go/exercise:saque -test solution` sem painel,
  `shell/chapter:arrays`, `database/pocket -scenario demo -test starter` sem painel, `editor/pocket -test solution`
  (com `ci"blue`, `5j0w` e `ciwblue` digitados), `browser/pocket` e `projection/pocket`, com `-test starter`.
- **`open -g` fotografa a janela inativa:** a barra lateral sai cinza e o seletor perde o azul, mesmo com o
  semáforo colorido, e o texto da foto está todo certo, então passa pela conferência. Antes de cada foto, traga a
  cópia para a frente (`open "<cópia>.app"`, sem `-n`) e espere um segundo.
- **Uma figura que anda é fotografada andada.** Parada no primeiro passo, ela parece vazia. `rust/chapter:colecoes`
  leva cinco `push`; `go/chapter:ponteiros`, três passos (o `*p = 20`); `parsers/chapter:generalizados`, o último
  passo. Nas duas primeiras, role até a figura caber inteira.
- **`-route` leva o curso na frente:** `rust/chapter:ownership`, `sql/exercise:estoque-baixo`,
  `library` para as Boas-vindas. Sem o prefixo, o app abre no último curso.

## Build

- **A `libpq` é aberta com `dlopen` pelo SQLCore (`LibPQ.swift`), e não ligada.** O app compila
  e abre sem o PostgreSQL, e o `otool -L` do executável não mostra a `libpq`. Cada função `PQ*`
  que o `PGConnection` usa é um ponteiro `@convention(c)` com a assinatura do `libpq-fe.h`,
  escrita à mão: uma função nova pede a declaração e o `dlsym` dela, e um tipo errado (um `int`
  declarado como `Int` de 64 bits) compila e corrompe em silêncio. As constantes (`CONNECTION_OK`,
  `PGRES_TUPLES_OK`) também são do header, copiadas em `LibPQ`. Antes, a ligação fraca obrigava a
  reabrir o app depois de instalar o PostgreSQL e dava SIGSEGV com a biblioteca ausente.

## Progresso

- **A importação do progresso antigo roda enquanto o curso não tem progresso aqui**: na
  abertura do app, só se `LearnThings/<curso>` não tem nenhum `.json`, e copia só os `.json` do
  topo. Era "só se a pasta não existe", e o servidor do SQL criava a pasta antes: um `swift test`
  antes da primeira abertura impedia a importação. Para importar de novo, tire os `.json` da
  pasta nova; nunca apague a pasta antiga.
- **Toda gravação de progresso passa por `ProgressFile`** (LearnCore): espera 400 ms entre
  teclas, grava na hora com `flush` (troca de idioma e `saveProgress`, que todo curso tem de
  implementar e o app chama antes de contar os resumos das Boas-vindas e antes de sair) e põe
  de lado como `progresso.unreadable-<data>.json` um arquivo que não decodifica, em vez de o
  curso recomeçar e sobrescrevê-lo. Antes, um ⌘Q logo depois de digitar perdia a última edição
  em todos os cursos menos o SQL, e o cartão das Boas-vindas podia ler o arquivo de antes do
  último exercício resolvido.
- **`solved` quer dizer "já passou uma vez", não "o código do editor passa".** O cabeçalho dizia
  "Resolvido" com o código inicial restaurado. A tela pergunta ao `codeState` da sessão; o progresso
  e as contagens seguem com `solved`. Nas peças, `PieceStatus.isMine` diz se o laboratório usa a do
  aluno, e `.mineEarlier`, que o código do editor já é outro.
- **Um exemplo no Rascunho pode ser escolha do aluno.** Quem confirma a troca do próprio código por um exemplo não quer o
  código do outro idioma por cima na volta: `playgroundChosen` guarda isso, e comparar com o texto do exemplo não basta.
- **Nos testes, segure o `CourseModel` até o fim** (`withExtendedLifetime`): as sessões guardam o app
  em `unowned`, e o compilador o solta no último uso.
- **Um teste não chega à pasta do aluno nem quando esquece de pedir a dele.** Um `CourseModel` aberto sem `launch.test`
  gravou uma tela no progresso de quem rodava os testes. Avisar não bastou: nos programas do `swift test`, o
  `LearnResources.applicationSupport` é uma pasta temporária, e o `theTestsNeverReachTheStudentsFolder` segura isso.
- **Uma janela de teste com barra de título aparece no monitor de quem está usando o Mac,** mesmo aberta em `x: -6000`: o
  macOS corrige o lugar na criação e a põe dentro da tela. E o `close` dela espera uma animação que não acaba sem o laço
  do app. Um teste por largura deixou 679 à vista. Mesmo fora do monitor, ela ainda aparece no Mission Control, a menos
  que seja `.transient`. Use a `OffscreenWindow` (`Tests/TestWindows`), que cuida das três coisas.
- **`UserDefaults(suiteName:)` num teste pede o caminho da pasta temporária no nome.** O `removePersistentDomain` esvazia
  os ajustes, mas deixa o arquivo, e os testes juntaram mais de dez mil em `~/Library/Preferences`. Com
  `NSTemporaryDirectory() + "nome-\(UUID())"` ele nasce na pasta que o sistema limpa.
- **Nos cursos de peças, o laboratório usa `passingCode`, não `code` nem `solved`.** Bastava a
  peça ter passado uma vez (`solved`) para o laboratório rodar o que estivesse no editor, e uma
  edição pela metade quebrava a Rede, o Banco, o Editor e o Navegador de bolso. A regra mora num
  lugar só: `CheckpointProgress.record(run:…)` guarda o código que passou em tudo, e
  `PieceProgressStore.minePieces` lê só ele. Progresso de antes não tem `passingCode`: o
  `confirmSolvedPieces` roda uma vez os testes no código gravado das peças resolvidas e só aceita
  o que passa; o resto fica com a referência até passar de novo. Um laboratório que já abriu
  compara as peças ao aparecer (`refreshPieces`) e reabre quando mudaram.

## Testes

- **Os testes do SQL têm o servidor deles**, em `~/Library/Caches/LearnThings/sql-tests`, na
  porta 54319, desligado no fim (`atexit`). Antes subiam o PostgreSQL na pasta do curso e
  recriavam `loja_correcao` com o app aberto. O banco modelo fica lá entre uma rodada e outra.

- **Exercício do SQL não pode depender de xid vizinho nem do que as outras conexões estão
  fazendo.** O guia foi escrito para o PGlite, com uma conexão só; o `guideSolutionsPassTheirChecks`
  corrigia com quatro conexões ao mesmo tempo, e o corretor de resultado roda a sua resposta e a de
  referência em transações separadas. O `c18-e19` perguntava sobre o "xid atual menos 1", que
  pode ser de outra transação ainda aberta, e sobre o próprio xid atribuído antes da consulta, que
  `pg_visible_in_snapshot` dá como visível se uma transação mais nova já terminou (o snapshot nunca
  lista o próprio xid entre os ativos). Imitando o corretor (as duas execuções em seguida, na mesma
  conexão) com outras conexões escrevendo, de 1% a 14% dos pares discordavam; raro no teste porque
  o xid anterior costuma ser o da execução de antes, já desfeita. Pergunte por limites do snapshot
  (`xmin − 1` é sempre visível, `xmax` nunca) ou por um xid que nasce na própria consulta, depois
  do snapshot.

- **Os testes corrigem os exercícios do SQL em fila, numa conexão só, como o app.** Com quatro
  conexões na mesma cópia, o `guideSolutionsPassTheirChecks` falhava de vez em quando com
  "deadlock detected" (40P01) no `c03-e19`. O BEGIN … ROLLBACK de cada correção não grava nada, mas
  segura as linhas até o fim: o `DELETE` do `c03-e14` (4, 6, 7, 8, 9, 10) e o `UPDATE` do `c03-e13`
  (1, 4, 9, 10) travam `catalogo` na ordem da tabela, e o `MERGE` do `c03-e19`, na dos baldes do
  `Hash Full Join` (2, 5, 10, 8, 6, 4, 9, 7). Martelando um par com `GuideGrader.check`, de 16 a 148
  deadlocks em 16 mil correções; em bancos separados, nenhum. Meça numa cópia nova: com a tabela
  inchada pelas correções o `MERGE` troca de plano e passa a seguir a ordem da tabela. O erro
  cai em qualquer um dos dois lados, então não procure defeito só no exercício acusado: o
  `postgres.log` em `~/Library/Caches/LearnThings/sql-tests` mostra as duas consultas. Nos testes
  de resposta errada é pior, porque o deadlock conta como recusa e o teste passa. A fila custa uns
  3 s por idioma; uma cópia do banco por conexão custaria quase o mesmo e 350 MB cada.

- **Vários `swift test` ao mesmo tempo (subagentes em worktrees) dão falsos vermelhos.** O
  `everyExperimentRunsCleanly` do Rust às vezes falha porque a pasta de build do cargo em
  `$TMPDIR/LearnThings/rust-cargo-target` é a mesma para todas as cópias. Só o SQL não pode
  rodar em paralelo de jeito nenhum (porta fixa): quem trabalha em paralelo usa
  `--skip SQLCoreTests`, e a suíte inteira roda uma vez, sozinha, depois de juntar. Vale também
  entre sessões do Claude em worktrees diferentes: duas rodando o SQL ao mesmo tempo dão
  `duplicate key value violates unique constraint "pg_database_datname_index"` no
  `DatabaseTests.shared`, e o `atexit` de uma desliga o servidor da outra. Antes de rodar o SQL,
  `ps aux | grep swiftpm-testing-helper` mostra se outra cópia está nos testes.

- **Conteúdo que sai do Swift para `Resources/` se prova igual antes de apagar o Swift.** Um
  teste temporário guarda o código antigo com nomes `legacy…`, tirado com `sed` de
  `git show HEAD:<arquivo>` em vez de copiado à mão (se o texto está numa tela, põe
  o alvo `<X>UI` de dependência do teste do curso só durante a prova) e compara byte a byte
  com o que carrega dos arquivos, nos dois idiomas. Mude um caractere num JSON para ver o teste
  falhar, desfaça só esse arquivo (nunca `git checkout -- .`, que leva o trabalho junto), e
  apague o teste e o `legacy…` antes do commit.

- **O prazo do `Watchdog` é tempo de CPU da thread do JavaScript, não relógio de parede.** O
  JavaScriptCore só corta depois de tantos segundos de CPU; com a máquina carregada (36 `yes` em
  12 núcleos), os 5 s do Editor viraram 18 s de relógio, e o teste que exigia menos de 15 s
  falhava. No Parsers era pior, porque o produto errava: a folga do Swift contava no relógio,
  vencia antes do watchdog e marcava como preso um laço que ele ainda ia cortar, pulando os
  testes seguintes. Não meça relógio em volta do watchdog: dê ao motor um prazo curto e escreva
  um laço que termina sozinho (`Date.now()` + 30 s ou mais) e devolve outra coisa, para que um
  motor que não corta falhe na asserção em vez de travar. Prazo do Swift em volta do JavaScript
  se mede na CPU da thread (`thread_info`), como o `ExerciseRunner` faz.
  Em volta de um processo (compilador, teste do Rust ou do Go), não meça o total: a compilação
  leva o que a máquina deixar. Confira o desfecho (`.timedOut`) e deixe o `.timeLimit` do teste
  pegar o prazo que não corta; um limite de relógio, quando precisar, fica perto do tempo que o
  defeito gastaria (os 30 s de um `sleep`), não do tempo normal.

- **O JavaScriptCore dentro de um processo nosso roda sem JIT, e a CPU de um teste varia mais de
  3 vezes.** Um laço que leva 50 ms com JIT leva 1,1 s no app e no `swift test`: sem a permissão
  `com.apple.security.cs.allow-jit` na assinatura, não há JIT. O perfil do Node, que tem JIT,
  aponta o lugar errado; use `node --jitless --cpu-prof`. E o prazo ser de CPU não protege da
  máquina cheia: no começo da suíte, um teste do `insert` que gasta 0,2 s sozinho chegou a 0,75 s.
  O `PieceRunner` contava no mesmo prazo de 1 s a peça do aluno e a de referência, e a solução
  certa caía por tempo de vez em quando. Agora cada metade tem o seu prazo. Mantenha a metade
  do aluno em até uns 250 ms com a referência.

- **Duas sessões rodando `SQLCoreTests` ao mesmo tempo brigam pela porta 54319.** Antes de rodar,
  pegue `mkdir ~/Learn/.sql-tests-lock` (com o nome da sessão em `owner`) e apague a pasta no fim,
  como a trava da VM. Se a pasta existe, rode `--skip SQLCoreTests` e deixe o SQL para depois.

- **A correção compara o efeito, e não o texto.** Uma constraint escrita de outro jeito, o código de saída que o
  enunciado não pede e a última casa de uma conta reprovavam resposta certa. Olhe o que a resposta faz (as linhas que
  aceita, o valor arredondado) e guarde ao lado do exercício duas respostas certas diferentes da oficial.
- **Todo exercício tem um caso contra a resposta errada mais comum, e outro contra o que o enunciado proíbe.** Antes de
  dar por pronto, estrague a solução de propósito (tire uma cláusula, troque um operador, `while` por `if`) e rode os
  testes: o que passar e der resultado errado vira um caso, e não uma frase a mais no enunciado.

- **Duas suítes que abrem telas de leitura não podem correr juntas.** O `ReadingPlace.Open.shared` é um só no processo, e
  uma lia o sumário da tela da outra ("passou por 2 títulos, e são 0"). `.serialized` só vale dentro da própria suíte: a
  `WindowFrameTests` fica dentro da `PlaceTests` por isso.
- **Numa janela com painel há dois split views, um dentro do outro.** O primeiro que se acha divide a tela e o painel; o da
  barra lateral é o que tem o item `.sidebar`. Mover a divisória errada abriu o painel e o alargou, e a barra de
  ferramentas foi medida com 460 pt de coluna. O teste confere a largura da janela e o painel antes de medir.
- **Uma janela de teste só mede a barra como o app com `titleVisibility = .hidden`.** O app usa
  `.unified(showsTitle: false)`. Com o título à vista a barra reserva lugar para ele, e os botões caem no » antes.
- **O mouse simulado não chega aos gestos do SwiftUI numa janela fora da vista.** Nem `window.sendEvent` nem
  `NSApp.sendEvent`, e girar a fila com `NSApp.nextEvent` encerra o processo com código 0 no meio do teste. Use as ações
  de acessibilidade, com `AXEnhancedUserInterface` ligado e `accessibilityEnabled` no ambiente. O arrasto se confere no
  app aberto.

## Barra de ferramentas e barra lateral

- **A barra mede cada item pela largura natural e manda para o menu de sobra (») o que não
  cabe.** No tamanho mínimo, o caminho do exercício (220 pt) empurrava o Testar para lá, e
  `.frame(minWidth:maxWidth:)` não adianta: a barra nunca encolhe um item. O caminho agora
  passa por um `Layout` que devolve a largura natural até um teto, e o título ganha reticências. O teto é o detalhe
  menos os botões que a tela põe na barra: cada tela os lista em `ScreenButton`, e o `PathBar` soma as larguras. Botão
  novo entra na lista; quem confere é o `WindowFrameTests`, com o título mais longo de cada curso.
- **A barra não mede um item de novo quando só o layout dele muda.** Com o teto num `Layout`
  (ou num `.frame(width:)`), o tamanho ficava o da primeira medição, e o caminho aparecia
  deslocado: por baixo do botão da barra lateral em 1440 pt, centralizado à direita no mínimo.
  O `.id(teto)`, com o teto em degraus de 20 pt, faz dele outra view e força a medição.
- **Posição inicial de uma `List` vai no primeiro layout, não num `.task`.** Trocar de curso refaz a barra lateral, e no
  `.task` ela aparecia no topo e rolava 0,3 s depois. O `sidebarAutoScroll` chama `proxy.scrollTo(rota)` num
  `onGeometryChange`, antes do primeiro desenho; a rota é o valor de cada `NavigationLink`, e é por ele que o
  `ScrollViewReader` acha a linha.
- **Escolha do aluno na barra lateral não mora no `@State` dela.** Cada troca de curso o apaga, e os grupos abertos
  voltavam fechados. Fica no modelo do curso.
- **O `.inspector` reabre na largura `ideal` quando a troca acontece dentro de uma animação do AppKit,** como a de um item
  de menu. A `CourseWindow` guarda a última largura e a passa como `ideal`.
- **O `@AppStorage` não vê mudar uma chave com ponto.** Lê uma vez e fica com o valor antigo. As chaves do
  `AdaptiveSplit` usam hífen.
- **Depois da abertura a lista só rola quando a linha está fora da vista.** Com `anchor: .center` a cada troca de
  rota, a lista andava com animação logo depois do clique e tirava a linha seguinte de baixo do ponteiro.
- **Numa lista longa o primeiro `scrollTo` para antes de um item do fim.** A `List` estima a
  altura das linhas que ainda não desenhou; no SQL (33 capítulos e os exercícios) o
  Laboratório de concorrência e o Esquema da loja ficavam fora da vista. O `sidebarAutoScroll`
  rola de novo 300 ms depois, com as linhas já medidas.
- **O botão do painel é um só, o `InspectorToggle` do LearnUI.** Cada curso tinha o seu (o
  Parsers com outro símbolo, o TCP sem a cor de destaque), e na mesma janela isso aparece.
  Peça comum da moldura vai para o LearnUI, nunca para uma cópia por curso. As Visões gerais dos
  cursos de peças saem do `PieceUI/PieceOverview.swift` pelo mesmo motivo.
- **A janela tem um `NavigationSplitView` só, o da `CourseWindow`.** Cada curso trazia o seu, e
  trocar de curso trocava o split view inteiro. O AppKit guarda na barra de ferramentas uma divisória
  por coluna; quando uma troca começava antes de o split view anterior entrar na janela, ele tirava
  uma divisória que não tinha registrado e o app caía ("Cannot unregister separator item because it
  was not previously successfully registered"). Era raro: o uso ao acaso levou meia hora para achar, e
  1.700 trocas seguidas não repetiram. Regra: o curso desenha as partes (`view(of:)`), e nada em volta
  da moldura leva `.id` nem `if` que a refaça. O `CourseWindowTests` cobra o mesmo split view nos dez
  cursos e nas Boas-vindas.
- **Para uma queda dentro do AppKit, repita num app mínimo antes de mudar o app.** Um programa de cem
  linhas com dois split views que se trocam caiu em 8 de 40 rodadas, e com um só, nenhuma divisória
  mudou. O app inteiro não dizia nem uma coisa nem outra.

## Tabelas e atalhos

- **`Link("texto", destination:)` e `Button("texto")` com `.buttonStyle(.link)` centralizam a segunda linha,** e um
  `.multilineTextAlignment(.leading)` por fora não muda nada: o estilo põe o dele por dentro. O alinhamento vai no `Text`
  do rótulo. O `.plain` respeita o de fora, e um `Text` com `AttributedString.link` também.

- **O fundo de um `GridRow` vai para cada célula, não para a linha.** Célula mais estreita que a
  coluna deixa a faixa da zebra (e o vermelho de um teste que falhou) em degraus. No
  `ResultGrid` cada célula ocupa a coluna com `.frame(maxWidth: .infinity, maxHeight:
  .infinity, alignment:)`; o `SchemaView` usa um `HStack` por linha.
- **Um `KeyHint(keys: "⌘↩")` não faz nada sozinho.** O editor (`EditorViews.swift`) só trata o
  ⌘↩ quando é o primeiro respondedor, então com o foco na barra lateral o botão mentia. Em tela
  com um editor só, o botão leva `.keyboardShortcut(.run)`; em página com
  vários cartões (exemplos, exercícios do guia), o atalho fica no editor de cada um.
- **Um `Text(…).fixedSize()` numa página que rola alarga a página inteira.** A legenda das peças, a 150% na
  janela mínima, cortava a Visão geral dos dois lados. Frase quebra: `fixedSize(horizontal: false, vertical: true)`.
- **Um `Text` que é só um link quebra a linha centralizado.** Pede `.multilineTextAlignment(.leading)`; o `ProseText`
  já tem.

## Responsividade

Nada de largura ou altura fixa para tabela, gráfico ou diagrama: o tamanho sai do espaço que a
tela tem. As peças estão no `LearnUI` e os tetos, no `Theme`.

- **`\.pane` diz o tamanho da coluna do meio** (`measuresPane()`, posto na raiz de cada curso).
  `pane.width(upTo:margins:)` e `pane.height(_:atLeast:upTo:)` substituem os `240`, `320` e `340`
  de antes, que sobravam na tela grande e faltavam na pequena.
- **Texto corrido fica em `Theme.measure`; só tabela, código e desenho passam dela**, com
  `.wideBlock(minimum:)`: do mínimo até a largura ideal do conteúdo, sem passar da oferecida.
  Texto dentro de um `wideBlock` também pede largura; no SQL ele leva `.asksNoWidth()`. Num
  `ViewThatFits`, que informa a largura ideal da primeira opção, o `wideBlock` vai em cada opção.
- **Tabela de texto é `FlexTable`:** quebra as células antes de rolar de lado, e só rola quando nem
  a maior palavra de cada coluna cabe. **Desenho é `FitDiagram`:** cresce até o teto, encolhe até
  ficar legível e, abaixo disso, rola.
- **View que mede a própria largura precisa de `frame(minWidth: 0, …)`.** Sem isso a medida
  antiga vira a largura mínima: a janela encolhe, a coluna não, e a página sai cortada dos dois
  lados. Um irmão de largura fixa no mesmo layout faz o mesmo (os quadrados do calendário do
  Histórico, que agora usam o `pane`). Foto numa janela que já abre pequena não pega esse
  defeito: encolha a janela com o app aberto.
- **A mesma medida sem o mínimo zero pode travar o app.** Uma coluna que é 40% da largura medida alarga a tabela, que
  alarga a medida: ela se aproxima do fim, a barra de rolagem fixa aparece ou some, a largura volta 17 pt, e tudo
  recomeça, com a CPU em 100%. Só acontece com "Mostrar barras de rolagem: Sempre" (ou com um mouse comum), em certas
  larguras e com o painel aberto. Foi no exercício `pratt-ternario` dos Parsers, a 130%; o `ScreenTests` pegou.
- **Numa tela que não rola, `pane.height` não pode ser altura mínima.** Vira a altura mínima da
  janela, que só cresce.
- **`HSplitView` ignora a largura ideal e, no macOS 26, pôs o painel da esquerda embaixo da barra
  lateral.** Use o `AdaptiveSplit` (`LearnUI`), que guarda onde o aluno deixou a divisória. Num `VSplitView`, `layoutPriority(1)`
  num painel fecha o outro.
- **`.sheet(isPresented:)` monta o conteúdo com o tamanho de janela de quando a tela abriu.**
  Passe o tamanho pelo item de `.sheet(item:)`.
- **`Picker` segmentado mantém a fonte antiga quando o `controlSize` muda.** Um `.id` novo resolve.
- **Um `.id` nunca fica solto numa opção de `ViewThatFits`.** Duas opções com o mesmo id derrubam o app ("child view IDs
  must be unique"), e o id de um tamanho de controle fica igual quando a letra cresce: `.regular` e `.small` viram os
  dois `.regular` a 130%, e o Navegador de bolso caía no segundo ⌘+. O id vai dentro de um `ZStack`, como em
  `figureControls(rebuilt:)`. Os testes de figura não pegavam, porque nenhum montava uma tela inteira: `ScreenTests`
  abre todas, de 100% a 200%, num processo por curso.
- **`scrollTo` no `onAppear` roda antes de o painel ter altura.** Vai num `.task`. Nem ali a largura
  é sempre a final: num painel estreito, a rolagem parava depois do fim do conteúdo e a tela ficava
  vazia. Repita o `scrollTo` no `onChange` do tamanho (`TestDetail`).
- **Confira em cinco tamanhos:** 800×700, 1160 com o painel aberto, 1440×900, 1900×760 (larga e
  baixa) e 2200×1300; mais `-textScale 1.5`.
- **Uma altura fixa vale para o desenho, nunca para o texto junto dele.** A pilha da Bancada e a legenda do Projetor
  cresciam com a letra dentro da altura de antes, e ficavam debaixo do vizinho. O `OverlapTests` procura isso em toda tela.
- **Nenhuma opção de um `ViewThatFits` traz um `ControlGroup` ou uma chave.** Os dois mudam de largura depois de criados: o
  `ControlGroup` normal vai de 79 para 80 pontos, e a chave grande, de 146 para 156. Numa largura exata a opção cabe ao
  nascer, deixa de caber ao assentar e sai; a tentativa seguinte a cria de novo, e as duas se revezam até o AppKit
  derrubar o app ("more Update Constraints in Window passes than there are views"). Foi a barra Reproduzir das figuras,
  em 336 pontos, em português e a 130%. Ponha o controle fora, e deixe a escolha só para o que muda (o rótulo do botão). O
  `FigurePlayerTests` passa por todas as larguras; numa janela sem barra de título os controles não mudam de medida, e o
  teste não veria nada.
- **Um `ViewThatFits` monta todas as opções, com tudo o que há dentro.** Na figura que anda pelo programa, cada opção
  levava o desenho de todos os passos, e aumentar a letra parava o app. Se só a disposição muda, use um `Layout` que
  escolhe entre lado a lado e embaixo (`BesideOrBelow`), com as medidas no `cache` e `explicitAlignment` devolvendo
  `nil`; sem o `cache` ele fica mais lento do que era. O `LetterCostTests` mede (`COST=1 COURSE=… ROUTE=…`).
- **Não zere uma medida no `onChange` da letra.** O zero pode chegar depois da medida nova, e o rótulo fica com a largura
  que não é a dele. Guarde a medida por rótulo e deixe a nova substituir a velha.
- **Um `Text` quebra depois do `$`, de um `+`, de um `!` e de um espaço dentro de `[[ ]]`.** O `LineGlue` põe ali um
  caractere que não aparece e não deixa quebrar, em todo pedaço de até 24 caracteres; a linha quebra nos espaços do
  código, e num caminho ou numa palavra composta também depois da barra e do hífen. Quem procura ou compara esse texto
  passa por `LineGlue.loosened`: a busca deixou de achar `${nome}` quando a cola entrou no meio.
- **O SwiftUI copia o texto que desenhou, com a cola junto**, e `$(ls)` com ela é erro de sintaxe no Terminal. Por isso um
  comando com espaços ficou uma rodada sem a cola, partindo depois do `$`. O `CleanCopy` a tira da área de transferência
  quando um menu manda `copy:` (o ⌘C, o Editar › Copiar e o clique direito passam todos por ali). Arrastar o texto
  selecionado para outro app não passa.

## Altura mínima da janela

- **Texto com `.fixedSize(horizontal: false, vertical: true)` numa faixa fixa (`safeAreaInset`)
  empurra a janela inteira.** Ao calcular a altura mínima, o SwiftUI mede esse texto numa
  largura quase nula, e ele vira uma coluna alta; com o conteúdo mais alto que a janela, tudo
  fica centralizado e corta em cima e embaixo. Foi o aviso "O PostgreSQL não subiu" do SQL:
  sem o banco, o título ia para baixo da barra, o seletor de curso sumia e o próprio aviso,
  com o "Tentar de novo", ficava fora da janela. Numa faixa assim use `.lineLimit(n)`. O erro voltou
  na faixa que conta o conserto do servidor: faixa nova entra em `theFooterNoticesFitTheWindow`.

## Diário de estudo e revisão

- **Uma contagem "para hoje" desconta o que já foi feito hoje.** A primeira fila da revisão
  pegava os 15 primeiros itens vencidos e os 5 primeiros novos; ao responder um, o seguinte da
  lista entrava no lugar e a contagem da barra lateral nunca descia. Por isso o diário guarda
  `lastReviewed` e `introduced`, e `StudySchedule.queue` tira os de hoje dos limites. A fila da
  sessão é tirada uma vez, quando a página abre.
- **No modo revisão, nada do exercício vai para o progresso.** Nas sessões, o `didSet` de `code`
  grava no progresso: o modo revisão tem de pular essa gravação, e voltar ao código salvo usa uma
  bandeira (`restoring`) para não regravar o que já estava lá. Dicas e solução também ficam na
  `ReviewRun`. Conferido na VM pelo conteúdo dos arquivos, não só pelo hash: abrir um exercício
  muda `lastRoute`, e o hash muda mesmo sem vazamento.
- **O cartão de exercício do guia do SQL guarda o estado na própria view.** O rascunho da
  revisão dele fica no `CourseModel` (`GuideReview`), e o cartão começa de novo quando entra ou
  sai da revisão (`onChange(of: review == nil)`).
- **Previsões e perguntas podem ser respondidas de novo.** "Responder de novo" apaga a resposta
  gravada: depois de um acerto, o progresso não mostra mais que o aluno errou. Só o diário guarda
  o erro, então os pontos fracos não podem ser calculados do progresso.
- **Ponto fraco só existe para item que volta na revisão.** O item sai da lista quando é acertado
  duas vezes na revisão; um checkpoint do TCP ou um exercício do guia sem corretor (`.never`)
  nunca entra nela e ficaria lá para sempre. `WeakSpot.list` deixa os `.never` de fora.
- **`StudyLog.key` é `nonisolated`.** O `StudyLog` é `@MainActor`, mas a chave é usada pelos
  catálogos e pela fila fora da thread principal.
- **O app do Anderson pode estar aberto.** Compile com `./build.sh` (sem `run`) e confira na VM;
  nunca feche a instância dele.

## Busca global

- **Item de menu guarda os valores de quando o menu foi desenhado.** O fecho do ⌘K levava o idioma, e a busca ficava uma
  troca atrás; o ⌘D marcaria a tela anterior. A ação lê o estado na hora de rodar (`library.openPage`).
- **`onKeyPress` não vê ↑ e ↓ num `TextField`.** O editor de campo do AppKit gasta as setas
  (leva o cursor ao começo ou ao fim) antes de o SwiftUI as receber. O painel da busca usa um
  `NSEvent.addLocalMonitorForEvents` enquanto está aberto, e o remove no `onDisappear`.
- **A lista do painel parou de acompanhar as teclas.** A primeira versão montava as linhas numa
  função `rows(header:content:)` que entregava o conteúdo ao closure do `ScrollViewReader`: o
  modelo tinha os resultados certos (conferido com `NSLog` na VM), mas a tela ficava com os da
  primeira letra, e a seleção não andava. Uma view própria (`SearchRows`) que recebe resultados,
  recentes e seleção por valor resolveu. Ao ver uma tela parada, confira o modelo com um log
  antes de mexer na busca.
- **`scrollTo` num ScrollView recém-criado se perde.** No Parsers, o `onChange(of: nav.anchor,
  initial: true)` rolava antes de o capítulo ter layout: vindo de outro curso, a busca abria o
  capítulo no topo. O primeiro pedido espera 250 ms numa `.task`, como o `ChapterView` do Code já
  fazia; os seguintes rolam no `onChange`.
- **Um app aberto por `nohup` dentro do `vmpal_exec` morre quando o comando termina.** Para ler o
  que o app escreve no stderr, abra com `open --stdout <arquivo> --stderr <arquivo> <app>`.
- **O ⌘K com o app atrás vai para o Finder** ("Connect to Server"). Antes de mandar teclas na VM,
  confira que o Learn Things está na frente.
- **O grifo e a marca de seção chegam pelo ambiente, não por parâmetro.** O `RootView` põe
  `searchHighlight`, `sectionMarks` e `bookmarkedRoutes` em volta da `CourseWindow`, e cada
  leitor lê só o que desenha. Texto que não passa por `highlighting(_:)` não grifa: um bloco de
  código novo num curso precisa chamá-lo. O grifo usa o atributo `foregroundColor` do
  `AttributedString` (preto), que vence o `foregroundStyle` da view só nos trechos grifados.
- **O grifo vale até a tela mudar.** `Library.placeChanged()` o descarta quando a rota aberta deixa
  de ser a do resultado; voltar à tela pelo Voltar não o traz de volta. Uma anotação aberta pela busca
  não grifa: o texto procurado é do aluno, não da tela.
- **Na VM, o botão que aparece ao passar o mouse às vezes não aparece.** Depois de o app abrir ou
  rolar sozinho (a busca leva à seção), o `onHover` do título só dispara quando o ponteiro sai da
  área de leitura e volta (passe pela barra de cima antes). Um clique onde o botão está
  invisível não faz nada: com opacidade 0, a view não recebe o clique.

## Sequência e histórico

- **`Color.clear` sem largura ocupa a largura toda.** O espaço acima dos dias da semana, no
  calendário, era `Color.clear.frame(height:)`: dentro de um `HStack` ele empurrava a grade para a
  direita do cartão. Dê largura (`frame(width: 0, height:)`) a todo espaçador que só deve ter
  altura.
- **`scrollTo` não alcança uma linha de um `LazyVStack` aninhado num `VStack`.** O clique num dia
  antigo do calendário rolava só alguns pontos. A pilha preguiçosa tem de ser a filha direta do
  `ScrollView`, com o cabeçalho dentro dela, e o `.id` no elemento inteiro do `ForEach`.
- **Quem decide "só a primeira leitura conta" é o histórico.** Os cursos avisam sempre que se
  chega ao fim de um capítulo (`study.read`); o `StudyHistory` ignora uma rota que já está em
  algum dia. Assim nenhum curso guarda estado novo, e o Parsers, que marca "visitado" ao abrir,
  conta como os outros.
- **`Date` vai para o JSON como número.** Um `history.json` de teste com data em texto não
  decodifica, e o `ProgressFile` o põe de lado como `unreadable-…`. Nos arquivos de teste, grave
  segundos desde 2001 (`787000000.0`).
- **A VM nova (14 de dezembro, à noite) não tem as ferramentas de linha de comando.** `python3`
  abre o pedido de instalação (feche com Cancelar), não há `swiftc`, e o `screencapture` não tem
  permissão de Gravação de Tela. Ferramentas em Swift são compiladas no Mac e passam pela pasta
  compartilhada `Downloads` (`/Volumes/My Shared Files/Downloads`); o `vmpal_send_files` pede acesso
  à Mesa da VM.

## Marcadores e anotações

- **Um item de barra posto pelo app em volta da `CourseWindow` entra na barra do curso.** O
  botão de marcador é um `.toolbar` no `RootView`, e não um em cada um dos quatro cursos: o
  SwiftUI junta os itens. Na janela mínima ele vai para o `»` do excesso; o popover, aberto pelo
  ⌥⌘N, aparece preso ao `»`.
- **Os títulos das telas só existiam depois de Todos os cursos aparecer.** `places` era lido no
  `refreshSummaries` da página; quem abria direto num curso via a rota crua no popover. O
  `Library` agora chama `refreshSummaries()` ao iniciar.
- **Na VM, `osascript` para o System Events (ou para o Finder) e o `screencapture` pedem
  permissão.** Os pedidos (Automação e Gravação de Tela para o VMPal Tools) ficam atrás da janela
  do app e passam despercebidos; um `vmpal_exec` com `osascript` fica parado esperando a resposta
  até estourar o prazo. Para trazer o app para a frente, `open -a "<caminho do .app>"` basta. Conceder é decisão do Anderson: recuse e não use esses comandos.
- **As coordenadas do `vmpal_act` seguem o último `vmpal_screenshot`.** Depois de uma captura com
  `maxWidth` 1600, um clique calculado numa de 1280 cai em outro lugar.
- **As seções marcadas usam a âncora que já existia em cada curso.** SQL, o id da seção
  (`c20-5`); Parsers, o `anchor` do título de nível 3 (igual nos dois idiomas, e 5 dos 15
  capítulos não têm nenhum); TCP e cursos de código, `s1`, `s2`… pela posição do `##`
  (`CourseSection.markdown`). Trocar um título de lugar num Markdown muda a âncora das seções
  seguintes: confira os dois idiomas juntos.
- **Na VM, o `vmpal_exec` não lê `~/Documents`.** O macOS pede ao VMPal Tools acesso à pasta, o
  comando fica parado até o prazo e o pedido aparece na tela. Recuse, e salve o que o app
  exporta em `~/sessoes/<sessão>` (no painel de salvar, ⇧⌘G).

## Dependências num Mac limpo

O snapshot "Limpa: sem CLT, Homebrew, Go, Rust e PostgreSQL" da VM é o Mac de quem acabou de
baixar o app. Teste nele qualquer mudança em como o app procura ou pede ferramentas.

- **Achar o `rustc` não basta.** Sem as Command Line Tools, o `cc` que ele chama para ligar o
  executável é o atalho da Apple: todo exemplo falhava com "linking with `cc` failed" e o macOS
  abria o instalador por trás da janela. O curso declara um `CourseSpec.prerequisite`, e o
  `ToolchainState.blocked` mostra o que falta com `xcode-select --install`. O Go não precisa das
  CLT (o `CGO_ENABLED=0` dispensa o clang); só o `-race` precisa, e o `SystemTools` lê isso na
  hora, então funciona assim que elas chegam, sem reabrir.
- **`brew install` não serve para quem não tem Homebrew.** Os textos de instalação perguntam ao
  `SystemTools.hasHomebrew`: sem ele, o Go oferece só o instalador oficial e o SQL copia o
  instalador do Homebrew mais `/opt/homebrew/bin/brew install postgresql@18`, numa linha só. Uma
  segunda linha colada no Terminal fica no buffer e o instalador do Homebrew a lê como a senha
  ou o Return que pede.
- **O PostgreSQL instalado com o app aberto entra no "Tentar de novo".** A `libpq` só é aberta
  quando o servidor sobe, do lado do `postgres` achado (`<prefixo>/opt/postgresql@18/lib/
  postgresql/libpq.5.dylib`), e uma tentativa que falhou não fica guardada. Antes ela carregava
  na abertura do app e o banner pedia "Reabrir o app".
- **Abrir pelo `-route` não grava o `lastCourse`.** Num teste aberto por rota, a abertura
  seguinte volta em Todos os cursos; quem entrou no curso pela barra lateral volta nele.
- **O instalador do Homebrew exige `sudo` de um usuário comum.** Na VM, um arquivo temporário em
  `/etc/sudoers.d/` com NOPASSWD, posto e tirado pelo `vmpal_exec_admin`, dispensa digitar a
  senha. As CLT entram como root com `softwareupdate -i` depois de criar
  `/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress`.

## Explique meu erro

O modelo do Mac (FoundationModels) explica erros de compilação e testes que falharam. A spec
está em `docs/explique-meu-erro.md`.

- **A VM não tem o modelo.** Ela responde `deviceNotEligible`, e o botão nem aparece. Na VM, abra
  as telas com `-explain fake` (resposta pronta, uma palavra por vez) ou com um dos estados
  `off`, `not-ready`, `language`, `ineligible` e `error`. O caminho do modelo de verdade só é
  conferido pelos testes do `SystemExplanationModel.map` e do `problem(for:)`, e num Mac com o
  Apple Intelligence ligado.
- **Toda tela de exercício roda os testes sozinha depois de editar.** O "Rodar ao editar" do
  Parsers vem ligado, e os outros cursos rodam de novo depois de uma rodada que já passou em
  algo. Contar essas rodadas no `explainScope` fechava a explicação a cada tecla, contra a
  decisão de mantê-la enquanto o aluno conserta. Só `runTests()` sem `automatic` soma em `runs`;
  o cartão de um teste fica dentro do `if !passed`, para sumir quando a rodada automática o
  conserta.
- **O cartão precisa estar dentro de uma rolagem.** Uma resposta passa fácil da altura do painel
  na janela mínima. Fora de um `ScrollView`, o cartão do erro de compilação empurrava as abas do
  Parsers para trás do editor e, no TCP, sumia com a lista de testes. Confira sempre em
  `-window 1100x680` com a explicação aberta. No Parsers, a rodada automática não zera o
  `compileError` antes do resultado, para a leitura não pular para o topo a cada edição.
- **Tirar o HTML do enunciado sem levar o código junto.** Um `<[^>]+>` genérico comia
  `Vec<String>` e `Option<i32>`. O `ExplainPrompt.plain` só tira as tags de HTML que os enunciados
  usam, pelo nome; `<code>` vira crase.
- **Dois tipos de erro do modelo.** No SDK do macOS 27, `LanguageModelSession.GenerationError`
  está obsoleto e o novo `LanguageModelError` só existe no 27. Os dois são tratados, o novo
  atrás de `#available(macOS 27, *)`. Com o alvo em macOS 26 o compilador não avisa da
  obsolescência.
- **Nada de modelo na nuvem.** O SDK também tem o `PrivateCloudComputeLanguageModel`. Um teste
  varre `Sources/` e falha se o nome aparecer: a promessa da tela é que nada sai do Mac.
- **No TCP, a fita ocupa o painel de testes.** Nos checkpoints com `view == .tape`, na janela de
  1440×900, a fita come quase toda a altura do painel, e o Explicar e os passos ficam abaixo.
  Para conferir na VM, arraste o divisor para cima devagar: `left_click_drag` com `durationMs`
  de 1500. O arrasto rápido não pega.
- **O arquivo do aluno chega pelo id, sem `.ts`.** O harness tira o nome da pilha
  (`user/bytestream.ts` vira `bytestream`), e o `CompileError` também usa o id. O
  `ErrorReport.piece` comparava com `checkpoint.fileName` (`bytestream.ts`), e a linha nunca
  chegava ao Explicar. Compare sempre com `checkpoint.id`; `fileName` é só para mostrar.
- **Um `Set` gravado em JSON sai numa ordem diferente a cada execução.** O Swift sorteia a semente
  do hash por processo, e o `readings` do `PieceState` saía ora `["camadas","perda"]`, ora ao
  contrário: o teste de ida e volta do TCP falhava só na suíte inteira. Grave em ordem
  (`readings.sorted()`). O `chapters` do `ProgressStore` do CodeUI ainda grava o `Set` direto.
- **Revisão de conteúdo de um curso de peças: escreva a resposta errada e veja se passa.** Na
  revisão de 20 de dezembro, 12 respostas erradas passavam no Editor, 36 no Banco de dados e 136
  no Navegador, com a conferência contra o Vim, o SQLite e o WebKit toda verde: casos gravados de
  um motor de verdade são amostra, e não substituem um teste direto por regra do enunciado. No
  Navegador a mesma busca achou quatro defeitos da referência.
- **O `find` de uma resposta errada não pode ter comentário**, porque a solução de cada idioma
  perde os comentários do outro e o trecho deixa de existir num deles.
- **Antes de ler algo que uma peça incompleta não cria, ponha uma conferência simples.** O código
  inicial tem de falhar num `expect`, e não numa exceção ao ler a página 3 que ele nunca alocou.
- **O laboratório não lê campo interno de uma peça.** O Banco de bolso lia `IndexCursor.path`, que
  o enunciado nunca pediu: com as peças do aluno ligadas, todo `DELETE` com índice quebrava. O que
  o laboratório usa de uma peça é o que o enunciado dela promete.
- **A pasta de rascunho da sessão é dividida entre os subagentes.** Dois que gravam `m1.json` na
  raiz dela se atropelam: cada um trabalha numa subpasta própria.
- **Texto que encurta precisa de um mínimo legível, ou de sumir.** Com letra grande na janela mínima, o
  nome do arquivo no topo do exercício encolhia até virar um risco entre dois pontos. Abaixo da largura
  em que dá para reconhecer o texto, tire o item (`ViewThatFits`).

## Figuras dos cursos

- **Um diagrama é um desenho nativo, não caracteres alinhados.** Nos cursos de peças e em Rust, Go e Shell é
  um bloco ```` ```figure <id> ```` com a legenda numa linha dentro (a busca a lê). O id é um caso de um enum
  `FigureGroup` em `<Curso>UI/Figures`, listado em `<Curso>Figures.swift`. As peças de desenho são as de
  `LearnUI/Figures`. No SQL a marca é um `<figure class="x-drawing">` nas edições de `tools/sql/chapters`, e o
  desenho mora em `SQLUI/Figures`. Rust, Go e Shell têm ainda as cercas `memoria`, `cola`, `pastas` e
  `alinhamento`. O `FigureTests` recusa cerca sem linguagem, traço de desenho, id repetido e figura citada em
  um idioma só.
- **Processo é figura que anda.** `FigureSteps` desenha o passo, guarda a altura da maior nota e traz o
  transporte (reproduzir, voltar, avançar, régua); `LanePlayer` faz o mesmo para uma troca de mensagens. Trocar o
  exemplo de uma figura de passos pede `.id(exemplo)`, ou ela continua no passo em que estava. Se o desenho
  muda de altura, os passos mais altos vão em `tallest`.
- **Programa que anda é `ProgramPlayer`** (`CodeUI/Figures`): o código com a linha da vez, a memória na sintaxe
  da cerca `memoria` e a saída, com o que mudou aceso sozinho. `CodeStage` põe outra coisa ao lado do código,
  `CallStack` desenha as chamadas em andamento, e `Lifelines`, a vida de donos e referências.
- **Chamada seguida do resultado em comentário também é diagrama digitado.** `direction(30); // [0.866, 0.5]`
  tem linguagem e nenhum traço de desenho: passava no `FigureTests` e no `diagramas-de-texto.py`, e saía
  como uma lista de números. Se o bloco mostra valores, é figura com controle, e a chamada colorida vai
  dentro dela (`LiveCode`). Fica como bloco o código que se lê como código: uma função, uma declaração.
- **Todo bloco de código tem cor e fica no centro da caixa.** O `CodeBox` dos cursos de peças escolhe o realce
  pela linguagem das crases (`ts`, `sql`, `html`, `svg`, `css`); `text` e `console` saem sem cor. O teste
  `everyCodeFenceHasColor` recusa uma linguagem sem realce.
- **O que é mais estreito que o cartão fica no centro.** O cartão centraliza a figura; dentro dela, o
  seletor, o desenho e a nota ficam cada um no centro, para uma nota comprida não empurrar o desenho.
  `alignment: .leading` na raiz de uma figura é quase sempre erro.
- **O leitor de tela não lê Markdown.** `accessibilityLabel(nota)` diz as crases e os asteriscos, e a dica do
  mouse também. Um desenho se descreve com `.figureDescription(texto)`, que tira a marcação e se cala quando o
  texto é a própria nota da figura; o resto passa por `MarkdownText.plain`. Fora de `FigureSteps`, a figura diz
  qual é a nota com `.environment(\.figureNote, nota)`.
- **`Toggle` com `.switch` e `TextField` não dizem o nome ao leitor de tela.** O macOS deixa o rótulo fora da
  chave, e o do campo vira só o texto de fundo. Use `.toggleStyle(.namedSwitch)` e um `accessibilityLabel` no
  campo e no `Stepper` cujo rótulo é o próprio valor.
- **`.accessibilityLabel("xid \(n)")` põe separador de milhar no número** quando o tipo inferido é
  `LocalizedStringKey`. Para um identificador, `Text(verbatim:)`.
- **Contagem é `lang.many(n, "row", "rows", "linha", "linhas")`** (`LearnCore/Counts.swift`), e `lang.noun` quando o
  número já está escrito. `"\(n) linhas"` só se `n` nunca for 1. Quantidade leva `lang.number`; posição, porta e
  número de sequência ficam sem separador.
- **Uma suíte que gira o laço de eventos mora num alvo de testes só dela.** Junto com `CoursePlacesTests`, a
  `SpokenFigureTests` encerrava o processo com código 0 e sem a linha "Test run": a suíte parecia verde e metade não
  rodou. Depois de rodar tudo, conte as linhas "Test run with" (uma por alvo), não só os erros.
- **`SpokenFigureTests` ouve as figuras de todos os cursos.** `COURSE=`, `ONLY=` e `TURNS=25` (mexe nos controles)
  restringem ou aprofundam, e `SPOKEN=<pasta>` grava o que se ouviu. Um botão apertado pela acessibilidade fora
  de um laço aninhado para o laço do processo, e os testes acabam com código 0 sem dizer nada.
  Junto moram o `TypedFigureTests` (digita em todos os campos) e o `SweptFigureTests` (leva os controles aos extremos);
  com `ONLY=<ids>` e `SWEPT=<pasta>` ou `TYPED=<pasta>`, cada estado vira uma foto, e `WIDE=388`, `BIG=1.5` e `LIGHT=1`
  mudam a largura, a letra e o tema. Tudo corre num bloco só do laço: sem um `autoreleasepool` por leitura, a suíte
  chegou a 5 GB, e sem um `CFRunLoopWakeUp` no fim ela podia dormir para sempre, porque os laços de dentro gastam o aviso
  de que o prazo do de fora acabou.
- **`--filter FigureTests` também roda testes do `SQLCoreTests` que sobem o PostgreSQL**, porque os arquivos de lá
  acabam em `FigureTests`. Só o alvo das figuras é `--filter '^FigureTests\.'`.
- **Id repetido em dois grupos some com uma figura sem ninguém acusar:** a primeira sai nos dois lugares.
- **`photographFigures` só mostra o estado inicial.** `STEPS=0,3,7` fotografa cada passo de uma `FigureSteps`.
  Numa figura com seletor, troque o valor inicial por um momento, fotografe cada estado e desfaça.
  `FIGURES=<pasta>`, `COURSE=<curso>` e `ONLY=<ids>` escolhem.
- **Não pinte um retângulo atrás de um texto para tapar uma linha.** A cor do cartão muda com o fundo e a
  aparência, e `.blendMode(.destinationOut)` sai claro na foto. Pare a linha antes do texto (`LaneDiagram`).
- **O enum de um `FigureGroup` é uma `View`, preso ao `MainActor`.** O dado que um teste lê vai numa
  `nonisolated extension`.
- **Uma `Grid` com `maxWidth: .infinity` e textos em `fixedSize` passa uns pontos da largura do cartão**, e a
  foto não mostra corte: compare a margem com a das outras figuras, a 150%.
- **`ViewThatFits` em cada linha mistura dois arranjos na mesma lista.** Ponha-o em volta da lista inteira.
- **Coluna estreita parte a palavra a 150%**, porque o título cresce até 1,6 e as medidas só até 1,4. Dê
  folga, ou limite a fonte.
- **`Text("\(n)")` formata o número pela região** (14.336). Posição e tamanho usam `Text(verbatim:)`.
- **A tabela do Markdown separa a célula em todo `|`, mesmo dentro de código.** Texto com `|` vai para
  uma `FigureTable`.
- **`swift test --skip-build` depois de uma compilação que falhou roda o binário antigo e passa.**
- **`FlowLayout` recebe de volta a largura que pediu, com outro arredondamento.** Sem a folga de meio ponto, a
  última peça descia para uma linha sem altura reservada e cobria o que vinha embaixo.
- **O Voltar é do app, e não do curso.** `Library` guarda por onde o aluno passou (`VisitHistory`), com as
  páginas do app e as telas de todos os cursos na mesma fila, e o `RootView` põe o botão na barra de todas.
  Um curso novo não faz histórico próprio: basta o `location` do `CourseHost` dizer a tela aberta. As setas
  para o exercício vizinho são ∧ e ∨.
- **Na troca de capítulo com uma seção pedida, a tela que sai recebe o `onChange` antes da que entra** e
  consumia o pedido: o capítulo novo abria no topo. O `jump` do `tracksReading` só vale para a tela cuja
  rota está aberta. O `ChapterScrollTests` confere isso, a volta ao ponto de leitura e a página solta
  depois do salto, nas telas de verdade; numa tela de imitação o erro não aparecia.
- **A borda da rolagem é `.hard`, e quem a põe é o `measuresPane`.** Com `.soft`, um painel escuro passava por baixo da
  barra na aparência clara e o nome da tela ficava ilegível. Uma tela nova não escolhe a borda dela.
- **A leitura guarda a linha, e não a distância do topo** (`PagePlace`, no `LearnUI`). Mudar a letra, a largura ou o
  idioma muda a altura de tudo o que está acima, e o `onScrollTargetVisibilityChange` se cala depois de um salto ou de
  uma mudança de largura: meça as linhas na hora, não guarde o último aviso. Um bloco novo numa página de leitura
  precisa de `pageRow` ou `pageSegment`, com o mesmo nome nos dois idiomas.
- **O id de um bloco da leitura é a posição dele e o capítulo, nunca o texto.** Com o exemplo traduzido no id, a
  troca de idioma desmontava a figura e ela voltava ao começo, só em Rust, Go e Shell. Só a posição também não serve:
  o mesmo id em dois capítulos levava a leitura para a linha errada.
- **Uma amostra traduzida se guarda pelo número, e não pelo texto** (`SampleText`, no `ShellUI`). O texto guardado
  ficava no idioma antigo, e o seletor sem nada marcado.
- **O modo de teste grava o progresso em dois arquivos por curso, um por idioma**, como o app: sem isso, um teste de
  troca de idioma passa sem ter lido nada do outro.
- **Quem decide onde a linha quebra é o `NSTextStorage`** (`lineBreak(before:within:)`), e não o delegate do layout,
  que só veta uma quebra por vez. Uma subclasse em Swift troca cada letra por uma ponte e deixa a digitação 10 a 20
  vezes mais lenta; o `CodeStorage` cria a subclasse em tempo de execução, sobre a classe do sistema.
- **A posição de uma rolagem se acerta dentro do layout, e não depois dele.** Quem corrige num `Task` ou num
  `DispatchQueue.main.async` desenha antes um quadro no lugar errado: a cada ⌘+ a página piscava noutra seção. O marcador
  da linha é uma `NSView`, e o `layout()` dela roda com todas as linhas já postas e nada na tela. Um teste que só olha o
  fim não vê isso: o `PlaceTests` mede a linha depois de cada entrega do Core Animation.
- **A barra lateral e o painel são vidro por cima da rolagem.** Abrir ou fechar um deles muda a coluna de texto, e a
  largura da rolagem continua a da janela. Quem esperava a largura mudar não segurava a leitura, que andava até 1.450
  pontos. Pergunte às linhas se elas mudaram de lugar no documento.
- **O quadro de uma `NSView` que voltou à tela pode ser o de quando ela saiu.** Leia de novo depois do layout. E o AppKit
  arredonda a rolagem para um ponto inteiro: não é o leitor rolando.
- **Um `.id` numa linha de `ForEach` passa a ser a identidade da linha inteira.** Com o texto do código nele, trocar o
  idioma trocava a linha em Rust, Go e Shell: a figura voltava ao começo e a leitura perdia o lugar. Ponha o `.id` dentro
  de uma pilha (`VStack(spacing: 0)`). A linha velha ainda fica na janela até a troca acabar: o marcador que vale é o
  último atualizado.
- **O teto de um campo de figura é um `TypingLimit`, e quem corta é o `LimitedField`.** Cortar dentro da figura dá o
  veredito de outro texto: a do GLR lia sete tokens e aceitava `1+2+3+4+`. Cortar no `set` do `Binding` deixa a sobra à
  vista, e cortar no `onChange` faz a figura calcular uma vez com tudo: trezentas letras coladas na do GLR passavam de
  7 GB. O campo escreve num rascunho, a figura recebe só o que coube, e o teto aparece ao lado. O `TypedFigureTests`
  digita em todos os campos dos dez cursos, na coluna de 388 pt, e acusa também a figura que um texto comprido alarga; o
  veredito contra outra conta fica no teste do curso.
- **A frase de uma figura sai do estado, e tem de valer nas pontas.** "A janela cai à metade" subia a janela de 1 para 2, e
  "a ordem não faz diferença" aparecia em 180°. Zero, os dois extremos, dois valores iguais e o último passo são onde ela
  mente. `SWEPT=<pasta>` com o `SweptFigureTests` escreve a frase ao lado dos controles em cada parada: leia, ponha a
  frase numa função do modelo e compare com a conta num teste.
- **`cacheDisplay` não desenha o efeito de borda da rolagem.** Uma foto fora da tela mostra o texto por baixo
  da barra mesmo com `.hard`; o fundo do `heroUnderToolbar`, que é uma view comum, aparece.
- **A barra só relê o rótulo, a dica e o tamanho de um item quando o `.id` dele muda.** Um botão desligado que
  diz o que falta, ou um caminho que encolhe, precisa de um `.id` feito do texto que muda.
- **Código comprido usa o `CodeScroll`, e um título na barra usa o `PathFit`.** O primeiro encolhe a letra até um
  piso e depois rola de lado; o segundo tira o contador, depois o capítulo, e só então corta o título.
- **Caminho, faixa do enunciado e selo são uma peça só, em `LearnUI`: `PathBar`, `PromptBanner` e `Pill`.** Cada curso
  tinha a sua cópia, e SQL e Parsers foram ficando diferentes dos outros oito. Um curso novo usa essas; o que
  ele precisar a mais entra como parâmetro, não como cópia.
- **Uma escolha feita numa lista não rola o painel para longe dela.** No navegador de bolso, clicar numa diferença levava
  o inspetor até o elemento na árvore e escondia os dois valores que o aluno queria comparar.
- **O selo do cabeçalho e o painel de testes leem o mesmo `savedRun`.** Sem rodada nesta sessão, os dois falam do
  resultado gravado; cada um com a sua conta, eles se contradiziam ao reabrir ou ao trocar o idioma.
