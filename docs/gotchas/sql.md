# Gotchas do curso de SQL

O que custou tempo no curso de SQL (parte disso quando ele ainda era um app separado) e a regra
que evita repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## Visual

- **O curso segue o Liquid Glass do macOS 26, não o visual antigo.** A primeira versão desenhava
  botões e cartões à mão, com cores fixas, e parecia um app legado ao lado do Language Model
  Builder. Regra: botões com `.glass`/`.glassProminent`, grupos de botões em `ActionBar`
  (`GlassEffectContainer`), vidro só na camada de controles e conteúdo em superfícies discretas
  com cantos concêntricos (`Theme.cardRadius`/`innerRadius`). Nada de `ButtonStyle` próprio.
- **Itens `.primaryAction` da barra não vão para a direita quando há inspector.** Ficam colados no
  título. Regra: o botão do painel mora na `.toolbar` do conteúdo do inspector (com
  `ToolbarSpacer(.flexible)`); com o painel fechado, volta para a barra principal.
- **`safeAreaInset` no `List` da barra lateral deixa o texto da lista por baixo do rodapé.** O
  efeito de borda de rolagem não vale para o `List`. Regra: rodapé num `VStack` abaixo da lista.
- **O painel da direita precisa ser preso ao `NavigationSplitView`, não ao detalhe.** Preso ao
  detalhe, ele fica embaixo da barra e com o fundo escuro do conteúdo, diferente do app de
  referência. Regra: `.inspector` no split view, com fundo `BehindWindowMaterial()`. Só isso já
  dá a coluna de altura total.
- **`.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)` desliga o efeito de borda da
  rolagem.** Uma versão deste arquivo o recomendava para o painel; com ele, o texto de qualquer
  tela que rola passava nítido por baixo do caminho na barra. Regra: não usar. A barra fica com o
  fundo que o sistema desenha, e o estilo do
  efeito é `.hard` em toda tela, posto pelo `measuresPane`.
- **Cor fixa de fundo some mal no painel translúcido.** Regra: dentro do painel e no código no
  meio do texto, `Theme.fill`, `Theme.inlineCode` e `Theme.selection` (branco com opacidade).
- **Títulos na fonte do sistema, serifa só no texto corrido.** `Theme.pageTitle`,
  `sectionTitle`, `screenTitle`; coluna de leitura `Theme.measure` centrada, e cartões, figuras,
  tabelas e código saem dela até `Theme.wideMaxWidth` (`wideBlock`; veja Responsividade no
  `gotchas.md`).
- **`.clipped()` no `ScrollView` não é remédio para vidro aparecendo atrás da barra.** O sintoma
  (botões em vidro de um cartão nítidos atrás dos controles da barra) vinha da barra com o fundo
  escondido, e o recorte só o disfarçava, cortando também o conteúdo que deveria rolar por baixo
  da barra, desfocado. Regra: nenhum `.clipped()` em `ScrollView` de página. O único que sobrou
  está no cabeçalho da Visão geral, onde recorta o brilho desfocado que passa da própria faixa.
- **Desde o macOS 14, `NSView` não recorta o próprio desenho (`clipsToBounds = false`).** A
  margem de números do editor desenhava uma linha até o topo da janela. Regra: a margem não é
  mais uma `NSRulerView` (veja `docs/gotchas/parsers.md`), e a view dela liga `clipsToBounds`.
- **`ScrollView([.horizontal, .vertical])` centraliza conteúdo menor que ele.** A grade de
  resultado ficava no meio do painel. Regra: `.defaultScrollAnchor(.topLeading)`.
- **Botão só com `Image(systemName:)` recebe do VoiceOver o nome do símbolo, às vezes errado**
  ("Ir ao final" no botão de voltar ao início). Regra: `Label("…", systemImage:)` com
  `.labelStyle(.iconOnly)`.
- **Um `NSScrollView` dentro da página prende a roda do mouse.** Regra: os editores usam
  `PassthroughScrollView`, que repassa a rolagem vertical quando não tem o que rolar.
- **Controle repetido no inspector e na tela é ruído.** O inspector explica; os controles ficam
  num lugar só.
- **Campo com HTML desenhado com `Text(campo)` mostra a tag, e tag que o `RichText` não conhece some
  calada.** Os termos das definições mostravam `<code>`, e `10<sup>18</sup>` virava `1018`. Regra:
  campo do guia com HTML passa por `GuideText` ou `GuideText.line`; `everyTagIsDrawn`
  (`GuideMarkupTests`, sem PostgreSQL) acusa o campo novo e a tag nova.
- **A serifa do sistema desenha `¹⁸` e `⁺` tortos e com um vão depois.** Regra: o `RichTextView` os
  põe na fonte do sistema. O que o Unicode não tem (`e^(−kn/m)`) sobe pela linha de base, com o
  `^(` e o `)` invisíveis no texto, para a cópia e o VoiceOver não lerem outro número.
- **O veredito vem antes do resultado, colado aos botões.** Embaixo de 34 linhas ele saía da tela, e
  quem errava não via aviso. O que nasce fora da vista chega com `pageScroll.reveal`, sem âncora,
  que só anda o que falta.

## PostgreSQL

- **O guia foi escrito no PGlite: sem workers paralelos, sem JIT e sem autovacuum.** Com os
  padrões de um servidor, planos dos exercícios saíam diferentes (`Gather Merge`, `Sort` extra,
  `Nested Loop` no lugar de `Hash Join`). Regra: `PostgresServer.configure()` aplica esses
  ajustes com `ALTER SYSTEM`, inclusive num servidor que já estava no ar.
- **`synchronous_commit = off` impede o VACUUM logo depois de um INSERT de marcar páginas como
  visíveis.** Sem o commit gravado no WAL, o hint bit não é posto, a página não fica all-visible,
  e um exercício de Index Only Scan falha. Regra: não usar commit assíncrono.
- **Escritas revertidas também incham as tabelas, e o planner estima linhas pelo tamanho do
  arquivo.** Depois de muitas correções, `clientes` tinha 3 páginas em vez de 1 e o plano trocava
  de algoritmo. Regra: corretores rodam em `loja_correcao`, trocado por uma cópia nova do modelo
  depois de cada correção (`DatabaseService.grade`). Rode todos os testes de um clique num `grade`.
- **LSNs gravados no setup do capítulo 22 vencem com a reciclagem do WAL.** `refreshWALRanges` regrava a
  faixa depois de cada cópia do modelo, mas cada verificação gasta um segmento de 16 MB, e os 256 MB do
  `wal_keep_size` acabavam em umas 17. Regra: antes de cada script, `hasLostWALRanges` olha se o primeiro
  arquivo da faixa ainda existe, e só então ela é regravada. Um slot ou um `wal_keep_size` maior guardaria
  WAL no disco do aluno para sempre.
- **Copiar o modelo com a estratégia padrão (WAL_LOG) passa ~350 MB pelo WAL.** Regra:
  `STRATEGY FILE_COPY`, meio segundo.
- **Mudou o jeito de montar o modelo? Suba `StoreDatabase.buildVersion`.** O marcador no
  `COMMENT ON DATABASE` guarda versão e impressão digital do conteúdo; sem isso, o banco antigo
  continua valendo.
- **`ANALYZE;` sem tabela, no setup de um capítulo, reanalisa o banco inteiro.** Quinze setups
  terminavam assim, e o do capítulo 16 deixa de propósito uma tabela com estatísticas velhas: o
  setup seguinte as corrigia e o exercício c16-e23 aceitava a resposta vazia. Regra:
  `StoreDatabase.statements(ofSetup:schema:)` troca o `ANALYZE` nu por um que só passa pelo
  schema do capítulo e por `public`.
- **Os schemas dos capítulos dividem o mesmo banco e repetem nomes de tabela** (`eventos` está em
  oito). `pg_class` ou `pg_stats` filtrado só por `relname`/`tablename` traz também as linhas dos
  outros capítulos. Regra: `oid = 'eventos'::regclass`, ou `schemaname` junto.
- **O texto de origem descreve o PGlite, não este servidor.** `standalone backend`, `fsync = off`,
  "sem lz4", "timeouts não disparam", "uma conexão só": tudo falso aqui. Regra: a troca é feita em
  `adaptations`, em `tools/sql/native.mjs`, cada trecho com a contagem exata de ocorrências;
  confira o fato no servidor do curso antes de escrever
  (`psql -h "$HOME/Library/Application Support/LearnThings/sql/run" -p 54318`), e rode
  `guideExamplesRunAsAnnounced`, que executa todos os exemplos.
- **Erro de conteúdo do guia entra em `corrections`, no mesmo `tools/sql/native.mjs`.** O HTML de
  origem (`tools/sql/sources/`) fica como é; `adapt` aplica `adaptations` (PGlite → servidor) e
  depois `corrections` (fatos errados no original), cada trecho com a contagem exata. Antes de
  aceitar um achado de revisão, procure o trecho no HTML: dois "erros" eram só perda do conversor
  para texto (um `2¹⁴` e uma caixa de aviso).
- **`lc_time`, `lc_numeric` e `lc_monetary` vinham do locale da máquina do `initdb`.** O guia
  diz que os três são `C` (capítulos 3, 6 e 13); eram `en_US.UTF-8` aqui e seriam `pt_BR` em
  outro Mac. Regra: `configure()` fixa os três em `C`.
- **Um corretor que só olha o estado final aceita "não fazer nada" quando o setup já deixa o estado
  certo.** Regra: `guideChecksRejectDoingNothing` tenta, em todo exercício, o editor como veio, um
  `SELECT 1` e a solução sem a primeira linha.
- **Enunciado que pede ordem precisa de `data-ordered="1"` e de desempate.** O c17-e16 pedia "da
  maior para a menor", mas a solução não tinha `ORDER BY` e a correção ignorava a ordem; MG e RS
  empatam. Regra: o enunciado diz o desempate, a solução ordena por ele, e a resposta errada que
  prova isso vai em `WrongAnswers.guide` (`plausibleWrongGuideAnswersAreRejected`).
- **Um exercício só cobra a regra que os dados dele exercitam.** `DISTINCT ON … data DESC` passava
  sem o `DESC` porque nenhum cliente mudava entre pedidos, e um `UPDATE` sem o `WHERE` do produto
  passava porque o `verify` só olhava aquele produto. Regra: rode a solução sem cada cláusula do
  enunciado; se ainda passar, mostre a linha que decidiu ou faça o `verify` olhar a tabela toda.
- **Regra que os dados da loja não exercitam vai para `tools/sql/checks/cNN.json`.** O corretor do
  guia compara com a solução só nesses dados, e mais de cem exercícios aceitavam resposta sem a cláusula
  do enunciado, constraint ao contrário ou o SQLSTATE certo vindo de outra tabela. Cada exercício
  declara ali os `cases` (dados ou verificação extras), o `expectOn` do erro e exemplos do que recusar
  e aceitar; o formato está em `tools/sql/checks.mjs`, e `guideChecksHoldTheirOwnExamples` cobra os
  exemplos. Regra: constraint, índice e permissão se conferem pelo efeito, nunca pelo nome.
- **A mensagem do erro não diz qual comando o provocou.** Um `INSERT` com UF de três letras passava no
  exercício que pede um `UPDATE`, e 59 dos exercícios de erro só olhavam o SQLSTATE. Regra: exercício de
  `check: error` declara `expectOn` (o que a mensagem diz) ou `expectIn` (o que o comando que falhou
  contém), com uma resposta errada em `rejects`; `errorExercisesSayMoreThanTheCode` cobra.
- **`BEGIN`, `COMMIT` e `ROLLBACK` do aluno valem o que ele escreveu, e mesmo assim nada fica.** O `NestedTransaction`
  os cumpre com savepoints dentro da transação que o app desfaz. Só `CALL`, `VACUUM`, `CREATE INDEX CONCURRENTLY` e os
  outros de `needsNoTx` rodam crus: no exercício, na cópia `loja_correcao`, jogada fora depois; no exemplo, na loja, com
  o aviso e o botão de restaurar. Regra: nunca pule um comando de transação sem dizer. O caso extra de um exercício
  cru acha o que a rodada anterior criou: no `verify`, procedure vai dentro de um `DO`, e o `setup` limpa antes.
- **Role, slot, `ALTER ROLE … SET`, `ALTER SYSTEM`, tablespace e outro banco não somem com a cópia.** São do servidor.
  `ServerState` lista cada um com o comando que o tira e o que o põe de volta: a cópia compara antes e depois, e o
  "Restaurar o banco da loja…" volta ao estado guardado no comentário do modelo. Catálogo partilhado novo
  (`pg_class.relisshared`) entra em `itemsSQL` e na lista do `ServerStateTests`. Quem mudar o texto desses comandos sobe
  o `buildVersion`: o estado guardado é comparado por ele, e com o texto antigo tudo parece sobra.
- **Conexão de administração não herda o que o aluno gravou.** Um `ALTER ROLE postgres SET` pode impedir até o login; as
  opções de partida da conexão ganham dele, e um `NOLOGIN` só sai com `postgres --single`. O corretor usa
  `connectToGrade`, que recomeça os parâmetros mudados.
- **O aluno é superusuário e pode trancar o servidor.** Um cartão com `DROP DATABASE postgres` fechava o curso para sempre:
  a administração entrava por esse banco. `ServerRepair` conserta por degraus, do comando comum ao `postgres --single`,
  que ignora papel, senha e `ALLOW_CONNECTIONS`, e à pasta de configuração refeita por um `initdb` à parte. Refazer o
  servidor (`destroy`) só no Restaurar, e só na pasta do curso. Estado novo que tranque entra em `ServerRepairTests`.
- **No macOS o PostgreSQL aceita `shared_buffers = '7000GB'`, e o Mac inteiro para.** A memória só é tomada quando
  lida, e um `TRUNCATE` ou um checkpoint lê tudo. Quem diz antes o que ele vai pedir é `postgres -C shared_memory_size`,
  sem subir nada. Teste de memória usa `PostgresServer.memoryLimit` e um pouco, nunca um número grande.
- **No modo de blocos da libpq, a etiqueta do comando vem no último bloco de linhas.** O resultado final chega sem linhas e
  com a etiqueta vazia, e apagava o `SELECT 6`: o Histórico do Editor dizia "sem comandos" em toda consulta.
- **`pg_file_settings` para no primeiro erro de sintaxe do `postgresql.conf`.** O que está no `postgresql.auto.conf` nem é
  lido: tirar o ajuste do aluno não basta quando o arquivo principal também não se lê.
- **Uma inscrição (`CREATE SUBSCRIPTION`) impede o `DROP DATABASE`, mesmo com `FORCE`.** `StoreDatabase.drop` a tira antes.
- **O Editor tem a sua conexão.** Na mesma do guia, um `SET SESSION CHARACTERISTICS` gravado no Editor mudava os cartões.
- **Um COMMIT imitado não troca o xid nem o `now()`, e não acaba com tabela `ON COMMIT`, cursor ou lock.** `CommitGap` só
  aparece quando o script olha para isso depois; aí o cartão roda de novo na cópia, com o COMMIT de verdade.
- **No Regex do Swift, `\b` não separa `contas.xmin`.** O padrão é o limite de palavra do Unicode. Use
  `.wordBoundaryKind(.simple)` para procurar em SQL.
- **O painel do laboratório não pode consultar por dentro de uma transação sem consulta.** A leitura tira a foto, e o
  `SET TRANSACTION` do aluno dá 25001. `probe` escolhe de onde ler.
- **Em exercício de `check: result`, o `verify` de um caso não roda.** Só o resultado é comparado, e um
  passo pulado que não muda o resultado passa. Regra: o `setup` do caso faz o passo aparecer no resultado
  (trigger, papel com RLS, `current_query()`). E `OFFSET … FOR UPDATE` trava também as linhas que pula:
  não serve de prova de que outro lote foi travado antes (c20-e6).
- **O detalhe de um teste dos exercícios práticos aparece como texto puro** (`TestResultsView`): sem
  `<code>` nem `<b>`, embora o `i18n.mjs` o confira como HTML.
- **O laboratório de concorrência muda `loja` de verdade (COMMIT).** Ele devolve os valores no fim
  do roteiro e ao recomeçar; ao sair, o `applicationShouldTerminate` do Learn Things chama o
  `prepareToQuit` do curso, que espera esse restauro (`concurrencyLab.finish()`) antes de parar o
  servidor, por no máximo 3 s. `willTerminate` não serve: é síncrono.
- **Revisão de conteúdo com muitos subagentes de uma vez estoura o limite de uso.** Um grupo de
  dois ou três capítulos por vez, perguntando antes do próximo.

## Swift

- **`internal` é palavra reservada**: `if let internal = …` não compila.
- **`defer` que altera o valor devolvido não muda a cópia já devolvida.** Regra: ajustar antes do
  `return`.
- **O `actool` resolve caminhos relativos na pasta de outro processo.** Ele repassa o trabalho a
  um daemon compartilhado, e com outra sessão compilando ícone ao mesmo tempo o erro citava a
  pasta de outro projeto. Regra: `Icon/compile.sh` passa só caminhos absolutos e confere se o
  `Assets.car` saiu.
- **Ler `@Environment` fora da hierarquia derruba o app.** `TestNotices.hasContent` é chamado
  numa cópia da view, fora da árvore; quando ela passou a ler `app.language` para montar o
  título do erro, o app parava com `EXC_BREAKPOINT` ao abrir um exercício com erro. Regra: função
  chamada de fora do `body` devolve dados, e o texto é montado no `body`.

## Testar no curso aberto

- Para abrir numa tela: `./build.sh run -route sql/<rota>`. Rotas (`Sources/SQLUI/Navigation.swift`):
  `welcome` (a Visão geral), `chapter:c01` … `chapter:c33`, `exercise:<id>` (os ids estão em
  `Resources/sql/pt/exercises.json`), `editor`, `plan`, `concurrency`, `schema`. Com
  `-anchor c01-3` (seção) ou `-anchor c01-e3` (exemplo, exercício ou pergunta) o capítulo rola até
  lá. `-appearance light|dark|light-hc|dark-hc` força a aparência; `-window 1160x680` abre no
  tamanho mínimo.
- `-test` mostra o que pedia clique, sem tocar no progresso do aluno (ele vai para um arquivo
  temporário): num exercício, `-test starter|solution|arquivo.sql` roda os testes; no editor,
  `-test run` executa; no lab de concorrência, `-test 4` anda quatro passos. As capturas do
  README saem assim, no escuro, com `-window 1440x900`, reduzidas para 1440 de largura.
- **A sequência de leitura não é a lista de capítulos.** Ela inclui o Plano e a Concorrência
  (⌘→ passa por eles), e a barra dizia "15 de 35" enquanto a Visão geral dizia 33. O "N de M"
  conta só capítulos.
- **Coluna de largura fixa numa tabela esmaga a coluna flexível na janela mínima.** Na árvore
  de planos o nome do nó virava "H…"; abaixo de 520 pt a barra de tempo sai e a coluna de
  linhas encolhe.
- **O mínimo da janela é a soma das colunas.** Barra lateral (ideal 260) + conteúdo (mínimo 560) +
  painel (ideal 340) = 1160 (o `.frame(minWidth: 1160)` de `SQLCourse.swift`). Com
  `minWidth: 1100` o SwiftUI não encolhia nada: empurrava 30 pt da barra lateral para fora da
  janela. Um `HStack` de controles com `.fixedSize()` mais largo que a coluna vaza para os dois
  lados; `ViewThatFits` com a versão empilhada resolve.
- A captura sai em 1x (1440×900 px) quando a janela está numa tela comum; não suponha Retina ao
  recortar.
- Os testes do SQL levam ~5 min (os dois idiomas), quase tudo nas correções de plano e nos
  exemplos do guia, cada uma numa cópia nova do banco.
- **O painel fica disponível em toda tela, a Visão geral também.** Com `isPresented` igual a
  `showInspector && !overview`, o SwiftUI devolvia `false` pelo `set` ao entrar na Visão geral, e isso
  gravava a preferência. Uma tela sem painel próprio ganha um; não desligue o painel por rota.
- **Confira também com "Aumentar contraste" do sistema ligado**, não só com `-appearance
  light-hc`: o azul da seleção escurece e a borda suave de rolagem some. Ícones e selos com
  cor na barra lateral usam `rowTint`, que fica branco na linha selecionada
  (`backgroundProminence == .increased`).
- **No escuro com "Aumentar contraste"**, o sistema deixa texto e ícone da linha selecionada num
  azul-claro apagado. Todo rótulo de linha da barra lateral leva `whiteWhenSelected()`, e o
  ícone também: ele não herda o estilo do `Label`, nem obedece a `.tint`. Fora da seleção o
  modificador não mexe em nada, para a cor do sistema continuar valendo. Só se vê com o
  sistema da VM no escuro; `-appearance dark` sozinho mostra o mesmo defeito.

## Dois idiomas

- **O banco é um só, com nomes em português, nos dois idiomas.** Uma tentativa anterior criou um
  esquema em inglês (`store`, `customers`, `products`) e um diretório de dados por idioma; o SQL
  dos exemplos deixava de ser o mesmo e a correção precisava de duas cópias de tudo. Regra: o SQL
  é idêntico byte a byte entre os idiomas (só comentários e literais que são texto mostrado ao
  aluno mudam), e o inglês explica o que cada tabela guarda no Esquema. O progresso também é um
  só: `LearnThings/sql/progresso.json`.
- **O inglês não sai do extrator.** `node tools/sql/extract.mjs` escreve `Resources/sql/pt/` e
  depois roda `tools/sql/i18n.mjs build`, que monta `Resources/sql/en/` com a estrutura do
  português e o texto de `tools/sql/translations/en/`. Cada entrada guarda o sha1 do trecho
  português; se ele mudou, o build para e `node tools/sql/i18n.mjs stale` lista o que
  retraduzir. `englishWasBuiltFromThisPortuguese` (`LanguageTests`) falha se o `guide.json` em
  inglês foi montado de outra versão do português.
- **`node tools/sql/i18n.mjs check` antes de commitar conteúdo ou textos da interface.** Ele
  confere traduções que faltam, velhas ou órfãs, SQL igual a menos de comentários, tags e
  `<code>` iguais, português que sobrou no inglês, e os pares `t("en", "pt")` do Swift
  (`Sources/SQLCore` e `Sources/SQLUI`) nos dois sentidos. Nome próprio português citado de
  propósito leva `"allow": "portuguese"` na entrada (no Swift,
  `tools/sql/translations/en/allowed-portuguese.json`).
- **SQL sem comentário passa igual para o inglês, com os rótulos e as mensagens em português.** O `check`
  não reclama. Exemplo que imprime texto próprio (`'tabela inteira'`, `RAISE NOTICE`) precisa de uma
  entrada com `"allow": "literals"`; texto que é só `<code>` com nome genérico, de `"allow": "code"`.
- **O texto do laboratório de concorrência é conteúdo, não Swift.** Os roteiros (`scenarios`) e o
  modo livre (`free`: título, resumo, desfecho por nível e a ajuda do painel) ficam em
  `Resources/sql/pt/concurrency.json`, escrito à mão (o `extract.mjs` não o toca); o inglês sai
  dele pelo `i18n.mjs build`, com o texto de `tools/sql/translations/en/concurrency.json` e o SQL
  dos passos copiado. Roteiro novo ou texto mudado: edite o português, `node tools/sql/i18n.mjs
  source concurrency <arquivo>`, traduza, `adopt concurrency <arquivo>` e `build`. O roteiro
  guarda só o id do capítulo; o botão "Ler o capítulo" mostra o título do guia. Ficam em Swift
  os rótulos da interface, o que é montado a partir do estado e o SQL com que os editores do
  modo livre abrem (`defaultFreeSQL`, igual nos dois idiomas).
  `concurrencyScenariosHaveTheSameShape` e `concurrencyFreeModeHasTheSameShape` (`LanguageTests`)
  conferem os dois idiomas.
- **A ordem das alternativas das perguntas não é a do HTML de origem.** No original a certa era a
  B em 81 de 142. `placeCorrectOption` (`extract.mjs`) põe a certa na posição
  (capítulo + número da pergunta) % 4 e mantém as outras na ordem; a `key` continua a letra do
  original, e é ela que o progresso guarda e que chaveia a tradução (`options/A`…). A letra na
  tela sai da posição (`GuideQuiz.letter(at:)`). Regra: explicação de pergunta não cita
  alternativa por letra nem por posição ("a terceira"); cite o conteúdo.
- **A numeração exibida não é o id a partir do c33.** O c33 aparece como capítulo 25 e c25…c32
  aparecem como 26…33. Ao conferir "veja o capítulo N" no texto, use o número exibido.
- **Menus do sistema seguem `AppleLanguages`, não o idioma do Learn Things.**
  `AppLanguage.save()` (`LearnCore`) grava `AppleLanguages` junto com `appLanguage`, e `-lang` o
  põe no domínio de argumentos; os menus Editar, Janela e Ajuda só trocam ao reabrir o app, o
  resto troca na hora.
- **Um bloco de código cujo `lang` contém `psql`, `sql` ou um dialeto é tratado como SQL** pelo
  conferidor; ao traduzir a etiqueta ("sql (já rodou no setup)"), mantenha a palavra.
- **Cache de view precisa saber do idioma.** As linhas do capítulo ficavam num cache por id; na
  troca de idioma a tela antiga ainda redesenhava uma vez com o capítulo do idioma anterior e
  gravava esse texto sob o mesmo id, e o corpo do capítulo seguia em inglês com o resto em
  português. Regra: o cache guarda o valor de origem e confere se ele é o mesmo.
- **A barra de ferramentas mede o item quando ele entra.** Trocar o texto de um `ToolbarItem` de
  curto para longo deixava o caminho cortado ("Funda… › The rel…"). Para mudar a forma conforme
  a largura, use dois itens em `if/else`, não um item com texto que muda.
- **Na largura mínima, conferir os dois idiomas.** Inglês e português quebram em lugares
  diferentes: o tamanho "104 kB" e "SESSION A · XID" só cortavam num deles.
- **Texto fora de `en/` e `pt/` não passa pela tradução.** Os testes de sobras de português olham só `en/`. O que
  aparece na tela, mesmo gravado em `database.json` ou dentro de um SVG, sai por idioma.
- **Texto cortado ou riscado numa figura não aparece em teste nenhum.** `tools/figures/check.swift`
  mede as letras de cada SVG de um JSON e aponta texto fora da figura, sobre outro texto ou cruzado
  por um traço. Rode-o nos dois idiomas depois de mexer numa figura do `guide.html`: a tradução pode
  ser mais larga que o original.
- **`d-line-muted` é cor de borda, não de seta.** No escuro ela quase some no fundo, e as chaves
  estrangeiras do diagrama da loja não se viam. Traço que carrega informação usa `d-line`.
- **A figura e os exemplos do capítulo usam os mesmos dados.** A árvore do capítulo 12 omitia Áudio,
  e o intervalo de Eletrônicos não batia com o do exemplo. Ao cortar um nó de uma figura, refaça os
  números ou diga que falta algo.
- **O teto do caminho na barra sai dos botões que a tela mostra.** O item que não cabe vai inteiro para
  o », sem reticências. Botão novo na barra entra no `buttons` do caminho (`ScreenButton`).
- **A consulta de verificação não é do aluno.** Mensagem sobre o resultado dela usa
  `source: .verification` no `ResultCompare`, senão cita uma coluna que ele nunca escreveu.
- **Erro mostrado com `localizedDescription` precisa ser `LocalizedError`.** Sem isso a tela diz só
  "SQLCore.PGError erro 1".
- **A Visão geral tem caminho na barra, como nos outros cursos.** Se o texto rolado aparecer por
  baixo dele, o conserto é no `heroUnderToolbar`, que é de todos, e não tirar o caminho de um curso.
- **Um desenho nativo no guia é um bloco `drawing`.** Uma edição de `tools/sql/native.mjs`, ou do arquivo do
  capítulo em `tools/sql/chapters`, põe a marca `<figure class="x-drawing" data-drawing="id" data-title="…">` no
  lugar do trecho do `guide.html`, e o `SQLUI/Figures` desenha. Teoria nova de um capítulo entra pelo mesmo arquivo.
- **"Desfazer ao final" é uma promessa, não um padrão.** O executor passava sozinho para o modo sem
  transação quando via um `COMMIT`, e o editor gravava um `DELETE` com o Desfazer ligado. Regra: quem
  mostra "desfeito" chama o `ScriptRunner.run` com `alwaysUndo`. O modo como veio é só para o que já
  nasce controlando a transação: setups, exemplos com `BEGIN` no original e experimentos abertos.
- **Plano de escrita se mede com a escrita desfeita.** Rodar o `DELETE` e depois o `EXPLAIN ANALYZE`
  mede uma tabela sem as linhas. O `tryRun` abre o savepoint antes do comando e volta a ele antes de medir.
- **Linha a menos abaixo de um `Limit` não é erro de estimativa.** O nó parou de ser lido. Só vale
  comparar o que foi lido até o fim, como o que alimenta um `Sort`.
- **A loja como está raramente separa a resposta certa da quase certa.** Nove exercícios aceitavam o
  erro que o próprio enunciado avisa (o limite do `BETWEEN`, o ano esquecido, a soma que por acaso
  fecha). Ao escrever um exercício, escreva a resposta errada que ele quer evitar em `rejects` e crie o
  caso em que ela falha.
- **`relfilenode` se repete entre bancos.** A cópia de correção nasce da loja, com os mesmos números, e
  o `pg_buffercache` é do servidor inteiro: toda consulta nele filtra por `reldatabase`.
- **Um caso que mede a resposta precisa dizer o que mediu.** O `verify` com colunas como
  `le_so_o_necessario` ou `criou_indice` recusava certo e explicava mal: o aluno lia "1 linha esperada não
  aparece" sobre uma coluna que ele nunca viu. Quem mede declara `says` no caso (`tools/sql/checks.mjs`),
  com o valor medido no texto, e a saída mostra só os comandos do aluno.
- **`ROLLBACK` não desfaz tudo.** `PREPARE` e as travas de sessão do `pg_advisory_lock` continuam na
  conexão, que é a mesma para todos os cartões. O `ScriptRunner` limpa os dois depois de cada execução
  desfeita.
- **Nomes de tabela e de índice se repetem entre os capítulos.** Há oito tabelas `eventos` no banco.
  Consulta em `pg_class` por `relname` compara `oid` com `'nome'::regclass`, que segue o `search_path`.
- **`ScrollPosition.scrollTo(id:)` prende a página no alvo.** Enquanto ninguém rola com o trackpad, qualquer mudança
  de layout volta a ele, mesmo depois de uma rolagem feita pelo código ou por acessibilidade. O capítulo só o usa
  para abrir na posição certa e o solta depois. O `proxy.scrollTo` não guarda o alvo.
- **Um salto na pilha preguiçosa se confere medindo, e não com hora marcada.** Ela só estima a altura do que nunca foi
  desenhado. Duas rolagens com 150 ms entre elas acertavam num Mac folgado e paravam antes do título num ocupado. O
  `SectionJump` rola até a medida do alvo dizer que ele está no topo.
- **Uma mudança de conteúdo na mesma passada em que a pilha preguiçosa corrige a posição não chega à tela.** A página
  abria no cartão salvo, uma tabela acima dele mudava de altura 0,1 s depois, e o "esperando" do cartão, posto naquele
  instante pela execução automática, ficava velho até a mudança seguinte. O corpo tinha sido avaliado com o valor novo.
  Regra: o que começa sozinho ao abrir a página espera `SectionJump.hasSettled`. Não espere o salto acabar: até lá o
  `PagePlace.pin` segura a linha quando o resultado de um exemplo de cima a empurra, e sem ele a figura descia até
  800 pt. O teste só vê a primeira parte com `Task.sleep` (o `screen.wait` força o layout e separa as duas passadas) e
  com a barra da janela por cima (`bar: true`).
- **Dois donos descontam o mesmo empurrão, e a página salta o dobro.** O exemplo acima da figura cresceu 803 pt: a pilha
  descontou, o `ScrollPosition`, que ainda guardava o alvo da abertura, descontou de novo, e a página ficou 803 pt abaixo
  até a medida seguinte. O alvo é solto assim que a página para nele, e dali em diante só o `PagePlace` a segura. Um teste
  que olha a posição no fim não vê isso: `theExampleAboveTheSavedRowDoesNotPushIt` olha cada quadro.
- **Voltar ao curso não é abrir o curso.** O `.task` da tela roda a cada volta. Chamar `start()` ali jogava fora as
  sessões e apagava o Testar por 1,2 s com o servidor pronto. O `ensureRunning` confere por trás, na fila das correções
  (entre uma e outra a cópia não existe), e só recomeça se o servidor não atende.
- **Texto que cita um número do banco precisa do banco naquele estado.** O roteiro de concorrência dizia
  "o estoque termina em 10", e o aluno já tinha gravado outro valor. O roteiro põe os valores de
  `watch.start` antes de começar e devolve os do aluno no fim.
- **O `SQLCoreTests` usa um servidor só, e dois processos se derrubam.** Quem termina primeiro o para no
  `atexit`, e o outro cai com "server closed the connection unexpectedly", às vezes no preparo do banco,
  o que parece defeito do setup. O `DatabaseTests.shared` segura `tests.lock`: o segundo processo espera.
- **O último resultado do `GuideVerdict.user` nem sempre é do aluno.** `tail` diz se foi a verificação ou o
  JSON do plano, e `inCase`, que as linhas vêm dos dados de um caso extra. A tela e o Explicar consultam
  os dois antes de mostrar as linhas como "seu resultado".
- **Uma conexão para todos os cartões pede fila.** O `DatabaseService.run` atende na ordem, e o
  `QueryTicket` diz quem espera e cancela só o próprio pedido. Cancelar pela conexão derrubava a consulta
  de outro cartão.
- **A folha de uma figura não pode medir o `NSApp.keyWindow`.** Com o app atrás de outro ele é `nil`, a
  folha abria do tamanho da coluna e "Ampliar" não ampliava. Use a janela principal.
- **`pg_partition_tree` de uma tabela comum volta vazio.** Somar o tamanho por ele dá nulo fora das
  particionadas; o `SchemaCatalog` recorre ao tamanho da própria tabela.
- **Coluna ou texto novo na loja pede a linha em inglês no `StoreGlossary`.** O banco fica em português
  nos dois idiomas, e o teste do glossário cobra as colunas e os textos fixos da loja.
- **O capítulo é uma pilha preguiçosa, e o `@State` de um cartão se perde quando ele sai da vista.** O
  veredito e a saída sumiam ao rolar. O que o cartão mostra fica no `ChapterCards`, criado pela página.
- **Posição inicial da página vai no `init` do `ScrollPosition`, não num salto depois de aparecer.** Num
  capítulo longo o topo aparecia primeiro. O salto em `onChange` fica para quem já está na página. Mesmo assim o primeiro
  quadro sai pela altura estimada, centenas de pontos fora do lugar: a página só aparece quando a `NSView` da linha está
  no alto (`PagePlace.isAtTop`). A medida do SwiftUI não serve, diz que chegou antes de as linhas de cima crescerem.
- **O pageinspect mostra as tuplas mortas das execuções anteriores.** O laboratório guarda o próximo xid
  ao começar e esconde o que morreu antes dele. A ordem vem de `age(t_xmin)`, porque o `lp` é reaproveitado.
- **Os trechos que a correção procura no plano não são texto para o aluno.** "on lojas" é um pedaço de
  linha do EXPLAIN; toda recusa de plano passa por `GuideGrader.planTerm`.
- **O aviso pronto da libpq mistura idiomas.** "WARNING" vem do servidor, em inglês, e "DICA" a biblioteca
  traduz pelo sistema. O `NoticeBox` monta o texto com os campos do resultado, com rótulos em inglês.
- **Código 57014 é o prazo ou o botão Parar.** `PGError.timedOut` e `PGError.interrupted` os separam; o que o
  aluno parou não é erro dele, e não marca linha nem fica vermelho.
- **Resposta que depende do fuso da sessão pede um caso em UTC.** A conexão do app abre em Brasília, e um
  `::date` direto passava como se o fuso estivesse no código.
- **Bloco novo no meio de uma seção desloca as traduções dela.** A chave leva a posição do bloco
  (`c25-10/16`): renumere as seguintes no `cNN.json` antes do `build`, senão todas aparecem como mudadas.
- **O SVG do `guide.html` já foi corrigido pelo `native.mjs`, e o original não.** Um `find` copiado do original
  não casa. Regra: `svgFigure(rótulo)` para trocar uma figura, e conferir em `native.mjs` se o trecho foi mexido.
- **`expect: "Index Scan"` num plano recusa `Index Only Scan`.** E a palavra SubPlan nunca aparece nas linhas que a
  correção lê (`guideLines`). Para exigir que a subconsulta vire join, peça o nó do join (`Hash Join`).
- **Exercício novo no meio do capítulo muda o número dos seguintes, não o id.** O progresso vai pelo id; as frases que
  citam “Exercício N” precisam ser conferidas nas duas línguas.
- **`FigureSteps(tallest:)` desenha o passo mais alto junto, e o `matchedGeometryEffect` acha dois donos.** Regra:
  posição calculada (`.position`) quando a peça anda entre passos.
- **Um `BEGIN` no meio de um envio com vários comandos engole os anteriores.** O `ROLLBACK` desfaz também o que veio
  antes dele no mesmo envio. Regra: preparo e transação em duas chamadas de `execNow`.
- **`lang.cents` recebe centavos.** Um preço em reais sai cem vezes menor, sem erro nenhum.
- **`MERGE` com uma cláusula inalcançável é recusado com `42601`.** Um `WHEN MATCHED` sem condição antes de outro não é
  ignorado: o comando nem roda.
- **A soma dos exercícios do guia está fixa em `ContentTests.guideLoads`.** Quem junta duas frentes soma os dois aumentos.
- **Cada figura é citada uma vez só no guia.** O `everyDrawingIsUsedOnce` recusa a segunda. Outro capítulo aponta para a
  seção com um link, ou cria um id próprio sobre a mesma peça.
- **Um `ORDER BY` em coluna indexada pode não ter `Sort`.** O `pull-one-row` ordenava por `id`, e o plano virava
  `Index Scan` com `LIMIT` pequeno: a figura mentia. Figura sobre `Sort` ordena por coluna sem índice, e o teste confere o plano.
- **Plano mostrado em figura depende das estatísticas.** Tabela criada no setup sem `ANALYZE` dá um custo antes do autovacuum e outro depois.
- **Transação abortada sem savepoint não segura nada.** Travas, xid e snapshot saem na hora do erro, não no `ROLLBACK`. Com
  savepoint, o que veio antes dele continua preso.
- **Uma transação esquecida aberta pendura o `DROP SCHEMA` do teste, e a trava dos testes junto.** O `Sessions.close()` desfaz
  todas antes de apagar o esquema.
- **Tabela `UNLOGGED` volta vazia depois de uma queda.** Não serve para mostrar o que o WAL recupera.
- **Página do mapa de espaço livre também ganha imagem no WAL quando há checksums.** Contar imagens sem filtrar o fork conta
  páginas a mais. As páginas de catálogo que o planner marca com hint bits também: quantas são muda entre rodadas, e o texto não promete número.
- **O `native.mjs` corrige o `guide.html` antes dos capítulos.** O `find` de um `cNN.mjs` casa com o texto já
  corrigido, e um SVG que ele trocou não está mais lá do jeito que o `guide.html` mostra.
- **Cada figura aparece uma vez só no guia.** Outro capítulo que precise dela põe um link para a seção.
- **Teste que cria índice ou tabela em `loja_correcao` roda dentro de uma transação desfeita.** Sem isso o que
  sobra muda o plano dos testes seguintes. E `RESET ALL` desfaz também o `search_path`.
- **`Text("\(número)")` agrupa os milhares na língua do Mac.** Num id ou num bloco, use `Text(verbatim:)`.
- **`chartPlotStyle` com `padding` tira os eixos do lugar do desenho por cima.** Dê a folga no domínio da escala.
- **Uma edição antiga do `native.mjs` faz a do capítulo casar 0 vezes.** As de lá rodam antes, e o `svgFigure`
  devolve o texto original. Se a figura sai, apague a edição morta; se a edição é global, adapte a busca.
- **Bloco posto antes de `<section>` some sem aviso.** Fica fora de qualquer seção e o extrator o ignora. Ponha-o
  antes do `</section>` anterior e procure o id no `guide.json`.
- **Vários comandos num `exec` são uma transação só.** `VACUUM` e `CREATE INDEX CONCURRENTLY` vão sozinhos.
- **`c33.catalogo_escrito()` conta pelo xid da transação de cima.** O que um savepoint gravou não aparece.
- **`t_infomask & 64` não prova um `FOR UPDATE`.** `FOR SHARE` liga esse bit e o 16: compare `& 80 = 64`.
- **Um `CREATE DATABASE` continua depois que o app fecha.** O servidor segue no ar, e o banco só aparece em
  `pg_database` no fim: o app reaberto tentava criar o mesmo e parava num `23505`. Quem cria ou apaga banco usa
  `StoreDatabase.administrator()`, que segura uma trava consultiva até a conexão fechar.
- **O `check` das traduções não via português dentro de código.** Um rótulo num `SELECT`, a mensagem de um `RAISE`, um
  comentário em Go passavam para o inglês. Agora ele compara cada trecho com as palavras que só o texto em português usa.
  Rótulo e mensagem se traduzem com `allow: literals`; dado de tabela entra em `data`, no `allowed-portuguese.json`.
- **Nome inventado dentro da frase também se traduz.** `GROUP BY nome_do_alias` e `pg_input_is_valid(texto, tipo)` são
  lugares a preencher, e passavam para o inglês porque o `<code>` tem de ser igual nos dois. O `check` agora recusa, em
  código no meio da frase, bloco parado e comentário, o nome com palavra portuguesa que não está na loja nem no capítulo.
  Traduza com `allow: code`; o que é objeto de verdade ou falso positivo entra em `names`, no `allowed-portuguese.json`.
  Ele não vê o lugar a preencher que por acaso é coluna do banco, como `nome` ou `valor`: esses se acham lendo.
- **O node-postgres guarda só a primeira palavra da resposta de um comando.** As gravações diziam `ALTER` onde o servidor
  diz `ALTER TABLE`. O extrator completa, e para se aparecer um comando que ele não conhece.
- **Duas figuras com o mesmo id não dão erro.** O segundo capítulo mostra a figura do primeiro. `GuideDrawingTests`
  agora confere; com os ids de exemplo e de exercício, procure o id antes de criar.
- **`find` dos capítulos é texto, não regex, e conta no guia inteiro.** Uma frase que se repete em outro capítulo
  casa duas vezes: leve mais contexto. E a legenda de `drawing` é HTML: `<code>`, não crase.
- **Resposta com `CONCURRENTLY`, `VACUUM` ou `DO … COMMIT` persiste no banco de correção.** O app renova a cópia
  depois. Num teste, cada resposta crua pede uma cópia nova.
- **Para saber se um passo veio em outra transação, compare o `xmin`.** O de `pg_constraint` muda no `VALIDATE`, e o
  de `pg_index`, a cada virada do `CONCURRENTLY`. Igual ao da criação, foi tudo num passo só.
- **O `ANALYZE` sorteia, e o custo de uma fração pequena anda mais de 12% entre rodadas.** Teste que compara custos usa
  `SET LOCAL default_statistics_target = 1000` antes, e a amostra vira a tabela inteira (até 300 mil linhas).
- **`accessibilityValue` num `Slider` só preenche a descrição (`AXValueDescription`).** O valor continua a ser a posição,
  "3" no lugar de "10.000 clientes", e há leitor que só olha o valor. Use `StopSlider`, `ValueSlider` ou o `.spoken(nome, valor)`.
- **Todo exercício que proíbe algo precisa de um teste que caia quando o aluno o faz.** "Sem `enable_*`", "sem recontar" e
  "sem injection" eram só frases: a resposta contrária passava. Ponha a resposta proibida em `rejects`.
- **Onde dois planos custam quase o mesmo, a amostra do `ANALYZE` decide qual sai.** Em 12 bancos montados do zero, a
  solução oficial do c05-e19 foi recusada em 1 e a do c08-e24 em 2, no app e nos testes, pelo mesmo caminho. O
  `StoreDatabase` faz o `ANALYZE` dos capítulos 5, 7 e 8 ler a tabela inteira. Exercício novo de plano pede várias
  montagens (`loja_modelo` refeito), e não várias correções no mesmo banco. Do 13 em diante a amostra é assunto das aulas.
- **`COPY … TO STDOUT` deixa a libpq esperando quem leia as linhas.** Sem `PQgetCopyData` até o fim, o `PQgetResult`
  devolve o mesmo estado para sempre, e nem cancelar solta. O `COPY … FROM STDIN` pede `PQputCopyEnd` com erro.
- **`LEFT JOIN … WHERE p.id IS NULL` não vira anti-join no 18.** O planner só converte quando a coluna testada aparece
  no `ON` (`p.cliente_id IS NULL`). Com a chave primária o plano é um join externo com `Filter`, e o resultado é igual.
- **Resposta que esquece um pedaço do enunciado passa quando a loja não tem a linha que a desmente.** Limite de mês
  (`< '2026-01-01'`), desempate e quantidade eram os piores: os pedidos param em dezembro, e quase não há empates.
  Troque pedaços da solução de propósito e veja o que ainda passa; o que não for equivalente pede um caso.
- **Empate só reprova quem esqueceu o desempate se a ordem gravada for a contrária.** Um `UPDATE` na linha de id menor
  a leva para o fim da tabela, e o `ORDER BY` incompleto devolve a outra primeiro.
- **Comparar o texto de uma constraint recusa quem acertou.** `pg_get_constraintdef` devolve `num_nonnulls(a, b)`
  diferente para cada ordem, e `>= 1` diferente de `> 0`. O `verify` insere linhas que têm de passar e linhas que têm
  de falhar, cada uma numa subtransação desfeita, e o resultado é a lista de aceites e recusas.
- **Com `enable_*` desligado, qualquer índice vira resposta.** Exercício que pede um índice ganha um caso que faz `RESET`
  dos parâmetros e pede o plano de novo. Quem aceita `Index Only Scan` precisa dele ainda mais: com o seq scan desligado,
  um índice que só contém as colunas é lido inteiro e passa. No 18, um índice com a coluna do filtro em segundo lugar
  também serve: é o skip scan.
- **`Actual Rows` maior que o estimado nem sempre é erro.** O lado interno de um Merge Join conta cada releitura, o
  `BitmapAnd` mostra 0, o bitmap de um BRIN conta páginas × 10, e quem está embaixo de um semi-join, de um `EXISTS` ou
  de um `LIMIT` cheio para antes do fim. As regras estão no `Builder` do `Plan.swift`, com planos medidos no teste.
- **O EXPLAIN pendura a CTE no nó de cima, e o tempo dela está dentro de quem a lê.** Descontar o filho do pai, como nos
  outros nós, dá o tempo da CTE duas vezes.
- **A altura de um capítulo é uma estimativa que muda em dezenas de milhares de pontos.** Se ela encolhe para menos do que
  a página já rolou, a coluna fica em branco com a barra no fim. Uma distância do topo não é um lugar: o `PagePlace` guarda a
  linha e a altura da tela em que ela estava, e devolve as duas medindo de novo até a página parar.
- **Quem diz o que está na tela é a vista, na hora.** O `onScrollTargetVisibilityChange` cala depois de saltos e de
  mudanças de largura, e quem guardava o último aviso levava a leitura a uma linha antiga (três correções remendaram esse
  aviso). Cada linha tem um `RowMarker`, e o `PagePlace` mede o quadro dele. A linha que saiu da tela continua na árvore,
  escondida e com o quadro velho: só vale marcador sem `isHiddenOrHasHiddenAncestor`.
- **Num teste fora da tela, `withAnimation { proxy.scrollTo }` não anda.** A janela sem monitor não recebe os quadros da
  animação. Para conferir a rolagem, tire a animação.
- **Um cartão que encolhe muito sai da pilha preguiçosa, e os ids de dentro dele somem.** O `scrollTo` para um passo do
  laboratório não faz nada; role antes até o id da linha, que a pilha sempre conhece.
- **Contar índices ou tabelas no `verify` recusa resposta certa com `CONCURRENTLY`.** O corretor roda esse script fora de
  transação, e o que ele criou continua lá quando a solução roda depois. O `verify` olha só o objeto que o enunciado pede.
- **`reloptions`, `amname`, `pg_get_viewdef` e a lista inteira de `pg_locks` recusam o que o enunciado não fixou.** Uma
  opção a mais, um `INCLUDE` ou o `AccessShareLock` de um `SELECT` mudam o texto. Compare a coluna que o exercício ensina,
  e escreva em `accepts` duas soluções diferentes da oficial.
- **O BEGIN do aluno dentro da transação do app não vale o que ele escreveu.** O `NestedTransaction` abre uma transação de
  verdade enquanto o script não gravou nada, e só depois passa a savepoints. O nível que não puder valer vai para
  `unmetModes`, e o app roda de novo na cópia ou diz. Comando de transação novo entra na tabela do `TransactionTests`, que
  roda cada script na conexão crua e no app e compara resultado, erro e estado.
- **Depois de um `DatabaseService.grade`, a cópia de correção ainda é trocada em segundo plano.** O teste seguinte achava
  `loja_correcao` pela metade e falhava com `08006` ou `08001`. O teste que corrige pelo app termina com `resetStore()`. O que
  tem o servidor dele e o para no fim espera antes `db.gradingQueue?.value`: a troca derrubou o teste seguinte uma vez em vinte.
- **O corretor também fala com o servidor.** Os `NOTICE` e `WARNING` do preparo e do `verify` não são do aluno.
- **O recuo da continuação de uma linha quebrada tem teto.** `CodeWrap.continuation` serve ao editor e à conta da altura do
  cartão; com o recuo inteiro, a 150% sobrava uma letra por linha.
- **A linha do salto anterior ainda mede depois de o alvo mudar.** `SectionJump.measure` só aceita a do alvo atual.
