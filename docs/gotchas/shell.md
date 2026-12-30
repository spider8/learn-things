# Gotchas do curso de Shell

O que custou tempo no curso de Shell (parte quando ele ainda era um app separado) e a regra que
evita repetir; leia também o `gotchas.md` da raiz, porque telas, editor e progresso são do
`CodeUI` e do app.

## O bash e as ferramentas

- **É o `/bin/bash` 3.2 do macOS, e as ferramentas são BSD** (`ShellToolchain.bash`). Nada de
  `declare -A`, `mapfile`, `${var,,}`, `grep -P`, `\d`, `sed -i` sem argumento, `sort -h` com
  GNU em mente. Quando algo muda no bash 4+ ou no GNU, o texto avisa em uma frase, e o exemplo
  roda no que o Mac tem.
- **No shell do agente, `grep` pode ser um alias para o ugrep.** Ao experimentar um comando para
  o curso, use `/usr/bin/grep`; senão a saída e as mensagens não batem com as do app.
- **O `printf` do bash 3.2 conta bytes na largura.** `%-10s` com `preço` sai uma coluna mais
  curta, porque `ç` ocupa dois bytes. O capítulo 1 (`ola-shell`) avisa; nos exercícios,
  cabeçalhos de tabela ficam sem acento.
- **Ambiente montado do zero** (`ShellToolchain.environment`). `PATH=/usr/bin:/bin:/usr/sbin:/sbin`,
  `LANG=en_US.UTF-8`, `TERM=dumb`, e `HOME` e `TMPDIR` = a pasta da rodada. Nada do Homebrew no
  `PATH`: um exemplo que funciona no Terminal pode não funcionar no app.
- **O `tr` BSD entende acentos em UTF-8** com esse `LANG`, então contar palavras do poema
  funciona; com `LANG=C` não funcionaria.
- **O texto do capítulo roda em inglês, e o Terminal do aluno pode estar em português.** Lá,
  `printf '%.2f' 3.14` dá `invalid number`, `awk` lê `18.90` como 18 e `sort -n` erra a ordem dos
  decimais. O texto recomenda `LC_NUMERIC=C` ou `LC_ALL=C`; prove com `LC_ALL=pt_BR.UTF-8`.
- **Comportamento do BSD que a memória erra.** `find -size -1M` é menos de 1 MiB (quem
  arredonda para cima na unidade e só acha os vazios é o `find` do GNU), `-mtime +30` quer 31 dias completos, `seq 1 0` conta para trás, `head -n 0`
  é erro, `grep -r` sem pasta procura na atual, o glob `[a-z]` do bash pega maiúsculas, e o
  `xargs` para num apóstrofo. Rode antes de escrever.

## Corretor e exemplos

- **O script fica na raiz da pasta da rodada** (`$TMPDIR/LearnThings/shell/<uuid>`), junto dos
  arquivos de dados. `ls` e `*` veem o próprio script (`exemplo.sh`, `example.sh` ou o arquivo
  do exercício). Exemplos e exercícios de glob criam uma subpasta com linhas escondidas (`#| `)
  ou com `files` do teste.
- **Exemplos recebem todos os arquivos de dados do idioma; exercícios, só os do `data`.**
- **Um exemplo `bash` passa só com código 0 e saída de erro vazia.** Os que escrevem na saída de
  erro de propósito são `bash,erro:trecho`; os que terminam com outro código, `bash,falha`. O rastro do `set -x` sai na
  saída de erro e não é erro: `bash,rastro:trecho`, sem a nota "dá um erro de propósito".
- **Linha escondida (`#| `) só serve quando o texto ao redor já diz o que ela prepara.** Um `echo *.jpg`
  cuja pasta ninguém descreveu mostra nomes que o leitor não sabe de onde vieram: deixe o `mkdir` e
  o `touch` à vista.
- **`bash -n` antes de rodar.** Erro de sintaxe vira diagnóstico com linha, e o script não roda.
  O bash repete a linha do código depois da mensagem (`` `código' ``); o parser
  (`Sources/ShellCore/Diagnostic.swift`) joga essa linha fora.
- **Processos na própria sessão.** O `ProcessRunner`, hoje no `CodeCore` e usado pelos três
  cursos de programação, usa `posix_spawn` com `POSIX_SPAWN_SETSID` e mata a sessão inteira ao
  terminar: um `sleep 100 &` do aluno não fica vivo. Matar só o grupo não basta: com `set -m`, o
  bash dá um grupo a cada comando em segundo plano, e o laço dele sobrevivia à rodada.
  `posix_spawn_file_actions_addchdir_np` é obsoleto no macOS 26; use o sem `_np`.
- **Um exercício que filtra por um nome testa também um pedaço dele** (`Nor`, `este`), com saída
  vazia. Só com nomes inteiros, `$2 ~ /$1/` passava em `regiao-por-argumento`.
- **Uma busca por chave testa também uma chave que é o começo de outra** (`porta` e `porta_tls`). Sem ela,
  esquecer o ` = ` depois da chave passava em `muda-valor`.
- **Num teste que termina com 0 sem esperar erro, uma reclamação do bash reprova.** `(( 08 >= 70 ))` dá
  `value too great for base`, e o `else` acertava a saída por acaso. Conta só o que o bash acusa com
  a linha do script (`Diagnostic.parseBash`); o que um programa escreve na saída de erro não reprova
  o aluno, só o gabarito (`solutionPasses`). Na tela, é o `message` do `TestResult`, e não o `failure`,
  que diz "O app não conseguiu rodar".
- **Uma contagem no formato do `uniq -c` não cobra o alinhamento.** Com `"ignoresIndent": true` no
  `exercise.json`, os espaços no começo das linhas não contam, e o enunciado diz isso.
- **Um "Use `head` e `tail`" no enunciado é um `required`.** Sem ele, `sed -n` passava. As duas
  palavras levam o mesmo motivo, como as proibidas do mesmo exercício.
- **Gabarito que mexe em arquivos não pode perder dados.** Renomear checa `[ -f ]` na origem e
  `[ -e ]` no destino (um `mv` para uma pasta põe o arquivo dentro dela; `mv -n` pula calado e
  sai com 0) e só anuncia a troca no `if mv ...; then`. Para fazer o `mv` falhar num teste, que
  só cria arquivos com conteúdo, use um nome de 251 bytes e uma extensão nova mais longa: passa
  dos 255 do APFS e dá `File name too long`.
- **Número digitado pelo aluno com zero à esquerda é octal no `(( ))`.** Valide os dígitos e leia
  com `10#$n`.
- **Texto do aluno dentro de um `s` do `sed` precisa de escape.** Na troca, `\`, `&` e o
  delimitador; no padrão, `[ ] \ . * ^ $`. Para não repetir a chave na troca, devolva-a com
  `\(...\)` e `\1`. Não escape `|` no padrão para o `grep`: no do macOS, `\|` é alternância.
- **A posição da resposta certa nas previsões varia** (`answerPositionsVary`). Para reordenar,
  mude a ordem das opções nos dois idiomas e mantenha os `id`: o progresso guarda o `id`, e a
  paridade compara a ordem.
- **Um `refactor` "sem laço" proíbe `while` e `until`.** Só com `while` na lista, `until ! read`
  passava. O enunciado cita tudo o que é proibido.
- **"Sem rodar programa nenhum" se confere com o PATH.** Uma lista de nomes proibidos esquece `perl`
  e `rev`. Com `"builtinsOnly": true` no `exercise.json`, os testes rodam com o PATH numa pasta
  vazia (`/var/empty`). Um PATH vazio de verdade procuraria na pasta atual.
- **`set -euo pipefail` tem muitas grafias.** A regra é um `pattern` que pede as três opções, juntas
  ou em vários `set`; `strictModeCountsInAnySpelling` tem as aceitas e as recusadas.
- **Um arquivo de teste cujo nome termina em `/` é uma pasta vazia**, em `files` e em `filesAfter`; o
  conteúdo é só o que a tela mostra. `find -name '*.tmp' -delete` só apaga pasta vazia, e o teste
  com um arquivo dentro dela não via o defeito.
- **Etapas do pipeline** saem do último comando de nível de topo do bloco (`PipelineTrace`, em
  `Pipeline.swift`). O teste confere que a última etapa dá a mesma saída que o bloco inteiro; o
  botão só aparece quando as etapas do código que roda batem com as do que aparece.
- **`-view stages` abre o pipeline com mais etapas do capítulo, e não o primeiro**, e rola até o bloco, não
  só até o título da seção. O bloco pode estar bem abaixo do título (`argumentos`, `robustez`): rolando
  só até ele, as etapas abriam fora da janela e a foto saía sem elas. O título leva a leitura à seção na hora; quando as
  etapas chegam, `stagesJump` rola até o bloco, que na página tem o próprio exemplo como id.
  Um `-view` que abre algo no meio da página rola até essa coisa, e a foto confere que ela aparece.
- **A cola do fim do capítulo é um bloco `cola`, não `text`** (`CheatSheet`, no `LearnCore`). Dois ou
  mais espaços separam as partes, e a última é a explicação: com um espaço só, a explicação gruda no
  comando. Dois comandos da mesma linha também se separam com dois espaços, sem "e", vírgula ou
  barra, porque cada um é copiado sozinho. O teste cobra uma explicação em toda linha e o mesmo
  número de comandos nos dois idiomas.
- **O `Highlighter` roda a cada tecla, com o texto pela metade.** Um `\` no fim de uma palavra passava
  do fim do texto e derrubava o app. Todo avanço de dois caracteres usa `min(u.count, …)`;
  `halfTypedTextStaysInsideTheText` pinta cada começo de um script.
- **O nome que o aluno procura também tem de aparecer onde não vale.** `grep "$1"` num arquivo passa se nenhum valor
  parecido estiver em outro campo, em outra linha ou no meio de outra palavra. Ponha no teste um que começa igual, um
  que está no campo errado e um com ponto, que como regex casa com o vizinho.

## As ferramentas do macOS por trás das figuras

- **A libc do macOS erra um casamento básico.** Em `baabca`, `a[^a]*[a-z]a*` devia casar `aa` no
  primeiro `a`, e `grep` e `sed` pegam `abca`; o `awk` acerta. O teste do motor de expressões
  (`anyPatternMatchesLikeSed`) desempata com ele, e aceita poucos casos assim.
- **`N` na última linha do `sed` do macOS perde a linha**: ele termina sem imprimir, como manda o
  POSIX. O do GNU imprime. E o `=` do macOS não aceita faixa.
- **O `sort` em `en_US.UTF-8` põe o hífen antes da vírgula**, ao contrário do ASCII. `lapis,` e
  `lapis-` trocam de ordem numa chave que vai até o fim da linha.
- **`xargs -I {}` não preserva a linha.** O do macOS parte a linha em palavras e junta de novo com um
  espaço só; aspas e barra invertida continuam valendo. Uma linha só de espaços vira um argumento vazio.
- **O `xargs` do macOS passa no máximo 5.000 argumentos por vez.** São eles, e não o `ARG_MAX`, que
  decidem quantas chamadas saem numa lista de nomes curtos.
- **Um teste que compara o motor com a ferramenta roda os casos em levas de 100** (`answers`, em
  `ToolFigureTests.swift`): um script com centenas de comandos passa dos 5 segundos do corredor.
- **Uma legenda de figura não pode repetir uma dica de exercício.** O índice da busca recusa os textos
  que entregam a resposta, e a falha aparece em `SearchTests`, longe da figura.
- **Só é fotografada a figura que um capítulo cita.** Zero fotos com o id certo quer dizer que a cerca
  ainda não está no texto.
- **`[A-Z]` não quer dizer a mesma coisa no bash e no grep.** Nos globs, o bash 3.2 em `en_US.UTF-8` segue a ordem
  do idioma, `aAbB…zZ`: `[A-Z]` pega `b` e deixa `a` de fora, e `é` vem logo depois de `e`. O `grep`, o `sed` e o `=~`
  casam pelo código do caractere, mas aceitam ou recusam o intervalo pela ordem do idioma: `[a-C]` vale e não casa com
  nada, `[C-a]` é erro. A ordem está em `GlobPattern`, e o `rangesFollowTheOrderOfBash` a confere no `/bin/bash`.

## Dois idiomas

- **O curso existe duas vezes, com os mesmos ids** (`Resources/shell/en` e
  `Resources/shell/pt`). Um capítulo, bloco, marca, título, teste, dica ou opção a mais num só
  dos lados quebra o `Tests/ShellCoreTests/LanguageTests.swift`. Mudou um, mude o outro no
  mesmo commit.
- **Os dados de exemplo mudam de nome e de conteúdo** (`vendas.csv`/`sales.csv`,
  `poema.txt`/`poem.txt`, em `Resources/shell/<idioma>/data`). A paridade só conta quantos são;
  quem mexe num precisa refazer as contas que o texto cita no outro.
- **O arquivo do aluno tem nome inglês no curso em inglês** (`"file"` no `exercise.json`), e os
  exemplos rodam como `example.sh`: é o nome que aparece nas mensagens do bash.
- **As respostas erradas ficam em `Tests/ShellCoreTests/WrongAnswers/<idioma>/<id>/`, com os
  mesmos nomes de arquivo nos dois lados.**
- **Trocar de idioma troca o arquivo de progresso** (`progresso.json`, `progress-en.json`, em
  `~/Library/Application Support/LearnThings/shell/`).
- **Os exemplos do Rascunho ficam em `Resources/shell/<idioma>/playground`**, com os mesmos
  nomes de arquivo nos dois idiomas. A ordem do `index.json` é a do painel, e o primeiro é o
  código com que o Rascunho abre. Os títulos não podem se repetir (o painel os usa como
  identidade); `PlaygroundSampleFiles` (em `PlaygroundSamplesTests.swift`) confere.
- **O glossário de erros do bash** tem o texto em `glossary.json` e os padrões, na ordem, em
  `Sources/ShellCore/ErrorGlossary.swift`. Entrada nova: padrão no Swift e id nos dois JSON.
- **As etapas são só do último pipeline.** O que vem antes dele no bloco roda (variáveis, funções,
  `cd`), mas com a saída descartada por `exec`; sem isso, num bloco com dois pipelines, a saída do
  primeiro aparecia no alto de cada etapa do segundo. Um `{ }` em volta serviria, mas o `exec` na
  mesma linha mantém os números de linha dos erros.
- **Um `\r` no texto do bash vira `^M` antes de virar diagnóstico** (`showingCarriageReturns`, em
  `Sources/ShellCore/Diagnostic.swift`). Escrito como veio ele não aparece, e a mensagem cita um
  comando que parece certo. A busca é por escalar: no Swift, `\r\n` é um `Character` só, e
  procurar `"\r"` no texto não acha nada.
- **Um arquivo que falta no fim do teste tem duas histórias**: o script o apagou, ou nunca o criou
  (`Mismatch.missing(existed:)`); e um que sobra, também (`.leftover(existed:)`). Uma frase só para
  as duas acusava de "não criado" um arquivo que o próprio teste tinha posto na pasta.

## O bash que as figuras e os exemplos mostram

- **O app roda `bash -n` antes do script**, e ele lê o arquivo inteiro sem executar nada: um padrão
  do `extglob` (`!(*.txt)`) é erro de sintaxe mesmo com o `shopt -s extglob` na linha de cima. Esses
  exemplos ficam em blocos `console`.
- **`.*` casa com `.` e `..` no bash 3.2 e não casa no zsh.** Um exemplo com arquivos escondidos
  usa `.[!.]*`.
- **`[ -n $v ]` sem aspas, com `v` vazia, dá certo**: sobra um argumento só, `-n`, e um texto não vazio
  é verdade. É o erro que a figura `test-arguments` mostra.
- **`shift 2` com um argumento só falha e não consome nenhum.** Num `while [ $# -gt 0 ]`, isso é um
  laço sem fim, e o teste acaba no limite de tempo.
- **Um sinal durante um comando em primeiro plano espera o comando só se há `trap` para ele.** Com
  apenas `trap … EXIT`, o bash sai na hora com 143 e deixa o `sleep` órfão. Meça antes de escrever.
- **Um modelo de figura que passa `&state` a uma closure que também muda `state` derruba o app**
  ("Fatal access conflict detected"). A closure recebe `() -> Void` e muda a variável capturada.
- **`.disabled` apaga as cores da resposta num botão `.plain`.** Depois da aposta, use
  `.allowsHitTesting(false)`.
- **A opção `leavesNothing` do `exercise.json`** reprova o script que deixa na pasta um arquivo que o
  teste não espera. É ela que cobra a limpeza do temporário em `grava-sem-estragar`.
- **Um campo de figura não filtra calado o que ele não sabe desenhar.** O aluno digita `{a,b}` ou `[0-9]`,
  o caractere some, e a figura responde sobre outro texto. Deixe passar e mostre um aviso; o teste
  sorteia padrões e compara com o bash, o zsh e o `/usr/bin/grep`.
- **`grep` na sua linha de comando pode ser outro programa** (um alias para o ugrep, por exemplo). Para
  conferir o que o curso diz, chame `/usr/bin/grep`.
- **No bash 3.2, `${nome^^}` não para o script.** Dá `bad substitution`, larga o comando com o laço ou a
  função em volta e segue na linha de baixo; só o `set -e` para.
- **O Rascunho não é uma cerca.** A pasta e o `HOME` são temporários, mas `/Users/…` e `..` alcançam os
  arquivos de verdade. Não prometa o contrário num texto.
- **Uma figura larga demais corta a página toda, e não só ela.** O `FigureCard` encolhe a letra
  até o desenho caber; no tamanho normal ele tem de caber em 382 pt, em toda escolha (`NarrowCardTests`).
- **O teste só cobra o código de saída que o enunciado diz.** O `status` do `tests.json` aceita um número,
  `"nonzero"` (o enunciado pede só que o script avise a falha) e `"any"` (o enunciado não fala do código: não
  achar nada é 0 no `awk` e 1 no `grep`). Um teste sem saída nenhuma e sem `status` cobra o 0.
  Vale em todos os testes do exercício, também nos que acham: um `while … [ … ] && printf` termina com o código da
  última linha lida, e o acerto saía reprovado.
- **Um `TextField` com `Binding` calculado chama o `set` ao ganhar o foco, com o texto que já estava lá.** Quem
  marca "o seu" no `set` precisa comparar antes com o texto de agora.
- **Um texto de exemplo só cobra as letras que ele tem.** Nenhum domínio tinha hífen nem dígito, e a expressão que os
  esquecia passava. Para cada classe do enunciado, um endereço que precisa dela e um que não pode tê-la.
