# Gotchas do curso de Rust

O que custou tempo no curso de Rust (parte quando ele ainda era um app separado) e a regra que
evita repetir; leia também o `gotchas.md` da raiz, porque telas, editor e progresso são do
`CodeUI` e do app.

## rustc

- **A sugestão do compilador nem sempre é a que o texto espera.** Para `printn!`, o rustc
  sugere `print!`, não `println!`; o exemplo virou `prinltn!`. Para `const X = 10;`, o `help`
  sugere `: i32`, e as funções do exercício usam `u32`: virou uma dica. Regra: antes de
  escrever "o compilador sugere…" num capítulo, num enunciado ou numa dica, rode o exemplo no
  rustc e leia a mensagem.
- **A saída em JSON do libtest só existe no nightly.** O `RustRunner` lê a saída em texto: cada
  teste roda num processo próprio (`--exact testes::nome --test-threads 1`), e ele procura
  `---- testes::nome stdout ----`, `panicked at arquivo:linha:coluna` e as linhas `left:` e
  `right:`. Os testes são escritos como `assert_eq!(obtido, esperado)` para `left` ser sempre
  o valor do aluno.
- **Os testes entram por `#[cfg(test)] mod testes;`, numa linha no fim do arquivo do aluno**, sem
  aspas: um `#[path = "…"]` fechava o texto que o aluno deixou aberto e criava erros. As linhas
  batem com as do editor, e `Diagnostic.within` traz para o fim do código dele o erro que cai na
  linha acrescentada.
- **O libtest guarda o que o `println!` escreve.** Um laço que imprime sem fim parece um que só não
  termina. Quem passa do prazo roda de novo com `--nocapture` por 1 s.
- **Notas que apontam para a biblioteca padrão trazem `/rustc/<hash do commit>/library/…`.**
  O `Diagnostic.parseRustc` (RustCore) tira o prefixo; sobra `library/alloc/src/macros.rs`.
- **Uma solução certa aparecia de vez em quando como "terminou de forma anormal (código 0)".**
  Os pipes eram lidos com `readabilityHandler` e, quando o processo acabava, o resto com
  `readDataToEndOfFile`. Um handler em curso já tinha tirado do pipe o último pedaço, o
  `test ... ok`, sem guardá-lo ainda. Só acontecia na VM, mais lenta: no Mac o teste de
  regressão passa até com o código antigo. Hoje o `ProcessRunner` (CodeCore) lê cada pipe até o
  EOF e só monta o resultado depois das duas leituras; mexeu nele, rode várias soluções na VM.
- **Os exemplos sem `fn main` são embrulhados num `fn main() {` na linha de cima**
  (`RustLanguage`). As linhas do erro ficam uma à frente das do bloco. Como o bloco não mostra
  números de linha, ficou assim; se um dia mostrar, ponha o `fn main() {` na mesma linha do
  primeiro comando, como o Go faz.

- **A explicação do `rustc --explain` usa links de referência** (`[shadowing]`, com o endereço no fim).
  `Diagnostic.resolvingLinks` os troca por links comuns; sem isso apareciam os colchetes.
- **O Clippy não roda o programa.** `RustRunner.clippy` devolve `process` nil mesmo quando dá certo; um
  processo fingido fazia o Rascunho dizer "rodou em 0 ms".
- **Um `f64` como chave de `HashMap` tem dois erros.** Com o tipo escrito (`HashMap<f64, i32>`), o `insert` e o
  `get` dão E0599 ("its trait bounds were not satisfied"). Com o tipo inferido ou `HashMap::from`, é E0277.
- **`abs(i32::MIN)` do C devolve o próprio `i32::MIN`** neste Mac, em depuração e em release, e o `man abs` o
  chama de indefinido. Para um `safe fn` de exemplo, `fabs` serve: responde a qualquer `f64`.
- **Um pânico dentro da biblioteca aponta para `/rustc/…/library/…`** (`iter().sum()` que estoura). A linha do
  aluno só sai de um backtrace, com `-C debuginfo=line-tables-only`: `callersOfLibraryPanics` recompila só aí.
- **O nome da versão errada de um exercício de escrever testes está no próprio teste**, na primeira linha do
  `#[should_panic]`: `// Versão errada: …`. O `FeedbackTests` cobra um em cada.
- **O `reserving:` de uma nota nunca é a nota.** A figura do HashMap devolvia o texto de medir quando o campo
  ficava vazio, e o aluno o lia. Um campo digitável precisa de resposta para vazio, espaço, emoji e texto longo.
- **Duas alças no mesmo lugar: só a de cima recebe o ponteiro.** Quem decide qual anda é o lado do arrasto
  (`TextCut.drag`); limitar cada uma pela outra trava a figura na ponta.
- **O `==` do Swift junta "ã" e "ã" escrito em dois sinais; o Rust compara bytes.** Texto digitado
  numa figura que conta bytes passa por `precomposedStringWithCanonicalMapping`.
- **Figura com exemplos de alturas diferentes usa `SameHeight`** (`FigureParts`), e não um `.id` solto: os
  botões de passo ficam no lugar ao trocar de exemplo.
- **O rustfmt diz o erro de sintaxe em texto solto.** O Formatar pede as mensagens ao rustc
  (`RustRunner.format` devolve `.unreadable`), que as dá com a linha.
- **A ordem dos campos na memória se mede, não se deduz.** Para `{ a: u8, b: u64, c: u8 }`, este rustc põe
  `b` em 0 e os `u8` na ordem escrita, `a` em 8 e `c` em 9. O `RustBasicsFigureTests` confere as seis ordens
  com `offset_of!`; se um rustc novo mudar, é ele que avisa.
- **Um `;` a menos não esconde os erros seguintes**: o rustc se recupera e segue. Um `)` a menos esconde, e é
  ele que serve para mostrar que a etapa seguinte não rodou (`compile-pipeline`).
- **`dyn PartialOrd` não existe** (E0393: a trait recebe o próprio tipo como parâmetro). Um exemplo que compara
  genérico com `dyn` precisa de outra trait.

## Testes do pacote

- **`let x = await …` não pode ser global num arquivo de testes.** O Swift recusa ("'async'
  call cannot occur in a global variable initializer"). A busca do rustc em
  `Tests/RustCoreTests/CourseTests.swift` é síncrona, com `Process`, sobre
  `RustToolchain.candidates()`.
- **As respostas erradas são arquivos `.rs` dentro de `Tests/RustCoreTests/WrongAnswers`.** Sem
  `exclude: ["WrongAnswers"]` no alvo de testes do `Package.swift`, o SwiftPM avisa de arquivos
  sem destino a cada build.
- **`swift test` compila também o app.** Uma mudança no `RustCore` que quebra a interface (um
  parâmetro novo de idioma, por exemplo) impede de rodar qualquer teste até o `RustUI`, o
  `CodeUI` e o `LearnThings` compilarem de novo.
- **Os testes do Rust levam uns 75 s** com os dois idiomas (eram metade): cada solução, código
  inicial, resposta errada e previsão é compilada pelo rustc uma vez por idioma. Para rodar só
  eles: `swift test --filter RustCoreTests`.

## Interface

- **Na janela mínima, o caminho da barra disputa espaço com os botões.** Com o nome do capítulo
  inteiro no caminho do exercício ("3. Tipos, funções e expressões › Tempo de forno"), o
  Testar ia para o menu de sobra (») em 1160 pt. O caminho do exercício mostra só
  "Capítulo 3" (`CourseModel`, no `CodeUI`). Regra: confira a barra na largura mínima, com a barra
  lateral e o painel abertos.
- **Título e nome da função lado a lado espremiam o título em quatro linhas** no detalhe do
  teste. O `TestPanel` usa `ViewThatFits(in: .horizontal)` com as duas formas, e `fixedSize()`
  nas peças da forma lado a lado: sem ele, o `lineLimit(1)` da função trunca e a primeira forma
  sempre "cabe".
- **`anchorPreference` num pai apaga a dos filhos para a mesma chave**, em vez de somar. A linha
  do desenho de memória marcava o próprio retângulo e sumia com o do ponto de dentro: nenhuma
  seta tinha começo, e nada avisava. Num pai, use `transformAnchorPreference`, como faz o
  `MemoryDiagramView`.
- **Numa previsão, o programa não pode ficar num `VSplitView`**: ele divide a altura ao meio, e
  nove linhas de código empurravam a explicação e a saída do rustc para baixo da dobra. O
  programa não muda, então ganha a altura das suas linhas (`PredictPanel`).
- **Um `fixedSize()` largo demais alarga a coluna inteira**, e o capítulo aparece cortado pela
  esquerda na janela mínima, do título para baixo. Foi um texto de 31 células no heap do
  capítulo 14. O desenho agora tem `ViewThatFits` com uma forma que rola de lado. Regra:
  fotografe todos os capítulos na largura mínima depois de acrescentar desenhos; o teste dos
  desenhos limita os blocos a 18 células.
- **`-test` grava o progresso num arquivo temporário** (`LearnResources.testProgressURL`), por
  isso cada foto feita com ele começa de zero exercícios resolvidos, e a barra lateral mostra
  "0 de …" mesmo com progresso salvo. Não é perda de progresso.
- **`lineLimit(3, reservesSpace: true)` não reserva nada para um texto vazio.** Ponha embaixo, escondido, o maior
  texto que o lugar vai receber (`WrappedOutput`, na figura do `?`).
- **O programa de uma figura também tem idioma.** As figuras em inglês mostravam `String::from("oi")`, porque só os
  nomes passavam pelo `lang.t`. Textos entre aspas entram junto; o teste das figuras roda nos dois idiomas.
- **Os arquivos de figuras deste curso dividem um módulo.** Um nome comum (`LinkArrow`, `CodeText`) pode já
  existir em outro arquivo: procure antes de criar. O que várias figuras usam está em `BasicsKit.swift`.

## Conteúdo

- **Um bloco `rust,ignore` não passa pelo compilador em lugar nenhum.** Os de Serde e de Tokio precisam da internet para
  baixar as crates e nunca foram compilados aqui. Quem mudar um deles compila antes num projeto do `cargo` à parte.
- **Conte bytes, não letras, antes de escrever um teste com acento.** `"céu".len()` é 4, e o
  teste de "empate" com `"mar"` saiu errado na primeira versão.
- **Um exercício cujo arquivo inicial não compila é Faça compilar**, mesmo que também peça
  para escrever corpos. O teste `starterFails` exige isso.
- **O leitor de capítulos só tem títulos `## `.** Um `###` aparecia como texto, com os
  cerquilhas. O teste `headingsAreSecondLevel` recusa outros níveis.
- **Um intervalo de exemplo também corta no meio de uma letra.** `&"olá mundo"[..3]` cai dentro
  do `á` e entra em pânico: o teste dos exemplos pegou isso no próprio capítulo de slices.
- **O erro de um `?` depende de o `parse` saber o tipo.** Com `let n: i32 = texto.parse()?;`
  numa função de outro tipo de erro, o rustc infere o tipo pelo `?` e dá um E0271 confuso
  ("type mismatch resolving `<i32 as FromStr>::Err`"). Com `texto.parse::<i32>()?`, o erro é o
  E0277 claro ("`?` couldn't convert the error"). O teste `starterFails` confere o código que o
  conceito e as dicas "O E0xxx diz…" citam.
- **Proibir só `for` num Refatore deixa passar um `while`** com os mesmos índices e
  acumuladores. Quando o assunto é "sem laço", proíba `for`, `while` e `loop`, e escreva uma
  resposta errada com a fuga óbvia.
- **Uma comparação de tamanho em bytes passa por testes sem acento.** A resposta errada com
  `len()` em `mais-longo` passou até entrar um teste de empate entre `"lua"` e `"céu"`.
- **O desenho de memória não mostra o nome dos blocos do heap**: só as setas da pilha. Um rótulo
  como "Box para b" fala de um nome invisível; escreva o conteúdo (`Item(2, Box ↓)`).
- **Diga o código do erro na abertura do bloco** (`rust,compile_fail,E0382`) sempre que o texto
  citar o código: o teste confere com o rustc, e um exemplo que passou a dar outro erro não
  passa despercebido.
- **Um efeito que o enunciado exige precisa de um teste que o observe.** Em `executar-futuro`,
  tirar o `wake_by_ref()` passava nos dois testes, porque o executor com `Waker::noop()` consulta
  de novo sem esperar o aviso. O teste agora chama `poll` com um waker que conta os avisos. Para
  cada exigência do enunciado, escreva a resposta errada que só deixa ela de fora.
- **Teste o maior valor que o tipo aceita, e não um valor perto dele.** O Fibonacci calculava
  um termo a mais e estourava no 93º, o maior que cabe em `u64`; o teste parava no 90º. O
  banco debitava a origem e estourava no crédito com o destino em `i64::MAX`. Toda conta que
  pode estourar entra na validação (`checked_add`) antes de mudar qualquer estado.
- **`f64` com `.round()` erra metades exatas.** `29.0 / 200.0 * 100.0` é `14.499999999999998`.
  Quando o enunciado fala de arredondar, diga o que acontece na metade e teste um empate.
- **O que um `exportar` escreve tem de voltar pelo `importar`, para toda entrada aceita.** Um
  título com `\n` partia a tarefa em duas linhas. O teste de ida e volta usa as entradas
  estranhas (quebras, `|`, acentos), não só as comuns.
- **Uma dica com código usa os nomes do arquivo inicial daquele idioma.** As dicas em inglês
  citavam `files` e `amount`, e o arquivo inicial ainda tinha `arquivos` e `valor`; copiar dava
  E0425. Faça a solução usar a expressão da dica, como ela está, para o `solutionPasses`
  compilá-la no lugar certo.
- **O `concept` entrega a resposta.** "Futuros são preguiçosos" resolvia a previsão. As telas do
  `CodeUI` só o mostram depois de resolver, responder ou ver a solução
  (`ExerciseProgress.showsConcept`); tela nova passa por essa regra. O título não tem essa proteção:
  nomeie nele o assunto, não a conclusão.
- **A ordem de um `HashMap` com duas chaves acerta metade das vezes.** Uma resposta errada sem
  ordenar passava por sorte. Um teste de ordem usa umas oito chaves e nenhuma na ordem certa.
- **"Sem `unwrap`" no enunciado só vale se algo cobrar.** O `forbidden` serve também em Faça
  compilar e Escreva, desde que o arquivo inicial não tenha a palavra fora de comentários.
- **Uma palavra proibida é conferida antes de compilar; uma obrigatória, depois dos testes.** Num
  Faça compilar, `forbidden` com uma palavra do arquivo inicial esconde o erro do rustc que o
  exercício ensina: tire a palavra do arquivo inicial (foi o `mut` de `sombreamento`).
- **`required` com uma palavra que o arquivo inicial já tem não cobra nada.** A constante de
  `forno` está lá, declarada, mesmo com 40 escrito nas funções. Dê à regra um `pattern` (expressão
  regular sobre o código sem comentários nem textos) que só case com o uso, e ponha em
  `RightAnswers` as respostas certas de outro jeito, para a regra não recusá-las.
- **O `word` de uma regra é o que o aluno lê; o `pattern` é o que se procura.** Com `let` no `word`, o cartão
  dizia que faltava `let` num código cheio deles. Dê ao `word` o nome da construção ("let com nome
  repetido"). Numa palavra proibida, use código que vale nos dois idiomas (`[i]`, `x =>`): a paridade
  compara o `word` das proibidas mesmo quando há `pattern`.
- **Uma construção proibida tem mais de uma forma.** `_ =>` proibido deixava passar `outra =>`, que pega o
  resto do mesmo jeito; `.len()` proibido deixava passar um índice contado com `.iter().count()`. E um
  `unsafe {}` vazio cumpria a exigência de `unsafe`: o `pattern` pede a leitura dentro dele.
- **A posição da resposta certa nas previsões varia** (`answerPositionsVary`). Para reordenar, mude a
  ordem nos dois idiomas e mantenha os `id`, que é o que o progresso guarda.
- **Uma alternativa de previsão não se explica sozinha.** "Não compila: E0308, a condição precisa ser `bool`"
  era a única com motivo, e era a certa. Ou várias alternativas trazem motivo, ou nenhuma.
- **"Use X" no enunciado precisa de `required`.** `limpar-fila` pedia `retain` e aceitava um laço com
  `remove(i)`; `tuplas` pedia `dividir` e aceitava repetir a conta.
- **"Sem alocar" se mede, não se proíbe por nome.** Com `to_string`, `to_owned` e `String` na
  lista, `format!` passava em `sem-alocacao`, e `vec![]` em `sem-coletar`. O arquivo de testes
  declara um `#[global_allocator]` que conta as alocações da thread, e um teste espera zero.
- **Quando o enunciado não diz se algo entra na conta, os testes aceitam os dois.** O histórico do
  `proj-banco` recusava quem registrava a abertura da conta. O teste agora mede quanto o histórico
  cresceu depois de abrir as contas, e o enunciado diz que esse registro é opcional.
- **O `reason` de uma regra é uma frase inteira, com maiúscula e ponto.** Ele aparece solto no
  cartão da recusa. O `ruleReasonsAreSentences` confere, no Rust e no Go.
- **A solução passa sem nenhum aviso.** O arquivo de testes de uma macro tinha um `use super::*`
  sobrando, e todo aluno ganhava "1 aviso" de um arquivo que não escreveu. O `solutionPasses`
  recusa avisos.
- **Desenho de memória ao lado de código tem de ser daquele código.** Um desenho mostrava
  `dados` no heap e o exemplo usava um array, que fica na pilha.
- **Negrito e itálico na mesma linha confundem o `portugueseHasNoEnglish`.** Ele tira o `*itálico*` por pares de
  asteriscos, e os do `**negrito**` desencontram os pares: a mensagem do rustc citada depois conta como inglês
  esquecido. Separe os dois em parágrafos.
- **Um `while n >= 0` com `n: u32` compila**, com o aviso `unused_comparisons`, e por isso não serve de arquivo
  inicial de um Faça compilar. `contagem-ate-zero` parte de `while i`, que é E0308, e o `n >= 0` ficou nas dicas.
- **Um teste de "o maior" precisa de um caso em que o maior é o ponto de partida.** Começar o máximo em `0` ou no
  mínimo da faixa, com `>`, passa enquanto alguém fica acima dele. Teste a pontuação igual ao mínimo.
- **`to_ascii_lowercase` passa por qualquer teste cujas maiúsculas são todas sem acento.** `"ação"` já vem em minúsculas:
  quem pega o atalho é `"Água"`. Vale para o Go, com `c + 32`.
- **Regravar um arquivo só se vê gravando duas vezes, a segunda com menos coisas.** Com um `salvar` só, acrescentar no
  fim ou escrever por cima sem cortar o resto dá o mesmo arquivo.

## Dois idiomas

- **O curso existe duas vezes, com os mesmos ids** (`Resources/rust/en` e `Resources/rust/pt`).
  Um capítulo, exemplo, teste, dica ou resposta de previsão a mais num só dos lados quebra o
  `Tests/RustCoreTests/LanguageTests.swift`. Mudou um, mude o outro no mesmo commit; as marcas
  dos blocos (`rust,compile_fail,E0382`, `memoria`, `pastas`) são as mesmas nos dois.
- **O arquivo do aluno pode ter outro nome em inglês.** `exercise.json` aceita `"file"`
  (`oven_time` para o id `forno`), e o módulo de testes é `tests` em inglês e `testes` em
  português (`RustLanguage.testModule`). Os nomes dos testes mudam com o idioma; o corretor lê o
  nome de cada um do próprio arquivo, então nada no Swift pode citar um nome de teste fixo.
- **Uma previsão que imprime prosa tem saída esperada diferente em cada idioma**, e o teste
  `answerMatchesTheCompiler` roda o rustc nas duas versões. Traduzir o texto do `println!` sem
  traduzir o `expect` reprova o teste, que é o que se quer.
- **As respostas erradas ficam em `Tests/RustCoreTests/WrongAnswers/<idioma>/<id>/`, com os
  mesmos nomes de arquivo nos dois lados**; o teste confere o espelho.
- **O detector de sobras de idioma tem falsos positivos conhecidos**: `from` em português (é o
  nome da trait `From`) e palavras inglesas entre crases duplas ou em itálico de citação de
  mensagem do rustc. Ele ignora código e citações; se acusar uma palavra legítima, ajuste a lista
  de exceções (`Leftovers`, no `LanguageTests`) em vez de reescrever a frase.
- **O rustc muda a redação das mensagens entre versões.** A 1.100 escreve *end byte index 2 is
  not a char boundary* e *borrow of moved value*; citações antigas no texto ficaram erradas. O
  texto cita a mensagem em inglês nos dois idiomas, porque é o que o aluno vê.
- **Os projetos do Rascunho ficam em `Resources/rust/<idioma>/playground/<id>/`**, com os
  arquivos de verdade e os mesmos ids nos dois idiomas; o `index.json` dá a ordem, e o primeiro
  é o código com que o Rascunho abre. Só entram `.rs`, `Cargo.toml` e `stdin.txt`: qualquer
  outro arquivo faz a lista inteira não carregar (`PlaygroundLibraryTests` pega). Todo
  `Cargo.toml` é igual ao `PlaygroundWorkspace.defaultCargoToml`; se a edição do Rust mudar,
  mude os 14 arquivos também.
- **As explicações dos erros do rustc** ficam em `glossary.json`, com o código (`E0382`) como id.
- **Trocar de idioma troca o arquivo de progresso** (`progresso.json` em português, o nome de
  sempre; `progress-en.json` em inglês, os dois em
  `~/Library/Application Support/LearnThings/rust/`). `ProgressStore.switchFile` (CodeUI) passa
  por `ProgressFile.move`, que grava na hora o que estava pendente no arquivo antigo antes de
  ler o novo: sem isso, o salvamento adiado escrevia o progresso de um idioma no arquivo do
  outro.
- **`-lang en|pt` vale só para aquela execução** (vem do domínio de argumentos do
  `UserDefaults`, em `AppLanguage.resolve`); a escolha do menu fica em `appLanguage`. Com
  `-test`, nada é gravado.
- **Os menus do sistema (Editar, Janela) só trocam de idioma na abertura seguinte**: o AppKit lê
  `AppleLanguages` uma vez, e `AppLanguage.save` grava o idioma lá. Os menus que o app declara
  trocam na hora; `-lang` vale para os do sistema naquela execução.
- **Na janela mínima, os títulos em inglês são mais longos**: o conceito ao lado do título do
  exercício virava "c…". Agora ele some quando não cabe inteiro (`ViewThatFits`, no
  `ExerciseView`). Confira a janela mínima em inglês depois de mexer em cabeçalhos.

## Figuras e fatos conferidos

- **`drop(guarda)` antes do `.await` não deixa o futuro `Send`.** O compilador olha o bloco em que
  a guarda foi declarada, não a última vez que ela foi usada: só um bloco próprio, fechado antes do
  `.await`, resolve. O conselho de usar `drop` aparece em muito material e não compila.
- **Contagem de `Rc`, tamanho de futuro, bandeira do `RefCell`: a figura afirma, o rustc confere.**
  O dado mora num tipo `nonisolated` da figura, e o teste (`RustProbe`, em `RustCoreTests`) monta o
  programa com os mesmos valores, roda e compara a saída. Mudou o exemplo da figura, rode o
  `*FigureTests` do capítulo.
- **O tamanho de um futuro e de uma closure é escolha do compilador**, sem promessa entre versões.
  Se o teste da figura quebrar depois de um `rustup update`, corrija o número da figura.
- **A lista de `Box` longa só estoura a pilha sem `-O`.** Com otimização o `drop` vira laço. O texto
  diz "compilado sem otimização"; não tire.
- **`fix` quer dizer "não compila"**: o teste do curso recusa um `fix` cujo começo compila. Um
  exercício que compila e está errado é `write`.

## VM do VMPal

- **Um aviso de outro app travado na VM faz o `screencapture -l` falhar** com "could not create
  image from window", mesmo com o id certo da janela. Feche os avisos (um "Parsers quit
  unexpectedly" de outra sessão, aqui) antes de fotografar.
- **A tela da VM dorme e o `screencapture -l` falha** com o mesmo "could not create image",
  depois de alguns minutos parada. Um `caffeinate` resolve, mas não com `&` dentro de um
  `vmpal_exec`: ele morre quando o comando termina. Rode o próprio `/usr/bin/caffeinate -d -t
  7200` como um job do `vmpal_exec`, com `waitSeconds` 0 e `timeoutSeconds` maior que o `-t`, e
  confira com `pgrep -l caffeinate`. Se a tela já dormiu, mova o mouse com o `vmpal_act`.
- **O `vmpal_send_files` abre uma janela do Finder** na Mesa da VM, por cima do app. Feche com
  `osascript -e 'tell application "Finder" to close every window'` antes de fotografar.
- **A VM tem as Command Line Tools**, que o rustc usa para ligar o executável. Instalar o Rust
  nela é só o `rustup` com `-y`. Antes de instalar, dá para fotografar o estado "rustc não
  encontrado" de verdade, sem `-toolchain missing`.
- **Desenho de memória usa os nomes do exemplo ao lado.** Dois deles mostravam variáveis que nenhum
  código do capítulo tinha. O teste confere a forma do bloco `memoria`, não os nomes: releia o
  exemplo ao mexer no desenho.
- **Erro de sintaxe quase nunca tem código.** O glossário escolhe a explicação pela mensagem
  (`ErrorGlossary.patterns`), e `RustSyntaxGlossaryTests` provoca cada uma no rustc instalado: ao atualizar o
  Rust, uma mensagem que mudou de palavras falha ali.
- **O enunciado diz tudo o que o teste cobra.** Uma mensagem de erro comparada com `assert_eq!` recusa quem a
  embrulhou com contexto; `contains` cobra o que o enunciado pede.
- **Um limite se testa nos vizinhos dele, e não só longe.** O bônus até 10 tinha testes com 0, 3 e 255, e 9 virava 11 sem
  ninguém ver.
