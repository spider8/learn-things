<h1 align="center">Aprenda Rust</h1>

<p align="center"><em>Rust com o compilador ao lado</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Capítulos curtos em que cada exemplo roda no rustc do seu Mac, e 141 exercícios corrigidos por testes:<br>
consertar um arquivo que não compila, escrever o que falta, apostar no que o compilador vai dizer ou reescrever um código que funciona sem uma palavra proibida.<br>
De ownership e empréstimos a traits, lifetimes, threads, async e unsafe, com um rascunho com Cargo ao lado.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Rust-edi%C3%A7%C3%A3o%202024-B7410E?logo=rust&logoColor=white" alt="Rust, edição 2024">
  <img src="https://img.shields.io/badge/Cargo-rustfmt%20%C2%B7%20Clippy-B7410E?logo=rust&logoColor=white" alt="Cargo, rustfmt e Clippy">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF?logo=swift&logoColor=white" alt="SwiftUI, Liquid Glass">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos de programação num app de macOS.

![O exercício Tentar sem pânico: o arquivo Rust no editor, dois dos três testes passando com o código inicial, e o enunciado e as dicas no painel](../../screenshots/pt-BR/rust.png)

## O que tem dentro

- **27 capítulos**, de *Olá, compilador* a *Unsafe Rust*: variáveis, tipos e expressões, ownership, empréstimos, slices, structs, enums e `match`, `Vec`, `String` e `HashMap`, erros com `Result`, módulos, genéricos e traits, as traits da biblioteca padrão na prática, lifetimes, closures e iteradores, `Box`, `Rc` e `Weak`, mutabilidade interior, threads, escrita de testes, uma revisão cumulativa, projetos práticos, arquivos e JSON, trait objects, `async`/`await` e Tokio, macros e `unsafe`.
- **229 blocos de Rust** nos capítulos. 167 têm **Executar**, 52 não compilam de propósito e têm **Compilar**, e 10 são só para ler.
- **50 figuras** que você percorre passo a passo, arrasta ou preenche, ao menos uma em cada capítulo, e 12 desenhos parados da pilha e do heap.
- **141 exercícios** de quatro tipos: 32 **Faça compilar**, 60 **Implemente**, 36 **Preveja** e 13 **Refatore**. Os 105 corrigidos por testes somam 452 testes.
- **Rascunho:** um projeto de um ou mais arquivos, rodado com o rustc ou com o Cargo, em Depuração ou Release, com entrada padrão, rustfmt e Clippy. Ele abre qualquer exemplo dos capítulos e vem com 24 experimentos, 7 deles projetos Cargo.
- **75 erros do compilador explicados** em português, ao lado da mensagem do próprio rustc: 46 pelo código, do E0004 ao E0765, com o texto do `rustc --explain` a um clique, e 29 que o rustc dá sem código, como um ponto e vírgula que falta ou uma aspa curva.

O curso procura o `rustc` em `$CARGO_HOME/bin`, `~/.cargo/bin`, `/opt/homebrew/bin` e `/usr/local/bin`, e compila na edição 2024. Sem ele, os capítulos continuam legíveis, e a Visão geral mostra o comando do rustup, **Copiar o comando**, **Instalador oficial** e **Procurar de novo**. Exercícios e exemplos rodam sem internet; um projeto Cargo no Rascunho só precisa de conexão para baixar as dependências, como o Serde.

## Capítulos

Cada capítulo é uma leitura numa coluna estreita, com os exercícios do capítulo listados no fim. **Executar** compila o bloco com o rustc e mostra embaixo o que ele imprimiu, com o tempo de compilação e o de execução. **Compilar** mostra o erro que o bloco foi escrito para dar, que é o assunto do parágrafo em volta. Os blocos que entram em pânico ou dão aviso de propósito dizem isso antes de rodar. Um bloco sem `fn main` roda como o corpo de uma, e os números de linha dos erros são os do próprio bloco. O botão à direita de cada bloco copia o exemplo para o Rascunho, para mexer à vontade.

As figuras mostram o que o texto explica enquanto acontece. Você percorre um programa e vê qual variável é dona de cada bloco do heap, aperta `push` e conta quando o `Vec` muda de lugar, arrasta as pontas de uma slice, puxa um iterador item por item, intercala duas threads até uma atualização se perder, ou olha o que uma `async fn` guarda enquanto espera.

Em nove capítulos, de *Ownership* a *Revisão cumulativa*, desenhos parados mostram a pilha e o heap a cada passo, o antes e o depois lado a lado: o quadro de cada função, os ponteiros como setas, `len` e `cap`, a variável que perdeu a posse riscada como *movido*, e o bloco já devolvido marcado como *liberado*, com borda vermelha tracejada.

![A seção Vec do capítulo Vec, String e HashMap: uma figura depois do quinto push, com len 5 e cap 8, o bloco antigo devolvido, os quatro itens copiados para o novo e as escritas que cada push custou](../../screenshots/pt-BR/courses/rust/memory.png)

## Exercícios

Cada exercício é um arquivo `.rs`, com o enunciado, as dicas e um link para o capítulo no painel. **Testar** (⌘↩) faz o rustc compilar o seu arquivo junto com o módulo de testes do exercício, acrescentado embaixo do seu código para que os números de linha de cada erro batam com os do editor. Depois, cada teste roda num processo próprio, com prazo de 3 segundos, e um laço sem fim derruba só o teste em que está. Quando o arquivo não compila, nenhum teste roda e o painel lista os erros do rustc em ordem, cada um com um link para a linha. Quando um teste falha, o painel mostra o valor esperado, o que o seu código devolveu, o pânico com a linha do seu arquivo e o que o seu `println!` imprimiu.

![O exercício Tempo de forno rodado com o código inicial: o teste da torta que passou do tempo entra em pânico porque a subtração em u32 estoura](../../screenshots/pt-BR/courses/rust/failing-test.png)

As dicas abrem uma de cada vez. **Ver a solução** pede confirmação na primeira vez e depois mostra a solução de referência, que dá para **Carregar no editor** ou conferir com o seu código. **Restaurar o código inicial** devolve o arquivo ao começo, e **Abrir no Rascunho** leva uma cópia do código para lá, onde dá para executar o `main` e ver o que ele imprime. Num Mac com Apple Intelligence, **Explicar**, ao lado de um erro do compilador ou de um teste que falhou, pede ao modelo do próprio Mac que explique o que deu errado, sem mostrar a solução a ele.

| # | Capítulo | Faça compilar | Implemente | Preveja | Refatore | Figuras e desenhos |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Olá, compilador | 1 | 1 | 1 | 0 | 2 |
| 2 | Variáveis e mutabilidade | 3 | 0 | 1 | 0 | 1 |
| 3 | Tipos, funções e expressões | 1 | 4 | 2 | 1 | 3 |
| 4 | Controle de fluxo | 1 | 3 | 2 | 1 | 2 |
| 5 | Ownership | 1 | 1 | 4 | 0 | 5 |
| 6 | Referências e empréstimos | 3 | 0 | 1 | 1 | 3 |
| 7 | Slices | 1 | 2 | 2 | 1 | 3 |
| 8 | Structs e métodos | 1 | 2 | 1 | 0 | 2 |
| 9 | Enums e match | 2 | 3 | 2 | 1 | 2 |
| 10 | Vec, String e HashMap | 0 | 3 | 2 | 2 | 2 |
| 11 | Erros com Result | 2 | 3 | 2 | 1 | 1 |
| 12 | Módulos e visibilidade | 1 | 1 | 1 | 0 | 1 |
| 13 | Genéricos e traits | 2 | 2 | 1 | 1 | 2 |
| 14 | Traits na prática | 2 | 1 | 1 | 0 | 2 |
| 15 | Lifetimes | 2 | 1 | 1 | 0 | 3 |
| 16 | Closures e iteradores | 1 | 3 | 1 | 2 | 2 |
| 17 | Box, Rc e Weak | 1 | 2 | 3 | 0 | 3 |
| 18 | Mutabilidade interior | 0 | 2 | 1 | 1 | 2 |
| 19 | Threads e comunicação | 2 | 4 | 1 | 0 | 5 |
| 20 | Escrevendo testes | 0 | 5 | 1 | 0 | 2 |
| 21 | Revisão cumulativa | 0 | 4 | 0 | 0 | 2 |
| 22 | Projetos práticos | 0 | 5 | 0 | 0 | 3 |
| 23 | Arquivos, JSON e ferramentas | 1 | 2 | 1 | 1 | 2 |
| 24 | Trait objects | 1 | 1 | 1 | 0 | 1 |
| 25 | Async/await e Tokio | 1 | 2 | 1 | 0 | 4 |
| 26 | Macros | 1 | 1 | 1 | 0 | 1 |
| 27 | Unsafe Rust | 1 | 2 | 1 | 0 | 1 |

Em *Escrevendo testes* os papéis se invertem: você escreve as asserções, e elas precisam passar na função certa e falhar em cada versão quebrada dela. *Projetos práticos* tem cinco exercícios maiores: uma calculadora com precedência de operadores, um banco com centavos inteiros e transferências atômicas, um analisador de texto, um gerenciador de tarefas que grava em texto e lê de volta, e um processador que divide o trabalho entre threads.

### Faça compilar

O arquivo começa quebrado, e a mensagem do compilador é o ponto de partida. Cada erro traz o texto do rustc como sairia no Terminal e um link para a linha. Quando ele é um dos 75 que o curso explica, uma explicação curta em português aparece logo abaixo, e, num erro com código, o link **rustc --explain** abre o texto longo do compilador, em inglês.

![O exercício Olhar e mexer ao mesmo tempo com o código inicial: o erro E0502, uma referência para dentro da lista ainda está viva quando o push a altera, com a explicação embaixo](../../screenshots/pt-BR/courses/rust/make-it-compile.png)

### Preveja

O programa é só para ler. Você escolhe uma das respostas (compila e imprime isto, não compila com aquele erro, entra em pânico) e usa **Responder** (⌘↩). O app marca a sua resposta e a certa, explica por quê e compila o programa de verdade: em **O que o rustc fez** aparece a saída, o pânico ou o erro, do jeito que o rustc deu. As previsões também voltam na revisão do dia do Learn Things, respondidas na própria página da revisão com as teclas de 1 a 4.

![A previsão Tuplas que copiam e que movem, respondida errado: a resposta certa é o E0382, e o erro do rustc fica ao lado da explicação](../../screenshots/pt-BR/courses/rust/predict.png)

### Refatore

O código já funciona e os testes já passam; o exercício proíbe uma palavra, como `clone`, `collect`, `for` ou `len`. O painel lista as palavras proibidas com o motivo de cada uma, e um arquivo que ainda usa alguma é recusado antes de compilar, com a linha de cada uso. Comentários e textos entre aspas não contam.

![O exercício Emprestar em vez de copiar com o código inicial, recusado: três linhas ainda chamam clone](../../screenshots/pt-BR/courses/rust/refactor.png)

## Rascunho

O Rascunho é um projeto Rust só seu, guardado entre uma abertura e outra. Um menu no cabeçalho escolhe o motor, rustc ou Cargo, e o perfil: Depuração, em que estouro de inteiro vira pânico, ou Release, com otimizações, para comparar tempos. A barra de abas cria módulos `.rs` (carregados com `mod nome;`) e, com o Cargo, edita o `Cargo.toml`; **Formatar** roda o rustfmt no arquivo aberto, **Clippy** roda o `cargo clippy` no projeto, e **Exportar Cargo…** salva tudo numa pasta Cargo independente. A aba **Entrada (stdin)** alimenta a entrada padrão. **Executar** (⌘↩) compila e roda; **Testar** (⇧⌘↩) roda o `rustc --test` ou o `cargo test`, e um arquivo cuja primeira linha é `// rustc --test` é compilado como uma suíte de testes. A execução para depois de 5 segundos.

![O Rascunho rodando o primeiro experimento, Olá, mundo, com a saída embaixo do editor e os experimentos por categoria no painel](../../screenshots/pt-BR/courses/rust/playground.png)

O painel abre qualquer um dos 28 exemplos dos capítulos ou dos 24 experimentos, que dá para filtrar por categoria:

| Categoria | Experimentos |
| --- | --- |
| Básicos e stdin | Olá, mundo · Ler linhas do stdin · Calculadora via stdin · Laço com valor · Mover e emprestar · Pânico em tempo de execução |
| Memória e alocação | Tamanhos, alinhamento e nicho · Ordem dos campos e padding · Crescimento e realocações do Vec · String, &str e Cow\<str\> · Box, Rc e Arc na memória |
| Comparar implementações | Vec::new vs capacidade inicial · Busca: Vec vs HashSet vs BTreeSet · Iterador preguiçoso vs collect · Montar texto: format! vs push_str · Clonar vs emprestar &str |
| Múltiplos arquivos e Cargo | Módulos em vários arquivos · Biblioteca e testes com Cargo · Relatório via stdin com Cargo |
| Projetos práticos | Calculadora de terminal · Sistema bancário · Analisador de texto · Gerenciador de tarefas · Processador paralelo |

## Como é conferido

Os testes do pacote passam cada pedaço do curso pelo rustc de verdade, em português e em inglês:

```bash
swift test --filter RustCoreTests
```

- a solução de cada exercício passa em todos os testes, e o código inicial não: um **Implemente** compila e falha, um **Faça compilar** não compila e o primeiro erro é o código que o exercício cita (e toda dica que diz "O E0xxx diz…" cita um erro que o rustc dá mesmo), um **Refatore** começa com uma palavra proibida;
- 277 respostas erradas mas plausíveis por idioma, de 105 exercícios, falham em pelo menos um teste ou são recusadas, com os mesmos nomes de arquivo nos dois idiomas;
- 36 respostas certas escritas de outro jeito que a solução, de 23 exercícios, são aceitas;
- a resposta certa de cada **Preveja** é o que o rustc faz com o programa: o mesmo código de erro, a mesma saída ou um pânico;
- cada exemplo dos capítulos faz o que a marca dele diz (roda limpo, falha com o código de erro que cita, entra em pânico ou dá aviso), e um erro na linha N de um bloco aparece na linha N;
- as figuras dizem o que o rustc faz: os testes montam os mesmos programas e comparam os tamanhos, as contagens, os erros e a saída;
- cada explicação de um erro sem código é provocada no rustc instalado, e uma mensagem que mude de palavras é notada;
- cada experimento do Rascunho roda limpo, e todo `Cargo.toml` deles é o manifesto padrão do curso;
- o runner interrompe um programa sem fim e um teste sem fim, alimenta a entrada padrão, lê as falhas de `assert_eq!` e os pânicos, e roda projetos com vários arquivos, Cargo, rustfmt e Clippy.

Os testes comuns aos cursos de Rust, Go e Shell (`swift test --filter CodeCoursesTests`) conferem que os dois idiomas têm os mesmos capítulos, seções, exemplos, exercícios, testes e dicas, sem frase sobrando do outro idioma, que todo desenho de memória é lido sem erro e que todo título de capítulo é de segundo nível. Sem o rustc, os testes que precisam dele são pulados. O curso não tem scripts próprios em `tools/`.

## Como é feito

As telas são as que os três cursos de programação dividem, no [CodeUI](../../../Sources/CodeUI), sobre o modelo e o executor de processos do [CodeCore](../../../Sources/CodeCore). O que é só do Rust fica no [RustCore](../../../Sources/RustCore): achar o rustc e o Cargo, compilar e rodar testes, exemplos e projetos do Rascunho, ler os diagnósticos em JSON do rustc e a saída do libtest, o glossário de erros e o realce de sintaxe. O [RustUI](../../../Sources/RustUI) tem os textos do curso e o Rascunho com vários arquivos. O conteúdo fica em [Resources/rust](../../../Resources/rust), uma vez por idioma, com os mesmos ids: capítulos em Markdown, uma pasta por exercício (enunciado, código inicial, solução, testes), os projetos do Rascunho e o glossário de erros.

Os blocos de código dos capítulos usam as marcas do mdBook: `rust` roda, `rust,compile_fail,E0382` precisa falhar com esse erro, `rust,should_panic` entra em pânico, `rust,ignore` só aparece, `rust,playground` lista o exemplo também no Rascunho, e `rust,aviso` precisa compilar com um aviso. Um bloco `figure` dá o nome de uma das figuras de [RustUI/Figures](../../../Sources/RustUI/Figures), e um bloco `memoria` vira desenho:

```
main
  nome: -> a  len 6, cap 6
heap
  a: [F e r r i s]
```
