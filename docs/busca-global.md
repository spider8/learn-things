# Busca global (⌘K)

⌘K abre, em qualquer tela, um painel de busca que procura nos seis cursos de uma vez. Return abre
o curso no trecho encontrado. O exemplo que motivou a busca: hoje não dá para achar onde o guia de
SQL explica `SKIP LOCKED`. Ele aparece em dez seções de seis capítulos, e a que o explica
("NOWAIT, SKIP LOCKED e filas de tarefas", `c20-5`) só se acha folheando o capítulo de Locks.

## O que entra no índice

O índice é montado no idioma do app, a partir do mesmo conteúdo que os cursos já leem de
`Resources/`. Cada linha do índice é um **documento**, e cada documento abre num lugar só.

| Curso | Documentos | Quantos (en) |
|---|---|---|
| Rust, Go, Shell | uma seção de capítulo (`##`); um exercício ou previsão (título e enunciado) | 520 seções, 353 exercícios |
| SQL | uma seção do guia; um exercício ou pergunta do guia; um exercício da prática | 356 seções, 34 da prática, mais os itens do guia |
| Parsers | uma seção de capítulo (o glossário do curso é um capítulo, então entra junto); um exercício; uma seção da Biblioteca do Scanner | 106 seções, 32 exercícios |
| TCP | uma leitura, dividida em seções; um checkpoint (título e resumo) | 7 + 7 leituras, 6 + 7 checkpoints (TCP e HTTP) e 3 opcionais |

Os quatro cursos de peças que vieram depois (Banco de dados, Editor de texto, Navegador e Projeção 3D)
entram como o TCP. O próprio curso e as telas dele que não são de ler nem de resolver (Visão geral,
laboratórios, Rascunho) também são documentos.

Ficam de fora:
- **Soluções, dicas e testes.** A busca não pode virar um atalho para a resposta.
- **O código dos exemplos do Rascunho.**
- **Os glossários de erros de Rust, Go e Shell.** Um verbete só aparece junto do erro que ele
  explica e não tem tela própria: um resultado não teria onde abrir.
- **Os textos de interface.**

A busca encontra o enunciado de um exercício, mas nunca a solução dele.

## Como a busca casa e ordena

- **Sem diferença de maiúsculas e acentos.** "funcao" acha "função", e "skip locked" acha
  `SKIP LOCKED`.
- **Cada palavra digitada precisa aparecer no documento**, em qualquer ordem, casando com o
  começo de uma palavra: "transa" acha "transação" e "lock" acha "locks", mas "lock" não acha
  "unlocked". Isso vale para todas as palavras, e não só para a última, para que plurais e
  conjugações não escondam um resultado.
- **Ordem dos resultados.** Casar no título vale mais que casar no título da seção, e este mais
  que casar no texto. Um bônus vai para:
  - a frase inteira aparecer como foi digitada;
  - a palavra casar inteira (e não só como prefixo).

  Com pontos iguais, vem antes o título mais curto ("Goroutines" antes de "Maps and goroutines";
  uma seção antes de uma pergunta de quiz, cujo título é a pergunta inteira), e depois a ordem do
  curso: um capítulo do começo vem antes de um do fim.
- **No máximo 50 resultados.** Cada um traz um trecho de uma linha em volta do primeiro acerto
  no texto, com as palavras em negrito.
- **Filtro por curso**, opcional (pelo id, pela sigla do selo, pelo nome ou por três letras do começo dele): começar com `sql:`, `rust:`, `go:`, `shell:`, `tcp:` ou
  `parsers:` limita a busca àquele curso.
- **Os cursos, os laboratórios e o Rascunho também são resultados**, antes dos capítulos que falam
  deles. Saem das telas que cada curso declara (`CourseEntry.places`): uma ferramenta nova entra sozinha.

## O painel

- **Formato.** ⌘K (Curso ▸ Buscar…) abre um painel flutuante no alto da janela, com o campo e a
  lista embaixo, no estilo do Abrir rapidamente do Xcode. É vidro, porque é controle e não
  conteúdo; a lista fica numa superfície discreta.
- **Teclado.**
  - ↑ e ↓ andam pela lista.
  - Return abre o resultado e fecha o painel.
  - Esc fecha o painel.
  - Um clique abre o resultado.
- **Cada linha** mostra o selo do curso, um ícone do tipo (seção, exercício, pergunta, verbete,
  leitura, checkpoint), o título e o lugar ("SQL · 18. Concorrência"), com o trecho embaixo.
- **Campo vazio.** Mostra as últimas 5 buscas que abriram algo; um clique repete a busca.
- **Primeira abertura.** O índice é montado fora da thread principal, uma vez por idioma, e fica
  guardado enquanto o app roda. Se a montagem não terminou, o campo já aceita texto e a lista
  diz "Montando o índice…".
- **Desempenho.** Cada tecla refaz a busca sobre o índice inteiro: são uns 1.500 documentos e
  alguns MB de texto já dobrado. A meta é ficar abaixo de 30 ms por busca no build de release.
  Se passar disso, a busca roda numa `Task` que a tecla seguinte cancela.

## Abrir no lugar certo

Cada documento leva um **alvo**: a rota e a âncora que o curso já aceita em `-route` e `-anchor`.
Por exemplo:
- `sql`, `chapter:c20`, `c20-5`;
- `rust`, `chapter:ownership`, `Moves`.

Assim, todo resultado também pode ser aberto pela linha de comando, e os testes conferem que cada
alvo existe sem desenhar tela nenhuma.

O contrato ganha duas peças:

- **`CourseEntry.search: @Sendable (AppLanguage) -> [SearchDocument]`.** Roda fora da thread
  principal, como `items`. Cada curso monta os documentos com os carregadores que já tem
  (`loadCourse`, `Guide`, `Catalog`), sem abrir a tela.
- **`CourseHost.open(route: String, anchor: String?)`.** Faz o que `-route` e `-anchor` fazem na
  abertura, com o curso já aberto ou não.
  - SQL e Parsers: `navigator.go(Route(key:), anchor:)`.
  - Cursos de código: `route` e `readingJump`.
  - TCP: `app.route`, sem âncora; uma leitura abre no começo.

  Uma rota que o curso não conhece não muda nada.

O app abre o curso (`Library.show(.course)`) e chama `open`. As âncoras que existem hoje:
- **SQL:** a seção é `c01-3` e um exercício é `c01-e3`.
- **Parsers:** as âncoras dos títulos.
- **Cursos de código:** o texto do título da seção, que é o que `readingJump` procura.
- **TCP:** as leituras não têm âncora. Uma busca que acha a seção 4 de uma leitura abre a leitura
  no começo. Pôr âncoras nas leituras do TCP fica para depois, se fizer falta.

## Onde fica o código

- **`LearnCore/Search.swift`:**
  - `SearchDocument` (curso, tipo, título, lugar, texto e alvo);
  - `SearchIndex`, que dobra o texto uma vez e guarda o vocabulário em ordem, com os documentos
    e campos de cada palavra; cada palavra da busca é um intervalo desse vocabulário, achado por
    busca binária, em vez de varrer o texto de todos os documentos a cada tecla. Medido na VM,
    em release: de 4 a 12 ms por busca, "b" incluído.

  São funções puras, com testes.
- **Cada `<X>UI` (ou o `<X>Core`, onde o carregador está):** os documentos do curso e
  `open(route:anchor:)`.
- **`LearnThings/SearchPanel.swift`:** o painel, a lista e o teclado. O índice e as últimas
  buscas ficam no `Library`. As últimas buscas são gravadas no `UserDefaults` (`recentSearches`).
- **`LearnThings/LearnThingsApp.swift`:** "Buscar…" ⌘K no menu Curso. ⌘K está livre: nenhum
  curso o usa.

## Fases

1. **Índice:** `SearchDocument`, `SearchIndex`, dobra de acentos e a ordem. Testes de casamento,
   prefixo, frase, ordem, filtro por curso e trecho.
2. **Documentos dos cursos:** `CourseEntry.search` nos seis cursos e `CourseHost.open`. Testes:
   - os seis cursos dão documentos nos dois idiomas;
   - nenhum documento tem texto vazio;
   - nenhum texto de solução ou dica entra no índice;
   - cada âncora do SQL, do Parsers e dos cursos de código existe no capítulo de destino;
   - "skip locked" traz primeiro a seção `c20-5` do guia de SQL, que tem as palavras no título.
3. **Painel:** ⌘K, o teclado, as últimas buscas e a abertura no lugar. Conferido na VM: escuro e
   claro, inglês e português, tamanho padrão e mínimo; uma busca em cada curso, abrindo o trecho
   certo.
4. **Fechamento:** README nos dois idiomas, com captura do painel, mais `gotchas.md` e `PLANO.md`.

## Fora do escopo

- **Grifar a palavra na página aberta.** A página rola até a seção, mas os quatro leitores (SQL,
  Parsers, cursos de código, TCP) desenham o texto cada um de um jeito, e grifar pede mexer nos
  quatro.
- **Core Spotlight.** Publicar os documentos no Spotlight do Mac custa pouco depois que o índice
  existe, mas é outra decisão: o Spotlight mostraria o conteúdo dos cursos fora do app.
- **Buscar nos dois idiomas ao mesmo tempo.**
- **Busca aproximada (erros de digitação).**

## Decisões

Aprovadas como recomendadas, em 14 de dezembro de 2026.

1. **Enunciados de exercícios no índice?** Recomendo que sim. Muitas vezes o que se lembra de um
   exercício é o enunciado, e não o título. Soluções e dicas ficam fora em qualquer caso.
2. **Painel flutuante ou página na barra lateral?** Recomendo o painel. A busca é um atalho para
   ir a outro lugar, e não um lugar para ficar; uma página mudaria a tela de onde se veio.
3. **Filtro por curso com `sql:`?** Recomendo que sim: custa pouco e evita que o SQL, o curso
   com mais texto, encha a lista.
4. **Últimas buscas no campo vazio?** Recomendo 5. Com o campo vazio, a alternativa é uma lista
   sem nada.
