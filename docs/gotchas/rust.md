# Gotchas

Coisas que custaram tempo neste projeto e a regra que evita repetir.

## rustc

- **A sugestão do compilador nem sempre é a que o texto espera.** Para `printn!`, o rustc
  sugere `print!`, não `println!`; o exemplo virou `prinltn!`. Para `const X = 10;`, o `help`
  sugere `: i32`, e as funções do exercício usam `u32`: virou uma dica. Regra: antes de
  escrever "o compilador sugere…" num capítulo, num enunciado ou numa dica, rode o exemplo no
  rustc e leia a mensagem.
- **A saída em JSON do libtest só existe no nightly.** O corretor lê a saída em texto: cada
  teste roda num processo próprio (`--exact testes::nome --test-threads 1`), e o app procura
  `---- testes::nome stdout ----`, `panicked at arquivo:linha:coluna` e as linhas `left:` e
  `right:`. Os testes são escritos como `assert_eq!(obtido, esperado)` para `left` ser sempre
  o valor do aluno.
- **Os testes entram por `#[path]`, no fim do arquivo do aluno.** A linha
  `#[cfg(test)] #[path = "testes.rs"] mod testes;` vai depois do código dele, então as linhas
  dos erros e dos pânicos batem com as do editor.
- **Notas que apontam para a biblioteca padrão trazem `/rustc/<hash do commit>/library/…`.**
  O `Diagnostic.parse` tira o prefixo; sobra `library/alloc/src/macros.rs`.
- **Uma solução certa aparecia de vez em quando como "terminou de forma anormal (código 0)".**
  Os pipes eram lidos com `readabilityHandler` e, quando o processo acabava, o resto com
  `readDataToEndOfFile`. Um handler em curso já tinha tirado do pipe o último pedaço, o
  `test ... ok`, sem guardá-lo ainda. Só acontecia na VM, mais lenta: no Mac o teste de
  regressão passa até com o código antigo. Regra: leia cada pipe até o EOF e só monte o
  resultado depois das duas leituras; para confirmar, rode várias soluções na VM.
- **Os exemplos sem `fn main` são embrulhados num `fn main() {` na linha de cima.** As linhas
  do erro ficam uma à frente das do bloco. Como o bloco não mostra números de linha, ficou
  assim; se um dia mostrar, ponha o `fn main() {` na mesma linha do primeiro comando.

## Testes do pacote

- **`let x = await …` não pode ser global num arquivo de testes.** O Swift recusa ("'async'
  call cannot occur in a global variable initializer"). A busca do rustc dos testes é síncrona,
  com `Process`, sobre `Toolchain.candidates()`.
- **As respostas erradas são arquivos `.rs` dentro de `Tests/`.** Sem
  `exclude: ["WrongAnswers"]` no alvo de testes, o SwiftPM avisa de arquivos sem destino a
  cada build.
- **`swift test` compila também o alvo do app.** Uma mudança no `RustCore` que quebra a
  interface (um parâmetro novo de idioma, por exemplo) impede de rodar qualquer teste até o
  app compilar de novo.
- **`swift test` leva uns 75 s** com os dois idiomas (eram metade): cada solução, código
  inicial, resposta errada e previsão é compilada pelo rustc uma vez por idioma.

## Interface

- **Na janela mínima, o caminho da barra disputa espaço com os botões.** Com o nome do capítulo
  inteiro no caminho do exercício ("3. Tipos, funções e expressões › Tempo de forno"), o
  Testar ia para o menu de sobra (») em 1160 pt. O caminho do exercício mostra só
  "Capítulo 3". Regra: confira a barra na largura mínima, com a barra lateral e o painel
  abertos.
- **Título e nome da função lado a lado espremiam o título em quatro linhas** no detalhe do
  teste. `ViewThatFits(in: .horizontal)` com as duas formas, e `fixedSize()` nas peças da forma
  lado a lado: sem ele, o `lineLimit(1)` da função trunca e a primeira forma sempre "cabe".

- **`anchorPreference` num pai apaga a dos filhos para a mesma chave**, em vez de somar. A linha
  do desenho de memória marcava o próprio retângulo e sumia com o do ponto de dentro: nenhuma
  seta tinha começo, e nada avisava. Num pai, use `transformAnchorPreference`.
- **Numa previsão, o programa não pode ficar num `VSplitView`**: ele divide a altura ao meio, e
  nove linhas de código empurravam a explicação e a saída do rustc para baixo da dobra. O
  programa não muda, então ganha a altura das suas linhas.
- **Um `fixedSize()` largo demais alarga a coluna inteira**, e o capítulo aparece cortado pela
  esquerda na janela mínima, do título para baixo. Foi um texto de 31 células no heap do
  capítulo 14. O desenho agora tem `ViewThatFits` com uma forma que rola de lado. Regra:
  fotografe todos os capítulos na largura mínima depois de acrescentar desenhos; o teste dos
  desenhos limita os blocos a 18 células.
- **`-test` grava o progresso num arquivo temporário**, por isso cada foto feita com ele começa
  de zero exercícios resolvidos. Não é perda de progresso.

## Conteúdo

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

## Dois idiomas

- **O curso existe duas vezes, com os mesmos ids** (`Resources/en` e `Resources/pt`). Um
  capítulo, exemplo, teste, dica ou resposta de previsão a mais num só dos lados quebra o
  `LanguageTests`. Mudou um, mude o outro no mesmo commit; as marcas dos blocos
  (`rust,compile_fail,E0382`, `memoria`) são as mesmas nos dois.
- **O arquivo do aluno pode ter outro nome em inglês.** `exercise.json` aceita `"file"`
  (`oven_time.rs` para o id `forno`), e o módulo de testes é `tests` em inglês e `testes` em
  português (`Exercise.testModule`). Os nomes dos testes mudam com o idioma; o corretor lê o nome
  de cada um do próprio arquivo, então nada no Swift pode citar um nome de teste fixo.
- **Uma previsão que imprime prosa tem saída esperada diferente em cada idioma**, e o teste
  `answerMatchesTheCompiler` roda o rustc nas duas versões. Traduzir o texto do `println!` sem
  traduzir o `expect` reprova o teste, que é o que se quer.
- **As respostas erradas ficam em `WrongAnswers/<idioma>/<id>/`, com os mesmos nomes de arquivo
  nos dois lados**; o teste confere o espelho.
- **O detector de sobras de idioma tem falsos positivos conhecidos**: `from` em português (é o
  nome da trait `From`) e palavras inglesas entre crases duplas ou em itálico de citação de
  mensagem do rustc. Ele ignora código e citações; se acusar uma palavra legítima, ajuste a lista
  de exceções em vez de reescrever a frase.
- **O rustc muda a redação das mensagens entre versões.** A 1.100 escreve *end byte index 2 is
  not a char boundary* e *borrow of moved value*; citações antigas no texto ficaram erradas. O
  texto cita a mensagem em inglês nos dois idiomas, porque é o que o aluno vê.
- **Trocar de idioma troca o arquivo de progresso** (`progresso.json` em português, o nome de
  sempre; `progress-en.json` em inglês). `ProgressStore.switchFile` grava na hora o que estava
  pendente no arquivo antigo antes de ler o novo: sem isso, o salvamento adiado de meio segundo
  escrevia o progresso de um idioma no arquivo do outro.
- **`-lang en|pt` vale só para aquela execução** (vem do domínio de argumentos do
  `UserDefaults`); a escolha do menu fica em `appLanguage`. Com `-test`, nada é gravado.
- **Os menus do sistema (Edit, Window, Help da Apple) seguem o idioma do macOS**, não o do app:
  só os menus que o app declara trocam na hora.
- **Na janela mínima, os títulos em inglês são mais longos**: o conceito ao lado do título do
  exercício virava "c…". Agora ele some quando não cabe inteiro (`ViewThatFits`). Confira a
  janela mínima em inglês depois de mexer em cabeçalhos.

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
  nela é só o `rustup` com `-y`. Antes de instalar, dá para fotografar o estado "Rust não
  encontrado" de verdade, sem `-toolchain missing`.
- **A VM é compartilhada entre sessões.** Use uma pasta própria (`~/polimento/learn-rust/`) e o
  `~/polimento/winid` que já está lá. O progresso em português da VM tem um exercício resolvido
  de sessões antigas; as fotos em português mostram "1 de 67".
- **`-test` abre com progresso vazio**, então uma foto de exercício com `-test starter` mostra
  "0 de 67" na barra lateral mesmo quando o progresso salvo tem exercícios resolvidos.
