# Gotchas do curso de Go

O que custou tempo no curso de Go (parte quando ele ainda era um app separado) e a regra que
evita repetir; leia também o `gotchas.md` da raiz, porque telas, editor e progresso são do
`CodeUI` e do app.

## O go e as mensagens

- **O Go não tem código de erro.** O glossário casa por trecho da mensagem: os padrões e a ordem
  ficam em Swift (`patterns`, em `Sources/GoCore/ErrorGlossary.swift`), o texto em
  `Resources/go/<idioma>/glossary.json`, com os mesmos ids. Entrada nova precisa do padrão no
  Swift e do id nos dois JSON (`GlossaryFilesTests` confere). A primeira entrada que casa
  vence: uma genérica (`cannot use`) precisa vir depois das específicas (`does not implement`,
  `overflows`), senão engole as outras. O teste `glossaryPrefersSpecificMessages` confere as
  três que já brigaram.
- **Um trecho curto demais no glossário explica o erro errado.** `does not satisfy` pegava também
  o tipo fora de uma restrição (`string missing in int | float64`), e `format %`, o `String()` que
  chama a si mesmo (`causes recursive`). Rode o erro no `go`, leia a mensagem inteira e ponha o
  caso particular antes do geral, com a mensagem real no `glossaryPrefersSpecificMessages`.
- **Os exemplos do Rascunho ficam em `Resources/go/<idioma>/playground`**, com os mesmos nomes
  de arquivo nos dois idiomas. A ordem do `index.json` é a do painel, e o primeiro é o código
  com que o Rascunho abre. Os títulos não podem se repetir (o painel os usa como identidade);
  `PlaygroundSampleFiles` (em `PlaygroundSamplesTests.swift`) confere.
- **O mesmo erro sai com e sem cabeçalho.** Dentro do `go test -c` e do `go build`, as mensagens
  vêm depois de `# exercicio` (compilação) ou `# [exercicio]` (vet), com `./` antes do arquivo.
  O `go vet .` rodado sozinho não escreve cabeçalho nem `./`. O `Diagnostic.parseGo` recebe
  `vetIsWarning: true` quando a saída inteira é do vet; sem isso, os avisos do Rascunho viravam
  erros e sumiam do filtro.
- **Índice fora do array (compilação) e índice fora da slice (pânico) se parecem.** O compilador
  diz `invalid argument: index 5 out of bounds [0:3]`; o runtime, `index out of range [3] with
  length 3`. O padrão `out of range [` casava os dois: o da compilação ficou só com
  `out of bounds`.
- **`go test -c` passa o vet antes.** Um `Printf` com verbo trocado não deixa os testes rodarem,
  e o painel mostra isso como "não compila" com o texto explicando que foi o vet. Os exercícios
  de "Faça passar pelo go vet" dependem disso.
- **O vet escreve os tipos com o nome do módulo do app** (`exercicio.Placar contains sync.Mutex`), que o
  aluno nunca viu. O `parseGo` tira o prefixo.
- **Mensagens com continuação.** `have (number)` / `want (int, int)` vêm em linhas recuadas com
  tab depois da mensagem; o parser junta à mensagem de cima.
- **A coluna do Go conta bytes.** O `^` do trecho converte para caracteres (e tab = 4 espaços)
  antes de desenhar, senão uma linha com acento desalinha a marca: é o
  `Diagnostic.snippet(..., counting: .bytes)` do `CodeCore`.
- **`int(7.9)` não compila.** Converter uma constante com casas para inteiro é erro
  (`truncated`); o exemplo do capítulo usa uma variável.

- **`go build` de outro pacote sai com 0 e grava um arquivo.** Com `package util`, o `-o` recebe uma
  biblioteca sem permissão de execução, e abri-la dava um `SpawnError` na tela. O `GoRunner.notMain`
  olha a linha do `package` antes de rodar e usa a frase do `go run` (`is not a main package`). O
  rustc faz o mesmo com `#![crate_type = "lib"]`, e o `RustRunner` confere se o arquivo é executável.
- **Cada explicação nova é provocada no `go` real.** O `GlossaryProgramTests` guarda o trecho que causa
  cada mensagem: quando o Go muda uma frase, é ele que falha, e não o aluno que fica sem explicação.
- **`cannot use` é também começo de erro de sintaxe.** `if x = 2` dá `cannot use assignment x = 2 as
  value`, e `if x := 2`, `cannot use x := 2 as value`, com o código do aluno no meio: este só uma
  expressão regular separa (`definesInCondition`).

## Exemplos dos capítulos

- **Uma mensagem pode citar uma segunda posição** (`./main.go:14:3: inner declaration of var total
  int`), que também precisa virar a linha do bloco. O `localize` corrige as duas.
- **O cabeçalho vai na mesma linha do começo.** `package main; import (...); func main() { ` fica
  na linha 1, para os números de linha dos erros baterem com os do bloco. Mas aí o trecho do erro
  e o Rascunho mostravam esse cabeçalho: `CodeExample.localize` (em `GoLanguage.swift`) tira o
  cabeçalho do trecho e corrige a coluna da linha 1, e `editable` dá ao Rascunho o programa
  formatado.
- **Declarações no meio de comandos soltos.** Um método não pode ficar dentro do `main`. Funções,
  tipos e constantes declarados num bloco com comandos soltos vão para depois do `main` (só essas
  linhas mudam de número; as constantes vão junto porque as funções podem usá-las). Um bloco só
  com `var`/`const`/`func`/`type` fica todo no nível do pacote, com um `main` vazio; um `var`
  seguido de comandos fica dentro do `main`.
- **Imports automáticos ignoram comentários e textos.** `// strings.ToUpper` não importa
  `strings`; senão o exemplo não compila por import sobrando.

## Conteúdo

- **Um exemplo citado no meio do texto também precisa compilar.** `uint8(250) + 10` aparecia
  como exemplo de conta que "dá a volta", mas é conta de constantes e o compilador recusa. O que
  o texto afirma sobre um trecho de código é conferido rodando o trecho, mesmo quando ele não
  está num bloco.
- **O curso fala do Go de três versões.** Os módulos declaram `go 1.25`
  (`GoToolchain.languageVersion`), o app aceita o 1.25 e o instalado aqui é o 1.27. Novidade de
  linguagem (`new(valor)` do 1.26, métodos genéricos e campos promovidos no literal do 1.27) só
  entra como texto, dizendo a versão; novidade de biblioteca (`errors.AsType`, 1.26) também,
  porque o exemplo não rodaria num Go 1.25.
- **Um teste de exercício precisa de uma resposta errada que ele pega.** Seis testes aceitavam
  respostas plausíveis: leitura sem trava (as leituras vinham depois do `Wait`), `Sleep` do prazo
  inteiro, filtro no lugar, `v == nil` no lugar de `len(v) == 0`, mensagem de erro com o texto já
  normalizado, nome vazio agrupado. Cada uma virou arquivo em `Tests/GoCoreTests/WrongAnswers`.
- **Conferir o total não prova que houve goroutines.** `return somar(v)` passava em "Somar em
  duas metades". Quando o enunciado pede concorrência, a função que o aluno chama é uma variável
  do pacote (`var somar = func…`), e um teste a troca por uma que avisa que começou e espera ser
  liberada: as duas metades precisam começar antes do prazo de 1 s. Nesse teste, uma goroutine
  que sobrou de outro teste chamaria a versão trocada; no app não acontece, porque cada teste
  roda num processo próprio.
- **O enunciado só fala do que o app mostra.** "Leia o `bissexto_test.go` no painel de testes"
  mandava procurar um arquivo que nenhuma tela abre. O `instructionsDoNotCiteTheTestFile` recusa.
- **A resposta certa das previsões muda de posição.** Nenhuma era a primeira opção, e marcar a
  segunda acertava 11 de 20. `answerPositionsVary` exige toda posição usada e nenhuma em mais de
  um terço. O progresso guarda o `id` da opção, então reordenar não perde respostas; mude a
  ordem igual nos dois idiomas (a paridade confere).
- **Árvore de pastas é um bloco `pastas`, e struct na memória, `alinhamento`** (`FolderTree` e
  `StructLayout`, no `LearnCore`). Na árvore, dois espaços por nível e `/` no fim de toda pasta. Na
  struct, só o campo, o tipo e os bytes dele: o preenchimento e o total saem da conta, então não os
  escreva. Os nomes e tipos são os do exemplo ao lado, que ninguém confere.

- **"A ordem muda a cada execução" tem de ser contado.** No exemplo antigo de goroutines, a mesma
  saída veio em 398 de 400 execuções: a `main` acabava antes de a goroutine começar. Rode algumas
  centenas de vezes antes de afirmar que algo varia, ou que nunca varia.
- **Um bloco que usa `runtime` e mede memória precisa ser um programa inteiro**, com `package main` e
  uma variável de pacote que receba o resultado. Dentro de um bloco solto, o compilador deixa o valor
  na pilha, e a conta de alocações dá zero.
- **Um pânico no corpo de um `for range` sobre iterador não faz o `yield` devolver `false`**: ele
  atravessa o iterador, e só os `defer` rodam. O texto chegou a dizer o contrário.
- **Um exercício de consertar não serve para um defeito que compila** (o mapa de dentro `nil`, a
  resposta do `yield` ignorada): o `starter.go` de um `fix` tem de falhar na compilação. Nesses
  casos, faça um `write`.
- **Um exercício que pede uma slice nova precisa mexer no resultado e olhar a original.** Só chamar a
  função e conferir `v` deixava passar quem devolve a própria `v` quando não há o que tirar.
- **Toda figura com programa entra em `CheckedPrograms.all`** (`Sources/GoCore/Figures/CheckedProgram.swift`), com
  a saída que ela mostra: o `FigureProgramTests` roda cada um no `go` e compara. O que a figura calcula
  sozinha (bits de uma runa, tamanho de uma struct, onde entra o `;`) tem um teste que faz a mesma conta em Go.
- **Um exercício de consertar precisa não compilar.** `erro com tipo e valor nil` e `limite da fatia` são
  defeitos que compilam: viraram exercícios de escrever, com o código errado no ponto de partida.
- **Uma figura pode entregar um exercício do mesmo capítulo.** A da variável do laço usava `defer` e
  mostrava a saída de `defer-no-laco`. Antes de escolher o programa de uma figura, leia os exercícios do capítulo.
- **`encoding/json` casa o nome do campo sem olhar maiúsculas.** Um exercício sobre tags em que a chave é só o
  nome em minúsculas passa sem tag nenhuma; a chave precisa ser outra (`num_paginas` para `Paginas`).
- **As chaves de um teste precisam fechar até dentro dos textos.** O `everyTestCanShowItsCode` conta `{` e `}` da
  função inteira: um JSON cortado, ou a mensagem `invalid character '}'`, o reprova. Use um JSON errado de outro jeito.
- **Proibir o `switch` não proíbe perguntar o tipo.** `if r, ok := f.(Retangulo)` é o mesmo switch; a
  asserção de tipo é proibida pelo `pattern` `\.\s*\(`.

## Figuras

- **O que a figura afirma é um modelo em `Sources/GoCore/Sketches`, comparado com o `go`.** O
  `SketchTests` escreve um programa a partir do modelo (todas as sequências de enviar, receber e
  fechar; as 64 combinações de dois bits; os pacotes da figura do `init`), roda e compara linha a
  linha. Um programa mostrado numa figura entra em `FigureProgram.all`, e a saída dele é conferida.
- **O relógio das figuras de concorrência é o do `testing/synctest`.** Medir "70 ms com 3
  trabalhadores" com o relógio de verdade falha numa máquina ocupada; dentro da bolha, o tempo é
  exato e o teste não espera.
- **A cópia escondida que reserva a altura precisa do seu próprio `Namespace`.** Com o mesmo do
  desenho visível, o `matchedGeometryEffect` leva as peças para a cópia, e a figura fica vazia.

- **Com precisão, o `%d` desliga o `0`.** `%08.2d` de 12345 completa com espaços, porque num inteiro o
  `.2` é o mínimo de algarismos. O `VerbSketch` não põe casas num inteiro.
- **A legenda sai do modelo, e não do último botão.** "Só esse parou" aparecia para o registro, que
  segue rodando, e o RWMutex descrevia esperas que com 1 ms não existem. `ContextSketch.story` e
  `LockQueueSketch.story` dizem o que houve, e o teste confere cada história contra o desenho.

## Corretor

- **Pacote `main` sem `func main` compila no `go test`.** Os arquivos dos exercícios de escrever
  não precisam de `main`; os de prever precisam, porque rodam com `go build`.
- **Cada teste roda num processo próprio** (`./testes.bin -test.run ^TestX$`), com 3 s
  (`GoRunner.testTimeLimit`). Um laço infinito num teste não derruba os outros, e o `os.Exit` do
  aluno aparece como falha do teste em que aconteceu.
- **O primeiro `go test -c` de uma máquina leva uns 3 s** (compila a biblioteca padrão para o
  cache); os seguintes, menos de 0,2 s.
- **O `go vet` do `go test` é só um pedaço do vet.** Ele roda `printf`, `errorsas`, `tests` e
  poucos outros; `copylocks` (mutex copiado) fica de fora. Um exercício de consertar que dependa
  desse aviso passaria direto. Por isso o corretor roda também o `go vet` inteiro, em paralelo, e o
  que ele diz do arquivo do aluno aparece como aviso ao lado dos testes, sem reprovar
  (`aCopiedMutexIsAWarning`).
- **`-race` não precisa de clang no Mac.** Com `CGO_ENABLED=0` ele compila e acusa a corrida sem as
  Command Line Tools (conferido no Go 1.27.5). O app chegou a desligar o detector sem elas; hoje todo
  exercício com `race` usa o detector. Só ele pega a leitura sem trava de
  `Tests/GoCoreTests/WrongAnswers/<idioma>/contador-seguro/so-escrita.go`.
- **O relatório do `-race` começa pelo acesso mais recente, que muitas vezes é o certo.** O app
  marcava o `c.total++` travado, e o defeito era a leitura sem trava em `Valor`. O `DataRace` lê os
  dois acessos, vê no código do aluno qual está sem trava e marca esse; a mensagem cita os dois.
- **Trava solta entre conferir e gravar não é corrida de dados.** O `-race` não a acusa, e um
  teste com um saldo só passava em quase metade das vezes. O `saque` repete a disputa pelo
  último saque em dez mil contas; com o detector, que muda o ritmo das goroutines, a resposta errada
  falhou em 12 de 12 execuções, e sem ele passou em 5 de 40.
- **`go,corrida` roda o bloco com `-race` e espera uma corrida.** No Rascunho, quem liga o detector é a
  primeira linha, `// go run -race`, que o `editable` desse bloco já leva. O relatório só vira
  explicação do glossário quando a saída de erro tem `WARNING: DATA RACE`.
- **Um laço sem condição tem várias grafias:** `for {`, `for true {`, `for ; ; {` e `for i := 0; ; i++ {`.
  A regra é um `pattern` com todas, e a recursão, que foge do `for`, fica no `required`.
- **Um `Lock` esquecido e um canal sem ninguém dão a mesma mensagem.** O runtime diz `all goroutines are
  asleep` nos dois. O estado de cada goroutine (`[sync.Mutex.Lock]`, `[chan receive]`) separa os casos, e a
  frase sobre o `Lock` que o app acrescenta escolhe a explicação `panico-deadlock-mutex`.
- **Um erro no arquivo de testes não é do arquivo do aluno.** Quando a assinatura muda, quem não compila é o teste.
  `Diagnostic.ofExercise` marca esses diagnósticos como `.tests`, sem explicação do glossário (vale também no Rust).
- **Um binário com `-race` espera 1 s antes de sair quando falhou.** Num laço de repetições de um
  teste, conte esse segundo; ele não quer dizer que o teste está lento.
- **Palavra proibida pode ter mais de um símbolo:** `for {` pega o laço sem condição e
  `interface{}` pega o apelido antigo de `any`. A procura exige o texto exato na mesma linha.
- **Conta com `float64` num teste usa valores em que as contas equivalentes empatam.** Somar
  `a/3 + b/3 + c/3` é uma resposta certa que falhava em `MediaDeTres(1, 2, 2)`.
- **Um deadlock com mil goroutines passa do teto de saída.** O runtime escreve a pilha de todas
  (940 KB em `saque`), e o app dizia que o programa "imprimiu demais". `TestOutput.withoutFloodedStack`
  reconhece o `fatal error` no começo da saída de erro. A linha marcada vem da goroutine parada num
  `Lock` dentro de um método chamado por outro; se ela ficou depois do corte, vale a primeira.
- **Uma construção pedida no enunciado, que não muda o resultado, vai no `required`.** Canal, mutex,
  goroutine e a chamada de `Ligar` podiam ser trocados por outra coisa que dava a mesma resposta. O
  `race` pega o total compartilhado; o que é correto de outro jeito (`atomic`, `sync.Map`) só o
  texto do código mostra. "Sem criar outra slice" se mede com `testing.AllocsPerRun` e uma slice
  grande: uma pequena fica na pilha e conta zero.
- **"Não divide o array" se testa em cada posição.** O `remover` só conferia o último índice, e
  `nomes[1:]` no primeiro passava. O teste muda a devolvida inteira depois de tirar cada um.
- **Deadlock é `fatal error`, não `panic`.** O corretor guarda os dois como pânico
  (`RunOutcome.Panic.fatal` diz qual), então `should_panic` e `"panics": true` cobrem o
  deadlock.

## Interface

- **`VSplitView` desloca a primeira metade quando a segunda troca de tipo.** No Rascunho, a
  saída alternava entre estado vazio, progresso e resultado direto como filho do split; depois
  de carregar um exemplo e rodar, o editor descia e deixava uma faixa vazia em cima. Cada metade
  tem um contêiner fixo em volta; hoje isso está no `SingleFilePlayground` do `CodeUI`, que o
  Rascunho do Go e o do Shell usam, e no `ExerciseView`.
- **Texto com crases em `Text(String)` aparece com as crases.** Estados vazios e introduções que
  citam `go test` passam por `LocalizedStringKey`.

## Dois idiomas

- **O curso existe duas vezes, com os mesmos ids** (`Resources/go/en` e `Resources/go/pt`). Um
  capítulo, bloco de código, título, teste, dica ou opção de previsão a mais num só dos lados
  quebra o `Tests/GoCoreTests/LanguageTests.swift`. Mudou um, mude o outro no mesmo commit.
- **O inglês traduz também o código**: nomes de funções, tipos e testes, comentários e o que os
  programas imprimem. Por isso o trecho do `erro:` de um bloco e o `expect.error` de uma previsão
  podem mudar entre os idiomas (citam nomes), e a saída esperada de uma previsão que imprime
  texto também. A paridade compara só se o trecho existe, não o texto.
- **Os testes ingleses chamam `check(t, what, got, want)`**, e o app lê as linhas `got:` e
  `want:`; no português continuam `confira` e `obtido:`/`esperado:`. O `GoRunner` escreve a
  função do idioma do exercício (`helper_test.go` ou `apoio_test.go`). Nenhum exercício pode
  declarar `check`, `show`, `confira` ou `mostra`.
- **O arquivo do aluno tem nome inglês** (`"file"` no `exercise.json`: `division_error` para
  `dividir`). Nunca com sufixo `_test`, `_linux`, `_arm64` e afins: o Go lê esses sufixos como
  restrição de plataforma e o arquivo some da compilação, com um erro que não aponta para o nome.
- **As dicas que citam uma mensagem** seguem ``The compiler says `…` `` ou ``go vet says `…` ``
  no inglês, e o teste confere a citação contra o erro do código inicial, como no português.
- **As respostas erradas ficam em `Tests/GoCoreTests/WrongAnswers/<idioma>/<id>/`, com os mesmos
  nomes de arquivo nos dois lados**; o teste confere o espelho.
- **Trocar de idioma troca o arquivo de progresso** (`progresso.json` em português, o nome de
  sempre; `progress-en.json` em inglês, em `~/Library/Application Support/LearnThings/go/`).
  `ProgressStore.switchFile` (CodeUI) grava antes o que estava pendente no arquivo antigo.
- **`-lang en|pt` vale só para aquela execução**; a escolha do menu fica em `appLanguage`.
- **Exemplos que dependem de palavras portuguesas foram adaptados, não traduzidos ao pé da
  letra**: contagens de bytes e runas usam palavras inglesas com acento (`née`, `résumé`,
  `café au lait`), dinheiro é `Cents`/`Dollars` com ponto decimal, tamanhos são S/M/L/XL. Ao
  mexer num desses exemplos, refaça as contas que o texto cita no idioma em que mexeu.
- **`git add <caminhos>` não isola o commit**: o que já estava no índice (um `git mv`, por
  exemplo) entra junto. Antes de commitar um lote, confira `git diff --cached --stat`. No
  repositório antigo do curso, renomeações de READMEs e capturas entraram assim no commit dos
  capítulos 1 a 6.

## Testar na VM

- **Numa VM sem Homebrew nem senha de administrador à mão, o Go entra pelo tarball oficial** em
  `~/sdk/go1.27.5`. `GoToolchain.candidates()` procura em `~/sdk/go1.*`, do mais novo para o
  mais velho.
- **O teste não cobra o que o enunciado cala.** Quantas vezes uma função é chamada, percorrer o iterador de
  novo e o texto exato de um erro da biblioteca precisam estar no enunciado, ou sair do teste.

## Mensagens do compilador

- **`do {` é um literal composto para o compilador.** A primeira queixa de um `do { x++ } while …` é do `x++`, que está certo;
  `parseGo` a tira quando há um `while` depois. Ao escolher uma explicação, veja qual erro sai primeiro, e não só se ela aparece.

## Testes dos exercícios

- **Com duas contas, uma trava só já protege as duas.** Soltar um dos mutexes na hora só aparece com três contas e
  100.000 voltas: com 20.000, um teste em dez passava.
- **Travar na ordem errada nem sempre prende.** A ordem se confere sem sorte: o teste segura a conta 1, chama
  `Transferir(b, a, 1)` e vê com `TryLock` se a conta 2 ficou livre.
- **"Sem guardar" e "com um balde de 8 bytes" só se cobram vendo a leitura.** `io.ReadAll` devolvia a conta certa. O
  teste entrega um `Reader` que anota o maior `len(p)`, e outro mede o `TotalAlloc` com um megabyte.
- **Uma restrição que lista só os tipos dos testes compila.** `int | float64 | string` passava no lugar de `cmp.Ordered`.
  O teste usa um tipo que o enunciado promete e não nomeia, e um feito a partir de `string`.
- **O primeiro erro no tempo e o primeiro da lista são o mesmo quando só uma tarefa falha.** O teste põe na frente uma
  tarefa que falha com outro erro quando é avisada.
- **Uma operação em bits passa com `+` e `-` se cada teste mexe num bit só.** Ligue e desligue dois de uma vez, com um
  deles já ligado.
- **Uma falha de leitura se testa duas vezes: com bytes e sem nenhum.** Com o erro só junto dos últimos bytes, parar em
  `n == 0` e devolver `nil` passava. Um `io.MultiReader` com um leitor que só falha no fim separa os dois.
- **O texto de um erro que acaba no `%w` se corta com `strings.Cut`.** Quem pede `errors.As` precisa de um erro com texto
  depois do `%w` e de um `errors.New` com o mesmo texto.
