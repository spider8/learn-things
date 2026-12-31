<h1 align="center">Aprenda Go</h1>

<p align="center"><em>Go com o compilador ao lado</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso de Go para macOS: capítulos curtos com exemplos que rodam na própria página,<br>
e exercícios corrigidos pelo <code>go test</code>, com o Go instalado no seu Mac.<br>
Do primeiro programa a goroutines, mutexes e genéricos, com os erros do compilador explicados.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Go-1.25%2B-00ADD8?logo=go&logoColor=white" alt="Go 1.25+">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![O exercício Saque sem saldo negativo, resolvido: mil goroutines sacam do mesmo saldo e os três testes passam](../../screenshots/pt-BR/go.png)

## O que tem dentro

- **21 capítulos**, de *Olá, Go* até *O que o runtime faz por você*, passando por variáveis, formatação, condicionais, funções, laços, structs, interfaces, erros, slices, mapas, ponteiros, pacotes, leitura e escrita, goroutines e canais, mutexes, padrões de concorrência, genéricos, iteradores e enums.
- **249 exemplos que rodam na página**: 198 que compilam e rodam, 31 que não compilam de propósito, 16 que terminam em pânico ou em deadlock, 2 de que o `go vet` reclama e 2 em que o detector de corridas acha uma corrida.
- **56 figuras** que você percorre passo a passo, arrasta ou preenche, ao menos uma em cada capítulo, e 5 desenhos parados da pilha e do heap.
- **115 exercícios** de quatro tipos: 62 **Implemente**, 19 **Faça compilar**, 31 **Preveja** e 3 **Refatore**. Os 84 em que você escreve código somam 317 testes.
- **108 erros explicados**: as mensagens mais comuns do compilador, do `go vet` e do runtime trazem uma explicação curta ao lado do texto original.
- **Rascunho**: um `main.go` só seu, com 5 programas de exemplo para começar.
- **Português do Brasil e inglês**, com os mesmos ids nos dois. O lado em inglês traduz também o código: nomes de funções, nomes dos testes, comentários e o que os programas imprimem.

Nada é baixado enquanto você estuda. O app chama o `go` do seu Mac com `GOTOOLCHAIN=local` e `GOPROXY=off`, então não há troca de versão do Go nem download de módulos.

## Capítulos

Cada capítulo é uma leitura com blocos de código. Um bloco de Go tem **Executar**: o `go` compila e roda, e a saída aparece embaixo, com o tempo de compilação e de execução. Um bloco feito para falhar tem **Compilar** e mostra o erro, que é o assunto do parágrafo, apontando a linha dentro do bloco. Os blocos não precisam de `package` nem de `import`: o app escreve o cabeçalho na mesma linha do código, para os números de linha dos erros baterem com os que você vê, e acrescenta os imports que o código usa. **Abrir no Rascunho** copia qualquer bloco para o Rascunho como um programa completo e formatado.

![O capítulo Ponteiros: um exemplo com & e *, e uma figura que o roda linha por linha, parada onde *p = 20 escreve em x pela seta](../../screenshots/pt-BR/courses/go/memory-diagram.png)

As figuras mostram o que o texto explica enquanto acontece: aperte `append` até o array mudar de lugar, atribua a uma interface e veja as duas metades dela, siga um pânico pela pilha, envie para um canal cheio e veja quem espera, ordene dois incrementos até um se perder, feche o círculo de um deadlock, cancele um contexto. Os capítulos de funções, slices e ponteiros têm também desenhos parados da memória: o quadro de cada função na pilha, ponteiros como setas e slices como janelas sobre o mesmo array.

## Exercícios

Cada exercício é um arquivo `.go` com enunciado, dicas que abrem uma de cada vez e o capítulo de onde ele vem. **Testar** (⌘↩) compila o seu arquivo junto com os testes (`go test -c`, que passa antes pelo `go vet`) e depois roda cada teste num processo próprio, com prazo de 3 segundos: um laço sem fim ou um `os.Exit` só derruba o teste em que aconteceu. ⌘[ e ⌘] levam à página anterior e à próxima, capítulos incluídos.

![Faça compilar: o exercício Quase uma Forma, com as linhas have e want do compilador e a explicação de um tipo que não satisfaz a interface](../../screenshots/pt-BR/courses/go/make-it-compile.png)

Num **Faça compilar**, o arquivo já começa quebrado. Os testes só rodam depois que ele compila, e o painel lista os erros em ordem, cada um com **Ir para a linha** e, quando a mensagem é conhecida, uma explicação do que ela quer dizer. Quando só o `go vet` reclamou, o painel avisa que o código compila e que os testes esperam o vet.

![Implemente: o exercício Ler uma porta com o código inicial, seis testes falhando e o esperado e o obtido do primeiro](../../screenshots/pt-BR/courses/go/failing-tests.png)

Num **Implemente**, você escreve as funções até todos os testes passarem. Um teste que falha mostra o que ele conferiu, o valor esperado e o obtido; um pânico mostra a linha do seu arquivo; o que o seu código imprimiu fica junto do teste. **Explicar**, ao lado de um erro ou de um teste que falhou, pede ao modelo do próprio Mac uma explicação em palavras simples. Dez exercícios, nos capítulos de goroutines, mutexes e padrões de concorrência, compilam com o detector de corridas (`-race`), que aponta a linha em que duas goroutines tocam no mesmo dado sem trava.

![Preveja: o exercício Dois append, um array, respondido errado, com a resposta certa, a explicação e o que o Go imprimiu](../../screenshots/pt-BR/courses/go/predict.png)

Num **Preveja**, o programa é só para ler, e você escolhe o que o Go vai fazer com ele: imprimir algo, recusar a compilação ou entrar em pânico. Depois de **Responder** (⌘↩), o app marca a sua escolha e a certa, explica o porquê e então compila e roda o programa de verdade, e a saída, o erro ou o pânico ficam ao lado da explicação.

Num **Refatore**, o código já passa nos testes e precisa continuar passando sem uma palavra: `else` em *Frete sem else*, `break` em *A condição no lugar certo*, `switch` e `any` em *Cada forma cuida da sua área*. O painel lista as palavras em **Sem usar**, e uma resposta que use alguma delas (fora de comentários e textos entre aspas) é recusada antes de compilar, com a linha.

**Mostrar a solução** abre a solução de referência numa folha, depois de uma confirmação enquanto o exercício não está resolvido; **Carregar no editor** troca o seu código por ela. Quando todos os testes passam, **Ver a solução** abre a mesma folha, para conferir com o que você escreveu.

| # | Capítulo | Exercícios |
| --- | --- | --- |
| 1 | Olá, Go | Olá, nome · Uma conta esquecida · Um import a mais · A chave que caiu de linha |
| 2 | Variáveis, tipos e constantes | Variáveis sem valor · Declarar duas vezes · Média de três notas · Estádio pequeno demais · Passou do limite |
| 3 | Formatação e texto | Etiqueta de preço · Verbos trocados · Quantos caracteres tem café? · Contar letras, e não bytes |
| 4 | Condicionais | Número como condição · De nota a conceito · Uma variável que acaba cedo · O depósito que sumiu · Cair no caso de baixo · Frete sem else |
| 5 | Funções | Quociente, resto e ok · Soma dos dígitos · Dois valores, uma variável · Três refeições · Depois do return · Uma função depois da outra · Um total que se lembra |
| 6 | Laços | Posições que pulam · A posição que ninguém usa · De trás para a frente · A condição no lugar certo · Adiado dentro do laço |
| 7 | Structs | Reuniões que se cruzam · Tem uma Pessoa, não é uma Pessoa · O placar copiado · Os mesmos campos, outra ordem · O envelope |
| 8 | Interfaces | Quase uma Forma · O retângulo que cresceu depois · Reais na tela · Qualquer coisa vira texto · Um preço que parecia decimal · Cada forma cuida da sua área |
| 9 | Erros | Divisão que pode falhar · O erro jogado fora · Um valor a menos no return · Ler uma porta · Qual campo faltou? · Erro embrulhado não é igual · Do pânico ao erro · A senha certa que dá erro |
| 10 | Arrays e slices | O maior da lista · Dois append, um array · Só os pares · O append que se perdeu · O pódio e o quarto lugar · Inverter no lugar · Tirar do meio |
| 11 | Mapas | Contar palavras · Chave que não compara · Zero ou ausente · O mapa que não foi criado · Os que aparecem de novo · Agrupar pela inicial · O mapa de dentro |
| 12 | Ponteiros | Trocar dois valores · O aniversário que não pegou · Quem tem o método · Um contador que conta · Usuário que pode faltar · O ponteiro ficou para trás |
| 13 | Pacotes e módulos | Minúscula não sai do pacote · Quem roda primeiro · A variável adiantada · Título vira endereço · Ano bissexto · Casos que pegam |
| 14 | Ler e escrever | O balde inteiro · Quantos bytes? · Linhas com alguma coisa · Quase um Writer · A ficha do livro |
| 15 | Goroutines e canais | Somar em duas metades · Ninguém do outro lado · Um a mais que a capacidade · O range que não termina · Dois canais num só · Com prazo · A soma que sai antes da hora |
| 16 | Mutexes | Um contador para muitas goroutines · Lista de presença · A trava que ninguém soltou · Saque sem saldo negativo · Transferências nos dois sentidos |
| 17 | Padrões de concorrência | No máximo três por vez · O relógio que ninguém desliga · Uma consulta que se pode abandonar · Quem para junto · O primeiro erro para todas |
| 18 | Genéricos | Filtrar qualquer lista · Comparar o que não se compara · Juntar por uma chave · Reais não é float64 · A sua própria restrição · Uma fila de qualquer coisa |
| 19 | Iteradores | De onde vem o yield · Quem imprime antes · Só os primeiros |
| 20 | Enums | Dias com nome · O que vale cada constante · Tamanho que vem de fora · Permissões em bits |
| 21 | O que o runtime faz por você | Um círculo sem ninguém de fora · Quantas coletas até o fim · Só o cabeçalho · Uma alocação só |

## Rascunho

![O Rascunho com o Olá, mundo executado e a lista de programas de exemplo no painel](../../screenshots/pt-BR/courses/go/playground.png)

O Rascunho é um `main.go` só, para testar uma ideia, rodar um exemplo de capítulo ou provocar o compilador de propósito. **Executar** (⌘↩) compila com `go build`, como faria o `go run`, e passa o `go vet` ao mesmo tempo: o que o vet aponta aparece como aviso, e o programa roda assim mesmo. Só a biblioteca padrão está disponível, a entrada padrão chega vazia e o programa é interrompido depois de 5 segundos. O painel tem 5 exemplos (*Olá, mundo*, *Goroutines e um canal*, *O append que divide a memória*, *Erro como valor* e *Pânico em tempo de execução*), e o código fica salvo entre uma abertura e outra.

## Onde o Go é procurado

O curso procura o `go` em `$GOROOT/bin`, `/usr/local/go/bin`, `/opt/homebrew/bin`, `/usr/local/bin` e `~/sdk/go1.*/bin`, porque um app aberto pelo Finder não herda o `PATH` do terminal. Sem ele, os capítulos continuam legíveis, e a Visão geral mostra como instalar, com **Copiar o comando** (`brew install go`, quando há Homebrew), **Instalador oficial** e **Procurar de novo**. Um Go mais velho que o 1.25 conta como ausente, porque todo módulo que o app compila declara `go 1.25`. O menu **Ajuda** tem links para o Tour pelo Go, o Effective Go, a especificação da linguagem e a documentação da biblioteca padrão.

## Como é conferido

A suíte de testes do Learn Things compila todos os arquivos Go do curso com o `go` que encontrar; sem o Go, esses testes são pulados. Nos dois idiomas, ela confere que:

- a solução de referência de cada exercício passa em todos os testes, e o código inicial não: um **Implemente** compila e falha, um **Faça compilar** não compila e o primeiro erro tem explicação, um **Refatore** usa a palavra proibida;
- uma dica que cita o compilador ou o `go vet` cita a mensagem que o código inicial recebe de fato;
- 199 respostas erradas plausíveis por idioma, em 84 exercícios, compilam e depois falham em pelo menos um teste ou são recusadas por uma palavra proibida, com os mesmos arquivos nos dois idiomas;
- a resposta certa de cada **Preveja** é o que o Go faz com o programa (a mesma saída, o mesmo erro ou o mesmo pânico), e a resposta certa não fica sempre na mesma posição;
- todo exemplo dos capítulos faz o que o bloco diz: roda, não compila com o erro citado, entra em pânico, recebe um aviso do `go vet` ou cai no detector de corridas;
- o que uma figura mostra é o que o `go` de verdade imprime para o mesmo programa;
- os erros de um exemplo apontam a linha que aparece no bloco, mesmo depois de o app tirar declarações de dentro do `main`;
- erros do compilador com linhas de continuação, avisos do `go vet`, pânicos, deadlocks, `os.Exit`, programas sem fim e testes sem fim são lidos certo da saída do `go`;
- o glossário de erros escolhe a entrada específica antes da genérica, tem as mesmas entradas nos dois idiomas, e cada explicação acrescentada é provocada no `go` instalado;
- o português e o inglês têm os mesmos capítulos, seções, exemplos, exercícios, testes, dicas e opções, sem texto esquecido do outro idioma, e nomes de arquivo em inglês que o Go não descarta como específicos de plataforma (`_test`, `_linux`, `_arm64`).

```bash
swift test --filter GoCoreTests
```

```bash
swift test --filter CodeCoursesTests
```

O segundo cobre as conferências que o Go divide com os cursos de Rust e de Shell. Não há scripts deste curso em `tools/`.

## Como é feito

Go, Rust e Shell dividem as telas e o modelo: capítulos, exercícios, o painel de testes e o Rascunho moram em [`CodeUI`](../../../Sources/CodeUI) e [`CodeCore`](../../../Sources/CodeCore). O que é só do Go:

- [`GoCore`](../../../Sources/GoCore): achar o `go` e a versão dele (`GoToolchain`), compilar e rodar exercícios, exemplos e o Rascunho (`GoRunner`), ler as mensagens do compilador e do vet (`Diagnostic`), o glossário de erros (`ErrorGlossary`), transformar os blocos dos capítulos em programas (`GoLanguage`) e as cores do código.
- [`GoUI`](../../../Sources/GoUI): os textos do curso, as instruções de instalação e os ajustes do Rascunho, em `GoCourse.swift`, e as figuras.
- [`Resources/go`](../../../Resources/go): `en/` e `pt/`, cada um com os capítulos em Markdown, uma pasta por exercício (enunciado, código inicial, solução e `main_test.go`), o `glossary.json` e os exemplos do Rascunho.
- [`Tests/GoCoreTests`](../../../Tests/GoCoreTests): os testes do curso e as respostas erradas, em `WrongAnswers/en` e `WrongAnswers/pt`.
