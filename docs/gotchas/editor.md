# Gotchas do curso de editor de texto

O que custou tempo no curso "Editor de texto" (um editor como o Vim, do zero) e a regra que evita
repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## Conteúdo

- **O conteúdo se escreve em `tools/editor/content`, não em `Resources`.** Cada checkpoint tem
  `meta.json`, `en.md`, `pt.md`, `starter.ts` e `tests.ts` com os dois idiomas lado a lado
  (`T('en', 'pt')` e linhas `// en:` / `// pt:`); `tools/editor/split.mjs` gera os arquivos de
  `Resources/editor/<idioma>`. Editar o gerado se perde na rodada seguinte; `split.mjs --check`
  diz se os dois estão de acordo. Já aconteceu: a correção do erro real nos testes do gap e dos
  pedaços foi feita só em `Resources`, e a rodada seguinte do `split.mjs` a desfez. Rode o `--check`
  antes de editar: se ele acusa algo, leve a diferença para a fonte primeiro.
- **Comentário em bloco com `en:` e `pt:` dentro passa inteiro para os dois idiomas.** O
  `split.mjs` só separa linhas `// en:` e `// pt:`; o teste "English content has no Portuguese"
  pegou três `/* en: ... pt: ... */`.
- **Rode `node tools/editor/check.mjs`, `wrong.mjs` e `challenge.mjs` antes do `swift test`.**
  Levam menos de um segundo e cinco segundos; o `check` confere solução, código inicial e a forma
  de cada falha, e o `wrong` as 201 respostas erradas, nos dois idiomas.
- **Teste de desempenho por tempo não pega uma busca linear.** No V8, o `rowOf` linear em 20 mil
  linhas cabia em 100 ms. O teste conta as leituras de `starts` com um `Proxy`: no máximo 40 por
  chamada.
- **Uma tecla com nome e um caractere só se separam pelo comprimento, e não pelo `<`.** Quem recusa tudo o que começa com
  `<` perde o `<` digitado. O teste do Modo Inserção digita `<`, `>` e `{` sozinhos.
- **O `count` vale para todo comando que o enunciado cita, inclusive `G`, `f` e o objeto de texto.** `d3iw` e `3fx`
  perdiam o número sem que nenhum teste notasse.
- **Um caso do Vim não substitui um teste direto.** Os testes das peças levam uma amostra de 2.247
  casos, 8 por comando, e 12 respostas erradas passavam por ela: gap que cresce sem dobrar, pedaço
  de `added` aumentado fora do fim, tabulação cortada antes de expandir, `N%` arredondado para
  baixo, `dotKeys` mudando a mudança guardada. Cada regra do enunciado tem um teste direto e uma
  entrada no `WrongAnswers.json`; para achar as que faltam, escreva a resposta errada e veja se
  passa.
- **Um caso do Vim que recusa uma resposta errada vai para o `PINNED` do `conform.mjs`**, que o grava sempre. A
  amostra é sorteada por um hash, e não toca em texto de uma letra, texto vazio, aspas simples nem crase.
- **Um gap buffer com o buraco cheio tem `gapStart === gapEnd`**, e as duas células do `moveGap` são a mesma. A solução
  oficial copiava a letra e depois limpava a célula de origem: digitar 16 letras e depois uma no meio apagava
  metade do texto, também no Editor de bolso. Nenhum teste movia um buraco cheio; o editor só chegava lá por acaso.
- **Regra que vale para um operador só se testa com os outros dois.** A regra do Vi é só do `d`, e o
  teste a negava no `y`: quem a aplicava ao `c` passava. Do mesmo jeito, um "devolve `null`" se testa
  com contagem e sem: `3j` na última linha andava, e só o `j` sozinho era conferido.
- **Texto de exemplo sem o caso vazio esconde um erro do editor.** O `ci(` em `f()` digitava no
  lugar do cursor, e não entre os parênteses: nenhum dos 16 textos do `conform.mjs` tinha um par
  vazio. O 17º (`f() "" {}`) tem. Ao acrescentar um comando, junte um texto em que ele não cobre
  nada.
- **O `VimEngineTests` do modo Vim do app também lê o `vimcases.ts`.** Depois de um
  `conform.mjs --write`, rode-o junto com o `EditorCoreTests`.
- **Lista fechada se confere inteira.** Um leitor de comandos sem `:`, `,`, `%`, `[` ou `'` passava
  em tudo: a amostra do Vim não toca em toda tecla. O enunciado lista as palavras da gramática, e
  um teste lê uma por uma.
- **Meio emoji numa foto derrubava o teste inteiro só no app.** Uma célula do gap buffer com metade
  de um par substituto passava no Node e voltava como `nil` no Swift, porque o `JSONDecoder` recusa um
  `\ud83d` solto. O `withReference` do harness agora dobra a barra, e a tela mostra o código. Uma ponte
  nova entre JavaScript e Swift precisa do mesmo cuidado.
- **Parâmetro que nenhum teste distingue sai da peça.** `backWord` tinha `stop` e `backEndWord`
  tinha `eol`, copiados do Vim e sempre `false` no curso: quem os ignorava passava, e o enunciado
  não tinha como explicá-los. O `key` do `operatorRange` saiu pelo mesmo motivo. O `empty` do `endWord` ficou, porque a peça 14 usa, e ganhou teste.
- **O que o aluno não escreveu numa peça não pode ser cobrado nela.** O teste da peça 6 rodava
  `dd`, que pedia um movimento `_` que o enunciado nem citava. O `_` foi para o `kernel.ts`
  (`lineMotion`), e o teste de operadores da peça 6 usa só os nove movimentos dela.
- **O enunciado lista o que vem pronto.** O app não mostra o `kernel.ts` em lugar nenhum, então os
  tipos e métodos que a peça usa vão antes das dicas ("O que vem pronto para esta peça"): os tipos
  num bloco de código com linhas de até 40 colunas, que é o que cabe no painel da direita, e os
  métodos numa lista, que quebra de linha. Código com comentário à direita rolava de lado no
  painel e escondia justamente a explicação.
- **Regra de trecho se atribui pelo teste de tirar.** O texto dizia que o `dw` na última palavra
  era a regra da coluna 0 da peça 12; tirando a regra, nenhum `dw` falha, porque quem segura é o
  `eol` do `forwardWord` (peça 9). A regra da coluna 0 é o `:help exclusive` (`db` no começo da
  linha), e a que vira por linha é a do `:help d`.
- **Toda afirmação sobre o Vim se confere no Vim deste Mac**, com `vim -u NONE -i NONE -N -es`.
  Um teste que esperava `2fu` na coluna 8 estava errado: no Vim ele falha. `d}` não existe no
  curso, e saiu de três textos. Em `"a" "b"`, `di"` no espaço do meio apaga o espaço: fora de
  uma aspa o Vim não conta pares. E o Kilo não usa `\x1b[2J`: pinta linha a linha com `\x1b[0K`.

- **O `conform.mjs` roda o Vim com `silent`, e não com `silent!`.** O `silent!` cala também o descarte das teclas que
  sobram quando um comando falha: um `.` que falhava digitava o resto como comandos no Vim do teste, e só ali. No
  teclado o Vim descarta o resto. Nenhum caso tinha um ponto que falha, e por isso o erro do motor passava.
- **Um ponto, como uma macro, para na primeira tecla que apita.** O motor seguia com as teclas que restavam: o
  `ci"azul<Esc>` numa linha sem aspas virava `azul<Esc>`, e um `cfo.dd` chamava a si mesmo sem fim.
- **Resposta equivalente passa.** O `i"` até a última letra, inclusivo, pega o mesmo que até a aspa, exclusivo. O teste
  compara o trecho (`sameCharacters`), e o `theInclusiveQuotesAreRightToo` guarda a resposta certa que era recusada.
- **Um teste de medida mostra o número medido.** "Esperado true, obtido false" não diz se faltou pouco: o passo devolve
  "no máximo 40" quando cabe, e o número quando não.

## Figuras

- As regras de toda figura estão no [gotchas.md](../../gotchas.md) da raiz, em "Figuras dos cursos".
- **O que uma figura mostra de um comando é um `EditExample`, conferido no motor.** O texto, o cursor,
  o trecho e o registrador não se escrevem à mão na view: `figureExamplesMatchTheEngine` roda cada um.
- **`FIGURES=<pasta> swift test --filter photographFigures` fotografa todas** em 15 s, estreitas,
  largas, no claro e em 150%, sem abrir o app. Os cliques ainda se conferem na VM.
- **O que muda a cada clique não pode mudar a altura do que está em cima do botão.** Na figura do
  `cwazul<Esc>` a nota passava de uma linha para duas, o botão descia e o clique seguinte caía fora
  dele. As fotos não mostram isso; só clicar várias vezes no mesmo ponto. `FigureNote(_:reserving:)`
  recebe os outros textos possíveis e guarda a altura do maior.
- **A figura é escolhida pela forma da foto, não pelo `view` do checkpoint.** Uma falha do
  `checkVim` mostra a tela (`{ lines, cursor, mode }`) até num checkpoint do gap buffer. O `view`
  diz só o que os testes desenham quando passam, e o teste "pictures have a shape" cobra que ele
  seja verdade: quem só tem a tela numa falha (keys, cursor, textobjects, repeat) fica sem `view`.

## Figuras da gramática e do histórico

- **Num script do Vim, as mudanças seguidas viram uma só no desfazer.** Para conferir a figura `undo-tree` com
  `vim -u NONE -N -es -S arquivo.vim`, ponha `let &ul=&ul` depois do `setline` e de cada mudança (`:help undo-break`).
  Sem isso o `setline` e o primeiro `cwazul` ficam no mesmo bloco, e o `g-` volta a um texto vazio em vez de `verde`.
- **O `%` do Vim respeita aspas duplas e não respeita comentários.** `f(")", x)` da coluna 1 vai à 8, e
  `f(a /* ) */, b)` vai à 7. O editor do curso conta todos; a figura `bracket-depth` diz os dois.
- **Constante estática de uma `View` nasce presa ao `@MainActor`.** O teste que a lê fora dele não compila:
  `nonisolated static let`, ou o dado mora no `EditorCore`, que é onde os testes o conferem com o motor.
- **O `Grid` mede a coluna do texto antes da coluna do desenho e a corta em 388 pt.** Desenho de largura fixa e nota que
  quebra em linhas vão numa `VStack` de `HStack`, com a largura do desenho dita.
- **Um passo do desafio pode perguntar pelo buffer (`"asks": "pieces"`).** O `challenge.mjs` o pula, porque o Vim não tem
  piece table; quem confere é o `LabTests`, na referência.

## Editor de bolso

- **O `WKWebView` usa um armazenamento não persistente e só navega para o HTML que o app monta**
  (`navigationType == .other`). O texto vai para o progresso pelo `__page.content()`, não por
  `localStorage`.
- **Comando para a página antes do `didFinish` se perde em silêncio.** O `evaluateJavaScript`
  numa página que ainda carrega não dá erro nenhum. O `PocketLab` guarda o que manda numa fila
  até o `pageLoaded()`; é assim que `-scenario challenge` funciona na abertura.
- **Ler um arquivo não é do laboratório.** O `TextFile.read` mora no `EditorCore`, fora do
  `@MainActor`, e os testes o chamam sem a interface.
- **Um arquivo do aluno que não carrega não derruba a página:** o `EditorEngine` roda cada arquivo
  num `JSContext` com prazo antes, e um que lança exceção ou não termina fica de fora, com aviso.
- **A tela mora numa rolagem com a altura do espaço (`GeometryReader` e `minHeight`).** Solta na coluna, a
  altura mínima dela era medida numa largura quase nula: com o desafio aberto, os textos com `fixedSize`
  pediam 1222 pt, mais que a janela. Vale para toda tela fixa com texto que quebra em linhas.
- **A página não pode mandar meio par substituto ao painel.** Um recorte por unidades UTF-16 parte um emoji, o
  `JSONSerialization` recusa a mensagem inteira e o painel para de atualizar.
- **Estado que o aluno espera reencontrar não mora na vista.** O SwiftUI destrói a `NSViewRepresentable` ao
  trocar de tela; o `WKWebView` do Editor de bolso é do `PocketLab`, e a vista só o hospeda.
- **O estado do editor também não mora na página montada.** Trocar as peças, o idioma ou entrar no desafio cria outro
  `Editor`, e recriá-lo só com o texto apagava o desfazer. Quem remonta a página leva o `__page.save()` e o devolve
  com `__page.restore()`; trocar o buffer troca só o `doc`.
- **Uma tecla recusada não pode deixar as seguintes soltas.** O `/` apitava e o resto da busca virava comandos
  (`o` abre linha, `d` apaga). A página engole o comando inteiro (`MISSING`, em `page.ts`).
- **O foco da página é o `#reader`, e não o `#editor`.** É um campo só de leitura com a cópia do texto, para o
  VoiceOver. As teclas sobem dele até o `#editor`; o CSS do foco usa `:focus-within`.
- **Teste ou texto se muda em `tools/editor/content`, nunca em `Resources/editor`.** O `split.mjs` grava por cima.
  Rode `split.mjs --check` antes de editar: ele acusa quem mexeu no gerado.
- **As mensagens da linha de status moram em `Editor.say`**, em inglês como no Vim, e o `page.ts` as troca no app em
  português. Mensagem nova do núcleo entra ali, e não solta no meio do comando.
- **Uma figura só é fotografada depois de citada numa leitura** (`split.mjs` primeiro), e as fotos rodam o binário dos
  testes: um `swift build` sem `--build-tests` deixa o antigo, e a figura nova "não existe".
- **Buraco numa linha se recorta com `eoFill`, e não com `.destinationOut`.** Na foto o `compositingGroup` não isolou a
  mistura e o fundo do cartão saiu branco. A `mode-machine` corta os caminhos com uma `Shape` antes de pôr a etiqueta.
- **Um `h` na coluna 0 e um `l` na última falham sem mexer na coluna desejada.** O `MiniEditor` das figuras copiava o
  cursor para o `want` mesmo parado, e só a comparação com teclas sorteadas pegou.
