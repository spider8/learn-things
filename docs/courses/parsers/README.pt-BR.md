<h1 align="center">Tokenizers e Parsers na prática</h1>

<p align="center"><em>do texto à árvore</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso sobre como o texto vira tokens e os tokens viram árvore, num app nativo para macOS. Vinte e um capítulos vão de<br>
um tokenizador escrito à mão à descida recursiva, ao Pratt, ao LR, ao PEG e ao Earley, com 47 diagramas para mexer, a maioria rodando um parser de verdade sobre a sua entrada.<br>
Depois você faz 40 exercícios em TypeScript, de um horário ao laço de um parser LR, e 1.538 testes os corrigem enquanto você digita.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app só de macOS.

![O capítulo LR e LALR: a barra lateral do curso com os capítulos e os módulos de exercícios, a ficha do capítulo e o código do analisador LR, e o painel com o índice da página, as duas figuras para mexer e o exercício do capítulo](../../screenshots/pt-BR/parsers.png)

## O que tem dentro

- **21 capítulos** em cinco grupos da barra lateral: Do texto aos tokens (o que um parser faz, o lexer, o tokenizador à mão, posições e comentários, textos e escapes, tokens e contexto), Dos tokens à árvore (gramáticas, as duas famílias), Técnicas (descida recursiva, LL(1) por tabela, Pratt, LR e LALR, a construção da tabela LR, PEG e packrat, combinadores, Earley e GLR), Construa seu parser (erros e recuperação) e Referência (comparativo, quem usa o quê, um glossário de 54 termos e 41 fontes).
- **47 diagramas para mexer** dentro dos capítulos. A maioria roda a técnica no motor do próprio guia: você escolhe ou digita uma entrada e vê o que o parser faz com ela, passo a passo quando há passos.
- **40 exercícios em 8 módulos**, com 1.538 testes no total e 3 ou 4 dicas cada um. Um módulo constrói um tokenizador em oito passos, e o último põe um parser em cima dele. Você escreve o código em TypeScript no editor do app, e no último módulo, o laço que roda sobre um autômato ou uma tabela prontos; ele roda no JavaScriptCore, sem Node e sem servidor.
- **Gramática:** o `calc.gram`, a gramática de uma calculadora em EBNF, com seis regras, que você pode editar; o app a analisa enquanto você digita e a desenha em diagramas de sintaxe.
- **Bancada de parsing:** uma expressão analisada por descida recursiva, Pratt ou shift-reduce, que dá para voltar passo a passo.
- **Biblioteca do Scanner:** a referência dos objetos `Scanner`, `TokenStream` e `ParseError` que todo exercício usa, com um laboratório que aplica os métodos a um texto.
- **Português do Brasil e inglês:** capítulos, diagramas, exercícios, dados dos testes, dicas e mensagens do corretor existem nos dois.

## O guia

Cada capítulo é uma coluna de leitura com o texto, esboços de código em JavaScript, tabelas e diagramas. Os capítulos de técnica abrem com uma ficha (direção, gramáticas que aceita, tempo, como se obtém). O painel da direita mostra o índice da página, os diagramas do capítulo em **Para mexer** e, em **Pratique**, os exercícios que usam a técnica; **Próximo**, no fim, leva ao capítulo seguinte.

O capítulo de Pratt é o mais longo, com 45 seções: força de ligação, `nud` e `led`, receitas para prefixo, pós-fixo, chamada, ternário e atribuição, erros e recuperação, nove armadilhas e sete jeitos de escrever o mesmo parser de expressões, da escada de níveis ao shunting-yard, comparados lado a lado.

![O laboratório de precedência do capítulo de Pratt: uma tabela com o nível e a associatividade de cada operador, a expressão 1 + 2 * 3 ^ 2 ^ 2 - 4 com as forças em volta de cada operador, e o agrupamento resultante](../../screenshots/pt-BR/courses/parsers/pratt-lab.png)

## Diagramas para mexer

| Capítulo | Diagramas |
| --- | --- |
| O que um parser faz | o mesmo programa em cinco formas; uma linha de código dos caracteres aos tokens e à árvore; a mesma entrada como CST e como AST |
| O lexer | a construção por subconjuntos; o maior casamento, com a marca no último estado final; quanto a construção pode crescer |
| O tokenizador à mão | o laço, com o caminho que o primeiro caractere escolhe |
| Posições e comentários | a tabela dos começos de linha e a busca que transforma uma posição em linha e coluna |
| Textos e escapes | o texto como foi escrito e o valor dele; três jeitos de reagir ao mesmo erro |
| Tokens e contexto | a pilha de modos de um texto com código dentro |
| Gramáticas | uma derivação feita por você; um texto, duas leituras; quantas árvores cabem numa expressão; de quem é o `else`; onde cada máquina perde a conta; o mapa das classes de gramática |
| Duas famílias | quem precisa escolher primeiro, de cima para baixo ou de baixo para cima |
| Descida recursiva | as três funções, a pilha de chamadas e as árvores montadas na volta de cada chamada; a recursão à esquerda, que não sai do lugar |
| LL(1) por tabela | FIRST e FOLLOW, uma passada por vez; a tabela de previsão, com a célula usada em cada passo; onde a tabela tem conflito; a gramática sem recursão à esquerda e a árvore que ela dá |
| Pratt | três disputas por um operando; o laboratório de precedência; o laço, um token por vez |
| LR e LALR | shift e reduce sobre uma tabela SLR(1) de 12 estados gerada pelo app; um conflito que você decide, e o yacc também |
| A construção da tabela LR | o autômato que nasce de um item só; o mesmo estado em LR(0), SLR, LR(1) e LALR |
| PEG e packrat | como a ordem das alternativas muda a linguagem; a repetição que não devolve nada; a tabela de memória, uma célula por pergunta; as chamadas de regra com e sem ela |
| Combinadores | cada combinador como uma caixa, chamada a chamada |
| Earley e GLR | os conjuntos de Earley, um item por vez; a floresta de árvores; a pilha em grafo do GLR; a tabela do CYK |
| Erros e recuperação | três estratégias de recuperação no mesmo arquivo; o modo pânico, token por token; a árvore verde e a vermelha; o que uma edição aproveita da árvore antiga; a pilha de níveis do Python |
| Comparativo | a sua situação escolhe as linhas certas da tabela comparativa |
| Quem usa o quê | uma linha do tempo de 1960 a 2024 |

Os diagramas passo a passo têm um reprodutor (início, passo anterior, reproduzir, próximo passo) e uma frase que explica cada passo. A entrada tem limite de tamanho e cada execução tem limite de tempo, para que uma entrada patológica não trave a janela.

![Os conjuntos de Earley para S → S "+" S | n com a entrada n + n + n, no último passo: os seis conjuntos lado a lado, cada item com o conjunto em que começou, e o S completo iniciado em 0, que aceita a entrada](../../screenshots/pt-BR/courses/parsers/earley.png)

## Exercícios

| Módulo | Exercícios | Testes |
| --- | --- | --- |
| 1. Primeiros passos | Sequência, Alternativas, Repetição, Opcional | 62 |
| 2. Recursão e estrutura | Recursão, Listas e erros precisos, Fatoração à esquerda | 63 |
| 3. O seu tokenizador | Números, nomes e símbolos, Palavras-chave e operadores, Comentários, linha e coluna, Textos com escapes, Continuar depois do erro, Indentação em tokens, Código dentro do texto, Do token à árvore | 337 |
| 4. Expressões | Recursão à esquerda, Precedência, Associação à direita, Cadeias pós-fixas | 135 |
| 5. Pratt a fundo | O laço do Pratt, Direita e prefixo, nud e led em tabela, Led que não é binário, Ternário e atribuição, Shunting-yard, Tabela de precedência | 315 |
| 6. Linguagens de verdade | Lexer e tokens, JSON completo, SELECT de SQL, Parser de regex | 256 |
| 7. Técnicas de produção | Tentativa e retorno, Mini-linguagem, Recuperação de erros | 147 |
| 8. Tabelas e autômatos | O maior casamento, Até nada mudar, A pilha no lugar das chamadas, Fecho e desvio, Empilhar e reduzir, Perguntar uma vez só, “Prever, ler, completar” | 135 |

![O exercício JSON completo resolvido: o editor de TypeScript com o parser, os 85 testes aprovados embaixo dele, e o painel com a tarefa e a gramática em diagramas de sintaxe](../../screenshots/pt-BR/courses/parsers/exercise.png)

- **Editor** com realce de TypeScript, números de linha, sugestão de métodos depois do ponto e a linha do erro marcada. **Testar** (⌘↩) roda todos os testes; com **Rodar ao editar** ligado, eles rodam de novo a cada mudança no código.
- **Testes** mostra, para cada entrada, se o parser deve aceitá-la (e com que valor) ou rejeitá-la com um `ParseError` numa certa posição, ao lado do que o seu parser fez. **Só as falhas** filtra a lista, e um teste que falhou abre no **Experimentar** ou pula para a linha dele.
- **Experimentar** roda o seu parser com qualquer entrada e desenha cada chamada de regra como uma caixa embaixo dos caracteres que ela consumiu, uma faixa por nível de aninhamento. O reprodutor refaz as chamadas uma a uma, e o clique numa caixa mostra a pilha de chamadas, o que ela devolveu e a linha que a chamou.
- **Console** junta a saída de `console.log`, separada por teste e pelo Experimentar.
- O painel traz a tarefa, a gramática em diagramas de sintaxe ou EBNF, o que `parse` devolve, o código que já vem pronto, a ideia por trás do exercício, onde a técnica aparece em compiladores de verdade e as **Dicas**, uma de cada vez. **Solução** pergunta antes de mostrar.
- Um laço infinito esgota o tempo só do teste em que está, e a recursão à esquerda aparece com o nome da regra, em vez de um estouro de pilha.

**Explicar**, ao lado de um erro de compilação ou de um teste que falhou, pede ao modelo do próprio Mac que explique por que falhou.

## Gramática

O `calc.gram` é a gramática da calculadora que a bancada analisa: `expr`, `term`, `unary`, `power`, `factor` e `number`. A **Análise** embaixo do editor aponta recursão à esquerda, nomes usados sem regra, regras que nenhum caminho alcança e regras que podem não ler nada. Do jeito que vem, a gramática tem recursão à esquerda em `expr` e em `term`, de propósito. **Diagramas de sintaxe** desenha um diagrama de trilhos por regra, as mudanças são salvas sozinhas, e **Restaurar o original** traz de volta a gramática que veio com o curso. A bancada analisa sempre a calculadora, seja o que for que você escreva aqui: deste arquivo, ela só tira se há recursão à esquerda.

![A tela Gramática: o calc.gram no editor, a análise apontando recursão à esquerda em expr e termo, e os diagramas de sintaxe das seis regras](../../screenshots/pt-BR/courses/parsers/grammar.png)

## Bancada de parsing

Você digita uma expressão, e a bancada a corta em tokens e monta a árvore numa prancheta, com a contagem de tokens, nós, profundidade, tempo e valor. A **Receita** escolhe a técnica (**Descida**, **Pratt** ou **Shift-reduce**) e se o `^` agrupa à esquerda ou à direita. O controle **Passo a passo** volta a montagem **Por token** ou **Por redução**, e a árvore é redesenhada só até aquele passo.

![A bancada de parsing com 2 * (3 + 4) - 10 / 5 analisado pelo Pratt: os tokens, a árvore completa na prancheta, o controle de passos e a receita, e o painel avaliando a árvore das folhas para a raiz](../../screenshots/pt-BR/courses/parsers/bench.png)

Trocar a técnica muda a ordem em que os nós aparecem, de cima para baixo na descida e no Pratt e as folhas primeiro no shift-reduce, e a árvore final continua a mesma. Como o `calc.gram` tem recursão à esquerda, a **Descida** para com a pilha estourada depois que `expr()` chama a si mesma sem consumir nenhum token; Pratt e shift-reduce aceitam a gramática como está. O painel lê a árvore pronta, das folhas até o resultado.

## Biblioteca do Scanner

A página de referência dos objetos de todo exercício: como cada construção do EBNF vira código (9 padrões), uma tabela que separa os métodos pelo que fazem com o cursor e quando o padrão não casa, **Qual usar?** para 6 situações, 5 **Erros comuns**, cada um dos 10 métodos do `Scanner` com o que faz, o que devolve, quando usar, um exemplo e um cuidado, e em que o `TokenStream` difere do `Scanner` em 8 métodos. O **Laboratório do cursor** aplica `peek`, `check`, `match` e os outros a um texto que você digita e mostra para onde o cursor anda. **Ver o código-fonte da biblioteca** abre o TypeScript da própria biblioteca.

## Atalhos

| Atalho | Ação |
| --- | --- |
| ⌘1 a ⌘4 | Visão geral, Gramática, Bancada de parsing, Biblioteca do Scanner |
| ⌘[ e ⌘] | num capítulo ou exercício, a página anterior e a próxima na ordem da barra lateral; nas outras telas, voltar e avançar |
| ⌃⌘← | voltar à tela de onde você veio |
| ⌘↩ | Testar num exercício, Analisar na bancada |
| ⌥⌘← e ⌥⌘→ | passo anterior e próximo passo no Experimentar |

## Como é conferido

```bash
swift test --filter ParsersCoreTests
```

Os testes do curso no repositório learn-things conferem, nos dois idiomas, que:

- a solução de referência de cada exercício passa em todos os testes dele, e o código inicial falha;
- 328 respostas erradas plausíveis por idioma, cobrindo os 32 exercícios, são recusadas cada uma por pelo menos um teste;
- um laço infinito no código do aluno esgota o tempo só do próprio teste, e uma regra com recursão à esquerda é detectada;
- as três técnicas da bancada montam a mesma árvore, a associatividade do `^` a muda, os erros apontam o token, e a gramática com recursão à esquerda leva a descida recursiva ao laço;
- o esperado de cada teste do último módulo é o que os motores das figuras dos capítulos calculam;
- os motores dos diagramas batem com o guia: a tabela SLR de 12 estados, os rastros de LL(1) e de LR, as duas derivações que o Earley guarda para uma soma ambígua, as chamadas do packrat crescendo em linha reta, as três estratégias de recuperação e as sete formas do Pratt dando as mesmas árvores;
- uma avaliação de diagrama que não termina é parada pelo watchdog, e uma entrada acima do limite não roda;
- capítulos, diagramas, exercícios, testes, dicas e biblioteca têm a mesma forma nos dois idiomas, sem português sobrando no conteúdo em inglês nem inglês no português;
- abrir o curso com `-test` deixa o progresso gravado idêntico, byte a byte.

## Como é feito

O motor mora em [`Sources/ParsersCore`](../../../Sources/ParsersCore): o leitor de EBNF e a análise de gramática, o executor de exercícios no JavaScriptCore (o TypeScript passa pelo Sucrase, e um watchdog corta laços), o motor do guia (`GuideEngine` e as extensões dele) e os três parsers da bancada em `Workbench`. As telas, com um arquivo por diagrama, ficam em [`Sources/ParsersUI`](../../../Sources/ParsersUI). O conteúdo fica em [`Resources/parsers`](../../../Resources/parsers), em `en/` e `pt/`.

Os capítulos e exercícios em português são extraídos de duas páginas HTML anteriores ao app, guardadas em `tools/parsers/sources`; os em inglês são uma tradução mantida à mão:

```bash
node tools/parsers/extract-guide.mjs
```

```bash
node tools/parsers/extract-playground.mjs
```
