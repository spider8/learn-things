# Gotchas

O que custou tempo na mescla e a regra que evita repetir. O que cada curso aprendeu quando era
um app separado está em `docs/gotchas/<curso>.md`: leia o do curso em que vai mexer.

## Módulos

- **Cada `<X>UI` tem o seu `Theme`, `AppModel`, `ContentView`, `Route`.** Não colidem porque são
  `internal`. O que for `public` no `LearnUI` ou no `LearnCore` não pode ter o nome de algo que um
  curso declara: um `Color(hex:)` interno no `LearnUI` e outro em cada curso compilava, até o do
  `LearnUI` virar público. Antes de tornar algo público, `grep` o nome nos seis módulos.
- **`HighlightKind` é a soma dos papéis das seis linguagens.** O `switch` da paleta de cada curso
  tem `default: text` para os papéis que a linguagem dele não produz. Um papel novo num realce
  precisa de cor na paleta daquele curso, senão sai na cor do texto sem aviso do compilador.
- **Testes que leem o código-fonte dependem do nome da pasta.** O teste de frases da interface do
  TCP procurava `Sources/BuildYourTCP`. Renomeou a pasta, procure o nome antigo nos testes.

## Menus

- **A barra de menus não aceita uma lista de menus de tamanho variável.** `CommandMenu` dentro de
  `ForEach` não compila em `Commands`. Os menus próprios de um curso (`courseMenus`) têm dois
  lugares fixos no app; um terceiro pede um terceiro `if`.
- **Os menus de um curso chegam como valor de foco (`focusedSceneValue`).** Fora da tela que os
  publica, o menu Exercício fica com um item desligado, para o ⌘↩ passar ao editor ou ao botão
  da tela. Um menu desligado nunca deve ganhar um item ligado com o mesmo atalho de outra tela.

## Rodar e fotografar

- **`pkill LearnThings` não para o PostgreSQL do SQL.** O SIGTERM pula o
  `applicationShouldTerminate`. Para fechar o app e o servidor: `osascript -e 'quit app "Learn
  Things"'`. O `build.sh run` usa `pkill`; o servidor que sobra é reaproveitado na abertura
  seguinte.
- **Com o Mac bloqueado, nada fotografa.** O `captura.sh` falha com "could not create image from
  window" e a VM do VMPal não retoma uma sessão suspensa. Confira com
  `ioreg -n Root -d1 -a | grep -A1 IOConsoleLocked`.
- **Fotos na VM:** a tela da VM tem 1600×1000 pt em Retina e o `vmpal_screenshot` reduz para
  1280; não confunda a janela reduzida com uma janela menor que o mínimo. Para fotos de
  verdade, rode `captura.sh` dentro da VM (ela tem as ferramentas de linha de comando) e traga
  com `vmpal_copy_out`. O `osascript` com System Events não tem permissão lá.
- **`-route` leva o curso na frente:** `rust/chapter:ownership`, `sql/exercise:estoque-baixo`,
  `library` para as Boas-vindas. Sem o prefixo, o app abre no último curso.

## Build

- **Aviso do ld sobre a `libpq` "built for newer version 27.2".** O PostgreSQL do Homebrew foi
  compilado neste macOS; o app pede 26. É inofensivo, e o app avulso do SQL tinha o mesmo aviso.
- **A `libpq` é ligada de forma fraca** (`-weak-lpq`). Confira com
  `otool -l .build/debug/LearnThings | grep -B2 libpq`: tem de aparecer `LC_LOAD_WEAK_DYLIB`.
  Sem isso, o app inteiro não abre num Mac sem o PostgreSQL, e não só o curso de SQL.
- **Ligação fraca não basta: a biblioteca ausente vira ponteiro nulo.** Na VM, com a `libpq`
  fora do caminho e o `postgres` instalado, abrir o SQL dava SIGSEGV em `PGConnection.init`.
  `PostgresServer.init` confere `PostgresServer.isLibpqLoaded` (um `dlsym` de `PQconnectdb`)
  antes de qualquer chamada `PQ*`. Para testar: copie o `.app`, troque o caminho da `libpq` com
  `install_name_tool -change`, assine de novo com `codesign -f -s -` e abra a cópia.

## Progresso

- **A importação do progresso antigo roda uma vez por curso**, na abertura do app, só se a pasta
  `LearnThings/<curso>` ainda não existe, e copia só os `.json` do topo. Para importar de novo,
  a pasta nova tem de sumir; nunca apague a pasta do app antigo.

## Conhecidos, de antes da mescla

- **No tamanho mínimo (1160 pt), o Testar de Rust, Go e Shell vai para o menu de sobra (»)** da
  barra de ferramentas. O Learn Rust avulso fazia o mesmo.
- **A barra lateral não rola até o item aberto** quando o app abre direto num capítulo
  avançado (`-route` ou Continuar). Nenhum dos apps avulsos fazia isso.
