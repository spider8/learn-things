# Learn Things

[Site](https://spider8.github.io/learn-things/pt/) · [English](README.md)

![Todos os cursos: a lista e o progresso de cada um](docs/screenshots/pt-BR/library.png)

Um app nativo de macOS com dez cursos práticos de programação numa janela só. Cada curso junta
leitura e um laboratório em que o seu código roda e é corrigido por testes:

| Curso | O que você constrói ou pratica | Laboratório |
|---|---|---|
| [**Redes**](https://github.com/spider8/build-your-tcp/blob/main/README.pt-BR.md) | o driver de uma placa de rede, os pacotes, uma pilha TCP/IP e um servidor HTTP, peça por peça, em TypeScript | Caminho completo, Rede de bolso, Emissor, Desafios |
| [**SQL**](https://github.com/spider8/learn-sql/blob/main/README.pt-BR.md) | SQL do modelo relacional a índices, planos e concorrência, num PostgreSQL de verdade | exemplos que rodam, laboratórios de plano e de concorrência |
| [**Tokenizers e Parsers**](https://github.com/spider8/parsers/blob/main/README.pt-BR.md) | um tokenizador escrito à mão, gramáticas e as principais técnicas de parsing, da descida recursiva ao Earley | diagramas animados, bancada de parsing, biblioteca do scanner |
| [**Rust**](https://github.com/spider8/learn-rust/blob/main/README.pt-BR.md) | Rust com o compilador ao lado | exercícios, previsões, um rascunho com Cargo |
| [**Go**](https://github.com/spider8/learn-go/blob/main/README.pt-BR.md) | Go com o compilador ao lado | exercícios, previsões, um rascunho |
| [**Shell**](https://github.com/spider8/learn-shell/blob/main/README.pt-BR.md) | scripts de shell, do `printf` às funções | exercícios, pipelines passo a passo, um rascunho |
| [**Banco de dados**](https://github.com/spider8/build-your-database/blob/main/README.pt-BR.md) | um banco relacional, das varints às B-trees, ao planner e ao log, em TypeScript, no formato de arquivo do SQLite | Banco de bolso, conferido com o `sqlite3`, e quedas de energia |
| [**Editor de texto**](https://github.com/spider8/build-your-editor/blob/main/README.pt-BR.md) | um editor parecido com o Vim, do buffer de texto aos operadores, movimentos e objetos de texto, em TypeScript, conferido com o Vim | Editor de bolso, exportável como uma página HTML só |
| [**Navegador**](https://github.com/spider8/build-your-browser/blob/main/README.pt-BR.md) | um motor de navegador, do tokenizador de HTML à cascata, à quebra de linhas, à pintura e aos links, em TypeScript, conferido com o WebKit | Navegador de bolso, ao lado do WebKit, num site que vem com o app |
| [**Projeção 3D**](https://github.com/spider8/build-your-3d-projection/blob/main/README.pt-BR.md) | um motor em TypeScript que projeta pontos e faces em SVG | Projetor de bolso, com câmera, globo e uma placa CPU ⇄ RAM |

Cada curso tem uma página própria, no repositório dele, com o conteúdo em detalhe: clique no nome.
O texto dessas páginas mora em [`docs/courses`](docs/courses) e é publicado por
`tools/landing/publish.sh`. O [site](https://spider8.github.io/learn-things/pt/) sai do mesmo texto,
gerado por `tools/site/site.mjs` e publicado por `tools/site/publish.sh`.

Na primeira vez, o app abre em **Todos os cursos**, com o progresso de cada um e o próximo item a
resolver. Depois, reabre onde você parou: no último curso aberto, na tela em que você estava, ou
em Todos os cursos, se foi ali que você saiu. Cada cartão diz **Começar** (abre a
Visão geral do curso, em que o primeiro cartão leva à primeira página por ler), **Continuar** (reabre
a última tela daquele curso) ou **Revisar**, quando o curso está concluído. Dentro de um curso, o
seletor no topo da barra lateral troca de curso ou volta a Todos os cursos; no menu **Curso**,
⌃⌘0 volta a Todos os cursos e ⌃⌘1 a ⌃⌘9 abrem os primeiros nove cursos. **Voltar**, no começo da barra de
toda tela (⌃⌘←), leva à tela de antes, mesmo em outro curso, e um capítulo reabre onde você parou de
ler. Todos os cursos estão em inglês e
português do Brasil; o menu **Idioma** troca todos de uma vez.

## Revisão e pontos fracos

![A revisão do dia: uma previsão de Rust, respondida com as teclas de 1 a 4](docs/screenshots/pt-BR/review.png)

O que você responde e resolve volta na **Revisão** (⌃⌘R, ou a barra lateral de Todos os cursos)
no dia seguinte, depois de 3, 7, 21 e 60 dias, e então a cada 120 dias. Uma resposta errada traz o
item de volta no dia seguinte. As perguntas do SQL e as previsões de Rust, Go e Shell se respondem
na própria tela de revisão (teclas de 1 a 4, Return para o próximo). Os exercícios com corretor
abrem no curso em modo revisão: começam do código inicial num rascunho à parte, e o código que
você salvou continua como estava. Resolver com dicas deixa o exercício no mesmo intervalo; ver a
solução ou desistir traz ele de volta no dia seguinte. Um dia tem no máximo 15 itens, no máximo
metade deles exercícios, e no máximo 5 itens que você resolveu antes de a revisão existir.

**Pontos fracos** lista o que você resolveu depois de abrir a solução ou as dicas e as respostas
que errou, os piores primeiro. Cada linha abre o item no curso. Um item sai da lista quando você
acerta duas vezes seguidas na revisão.

## Histórico

![Histórico: 15 dias seguidos, o calendário do ano e o que foi estudado hoje](docs/screenshots/pt-BR/history.png)

O **Histórico** (⌃⌘H, na barra lateral de Todos os cursos) mostra cada dia em que você estudou:
exercícios resolvidos, perguntas e previsões respondidas, capítulos lidos até o fim e revisões.
Abrir uma dica ou a solução não conta, e um capítulo conta só na primeira vez em que você chega ao
fim dele. No alto ficam a sequência (dias seguidos, terminando hoje ou ontem), a maior sequência e
os dias estudados; depois, um calendário com tantas semanas quantas couberem, até um ano. Clicar
num dia rola a lista até ele. Cada linha abre o item ou o capítulo no curso. Todos os cursos
mostra a sequência numa linha, com o que você fez hoje. Zerar um curso não apaga o histórico dele.

## Marcadores e notas

![Marcadores e notas: telas e seções marcadas e anotadas em oito cursos](docs/screenshots/pt-BR/notes.png)

Qualquer tela de um curso (um capítulo, uma leitura, um exercício, um checkpoint) pode ter um
marcador, para voltar a ela, e uma anotação, um texto simples seu. O botão de marcador na barra do
curso abre os dois; **Marcar esta tela** (⌘D) e **Anotação…** (⌥⌘N) ficam no menu **Curso**. A
anotação é gravada enquanto você digita, e a mesma tela a mostra nos dois idiomas. **Marcadores e
notas** (⌃⌘B, na barra lateral de Todos os cursos) lista tudo por curso, o mais recente primeiro,
com o filtro Tudo/Marcadores/Anotações; uma linha abre a tela, e o clique direito tira o marcador
ou apaga a anotação. A busca também acha as anotações. Zerar um curso não as apaga.

Uma seção de um capítulo ou de uma leitura também pode ser marcada: passe o mouse sobre o título
dela e clique no marcador que aparece ao lado. As seções marcadas aparecem embaixo da tela delas,
no popover da anotação e em Marcadores e notas, e abrem roladas até a seção. Uma tela com
marcador, nela ou numa das suas seções, mostra um na barra lateral do curso. **Arquivo ▸
Exportar marcadores e notas…** (⇧⌘E, também um botão na página) salva tudo num arquivo Markdown,
curso por curso, na ordem do curso.

## Busca

![Buscando "buffer": checkpoints, exercícios, leituras e seções do Editor de texto, Go, Rust, SQL e Banco de dados](docs/screenshots/pt-BR/search.png)

**Buscar…** (⌘K, no menu **Curso**) procura nos dez cursos de uma vez: seções de capítulos e
leituras, enunciados de exercícios e checkpoints, perguntas de quiz, o glossário e a biblioteca
do Parsers, e os próprios cursos, com os laboratórios, os Rascunhos e as Visões gerais. Cada palavra digitada casa com o começo de uma palavra, sem ligar para maiúsculas e
acentos, e o título conta mais que o texto. As suas anotações também entram. ↑ e ↓ andam pelos resultados, Return abre um deles na
seção, Esc fecha. A tela aberta grifa as palavras buscadas, no texto e no código, até você sair
dela. Começar com o nome de um curso, ou a sigla do selo dele (`3d`, `db`, `vi`), e dois-pontos (`sql: skip locked`,
`rust: borrow`) busca só naquele curso. O nome que aparece no app também vale, nos dois idiomas
(`banco de dados: wal`), ou as três primeiras letras dele quando só um curso começa assim, e símbolos como `2>&1` casam como foram digitados. Com o campo vazio, o painel mostra as cinco últimas buscas.
Dicas e soluções ficam fora da busca.

## Explique meu erro

Quando um exercício não compila ou um teste falha, **Explicar**, junto do erro, pede ao modelo do
próprio Mac (o Apple Intelligence, pelo framework FoundationModels) que explique o erro em
palavras simples, no idioma do app. Ele recebe o enunciado, o seu código com os números das
linhas e o erro ou o teste que falhou, nunca a solução nem as dicas, e é instruído a apontar a
linha e a causa em vez de escrever o conserto. A resposta aparece aos poucos num cartão abaixo do
erro; **Parar** guarda o que já veio, e **Explicar de novo** pede outra. Nada sai do Mac e nada é
gravado.

Está nos dez cursos: erros de compilação e testes que falharam no Rust, Go, Shell, Parsers, Redes, Banco de dados, Editor de texto, Navegador e Projeção 3D,
erros do PostgreSQL e linhas erradas na prática do SQL, e o **Verificar** do guia do SQL. O cartão
fecha quando você roda os testes de novo, escolhe outro teste, sai do exercício ou troca o
idioma; editar o código, e a rodada que a edição dispara sozinha, não fecham. Num Mac que não
roda o modelo (Intel, máquina virtual) o botão não aparece. Com o Apple Intelligence desligado, o
modelo ainda baixando ou sem o idioma do app, o cartão diz isso e o que fazer.

## Modo vim

**Editar ▸ Modo vim** (⌥⌘V) liga as teclas do Vim nos editores de código dos dez cursos. Ele começa
desligado. Tem movimentos, operadores com contagem e objetos de texto (`d2w`, `ci"`), `.`, busca com
`/` e modo visual por caractere e por linha. O cursor vira um bloco, uma faixa embaixo do código
mostra o modo e o comando que você está digitando, e a numeração conta a partir do cursor
(**Editar ▸ Numeração relativa** desliga isso).

O `y` também copia para a área de transferência do Mac; `d`, `c` e `x`, não, e `"+p` ou ⌘V cola de
lá. Os atalhos do Mac, como ⌘Z e ⌘↩, continuam valendo. Não há macros, marcas, registros com nome,
visual em bloco nem `:s`. **Ajuda ▸ Comandos do modo vim** lista o que há.

## Dentro dos cursos

**Redes.** O Caminho completo segue uma troca da aplicação ao driver da placa e ao cabo, byte a byte, e a
Rede de bolso reproduz um cenário entre vários computadores, com as suas peças ou as de referência. Seis
peças opcionais acompanham os vinte e cinco checkpoints.

![Redes](docs/screenshots/pt-BR/tcp.png)

**SQL.** Cada exemplo roda no PostgreSQL do próprio curso. A maioria é desfeita ao final; confira
o aviso de cada bloco para saber se as alterações ficam no banco do curso (*grava no banco* ou *o
script controla a transação*).

![SQL](docs/screenshots/pt-BR/sql.png)

**Tokenizers e Parsers.** Um capítulo por técnica, com a gramática que você está editando na barra lateral.

![Tokenizers e Parsers](docs/screenshots/pt-BR/parsers.png)

**Rust.** Um exercício: o rustc compila o seu arquivo junto com os testes.

![Rust](docs/screenshots/pt-BR/rust.png)

**Go.** O `go test` confere o seu arquivo, aqui com mil goroutines sacando do mesmo saldo.

![Go](docs/screenshots/pt-BR/go.png)

**Shell.** Os blocos de shell executáveis rodam numa pasta temporária com os arquivos de exemplo do curso.
Nada os cerca ali: um script com um caminho completo ou com `..` alcança os seus arquivos de verdade.

![Shell](docs/screenshots/pt-BR/shell.png)

**Banco de dados.** O Banco de bolso roda SQL num arquivo que as suas peças escrevem, mostra cada
página, árvore, plano e quadro do log, e abre o mesmo arquivo no `/usr/bin/sqlite3` para conferir. A
Queda de energia corta a energia depois de qualquer gravação, e os Desafios cobram do banco inteiro um
limite de páginas lidas.

![Banco de dados](docs/screenshots/pt-BR/database.png)

**Editor de texto.** O Editor de bolso roda o editor inteiro com as suas peças, na estrutura de
texto que você escolher, e mostra o modo, o registrador, os pedaços ou o buraco, a pilha do
desfazer e cada tecla que chega.

![Editor de texto](docs/screenshots/pt-BR/editor.png)

**Navegador.** O Navegador de bolso abre o site do curso com as suas peças e desenha a mesma
página no WebKit ao lado; o inspetor mostra os tokens, o DOM, a cascata, as caixas e as linhas da
página.

![Navegador](docs/screenshots/pt-BR/browser.png)

**Projeção 3D.** A Visão geral mostra o mapa das 13 peças e leva ao percurso guiado, em que você marca
um ponto e acompanha as contas, uma etapa por peça. Na câmera, abra **Do mapa ao globo**. No
**Projetor de bolso**, arraste para orbitar, selecione um vértice ou uma face e exporte o quadro em SVG.

![Projeção 3D](docs/screenshots/pt-BR/projection.png)

## Baixar

O app está na [release mais recente](https://github.com/spider8/learn-things/releases/latest), num zip para macOS 26
ou mais novo, em Apple silicon. Mova o **Learn Things** para Aplicativos e abra. Ele é assinado, mas
não é notarizado pela Apple, então na primeira vez o macOS diz que não conseguiu verificá-lo: feche o
aviso, abra **Ajustes do Sistema › Privacidade e Segurança** e clique em **Abrir Mesmo Assim**,
em Segurança. O macOS pede uma vez o nome e a senha de um administrador. Ou, antes de abrir pela
primeira vez:

```bash
xattr -dr com.apple.quarantine "/Applications/Learn Things.app"
```

O que mudou em cada versão está no [changelog](CHANGELOG.md), em inglês.

## Requisitos

- macOS 26 ou mais novo, Apple silicon
- Para compilar: Swift 6.2 (Xcode 26 ou as ferramentas de linha de comando correspondentes)
- Por curso, conferido quando você o abre, com o comando de instalação na tela:
  - SQL: PostgreSQL 18 do Homebrew (`brew install postgresql@18`)
  - Rust: `rustc` e `cargo` ([rustup](https://rustup.rs))
  - Go: Go 1.25 ou mais novo (`brew install go`)
  - Redes, Parsers, Shell, Banco de dados, Editor de texto, Navegador e Projeção 3D usam o que vem no macOS
- Explique meu erro: o Apple Intelligence ligado, num Mac que o suporte

O app abre sem nenhum deles; só o curso que precisa de um pede.

## Compilar e abrir

```bash
./build.sh run
```

Isso compila `build/Learn Things.app` em release e o abre. Argumentos úteis para conferir uma
tela sem clicar até ela:

```bash
./build.sh run -route library
./build.sh run -route projection/welcome
./build.sh run -route projection/guide
./build.sh run -route projection/pocket
./build.sh run -route history
./build.sh run -route notes
./build.sh run -route review
./build.sh run -route rust/chapter:ownership -appearance light
./build.sh run -route sql/exercise:estoque-baixo -test solution
./build.sh run -lang pt -window 1100x680
./build.sh run -search "skip locked"
```

`-route` recebe `library`, `review`, `weak` (pontos fracos), `history`, `notes` ou um curso (`tcp`, `sql`,
`parsers`, `rust`, `go`, `shell`, `database`, `editor`, `browser`, `projection`) e, depois de uma barra, a rota daquele curso. `-anchor` rola o
capítulo aberto por `-route` até uma seção. `-test` roda um exercício com a solução ou o código
inicial sem mexer no seu progresso. `-view` abre uma tela numa das vistas dela: `tree`, `wal` ou `sqlite`
no Banco de bolso, uma aba do inspetor no Navegador de bolso, uma etapa de 1 a 13 do percurso guiado da Projeção 3D, `stages` num capítulo do Shell, para o pipeline mais longo dele. `-search` abre com o painel da busca mostrando aqueles
resultados. `-explain` faz as vezes do modelo do Mac: `fake` escreve uma resposta pronta, e `off`,
`not-ready`, `language`, `ineligible` e `error` mostram cada estado em que ele não responde.

## Testes

```bash
swift test
```

Vários minutos, a maior parte com o curso de SQL subindo o próprio PostgreSQL e os de Rust,
Go e Shell compilando cada solução de referência e cada resposta errada.

## Progresso

O progresso fica em `~/Library/Application Support/LearnThings/<curso>/`, um arquivo por idioma
(`progresso.json` e `progress-en.json`). O código fica no idioma em que foi escrito; o que foi
resolvido, as dicas e os capítulos lidos valem nos dois. O SQL guarda um `progresso.json` só, para os dois
idiomas, ao lado dos dados do PostgreSQL em `sql/pgdata`. O que a revisão e os pontos fracos sabem
(dicas, soluções, erros e o intervalo de cada item) fica em `LearnThings/study-log.json`, um nível acima; na
primeira vez, ele é preenchido a partir do progresso que você já tinha. O histórico fica em
`LearnThings/history.json`, um registro por dia, e começa com as datas que o diário já tinha. Os
marcadores e as anotações ficam em `LearnThings/notes.json`, um arquivo só para os dois idiomas.
Na primeira vez que o Learn Things abre, ele copia o progresso dos apps avulsos antigos, se
houver. Copia e nunca move: os apps antigos continuam com o que tinham.

## Organização

```
Sources/
  LearnCore/    idiomas, cursos, recursos, importação do progresso, diário de estudo e agenda da revisão, histórico, anotações, índice da busca
  LearnUI/      o contrato de curso, o seletor de curso, menus comuns, cores, escala do texto, o que as figuras dividem
  LearnThings/  o app: janela, Todos os cursos, revisão, pontos fracos, histórico, marcadores e notas, busca, menus, idioma
  <X>Core/      o motor de cada curso, sem interface (TCPCore, SQLCore, ParsersCore, DatabaseCore, EditorCore, BrowserCore, ProjectionCore)
  <X>UI/        as telas de cada curso (TCPUI, SQLUI, ParsersUI, DatabaseUI, EditorUI, BrowserUI, ProjectionUI)
  PieceCore/, PieceUI/   o que Redes, Banco de dados, Editor de texto, Navegador e Projeção 3D dividem: peças de TypeScript rodadas contra testes, checkpoints, leituras
  CodeCore/     o modelo comum dos cursos de programação e o ProcessRunner; cada linguagem é um motor
  RustCore/, GoCore/, ShellCore/   o que é de cada linguagem: formato, exemplos, erros, ferramenta, execução
  CodeUI/       as telas comuns dos cursos de programação, o editor e o tema
  RustUI/, GoUI/, ShellUI/   os textos de cada curso (um CourseSpec) e o Rascunho dele
Resources/<curso>/    conteúdo do curso, em en/ e pt/
tools/<curso>/        ferramentas de conteúdo (conferência de tradução, geradores)
docs/gotchas/         o que custou tempo em cada curso e a regra que evita repetir
docs/courses/<curso>/    a página de cada curso (en e pt), publicada no repositório dele por tools/landing
tools/site/           o site (GitHub Pages, branch gh-pages), a partir de docs/courses e deste README
```

## Licença

MIT. Veja [LICENSE](LICENSE).
