# Objetos de texto
concept: iw aw, i" a", i( a( e os outros parênteses, ip ap: um trecho achado em volta do cursor
role: os substantivos

Um movimento começa no cursor. Um **objeto de texto** é achado em volta dele: `diw` apaga a palavra em que o cursor está, em qualquer ponto da palavra, e `ci"` muda o texto entre as aspas onde o cursor está. Todo objeto vem em dois tamanhos. `i`, de dentro, é a coisa em si. `a` pega o entorno também: `aw` pega os brancos depois da palavra, `a"` as aspas e os brancos depois delas, `a(` os parênteses.

Escreva `textObject(doc, pos, key, count)`, em que `key` são as duas teclas do objeto (`iw`, `a"`, `i(`) e a resposta é `{ start, to, kind, ok }`, nos mesmos termos de um movimento: o trecho vai de `start` até `to`, e `kind` diz se `to` entra. Os testes comparam o trecho: `inclusive` até a última letra e `exclusive` até a aspa seguinte valem o mesmo. Os operadores da peça anterior seguem daí. Como as caminhadas da peça 9, cada tipo de objeto é a tradução de uma função do `src/textobject.c` do Vim. É a maior peça do curso, e dá para escrever um tipo por vez: os testes vão na ordem abaixo, e `null` serve para os tipos que ainda faltam. Dos oito testes, as palavras resolvem os dois primeiros, as aspas o terceiro, os parênteses os três seguintes e os parágrafos o sétimo. O último confere os quatro tipos com o Vim.

- **Palavras** (`current_word`): `iw` é a sequência de mesma classe sob o cursor, brancos inclusive, então `iw` sobre brancos pega os brancos. `aw` acrescenta os brancos depois da palavra ou, quando não há (no fim de uma linha, ou com pontuação logo depois), os brancos antes dela, mas nunca o recuo da linha. Sobre brancos, `aw` pega os brancos e a palavra seguinte. Uma contagem pega tantas: para o `iw`, cada sequência de brancos conta como uma, então `2iw` é uma palavra e o espaço depois dela; para o `aw`, cada palavra vem com os brancos dela, então `2aw` são duas palavras.
- **Aspas** (`current_quote`): com o cursor sobre uma aspa, os pares contados desde o começo da linha dizem se ela abre ou fecha. Fora de uma aspa, o Vim não conta pares: vale a aspa de antes do cursor e a seguinte, e por isso em `"a" "b"` o cursor no espaço do meio pega o espaço. Sem aspa antes do cursor, vale o primeiro par depois dele na linha. Uma barra invertida escapa o caractere seguinte. `i"` deixa as aspas de fora; `a"` as pega, e os brancos depois ou, quando não há, antes. A única contagem que muda algo é a do `2i"`, que pega as aspas também, mas nenhum branco.
- **Parênteses** (`current_block`): ache o parêntese de abrir sem par antes do cursor e o par dele depois, atravessando linhas; uma contagem sai tantos níveis. Quando o cursor não está dentro de nenhum par, vale o próximo par depois dele, e a contagem entra em vez de sair: `2i(` pega o par que está dentro do próximo, e falha se não há nenhum. Para as chaves do `i{` e do `a{`, um cursor no recuo de uma linha conta como se estivesse no primeiro não branco. `i(` deixa os parênteses de fora, e quando o de fechar está sozinho na linha, essa linha fica de fora também, e isso faz `di{` num bloco apagar exatamente as linhas de dentro.
- **Parágrafos** (`current_par`): um parágrafo é uma sequência de linhas com texto, ou uma sequência de linhas em branco; `ip` é a sequência sob o cursor. `ap` acrescenta as linhas em branco depois do parágrafo ou, quando ele é o último do texto, as de antes; sobre linhas em branco, `ap` pega essas linhas e o parágrafo seguinte. A contagem funciona como nas palavras: `2ip` é um parágrafo e as linhas em branco depois dele, `2ap` são dois parágrafos com as deles, e pedir mais do que o texto tem dá `null`. Os objetos de parágrafo são por linha.

Devolva `null` quando não há objeto para achar; para palavras, devolva `ok: false` com `to` onde a busca parou, e o editor deixa o cursor ali, como o Vim faz.

O que vem pronto para esta peça:

- O `Walker` da peça 9, com `char()`, `inc()` e `dec()`.
- `w.incl()` e `w.decl()`: como `inc()` e `dec()`, mas sem parar no fim de uma linha que tem texto.
- `w.left()`: uma coluna para a esquerda sem sair da linha; devolve `false` na coluna 0.
- `w.inIndent(1)`: só há brancos do começo da linha até o cursor, ele inclusive.
- `doc.line(row)` e `doc.lineCount()`, como na peça 6. `doc.isWhiteLine(row)`: a linha é vazia ou só tem brancos.
- `before(a, b)` e `isBlank(ch)`, e `charClass`, `endWord` e `forwardWord`, os da peça 9.

## Hints
- Escolha pelo `key[1]`: `w`/`W` para palavras, as três aspas, os quatro parênteses de abrir, e `p`. O leitor de comandos já transformou `)` e `b` em `(`, `}` e `B` em `{`, e assim por diante.
- Para palavras, volte ao começo da sequência sob o cursor (o `charClass` do caractere anterior muda), e depois use `endWord(w, 1, big, true, true)` e `forwardWord(w, 1, big, true)` da peça 9, como o `current_word` faz.
- Para aspas, trabalhe com a linha como string. Escreva `next(col)`, a próxima aspa não escapada a partir de `col`, e se o cursor está numa aspa, conte os pares desde a coluna 0 para saber se ela abre ou fecha um.
- Para parênteses, uma função auxiliar que anda de uma posição com `inc()` ou `dec()`, guardando a profundidade, até achar um parêntese sem parceiro, resolve as duas pontas.
- O trecho do `i(` começa um caractere depois do parêntese de abrir e termina um antes do de fechar. Se isso der menos que nada, como em `()`, devolva um trecho exclusivo vazio que começa e termina no parêntese de fechar: é ali que o `ci(` começa a digitar.

## Reading: Substantivos para os verbos
Os objetos de texto são uma das coisas que o Vim acrescentou; o Vi não tinha nenhum. Eles completam a gramática da parte 3: os operadores são verbos, os movimentos dizem "daqui até lá", e os objetos dizem "esta coisa". O `ci"` mostra por quê: funciona de qualquer ponto de dentro da string, sem levar o cursor até a aspa.

As regras parecem arbitrárias até você tentar editar código com elas. O `aw` pega os brancos depois de uma palavra para apagar a palavra e deixar a frase com os espaços certos. O `a"` pega os brancos pelo mesmo motivo. O `i{` deixa de fora uma chave de fechar sozinha na linha para o `di{` esvaziar um bloco sem juntar as chaves.

Como no `%`, este curso conta todo parêntese que encontra, enquanto o Vim, partindo de fora das aspas duplas, pula os que estão dentro delas.

O último teste confere cada objeto com casos gravados do Vim de verdade nos textos de exemplo do curso, inclusive os estranhos: um cursor sobre uma aspa, uma contagem maior que o aninhamento, um parágrafo no fim do arquivo.

## Rules
- `i` é o objeto; `a` acrescenta o entorno: brancos, aspas, parênteses ou linhas em branco.
- `iw` sobre brancos pega os brancos; `aw` pega os brancos depois da palavra, ou antes quando não há depois.
- Sobre uma aspa, os pares contam desde o começo da linha; fora dela, valem a aspa de antes e a seguinte. A barra invertida escapa.
- Os parênteses se aninham, atravessam linhas, e uma contagem sai mais níveis; fora de qualquer par, vale o próximo, e a contagem entra nele.
- Um parêntese de fechar sozinho na linha fica fora de `i(`, `i[`, `i{` e `i<`.
