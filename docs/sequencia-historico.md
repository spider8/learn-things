# Sequência e histórico

Uma página **Histórico** mostra, dia a dia, o que foi estudado nos seis cursos: os exercícios
resolvidos, as perguntas e previsões respondidas, os capítulos lidos e as revisões feitas. No alto
ficam a **sequência** (quantos dias seguidos com algum estudo), a maior sequência e um calendário
dos últimos meses. Todos os cursos ganham uma linha com a sequência e o que já foi feito hoje.

O diário da revisão (`study-log.json`) já sabe quando cada item foi resolvido (`firstSolved`) e
revisado (`lastReviewed`), mas guarda só o último estado de cada item: não diz o que aconteceu em
cada dia, nem quais capítulos foram lidos.

## O que conta como estudo

Um dia conta para a sequência quando tem pelo menos uma destas coisas:

| Atividade | De onde vem |
|---|---|
| Resolver um exercício ou checkpoint (testes passando) | `StudyEvent.solved`, que os cursos já mandam |
| Responder uma pergunta ou previsão, certo ou errado | `StudyEvent.solved` e `.missed` |
| Responder ou refazer um item na revisão do dia | `StudyLog.review` |
| Ler um capítulo ou leitura pela primeira vez | novo: o curso conta quando marca o capítulo como lido |

Ler um capítulo conta porque metade do estudo é leitura: quem passa o dia lendo um capítulo longo
do SQL não pode perder a sequência. TCP, SQL e Rust/Go/Shell já marcam um capítulo como lido
quando se chega ao fim dele (ou pelo ✓), e passam a contar isso ao diário na mesma hora, uma vez
por capítulo. O Parsers marca o capítulo como visitado já ao abrir; para o histórico ele passa a
contar só ao chegar ao fim, como os outros, e a marca de visitado dele fica como está. Desmarcar
não apaga o dia.

Não contam: abrir uma dica, abrir a solução, só abrir uma tela, rodar código no Rascunho.

## A sequência

- **Sequência atual:** dias seguidos com estudo, terminando hoje ou ontem. Hoje sem estudo ainda
  não quebra a sequência: a linha de Todos os cursos diz "estude hoje para manter".
- **Maior sequência** e **dias estudados** no total, desde que o histórico existe.
- **O dia é o do calendário local** (`StudyDay`), como na revisão.
- Sem "congelar" a sequência, sem metas diárias e sem notificações (ver Decisões).

## O histórico em disco

Um arquivo novo, `Application Support/LearnThings/history.json`, ao lado do `study-log.json`, um
só para os dois idiomas (os ids são os mesmos). Cada dia guarda conjuntos de chaves, sem repetição:

```swift
struct StudyDayRecord: Codable {
    var solved: Set<String>     // "rust/variaveis1": exercícios, checkpoints, perguntas acertadas
    var missed: Set<String>     // perguntas e previsões erradas
    var reviewed: Set<String>   // revisados no dia
    var reviewMissed: Set<String>   // os revisados cuja última resposta do dia foi errada
    var read: Set<String>       // "sql/chapter:c20", "tcp/reading:camadas"
}
// history.json: { "days": { "2026-12-14": StudyDayRecord, ... } }
```

Um ano de estudo diário dá algumas centenas de KB. Arquivo separado porque o diário é lido e
gravado a cada evento, e o histórico só cresce.

**Começo do histórico.** Na primeira abertura com esta versão, o histórico é preenchido com o que
o diário já tem data: `firstSolved` (itens resolvidos depois de o diário existir) e `lastReviewed`.
O progresso de antes do diário não tem datas, então não entra.

**Zerar o progresso de um curso** não apaga o histórico: ele registra o que foi feito, e não o
estado do curso.

## Os títulos

O histórico guarda só chaves; os títulos vêm do idioma atual na hora de mostrar:

- **Itens** (exercícios, perguntas, checkpoints): dos catálogos que o app já lê (`catalogs`).
- **Capítulos e leituras:** um catálogo novo, `CourseEntry.places(language) -> [Place]`, com a
  rota, o título e onde fica (a parte do curso) de cada tela que dá para abrir: capítulos, leituras,
  exercícios, checkpoints. Roda fora da thread principal, como `items`. A feature de anotações e
  marcadores usa o mesmo catálogo.

Uma chave que o curso não conhece mais (um capítulo que mudou de id) aparece como o id cru, em
cinza, e não abre nada.

## A página Histórico

Uma página do app na barra lateral, abaixo de Pontos fracos: **Histórico** (⌃⌘H,
`-route history`), sempre visível. A contagem ao lado é a sequência atual.

```
┌────────────────────────────────────────────────────────────────┐
│  5 dias seguidos      maior: 12      31 dias estudados          │
│                                                                │
│  ▢▢▢▣▢▣▣  ... uma coluna por semana, seg a dom, até um ano ...    │
│  ▢▣▣▣▢▢▣                                                       │
│                                                                │
│  Hoje                                                          │
│   [Rs] Resolveu  Emprestar em vez de copiar · Referências      │
│   [SQL] Leu     20. Locks                                     │
│   Revisou 8 itens, 6 certos                                    │
│  Ontem                                                         │
│   ...                                                          │
└────────────────────────────────────────────────────────────────┘
```

- **Calendário:** tantas semanas quantas couberem na largura (de 13 a 53; na janela padrão, um
  ano), um quadrado por dia, mais forte quanto mais atividades.
  Clicar num dia rola a lista até ele. Cada quadrado tem rótulo de acessibilidade ("14 de
  dezembro: 3 exercícios, 1 capítulo").
- **Lista:** os dias com estudo, do mais novo para o mais velho, cada um com as atividades
  agrupadas por tipo, com o selo do curso, o título e o lugar. Clicar abre o item ou o capítulo no
  curso (`reveal(item:)` ou `open(route:anchor:)`). A revisão aparece numa linha só por dia ("Revisou
  8 itens, 6 certos"), que abre a revisão se ainda houver o que revisar.
- Dias sem estudo não aparecem na lista; um buraco de mais de um dia aparece como uma linha discreta
  ("3 dias sem estudo").
- Sem histórico ainda: um estado vazio que diz o que conta como estudo.

## Em Todos os cursos

Abaixo do título, antes da seção de revisão, uma linha só:

- com sequência e estudo hoje: o símbolo `flame` e "5 dias seguidos · hoje: 2 exercícios,
  1 capítulo";
- com sequência e nada hoje: "5 dias seguidos · estude hoje para manter";
- sem sequência: nada.

A linha inteira abre o Histórico.

## Onde fica o código

- `LearnCore/StudyHistory.swift`: `StudyDayRecord`, `StudyHistory` (o arquivo, `record`, o
  preenchimento inicial) e as contas puras (`streak(today:)`, `longest`, `days`), com testes.
- `StudyLog` repassa ao histórico o que recebe (`record`, `review`); o protocolo `StudyRecorder`
  ganha `recordRead(route:course:)`, e `CourseStudy` ganha `read(_ route:)`.
- Cada curso chama `study.read(rota)` sempre que se chega ao fim de um capítulo ou se marca o ✓.
  Quem decide que só a primeira leitura conta é o histórico: ele ignora uma rota que já foi lida
  em algum dia. Assim nenhum curso precisa guardar estado novo.
- `CourseEntry.places` em cada curso, com teste (`CoursePlacesTests`) de que toda rota do catálogo
  abre (`Route(key:)`) nos dois idiomas.
- `LearnThings/HistoryView.swift`: a página e o calendário; a linha de Todos os cursos em
  `LibraryView`.

## Fases

1. **Histórico em disco:** `StudyHistory`, repasse do `StudyLog`, preenchimento inicial, contas da
   sequência. Testes das contas (virada de dia, buraco, hoje sem estudo, fuso) e do arquivo.
2. **Capítulos lidos e catálogo de lugares:** `read` nos quatro cursos e `places` nos seis, com
   testes de que as rotas abrem e de que ler duas vezes conta uma.
3. **Página e linha de Todos os cursos.** Na VM: escuro e claro, inglês e português, padrão e
   mínimo; histórico vazio, um dia, vários dias com buraco; abrir um item e um capítulo pela lista.
4. **Fechamento:** README nos dois idiomas com captura, `gotchas.md`, `PLANO.md`.

## Fora do escopo

- Metas diárias, lembretes e notificações.
- Tempo de estudo (cronometrar telas abertas).
- Gráficos por curso ou exportar o histórico.
- Reconstruir dias de antes do diário a partir do progresso antigo, que não tem datas.

## Decisões

Aprovadas como recomendadas, em 14 de dezembro de 2026.

1. **Ler um capítulo conta como estudo?** Recomendo que sim, uma vez por capítulo, na primeira
   leitura. Sem isso, um dia inteiro de leitura não conta.
2. **"Congelar" a sequência num dia sem estudo?** Recomendo que não. A sequência é para você ver
   o ritmo, não para punir; um dia perdido zera a atual, mas a maior sequência e o calendário
   continuam mostrando o que foi feito.
3. **Arquivo próprio (`history.json`) ou dentro do `study-log.json`?** Recomendo arquivo próprio:
   o diário é regravado a cada evento e o histórico só cresce.
4. **Zerar um curso apaga o histórico dele?** Recomendo que não: o histórico registra o que
   aconteceu.
5. **Ordem das duas features.** Recomendo fazer esta primeiro: ela cria o catálogo de lugares
   (`places`) que as anotações e marcadores também usam.
