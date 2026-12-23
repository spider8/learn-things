# Revisão espaçada e pontos fracos

Proposta de 14 de dezembro de 2026. As decisões marcadas **(a decidir)** estão reunidas no fim,
cada uma com uma recomendação.

O objetivo é fazer voltar, em intervalos crescentes, o que o aluno já resolveu em qualquer um dos
seis cursos, começando pelo que ele resolveu com ajuda ou errou. Hoje quem termina um capítulo nunca
mais vê aquele conteúdo.

## O que o código tem hoje

Conferido no código e nos `Resources` desta data:

- **O progresso não tem datas.** Os `ExerciseProgress` (`CodeUI`, `SQLUI`, `ParsersCore`) e o
  `CheckpointProgress` (`TCPUI`) guardam `solved`, `passed`, `total`, `hintsShown` e
  `sawSolution`. Não registram quando nada aconteceu.
- **O progresso é um arquivo por idioma** (`progresso.json` e `progress-en.json`), porque o
  código do aluno é escrito sobre o arquivo inicial de cada idioma. O resolvido, as dicas e os
  capítulos lidos valem nos dois (`SharedProgress`). O SQL é a exceção: um
  `progresso.json` só, para os dois. **Os ids são os mesmos nos dois
  idiomas** (conferido no guia e nos exercícios do SQL, nos exercícios do Parsers, nos checkpoints do
  TCP e nas pastas dos exercícios de Rust, Go e Shell).
- **`sawSolution` não significa a mesma coisa em todos os cursos.** Nos exercícios do guia do SQL
  (`GuideExerciseCard.openSolution`), ele só é marcado quando a solução é aberta antes de resolver.
  No `CodeUI`, no TCP, no Parsers e na prática do SQL, também é marcado quando o aluno abre a solução
  depois de acertar, só para comparar. Isso não diz se ele precisou de ajuda.
- **`hintsShown` volta a zero** quando o aluno esconde as dicas (`hideHints` no `CodeUI`, no TCP,
  no Parsers e na prática do SQL). O progresso não guarda que ele as viu.
- **Uma previsão fica `solved` só se acertou**, e "Responder de novo" apaga a resposta gravada
  (`CodeUI/ExerciseSession.answerAgain`). **Uma pergunta do SQL também pode ser respondida de
  novo**, e a resposta nova substitui a anterior (`QuizCard`, `answerQuiz`). Nos dois, o erro
  não fica no progresso depois que o aluno acerta: só o diário guarda que ele errou.
- **O app só abre um curso numa tela na primeira vez** (`Library.pendingRoute`, lido uma vez em
  `host(for:)`). O `CourseHost` não tem como mandar para outra tela um curso que já está aberto.
- **Os atalhos `⌃⌘0` a `⌃⌘6`** abrem Todos os cursos e cada curso (`LearnThingsApp`).

### Os itens de cada curso

| Curso | Item | Quantos | Como é corrigido |
|---|---|---|---|
| SQL | pergunta do guia (`cNN-qN`) | 142 | alternativa certa |
| SQL | exercício do guia (`cNN-eN`) | 694 com corretor, 40 sem (`check: none`) | banco |
| SQL | exercício da prática | 34 | banco |
| Rust | previsão / escrever, consertar, refatorar | 29 / 92 | alternativa / testes |
| Go | previsão / escrever, consertar, refatorar | 20 / 56 | alternativa / testes |
| Shell | previsão / escrever, consertar, refatorar | 18 / 58 | alternativa / testes |
| Parsers | exercício | 25 | testes |
| TCP | checkpoint | 6 | testes (cada um leva horas) |

As perguntas e as previsões (209 itens) se respondem em segundos e não precisam do PostgreSQL, do
`rustc` nem do `go`. Os exercícios com corretor (cerca de 960) levam de minutos a horas e precisam
da ferramenta de cada curso.

## Fase 1: o diário de estudo

Uma peça nova no `LearnCore` que registra o que aconteceu com cada item, e quando. Ela fica ao lado
do progresso de cada curso e não o substitui: `solved` continua sendo do curso, e as datas, a ajuda
usada e a agenda de revisão ficam no diário.

**Arquivo.** Há um só, `Application Support/LearnThings/study-log.json`, válido para os dois
idiomas porque os ids são os mesmos. A gravação é feita pelo `ProgressFile`, com o mesmo atraso.
O app grava o diário em `prepareToQuit` e antes de contar os resumos das Boas-vindas.

**Modelo.**

```swift
struct ItemRef: Hashable, Codable { let course: CourseID; let id: String }   // "sql/c03-q2"

struct StudyEntry: Codable {
    var firstSolved: Date?      // nil nos itens que vieram do progresso antigo
    var help: Help              // a ajuda usada até o primeiro acerto
    var missed: Int             // respostas erradas (previsão, pergunta, revisão)
    var step: Int?              // posição na escada de intervalos; nil = fora da fila
    var due: Day?               // dia da próxima revisão
    var lastReviewed: Day?
    var seeded: Bool            // veio do progresso antigo, sem data
}
enum Help: String, Codable { case none, hints, solution }
```

`Day` é a data do calendário local (`yyyy-MM-dd`), não um `Date`. A fila é decidida por dia, e um
`Date` cru faz o item mudar de dia quando o fuso muda.

O decodificador aceita campos ausentes, como os `SavedState` de hoje. Um arquivo que não decodifica
é posto de lado pelo `ProgressFile` (já é assim).

**Quem registra.** O curso avisa o diário no momento em que algo acontece. O diário chega a cada
curso por `CourseEntry.open`, como um parâmetro a mais (um protocolo `StudyRecorder`, para que os
testes possam usar um falso). Nenhum curso lê o diário direto do disco. São três eventos:

- `hint`: uma dica aberta (onde hoje `showNextHint` aumenta `hintsShown`);
- `solution`: a solução aberta (onde hoje `openSolution` marca `sawSolution`);
- `solved` ou `missed`: onde hoje `solved` passa a `true`, e onde uma resposta sai errada.

| Onde | `solved` / `missed` |
|---|---|
| `CodeUI/ExerciseSession` (testes e previsão) | testes passaram; previsão certa ou errada |
| `SQLUI/Exercises/ExerciseSession` | testes passaram |
| `SQLUI/Chapter/GuideExerciseCard` (`grade`) | corretor aprovou (`markDone` não conta: não tem corretor) |
| `SQLUI/Chapter/QuizCard.choose` | alternativa certa ou errada |
| `ParsersUI/ExerciseSession` | testes passaram |
| `TCPUI/CheckpointSession` | testes passaram |

O diário guarda em `help` a maior ajuda usada **até o primeiro acerto**: `hint` sobe para
`.hints`, `solution` sobe para `.solution`, e os eventos depois do acerto são ignorados. A ajuda
não pode ser lida do progresso na hora do acerto, porque `hideHints` zera `hintsShown`, e a solução
aberta depois de acertar não é ajuda. Com o diário recebendo os eventos, nenhuma das duas coisas
importa para os dados novos, e o significado do progresso não muda.

**Zerar o progresso de um curso** (`requestReset`, quando o aluno confirma) também apaga as
entradas daquele curso no diário.

**Importação do progresso antigo.** Roda uma vez, e o diário guarda `seededAt`. Cada curso entrega
o estado dos seus itens (`CourseEntry.studyItems`, fora da thread principal como o `summary`),
lendo **os dois** arquivos de idioma. Um item resolvido em qualquer um dos dois vira uma entrada com
`seeded = true`, `firstSolved = nil` e `help` aproximado pelo progresso. Nos cursos em que
`sawSolution` pode ter sido marcado depois do acerto, ele conta como `.hints`, e não como
`.solution`: é melhor subestimar a ajuda do que encher os pontos fracos de falsos positivos. Uma
previsão respondida errado ou uma pergunta com a alternativa errada vira `missed = 1`.

**Arquivos:** `LearnCore/StudyLog.swift` (modelo, arquivo, importação),
`LearnCore/StudySchedule.swift` (fase 3, mas a escada pode nascer aqui), `LearnUI/CourseHost.swift`
(contrato), `LearnThings/Library.swift` e `Courses.swift`, e os seis pontos de chamada. Como passa
de cinco arquivos, a fase se divide em duas: **1a**, o `LearnCore`, o contrato e os testes; **1b**,
ligar os cursos.

## Fase 2: pontos fracos

**Definição.** Um item é ponto fraco se foi resolvido com `help != .none` ou se `missed > 0`.
Deixa de ser quando é acertado duas vezes seguidas na revisão (fase 3). Refazer no curso não conta:
o curso não distingue um exercício refeito de um que só rodou os testes de novo. Por isso só entram
os itens que voltam na revisão: um checkpoint do TCP ou um exercício do guia sem corretor (`.never`)
nunca seria acertado nela e ficaria na lista para sempre.

**Onde aparece.** Em Todos os cursos, numa seção abaixo do cabeçalho e acima dos cartões: o total e
os primeiros itens, agrupados por curso, com o motivo ("viu a solução", "usou 2 dicas", "errou a
previsão"). "Ver todos" abre a lista completa no detalhe, por um item novo na barra lateral, abaixo
de Todos os cursos.

**Abrir o item.** Clicar abre o curso no item. Para isso o contrato ganha
`CourseHost.reveal(item: String)`: o curso sabe a tela e a âncora de cada um dos seus itens (um
exercício do guia do SQL é `chapter:cNN` com a âncora `cNN-eN`; uma previsão do Rust é
`exercise:<id>`). O `Library` abre o curso (`open`) e chama `reveal`, o que também funciona se o
curso já estava aberto. O `-route` com `pendingRoute` continua como está.

**Títulos.** `studyItems` traz o título de cada item no idioma, como o `CourseItem` do resumo já faz.

## Fase 3: a revisão do dia

**O que entra (decidido, ver 1).** Nesta fase entram só as perguntas do SQL e as previsões de
Rust, Go e Shell: 209 itens que se respondem na própria tela de revisão, sem abrir o curso e sem
depender da ferramenta instalada. Os exercícios com corretor ficam para a fase 4.

**A escada.** Os intervalos são de 1, 3, 7, 21 e 60 dias. Um item entra na fila (`step = 0`,
`due = amanhã`) no primeiro acerto. Na revisão:

- **acertou**: `step + 1`, e `due` passa a ser hoje mais o intervalo daquele degrau;
- **errou**: `step = 0`, `due = amanhã`, `missed + 1` (e o item vira ponto fraco).

Depois do último degrau, o item continua voltando a cada 120 dias (decidido, ver 3). A escada é uma
função pura (`StudySchedule.apply`), testada sem relógio. Um item importado começa do degrau 0, e
o dia em que ele entrou na revisão fica em `introduced`.

**A fila do dia.**

1. Itens com `due <= hoje`, do mais atrasado ao mais recente.
2. Itens importados (`seeded`) que ainda não estão na fila, com os pontos fracos primeiro, entram
   no máximo 5 por dia. Sem isso, o primeiro dia teria 200 itens.
3. O total do dia tem um limite de 15 (decidido, ver 2). O que passar do limite fica para amanhã,
   sem penalidade.
4. Os cursos se intercalam: dois itens do mesmo curso só ficam seguidos quando não sobra outro.

Os limites descontam o que já foi revisado hoje (`lastReviewed`, `introduced`): sem isso, a contagem
da barra lateral se refaria cheia a cada resposta. A fila da sessão é tirada quando a tela abre e
não muda enquanto o aluno revisa; sair para o curso ("Abrir no curso") e voltar continua de onde
parou. O link só aparece depois da resposta, porque no curso o item está respondido, com a resposta certa.

**A tela.** "Para revisar hoje: N" é a primeira seção de Todos os cursos, com o botão "Começar". A
revisão também ganha um item na barra lateral com o número do dia, e o atalho `⌃⌘R` (decidido,
ver 4). Na revisão aparece um cartão por vez, com o selo do curso e "3 de 12" no alto:

- **Pergunta do SQL**: o enunciado e as alternativas; depois da escolha, certo ou errado e o
  "Por quê". O texto é HTML, desenhado pelo `RichTextView` do `LearnUI` com o estilo do SQL.
- **Previsão**: o código (com o realce do curso, só leitura), as opções e,
  depois da escolha, a resposta e a `explanation`. O programa não roda aqui: a resposta certa já foi
  conferida nos testes do pacote contra a ferramenta de verdade.

`1` a `4` escolhem a alternativa e `Return` passa para o próximo cartão. No fim aparece um resumo:
quantos certos, os que voltam amanhã e quando é a próxima revisão. Cada curso entrega um baralho
(`CourseEntry.reviewDeck`, protocolo `ReviewDeck`: alternativas, se a escolha está certa, o cartão),
reaproveitando as peças dele (`QuizBody` no SQL, `OptionRow` nos cursos de programação), e o app
só monta a sequência e guarda a escolha.

**Idioma.** A revisão aparece no idioma do app. Trocar o idioma no meio redesenha o cartão atual no
outro idioma, e a resposta já dada continua valendo.

**Rota.** `-route review` abre a revisão, para as capturas de tela e os testes.

## Fase 4: refazer exercícios na revisão

Um exercício com corretor que chega na fila abre no curso em **modo revisão**: o editor começa do
código inicial num rascunho à parte, e o `code` gravado no progresso não muda. Há três resultados:

- passou nos testes sem dicas: **acertou**;
- passou com dicas: **difícil**, fica no mesmo degrau e `due` vira hoje mais o intervalo atual;
- abriu a solução ou desistiu: **errou**.

Isso precisa de suporte em quatro sessões (`CodeUI`, a prática do SQL, o guia do SQL e o Parsers).
O app passa ao curso uma `ReviewRun` (`CourseHost.review(item:run:)`, no `LearnUI`): o curso só
conta "abriu uma dica", "abriu a solução" e "passou", e a run decide o resultado. A `ReviewBanner`
no alto do exercício tem Desistir e Voltar à revisão (sair sem resposta deixa o item pendente). No
guia do SQL o cartão guarda o estado na própria view, então o rascunho da revisão fica no
`CourseModel` (`GuideReview`). Na tela de revisão, o cartão de um exercício tem "Refazer no curso" e
"Pular": um item pulado continua na revisão de hoje, e o resumo oferece voltar aos pulados.
Os 40 exercícios do guia do SQL sem corretor e os 6 checkpoints do TCP ficam fora: os primeiros não
têm como dar certo ou errado, e os outros levam horas.

Como são cerca de 960 itens, a entrada deles na fila segue a mesma regra dos importados (no máximo
5 novos por dia), e eles ocupam no máximo metade do limite diário, para a revisão não virar uma
sessão de duas horas.

## Testes e verificação

- `StudySchedule`: a escada, os erros, o limite diário, a entrada gradual dos importados e a
  intercalação dos cursos, com dias fixos.
- `StudyLog`: decodificar um arquivo sem campos novos; importar a partir de arquivos de progresso de
  exemplo nos dois idiomas, inclusive um item resolvido só em inglês; zerar um curso.
- Os pontos de chamada: um teste por curso de que resolver grava `firstSolved` e o `help` certo.
- A tela: capturas no claro e no escuro, em português e em inglês, no tamanho padrão e no mínimo,
  com `-route review` e `-route library`, como na etapa 7 do `PLANO.md`.

## Fora do escopo

Widget e notificação de "N para revisar", sequência de dias seguidos, sincronização por iCloud e
algoritmos adaptativos (SM-2, FSRS). A escada fixa resolve o primeiro problema, e o diário já guarda
o que um algoritmo melhor precisaria depois.

## Decisões

Aprovadas como recomendadas, em 14 de dezembro de 2026.

1. **A fase 3 só com perguntas e previsões?** Recomendo que sim. São 209 itens rápidos, que não
   dependem de ferramenta instalada, e dá para validar a escada e a tela antes de mexer nas quatro
   sessões de exercício.
2. **Limite diário.** Recomendo 15, fixo. O app ainda não tem janela de Ajustes, e criar uma só
   para isso não vale a pena agora. Se 15 se mostrar pouco ou demais, vira uma opção no menu.
3. **Depois de 60 dias.** Recomendo continuar a cada 120 dias. Tirar o item da fila de vez é
   tentador, mas os erros de memória aparecem justamente depois de meses.
4. **Atalho.** Recomendo `⌃⌘R`, ao lado dos `⌃⌘0` a `⌃⌘6` que já trocam de tela no app. Hoje
   nenhum menu usa `R` (rodar é `⌘Return`).
