# Learn Things: plano da mescla

Um app nativo de macOS que reúne os seis cursos que hoje são apps separados (TCP do zero,
SQL a fundo, Parsers, Learn Rust, Learn Go, Learn Shell) num app só: uma janela, uma barra
lateral, um tema, um editor, um idioma e um progresso. **Cada curso mantém o melhor que tem**:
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
LearnCore        sem interface: idioma, recursos, JSONValue, watchdog, processos, texto rico
                 do HTML dos guias, desenho de memória, tipos de realce, o resumo de progresso
                 que as Boas-vindas mostram
<X>Core          motor de cada curso, sem interface, quase como era no app dele
                 (TCPCore, SQLCore + CLibPQ, ParsersCore, CodeCore + RustCore, GoCore, ShellCore)
LearnUI          o que é igual: tema, editor de código, Markdown, cartões, pílulas, estados
                 vazios, cabeçalhos, escala do texto, moldura do painel, o protocolo de curso
<X>UI            as telas de cada curso, mantidas como eram e ajustadas para as peças comuns
                 (TCPUI, SQLUI, ParsersUI, CodeUI para Rust, Go e Shell)
LearnThings      o app: janela, seletor de curso, Boas-vindas, menus, idioma, rotas
```

**Rust, Go e Shell** são o mesmo app com outro compilador: capítulo, exercício, previsão,
painel de testes e Rascunho viram uma família só (`CodeCore`, `CodeUI`), e cada linguagem entra
como um motor (`RustCore`, `GoCore`, `ShellCore`) com o seu runner, diagnósticos e extras (o
Cargo do Rust, os passos de pipeline do Shell, os desenhos de memória do Rust e do Go). Onde os
três divergem, fica a versão melhor.

**TCP, SQL e Parsers** mantêm as telas de capítulo, exercício e laboratório deles, trocando
tema, editor e componentes repetidos pelas peças comuns.

## O contrato de um curso

Cada `<X>UI` entrega um `CourseModule` ao app: nome, cor e monograma, as seções da barra
lateral, a tela de uma rota, o painel da direita, o caminho na barra, os comandos de menu
próprios, o resumo de progresso para as Boas-vindas e a checagem do que falta instalar. O app
não sabe nada além disso de nenhum curso.

## Progresso

Cada curso continua com o formato de progresso dele, agora em
`~/Library/Application Support/LearnThings/<curso>/`. Na primeira vez que um curso abre, os
arquivos do app antigo (`TCPdoZero`, `SQLaFundo`, `Parsers`, `LearnRust`, `LearnGo`,
`LearnShell`) são **copiados**, nunca movidos: os apps antigos continuam funcionando com o que
tinham. O banco do SQL (`pgdata`) não é copiado; o curso cria o seu na primeira abertura, como
o app antigo fazia.

## Dependências por curso

O app abre sempre. Cada curso confere o que precisa quando é aberto e mostra o que falta com o
comando de instalação: Rust (`rustc`), Go (`go` 1.25+), SQL (PostgreSQL 18 do Homebrew); TCP,
Parsers e Shell usam o que vem no macOS. A `libpq` é ligada de forma fraca, para o app abrir
sem o PostgreSQL instalado.

## Etapas

1. Pacote, `LearnCore`, `LearnUI` e a moldura do app com o contrato de curso.
2. Learn Rust, Learn Go e Learn Shell numa família só.
3. Parsers, com as telas dele.
4. TCP do zero, com as telas dele.
5. SQL a fundo, com as telas dele.
6. Boas-vindas, troca de curso, importação do progresso, menus e rotas.
7. Verificação: build sem avisos, todos os testes, telas no claro e no escuro, no tamanho padrão e
   no mínimo, primeira abertura na VM; README, `gotchas.md`.
