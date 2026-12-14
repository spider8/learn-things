# Anotações e marcadores

Qualquer tela de um curso (capítulo, leitura, exercício, checkpoint) pode ganhar um **marcador**,
para voltar depois, e uma **anotação**, um texto livre seu. Uma página **Marcadores e notas**
reúne tudo dos seis cursos, e a busca ⌘K passa a achar o texto das anotações.

Hoje não há onde guardar "voltar aqui" nem "errei este por causa de X". O mais perto disso são os
pontos fracos, que o app calcula sozinho.

## O que se marca

A unidade é a **tela**: a rota que o curso já usa em `-route` e na busca (`chapter:c20`,
`exercise:variaveis1`, `reading:camadas`, `checkpoint:reassembler`). Uma tela tem no máximo um
marcador e uma anotação.

- As rotas são as mesmas nos dois idiomas, então a anotação feita em inglês aparece na mesma tela em
  português. O texto fica como foi escrito.
- Marcar uma **seção** dentro do capítulo, ou grifar um trecho, fica de fora (ver Fora do escopo):
  cada um dos quatro leitores desenha o texto de um jeito, e as âncoras do Rust/Go/Shell são o
  texto do título, que muda com o idioma.

## Na tela do curso

Um botão na barra de ferramentas de cada curso, à direita, com o símbolo `bookmark`:

- Vazio quando a tela não tem nada; `bookmark.fill` com marcador; um ponto ao lado quando há
  anotação.
- Clicar abre um popover:

```
┌──────────────────────────────────────────┐
│ 20. Locks                         SQL    │
│ [■] Marcador                             │
│ ┌──────────────────────────────────────┐ │
│ │ Reler SKIP LOCKED antes da prova de  │ │
│ │ filas. O exemplo do lab é o melhor.   │ │
│ └──────────────────────────────────────┘ │
│ editada hoje, 16:40         Apagar nota  │
└──────────────────────────────────────────┘
```

- O texto é gravado enquanto se digita (com o mesmo atraso do progresso), sem botão Salvar. Uma
  anotação apagada até ficar vazia deixa de existir.
- **Menu Curso:** "Marcar esta página" (⌘D) liga e desliga o marcador; "Anotação…" (⌥⌘N) abre o
  popover. Os dois ficam desligados nas páginas do app (Todos os cursos, Revisão…), que não são
  telas de curso.
- Telas que não são capítulo nem exercício (a Visão geral, o Rascunho, a Rede de bolso do TCP)
  também podem ser marcadas: a rota delas já existe (`welcome`, `playground`, `network`).

## A página Marcadores e notas

Uma página do app na barra lateral: **Marcadores e notas** (⌃⌘B, `-route notes`), visível quando
houver algum. A contagem ao lado é o total.

- No alto, um seletor: Tudo · Marcadores · Anotações.
- A lista é agrupada por curso, na ordem dos cursos, e dentro de cada curso a mais recente primeiro.
  Cada linha: o símbolo do marcador (se houver), o título da tela e onde fica, as duas primeiras
  linhas da anotação e quando foi editada.
- Clicar abre a tela no curso. Clique direito: Tirar marcador, Apagar anotação. Apagar uma anotação
  com texto pede confirmação, que diz que não dá para desfazer.
- Sem nada ainda: um estado vazio que explica o ⌘D.

## Na busca ⌘K

As anotações entram na busca com um tipo novo, **Anotação** (símbolo `note.text`). O título é o
da tela; o texto, o da anotação. Ao contrário do índice dos cursos, montado uma vez por idioma, as
anotações são buscadas à parte a cada tecla (são poucas) e misturadas aos resultados pela mesma
pontuação, para uma anotação nova aparecer sem remontar o índice.

## Em disco

`Application Support/LearnThings/notes.json`, um arquivo só para os dois idiomas:

```json
{ "pages": {
    "sql/chapter:c20": { "bookmarked": true, "text": "Reler SKIP LOCKED…",
                         "created": 787520400, "modified": 787520470 }
} }
```

- **Zerar o progresso de um curso** não apaga marcadores nem anotações: são seus, e não progresso.
- Uma tela que o curso não conhece mais (um id que mudou) continua na página, com o id cru em
  cinza, para a anotação não se perder; clicar não abre nada, e dá para apagar.

## Os títulos

Os títulos vêm do catálogo de lugares `CourseEntry.places(language)`, criado pela feature de
sequência e histórico (`docs/sequencia-historico.md`): rota, título e lugar de cada tela, no
idioma atual. O popover e a página usam o mesmo catálogo.

As datas são segundos desde 2001, como o `JSONEncoder` grava um `Date`.

## Onde fica o código

- `LearnCore/PageNotes.swift`: o arquivo, `PageNote` e `PageNotes` (`@Observable`: marcar,
  escrever, apagar, listar), com testes.
- `CourseHost.location: String?`: a rota da tela aberta agora; `nil` num curso que não abriu.
- `LearnThings/NoteButton.swift`: o botão e o popover. O app o põe numa `.toolbar` em volta de
  `host.makeRoot()`, e o SwiftUI o junta à barra do curso: um lugar só, em vez de um botão em
  cada um dos quatro cursos (mudou na fase 2).
- `LearnThings/NotesView.swift`: a página. Os comandos ficam no menu Curso
  (`LearnThingsApp.swift`); as anotações entram na `GlobalSearch` por `SearchIndex.merge`.

## Fases

1. **Anotações em disco:** `PageNotes` com testes (gravar e ler, anotação vazia some, marcador sem
   anotação, as duas coisas juntas, rota com `/` e `:`).
2. **Na tela do curso:** `location` nos quatro hosts, o botão nas quatro barras e o menu Curso. Na
   VM: marcar e anotar um capítulo e um exercício em cada curso, trocar de idioma e ver a mesma
   anotação, ⌘D e ⌥⌘N; escuro e claro, padrão e mínimo.
3. **A página e a busca:** a página com o seletor, abrir, tirar marcador, apagar com confirmação;
   uma anotação achada pelo ⌘K.
4. **Fechamento:** README nos dois idiomas com captura, `gotchas.md`, `PLANO.md`.

## Fora do escopo

- Marcar uma seção dentro do capítulo, ou grifar um trecho.
- Formatação na anotação (Markdown, imagens). O texto é simples.
- Mostrar o marcador na barra lateral de cada curso, ao lado do capítulo: são quatro barras
  laterais diferentes. A página e o botão já mostram.
- Exportar as anotações.

## Decisões

Aprovadas como recomendadas, em 14 de dezembro de 2026.

1. **Marcar a tela inteira, e não uma seção?** Recomendo a tela. A seção pede mexer nos quatro
   leitores e não sobrevive à troca de idioma no Rust/Go/Shell.
2. **Marcador e anotação na mesma tela, ou só um dos dois?** Recomendo os dois, independentes:
   marcar é "voltar aqui"; anotar é "o que eu pensei aqui".
3. **Anotações na busca ⌘K?** Recomendo que sim: é o jeito de achar uma anotação pelo que se
   escreveu nela.
4. **Zerar um curso apaga as anotações dele?** Recomendo que não.
5. **Apagar uma anotação pede confirmação?** Recomendo que sim quando tiver texto; tirar um
   marcador, não (dá para marcar de novo).
