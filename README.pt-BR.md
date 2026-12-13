# Learn Things

[English](README.md)

Um app nativo de macOS com seis cursos práticos de programação numa janela só. Cada curso junta
leitura e um laboratório em que o seu código roda e é corrigido por testes:

| Curso | O que você constrói ou pratica | Laboratório |
|---|---|---|
| **TCP do zero** | uma pilha TCP/IP e um cliente HTTP, peça por peça, em TypeScript | Rede de bolso, Emissor, Desafios |
| **SQL a fundo** | SQL do modelo relacional a índices, planos e concorrência, num PostgreSQL de verdade | exemplos que rodam, laboratórios de plano e de concorrência |
| **Parsers** | gramáticas e as principais técnicas de parsing, da descida recursiva ao Earley | diagramas animados, bancada de parsing, biblioteca do scanner |
| **Learn Rust** | Rust com o compilador ao lado | exercícios, previsões, um rascunho com Cargo |
| **Learn Go** | Go com o compilador ao lado | exercícios, previsões, um rascunho |
| **Learn Shell** | scripts de shell, do `printf` às funções | exercícios, pipelines passo a passo, um rascunho |

O app abre em **Todos os cursos**, com o progresso de cada um e por onde continuar. Dentro de um
curso, o seletor no topo da barra lateral troca de curso ou volta a Todos os cursos (⌃⌘0, ⌃⌘1 a
⌃⌘6). Todos os cursos estão em inglês e português do Brasil; o menu **Idioma** troca todos de
uma vez.

O Learn Things junta seis apps que eram separados (TCP do zero, SQL a fundo, Parsers, Learn
Rust, Learn Go, Learn Shell). Cada curso mantém as telas e o laboratório dele; o que eles faziam
do mesmo jeito virou uma peça só.

## Requisitos

- macOS 26 ou mais novo, Apple silicon
- Swift 6.2 (Xcode 26 ou as ferramentas de linha de comando correspondentes)
- Por curso, conferido quando você o abre, com o comando de instalação na tela:
  - SQL a fundo: PostgreSQL 18 do Homebrew (`brew install postgresql@18`)
  - Learn Rust: `rustc` e `cargo` ([rustup](https://rustup.rs))
  - Learn Go: Go 1.25 ou mais novo (`brew install go`)
  - TCP do zero, Parsers e Learn Shell usam o que vem no macOS

O app abre sem nenhum deles; só o curso que precisa de um pede.

## Compilar e abrir

```bash
./build.sh run
```

Isso compila `build/Learn Things.app` em release e o abre. Argumentos úteis para conferir uma
tela sem clicar até ela:

```bash
./build.sh run -route library
./build.sh run -route rust/chapter:ownership -appearance light
./build.sh run -route sql/exercise:estoque-baixo -test solution
./build.sh run -lang pt -window 1100x680
```

`-route` recebe um curso (`tcp`, `sql`, `parsers`, `rust`, `go`, `shell`) e, depois de uma
barra, a rota daquele curso. `-test` roda um exercício com a solução ou o código inicial sem
mexer no seu progresso.

## Testes

```bash
swift test
```

Uns cinco minutos, a maior parte com o curso de SQL subindo o próprio PostgreSQL e os de Rust,
Go e Shell compilando cada solução de referência e cada resposta errada.

## Progresso

O progresso fica em `~/Library/Application Support/LearnThings/<curso>/`, um arquivo por idioma.
Na primeira vez que o Learn Things abre, ele copia o progresso dos apps avulsos antigos, se
houver. Copia e nunca move: os apps antigos continuam com o que tinham.

## Organização

```
Sources/
  LearnCore/    idiomas, cursos, recursos, importação do progresso, tipos de conteúdo comuns
  LearnUI/      o contrato de curso, o seletor de curso, menus comuns, cores, escala do texto
  LearnThings/  o app: janela, Todos os cursos, menus, idioma
  <X>Core/      o motor de cada curso, sem interface (TCPCore, SQLCore, ParsersCore, RustCore, GoCore, ShellCore)
  <X>UI/        as telas de cada curso (TCPUI, SQLUI, ParsersUI, RustUI, GoUI, ShellUI)
Resources/<curso>/    conteúdo do curso, em en/ e pt/
tools/<curso>/        ferramentas de conteúdo (conferência de tradução, geradores)
docs/gotchas/         o que cada curso aprendeu quando era um app separado
```

## Licença

MIT. Veja [LICENSE](LICENSE).
