# Learn Things: plano da mescla

Um app nativo de macOS que reúne os seis cursos que hoje são apps separados (TCP do zero,
SQL a fundo, Parsers, Learn Rust, Learn Go, Learn Shell) num app só: uma janela, um seletor de
curso, um idioma, menus comuns e o progresso de todos numa tela. **Cada curso mantém o melhor que tem**:
onde a mecânica dele pede uma tela diferente e isso dá uma experiência melhor (a rede de bolso
e os checkpoints do TCP, os exemplos que rodam no banco do SQL, os diagramas animados e a bancada
do Parsers, a previsão e o Rascunho com Cargo do Rust), a tela dele continua. O que os cursos
fazem do mesmo jeito passa a ser uma peça só.

A mescla terminou na etapa 12. Hoje o app tem dez cursos; as etapas seguintes contam as funções
e os cursos que vieram depois dela.

Decidido com o Anderson em 13 de dezembro de 2026:

- **Nome** Learn Things, pasta `~/Learn/learn-things`, bundle `local.learn.learn-things`.
- **Monorepo.** O código dos seis apps é copiado para cá; os seis repositórios ficam congelados
  como estão. O trabalho continua só aqui.
- **Unificação do que é igual, o melhor de cada curso no resto.** Primeiro pedido foi unificação
  total; no mesmo dia o Anderson ajustou: um curso com mecânica própria que dá uma UX melhor
  mantém a sua interface.
- **Mesma janela.** Boas-vindas com todos os cursos; um seletor no topo da barra lateral troca de
  curso sem abrir outra janela.
- **Fora desta etapa:** revisão espaçada, fila diária, cartões. Nada de funcionalidade nova além
  do que a mescla exige.

## Módulos

```
LearnCore        sem interface: idioma, cursos (CourseID), opções da linha de comando
                 (LaunchOptions), recursos e progresso em disco, JSONValue, watchdog, texto rico
                 dos guias, desenho de memória, tipos de realce, o estilo de edição de cada
                 linguagem, o realce de TypeScript e o motor do modo Vim (LearnCore/Vim)
<X>Core          motor de cada curso, sem interface, quase como era no app dele
                 (TCPCore, SQLCore, ParsersCore, DatabaseCore, EditorCore, BrowserCore,
                 ProjectionCore)
CodeCore         o modelo dos cursos de programação (curso, capítulo, exercício, previsão,
                 testes, diagnóstico, rodada), o ProcessRunner e os protocolos do motor
                 (CodeLanguage, CodeToolchain, CodeRunner)
PieceCore        a mecânica dos cursos de peças (TCP, Banco de dados, Editor de texto, Navegador e
                 Projeção 3D): checkpoint e livro de checkpoints, leitura, o executor dos testes
                 em TypeScript com a referência na sombra (PieceRunner e o harness em
                 shared/js), o relatório de erro, o formato do arquivo de progresso e a última
                 versão de cada peça que passou em todos os testes, a que os laboratórios rodam
                 em "Minhas peças"
RustCore, GoCore, ShellCore   só a linguagem de cada um: formato, realce, exemplos,
                 glossário, a ferramenta e quem compila, roda e testa (e o Cargo, o pipeline)
LearnUI          o contrato de curso (CourseHost), o seletor de curso, os menus que um curso
                 entrega (MenuContent), a ordem das páginas de um curso (CourseSteps), o que as
                 figuras dividem, cores adaptáveis,
                 vidro do painel, escala do texto, as chaves dos ajustes comuns (SettingsKey),
                 linhas, rótulo e rodapé de progresso da barra, o tema base (cores, raios e
                 tipos iguais em todos os cursos, as cores do código, cartão, rótulo, barra de
                 ações, atalho), o editor de código (cada curso dá a linguagem e a paleta,
                 feita do tema dele), o texto dos guias (MarkdownText do TCP e dos de
                 programação, RichTextView do HTML do SQL e do Parsers; cada curso dá o bloco
                 de código e, no HTML, o RichTextStyle dele), e as teclas e a faixa do modo Vim
                 (VimController, VimStatusBar)
<X>UI            as telas de cada curso, como eram (TCPUI, SQLUI, ParsersUI), e o que o
                 tema do curso tem de seu (DatabaseUI: o Banco de bolso, o mapa de páginas e a árvore;
                 EditorUI: o Editor de bolso num WKWebView e as figuras do gap buffer e da piece table;
                 BrowserUI: o Navegador de bolso, com o motor do aluno e o WebKit lado a lado, e o inspetor;
                 ProjectionUI: o Projetor de bolso, com a placa que gira e o mapa que vira globo)
CodeUI           as telas comuns dos cursos de programação: capítulo, exercício, previsão,
                 painel de testes, o que o tema deles tem de seu, barra lateral, Visão geral,
                 Rascunho de um arquivo
PieceUI          as telas comuns dos cursos de peças: checkpoint (editor, testes, painel),
                 leitura e o painel dela, o menu Checkpoint, o progresso; o curso dá o
                 PieceCourse (partes, textos, ação extra, o desenho acima dos passos); e o
                 que a visão geral dos dois tem igual (cartão de atalho, cabeçalho, selo de estado)
RustUI, GoUI, ShellUI   só o CourseSpec de cada curso (os textos em que difere) e o Rascunho
                 dele (o do Rust, com vários arquivos e Cargo, é próprio)
LearnThings      o app: janela, Boas-vindas com todos os cursos, menus comuns, idioma, rotas,
                 a linha de comando (lida uma vez) e o ambiente comum dos cursos
```

**TCP, SQL e Parsers** mantêm as telas de capítulo, exercício e laboratório deles, e os menus
próprios (Rede no TCP; Navegar no Parsers; Navegar e Banco no SQL).

**Rust, Go e Shell** são uma família só desde a etapa 8: as telas estão no `CodeUI`, e cada
curso declara um `CourseSpec` e o seu Rascunho. Onde as três versões divergiam, ficou a melhor
de cada uma; os commits da etapa dizem qual e por quê. O editor de código e o tema base são
um só para os seis cursos, no `LearnUI`; cada curso estende o `Theme` com o que tem de seu
(a cor de destaque, o trilho, o título das telas) e só onde o valor difere.

O que mais de um curso lê do disco fica em `Resources/shared/js`: o sucrase, que tira os tipos do
TypeScript no Parsers e nos cursos de peças, e o `harness.ts`, que roda os testes de peça.

## O contrato de um curso

Cada `<X>UI` entrega um `CourseEntry` ao app: como abrir o curso (um `CourseHost`) e como
resumir o progresso dele para as Boas-vindas sem abri-lo. O `CourseHost` desenha o split view
do curso inteiro, troca o idioma, abre a confirmação de zerar o progresso, dá os itens do menu
Ajuda, grava na hora o progresso que espera o atraso (`saveProgress`, que o app chama antes de
contar os resumos e antes de sair) e fecha o que precisa antes de o app sair (`prepareToQuit`:
o PostgreSQL do SQL; nos outros cursos, nada). O curso entrega o menu da tela aberta (`screenMenu`) e
os menus próprios dele (`courseMenus`), e o app os põe na barra, sem depender do foco. `path` dá as
leituras e os exercícios na ordem da barra lateral: ⌘[ e ⌘] vão à página vizinha em todo curso, e fora
desse caminho só o SQL e o Parsers voltam e avançam no histórico (`stepsThroughHistory`).

O app lê a linha de comando uma vez, em `LaunchOptions`, e abre cada curso com
`open(idioma, tela, launch)`: a tela é o que `-route` pediu para aquele curso, sem o prefixo, e
`launch` traz o resto (`-test`, `-anchor`, `-scenario`, `-step`, `-toolchain`, `-shellcheck`).
`-lang`, `-appearance` e `-window` ficam com o app. Nenhum curso lê argumentos do `UserDefaults`.

O idioma tem uma fonte só, o `Library` do app. Ele o põe no ambiente (`\.appLanguage` e
`\.locale`) na raiz da janela e o passa a cada curso aberto (`setLanguage`), que o guarda no seu
modelo. A escala do texto também entra uma vez, na raiz do curso aberto; os dez cursos a seguem, e
`scalesText` só é falso na tela de um curso que não abriu. `AppLanguage.current` espelha o idioma do app só para o SQLCore,
que monta mensagens do PostgreSQL onde ninguém lhe passa o idioma. Os ajustes de todos os cursos
gravados no `UserDefaults` (`textScale`, `showInspector`) têm a chave em `SettingsKey`, com os
nomes dos apps avulsos; os de um curso só (`checkpointPanel` do TCP, `grammarView` do Parsers)
ficam na tela dele.

Para a revisão e os pontos fracos (`docs/revisao-espacada.md`), o `CourseEntry` também entrega,
sem abrir o curso, o que o progresso antigo já sabia (`seed`), o catálogo de itens com título,
lugar e forma de revisão (`items`) e, nos cursos com perguntas ou previsões, um `ReviewDeck` que
desenha o cartão. O curso conta ao diário (`CourseStudy`) quando um item é resolvido, errado, ou
resolvido com dicas ou solução. O `CourseHost` mostra um item pelo id (`reveal(item:)`) e abre um
exercício para refazer em modo revisão (`review(item:run:)`), sem tocar no progresso.

Para a busca global (`docs/busca-global.md`), o `CourseEntry` entrega os documentos do curso num
idioma (`search`), lidos dos recursos sem abrir o curso: seções, enunciados e perguntas, nunca
dicas ou soluções. O `CourseHost` abre um resultado na rota e na seção dele
(`open(route:anchor:)`).

## Progresso

Cada curso continua com o formato de progresso dele, agora em
`~/Library/Application Support/LearnThings/<curso>/`. Na abertura do app, para cada curso que
ainda não tem nenhum `.json` nessa pasta, os `.json` do app antigo (`TCPdoZero`, `SQLaFundo`, `Parsers`,
`LearnRust`, `LearnGo`, `LearnShell`) são **copiados**, nunca movidos: os apps antigos
continuam funcionando com o que tinham. O banco do SQL (`pgdata`) não é copiado; o curso cria o
seu na primeira abertura, como o app antigo fazia.

## Dependências por curso

O app abre sempre. Cada curso confere o que precisa quando é aberto e mostra o que falta com o
comando de instalação: Rust (`rustc`), Go (`go` 1.25+), SQL (PostgreSQL 18 do Homebrew). Os
outros usam o que vem no macOS: o Banco de dados confere o arquivo no `/usr/bin/sqlite3`, e o
Navegador e o Editor de texto usam o WebKit. A `libpq` é aberta com `dlopen` quando o servidor do
SQL sobe: o app compila e abre sem o PostgreSQL, e o que for instalado com ele aberto já serve.

## Etapas

1. Feito: pacote, `LearnCore`, `LearnUI` e a moldura do app com o contrato de curso.
2. Feito: Learn Rust, Learn Go e Learn Shell como cursos (três módulos até a etapa 8).
3. Feito: Parsers, com as telas dele.
4. Feito: TCP do zero, com as telas dele.
5. Feito: SQL a fundo, com as telas dele.
6. Feito: Boas-vindas, troca de curso, importação do progresso, menus e rotas.
7. Feito: build, todos os testes, as sete telas no claro e no escuro, no tamanho padrão e no
   mínimo, em inglês e em português, e a primeira abertura na VM sem a `libpq` e sem o Go.
8. Feito: `CodeCore` e `CodeUI`, juntando Rust, Go e Shell numa família só, com o melhor dos
   três: um `ProcessRunner`, o modelo comum com cada linguagem como motor, as telas comuns e um
   Rascunho de um arquivo para Go e Shell. A barra lateral rola até o item aberto e o Testar
   não vai mais para o menu de sobra numa janela estreita.
9. Feito: a primeira limpeza depois da revisão de 13 de dezembro de 2026. Os cursos passaram a
   se chamar só TCP, SQL, Parsers, Rust, Go e Shell. A Visão geral de cada curso lê título e
   subtítulo do `CourseID` e não tem mais o seletor de idioma dos apps avulsos. Os textos que
   falavam "do app" no lugar de "do curso" foram corrigidos, assim como o caminho dos dados no
   capítulo 22 do SQL. Todo progresso é gravado por `ProgressFile`, que grava ao sair do app e
   guarda à parte um arquivo ilegível. Os testes do SQL usam um servidor só deles, e as
   ferramentas do SQL voltaram a rodar.
10. Feito: o kit comum. As ferramentas de conteúdo de TCP e Parsers voltaram a rodar sobre
    `Resources/`, e os `docs/gotchas/*.md` herdados viraram gotchas de cada curso. Um editor de
    código, um tema base, o texto dos guias (Markdown e HTML), o histórico de navegação, o
    rodapé da barra lateral, o realce de TypeScript e o `sucrase.js` existem uma vez só. A linha
    de comando é lida uma vez pelo app e entregue aos cursos; idioma e escala do texto entram no
    ambiente uma vez. Na mesma passada: os resumos das Boas-vindas saem da thread principal e
    leem só o que o cartão mostra; um curso com conteúdo faltando abre uma tela de erro em vez
    de derrubar o app; parar o PostgreSQL não trava mais a janela; os erros dos exemplos de Rust
    apontam a linha certa; as demos do Parsers guardam o resultado, têm limite de entrada e
    prazo; os testes de paridade, sobras e conteúdo de Rust, Go e Shell existem uma vez
    (`CodeCoursesTests`).
11. Feito: SQL e Parsers seguem o tamanho do texto (⌘+, ⌘−, ⌘0) como os outros cursos; as
    demos e diagramas do Parsers e os laboratórios do SQL ficam no tamanho em que foram
    desenhados. O progresso pendente é gravado antes de contar os resumos das Boas-vindas.
12. Feito: os nomes que sobraram dos apps avulsos e o conteúdo que estava em Swift. O modelo
    de cada curso se chama `CourseModel` (era `AppModel` no TCP, no SQL, no Parsers e no
    `CodeUI`). A tela de abertura de cada curso é a Visão geral também no código:
    `Route.overview`, `OverviewView`, `OverviewInspector` (eram `welcome`/`Welcome…`); a chave
    `"welcome"` ficou, porque está gravada no progresso e é a do `-route`. Os comentários que
    diziam "o app" querendo dizer o curso, e o aviso do Go antigo, falam do curso. Ficaram de
    propósito: as pastas dos apps avulsos em `CourseID.legacySupportFolder` (a importação lê
    delas), as chaves do `UserDefaults`, os arquivos de progresso, o `ContentView` de cada curso
    (nome genérico do SwiftUI, sem "app") e a variável `app` que guarda o `CourseModel` nas
    telas (uns 2000 usos).
    O conteúdo saiu do Swift para `Resources/<curso>/<idioma>/`: os projetos do Rascunho do
    Rust (`playground/`, uma pasta por projeto com os arquivos de verdade; o primeiro é o código
    com que o Rascunho abre), os glossários de erros de Rust, Go e Shell (`glossary.json`; os
    padrões e a ordem continuam em Swift), os exemplos do Rascunho de Go e Shell
    (`playground/`), os roteiros e o modo livre do laboratório de concorrência do SQL
    (`concurrency.json`, o inglês gerado por `tools/sql/i18n.mjs`), os desafios e os textos dos cenários, do mapa da
    pilha e dos painéis do TCP (`challenges.json`, `scenarios.json`, `screens.json`, e `role` e
    `chapter` em cada `checkpoint.json`), e a página da Biblioteca do Scanner, as classes de
    gramática, a escolha de técnica e as estratégias de recuperação do Parsers
    (`library-page.json` e `demos.json`, escritos à mão; o `library.json` continua gerado).
    Cada mudança foi provada igual byte a byte ao Swift antigo por um teste temporário. O que é
    montado a partir de um estado (leitura do plano, correção, rastros do Pratt, eventos da
    rede), o `CourseSpec` e as legendas dos diagramas interativos do Parsers ficam em Swift.
    A leitura desses arquivos nos cursos de programação é uma só, no `CodeCore`: o glossário
    (`GlossaryEntry.load`; `MessageGlossary` escolhe a explicação pelo texto da mensagem no Go e
    no Shell, com os trechos que cada curso dá) e os exemplos do Rascunho de Go e Shell
    (`PlaygroundSamples`).
13. Feito: o diário de estudo, os pontos fracos e a revisão do dia (o spec está em
    `docs/revisao-espacada.md`). `LearnCore` tem o diário (`StudyLog`, em `study-log.json`), a
    escada e a fila (`StudySchedule`, funções puras com testes) e os pontos fracos; o app tem as
    páginas Revisão (⌃⌘R, `-route review`) e Pontos fracos (`-route weak`) e as seções delas em
    Todos os cursos.
14. Feito: a busca global (o spec está em `docs/busca-global.md`). `LearnCore` tem o índice
    (`SearchIndex`, com o vocabulário em ordem e testes de casamento, ordem, filtro e trecho) e o
    texto simples do Markdown (`SearchText`); cada núcleo de curso monta os próprios documentos,
    com testes de que as âncoras existem e de que dicas e soluções não vazam. O app tem o painel
    (⌘K, `-search`), com as cinco últimas buscas e o filtro `curso:`.
15. Feito: a sequência e o histórico (o spec está em `docs/sequencia-historico.md`). `LearnCore`
    tem o histórico (`StudyHistory`, em `history.json`, que o diário alimenta), as contas da
    sequência (`StudyStreak`) e a montagem dos dias (`HistoryTimeline`), com testes. O contrato
    ganhou `CourseEntry.places`, as telas de cada curso por rota, com teste de que toda rota abre
    (`CoursePlacesTests`), e `CourseStudy.read`, que os cursos chamam ao chegar ao fim de um
    capítulo. O app tem a página Histórico (⌃⌘H, `-route history`) e a linha da sequência em
    Todos os cursos.
16. Feito: marcadores e anotações (o spec está em `docs/anotacoes-marcadores.md`). `LearnCore`
    tem `PageNotes`, em `notes.json`, com testes, e `SearchIndex.merge`, que junta as anotações
    aos resultados dos cursos. O contrato ganhou `CourseHost.location`, a rota da tela aberta. O
    app põe o botão de marcador na barra de cada curso, com o popover da anotação, os comandos ⌘D
    e ⌥⌘N, e a página Marcadores e notas (⌃⌘B, `-route notes`).
17. Feito: Explique meu erro (o spec está em `docs/explique-meu-erro.md`). `LearnCore` tem
    `ErrorReport`, `ExplainPrompt` e o `ErrorExplainer`, que fala com o modelo do Mac pelo
    FoundationModels (ou com o roteiro do `-explain`), com testes do pedido, da disponibilidade e
    do fluxo. `LearnUI` tem o `ExplainButton` e o `ExplanationCard`. Cada núcleo converte as suas
    falhas em `ErrorReport` (`CodeCore`, `SQLCore`, `ParsersCore`, `TCPCore`), e o botão está nos
    erros de compilação e nos testes que falharam dos seis cursos e no Verificar do guia do SQL.
18. Feito: o sétimo curso, Banco de dados (o spec está em `docs/banco-do-zero.md`). O aluno
    escreve em TypeScript as peças de um banco relacional que grava no formato de arquivo do
    SQLite: varint, registro, página e pager (parte 1), cursor, inserir, remover e índice
    (parte 2), com seis leituras. O Banco de bolso roda SQL sobre as peças dele ou as de
    referência, mostra o mapa de páginas, cada página em bytes e cada árvore, volta passo a passo
    pelo que o último comando tocou, e confere o arquivo no `/usr/bin/sqlite3`. A mecânica é a
    do TCP: `PieceCore` e `PieceUI` ganharam o que a visão geral dos dois tem igual.
19. Feito: o oitavo curso, Editor de texto (o spec está em `docs/editor-vim.md`), um editor como o
    Vim a partir do buffer de texto: quatro partes, 16 peças e 8 leituras. O Editor de bolso roda
    num `WKWebView` com as peças do aluno ou as de referência, e o Vim de verdade é o juiz das
    peças (`tools/editor/conform.mjs`).
20. Feito: o nono curso, Navegador (o spec está em `docs/navegador-do-zero.md`), um motor de
    renderização sem rede e sem JavaScript: quatro partes e 12 peças, do tokenizador de HTML à
    cascata do CSS, às caixas, às linhas, à pintura e aos cliques. O WebKit é o juiz, nos casos
    gravados dos testes (com os do html5lib-tests e do WPT) e ao vivo no Navegador de bolso, que
    mostra as duas páginas lado a lado num site que vem no app e marca cada diferença.
21. Feito: o Banco de dados inteiro. A parte 3 (a consulta: catálogo, operadores, junções e
    planner), a 4 (a queda: log de escrita antecipada, recuperação, checkpoints e snapshots) e a 5
    (mais perto do SQLite: afinidade de tipos, `ALTER TABLE` e o índice compartilhado `-shm`)
    levaram o curso a 19 peças e 13 leituras. Laboratórios novos: Queda de energia, Desafios e
    Dois processos, em que este banco e o `/usr/bin/sqlite3` abrem o mesmo arquivo. Os specs da
    parte 5 estão em `docs/banco-do-zero-{tipos,alter,processos}.md`.
22. Feito: "Minhas peças" passou a rodar, em todo laboratório de peças, a última versão de cada
    peça que passou em todos os testes, não o código do editor. Mexer numa peça não quebra mais o
    laboratório no meio do caminho.
23. Feito: o décimo curso, Projeção 3D (o spec está em `docs/projecao-3d.md`), um motor em
    TypeScript que leva pontos 3D a SVG: 13 peças, do plano de desenho à vista isométrica, às
    caixas com faces escondidas e luz, e à câmera com perspectiva e recorte. Cada etapa começa
    com uma aposta no que o desenho vai fazer. O Projetor de bolso gira a placa, mostra os números
    de vértices e faces, exporta o quadro em SVG e, a partir da câmera, leva do mapa ao globo.
24. Feito: o modo Vim em todo editor de código (o spec está em `docs/modo-vim.md`), portado do
    Rede Lab sem comandos novos e desligado por padrão (⌥⌘V). Antes dele, cada editor ganhou o
    próprio histórico de desfazer.
25. Feito: versões e publicação. O app segue o SemVer, com o `CHANGELOG.md` no formato Keep a
    Changelog, e cada versão sai no GitHub Releases como um zip (0.1.0 a 0.6.0, de 20 a 23
    de dezembro de 2026). Cada curso tem uma página (`docs/courses`, publicada no repositório dele
    por `tools/landing`), e o site no GitHub Pages sai delas e do README (`tools/site`).
26. Feito: a revisão completa dos dez cursos (o resumo está em `docs/revisao-2026-12.md`). Cada
    afirmação dos textos e cada exercício foi conferido, os desenhos parados viraram figuras para
    mexer, a correção passou a recusar os erros mais comuns e a aceitar mais respostas certas, e
    o app inteiro foi usado como um aluno o usaria. A Projeção 3D ganhou a Visão geral dos outros
    cursos de peças; o TCP, a conexão persistente e três peças opcionais.
