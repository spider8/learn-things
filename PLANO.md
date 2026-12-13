# Learn Things: plano da mescla

Um app nativo de macOS que reúne os seis cursos que hoje são apps separados (TCP do zero,
SQL a fundo, Parsers, Learn Rust, Learn Go, Learn Shell) num app só: uma janela, um seletor de
curso, um idioma, menus comuns e o progresso de todos numa tela. **Cada curso mantém o melhor que tem**:
onde a mecânica dele pede uma tela diferente e isso dá uma experiência melhor (a rede de bolso
e os checkpoints do TCP, os exemplos que rodam no banco do SQL, os diagramas animados e a bancada
do Parsers, a previsão e o Rascunho com Cargo do Rust), a tela dele continua. O que os cursos
fazem do mesmo jeito passa a ser uma peça só.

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
LearnCore        sem interface: idioma, cursos (CourseID), recursos e progresso em disco,
                 JSONValue, watchdog, texto rico dos guias, desenho de memória, tipos de realce
<X>Core          motor de cada curso, sem interface, quase como era no app dele
                 (TCPCore, SQLCore + CLibPQ, ParsersCore, RustCore, GoCore, ShellCore)
LearnUI          o contrato de curso (CourseHost), o seletor de curso, os menus que um curso
                 publica, cores adaptáveis, vidro do painel, escala do texto, linhas da barra
<X>UI            as telas de cada curso, como eram (TCPUI, SQLUI, ParsersUI, RustUI, GoUI, ShellUI)
LearnThings      o app: janela, Boas-vindas com todos os cursos, menus comuns, idioma, rotas
```

**TCP, SQL e Parsers** mantêm as telas de capítulo, exercício e laboratório deles, e os menus
próprios (Rede no TCP; Navegar no Parsers; Navegar e Banco no SQL).

**Rust, Go e Shell** ainda são três módulos de interface quase iguais (de 2 a 380 linhas de
diferença por arquivo). Juntá-los numa família só pede antes um `CodeCore` comum (curso,
capítulo, exercício, diagnóstico) com cada linguagem como um motor; ficou para a etapa 8.

## O contrato de um curso

Cada `<X>UI` entrega um `CourseEntry` ao app: como abrir o curso (um `CourseHost`) e como
resumir o progresso dele para as Boas-vindas sem abri-lo. O `CourseHost` desenha o split view
do curso inteiro, troca o idioma, abre a confirmação de zerar o progresso, dá os itens do menu
Ajuda e fecha o que precisa antes de o app sair (o PostgreSQL do SQL). As telas publicam o menu
do exercício aberto e os menus próprios do curso como valores de foco; o app os põe na barra.

## Progresso

Cada curso continua com o formato de progresso dele, agora em
`~/Library/Application Support/LearnThings/<curso>/`. Na abertura do app, para cada curso que
ainda não tem essa pasta, os `.json` do app antigo (`TCPdoZero`, `SQLaFundo`, `Parsers`,
`LearnRust`, `LearnGo`, `LearnShell`) são **copiados**, nunca movidos: os apps antigos
continuam funcionando com o que tinham. O banco do SQL (`pgdata`) não é copiado; o curso cria o
seu na primeira abertura, como o app antigo fazia.

## Dependências por curso

O app abre sempre. Cada curso confere o que precisa quando é aberto e mostra o que falta com o
comando de instalação: Rust (`rustc`), Go (`go` 1.25+), SQL (PostgreSQL 18 do Homebrew); TCP,
Parsers e Shell usam o que vem no macOS. A `libpq` é ligada de forma fraca, para o app abrir
sem o PostgreSQL instalado.

## Etapas

1. Feito: pacote, `LearnCore`, `LearnUI` e a moldura do app com o contrato de curso.
2. Feito: Learn Rust, Learn Go e Learn Shell como cursos (ainda três módulos; ver a etapa 8).
3. Feito: Parsers, com as telas dele.
4. Feito: TCP do zero, com as telas dele.
5. Feito: SQL a fundo, com as telas dele.
6. Feito: Boas-vindas, troca de curso, importação do progresso, menus e rotas.
7. Verificação: build e todos os testes feitos; telas conferidas no Mac (Rust, Parsers, SQL,
   Boas-vindas). Faltam as fotos no claro e no escuro no tamanho mínimo e a primeira abertura
   na VM, que pedem o Mac desbloqueado.
8. Depois: `CodeCore` e `CodeUI`, juntando Rust, Go e Shell numa família só, com o melhor dos
   três; tema e editor de código comuns no `LearnUI`.
