# Objetos de texto
concept: iw aw, i" a", i( a( e os outros parênteses, ip ap: um trecho achado em volta do cursor
role: os substantivos

Um movimento começa no cursor. Um **objeto de texto** é achado em volta dele: `diw` apaga a palavra em que o cursor está, em qualquer ponto da palavra, e `ci"` muda o texto entre as aspas onde o cursor está. Todo objeto vem em dois tamanhos. `i`, de dentro, é a coisa em si. `a` pega o entorno também: `aw` pega os brancos depois da palavra, `a"` as aspas e os brancos depois delas, `a(` os parênteses.

Escreva `textObject(doc, pos, key, count)`, em que `key` são as duas teclas do objeto (`iw`, `a"`, `i(`) e a resposta é `{ start, to, kind, ok }`, nos mesmos termos de um movimento: o trecho vai de `start` até `to`, e `kind` diz se `to` entra. Os operadores da peça anterior seguem daí. Como as caminhadas da peça 9, cada tipo de objeto é a tradução de uma função do `textobject.c` do Vim:

- **Palavras** (`current_word`): `iw` é a sequência de mesma classe sob o cursor, brancos inclusive, então `iw` sobre brancos pega os brancos. `aw` acrescenta os brancos depois da palavra ou, quando não há (no fim de uma linha), os brancos antes dela. Uma contagem pega tantas palavras, contando cada sequência de brancos como uma.
- **Aspas** (`current_quote`): as aspas formam pares desde o começo da linha, então em `"a" "b"` o cursor entre as duas strings não está dentro de uma terceira. Uma barra invertida escapa o caractere seguinte. Se o cursor não está dentro de um par, vale o primeiro par depois dele na linha. `i"` deixa as aspas de fora; `a"` as pega, e os brancos depois (ou antes).
- **Parênteses** (`current_block`): ache o parêntese de abrir sem par antes do cursor e o par dele depois, atravessando linhas; uma contagem sai tantos níveis. Quando o cursor não está dentro de nenhum par, vale o próximo par depois dele. `i(` deixa os parênteses de fora, e quando o de fechar está sozinho na linha, essa linha fica de fora também, e isso faz `di{` num bloco apagar exatamente as linhas de dentro.
- **Parágrafos** (`current_par`): um parágrafo é uma sequência de linhas com texto, ou uma sequência de linhas em branco; `ip` é a sequência sob o cursor, e `ap` acrescenta as linhas em branco depois dela. Os objetos de parágrafo são por linha.

Devolva `null` quando não há objeto para achar; para palavras, devolva `ok: false` com `to` onde a busca parou, e o editor deixa o cursor ali, como o Vim faz.

## Hints
- Escolha pelo `key[1]`: `w`/`W` para palavras, as três aspas, os quatro parênteses de abrir, e `p`. O leitor de comandos já transformou `)` e `b` em `(`, `}` e `B` em `{`, e assim por diante.
- Para palavras, volte ao começo da sequência sob o cursor (o `charClass` do caractere anterior muda), e depois use `endWord` e `forwardWord` da peça 9 com `stop` e `eol` ligados, como o `current_word` faz.
- Para aspas, trabalhe com a linha como string. Escreva `next(col)`, a próxima aspa não escapada a partir de `col`, e se o cursor está numa aspa, conte os pares desde a coluna 0 para saber se ela abre ou fecha um.
- Para parênteses, uma função auxiliar que anda de uma posição com `inc()` ou `dec()`, guardando a profundidade, até achar um parêntese sem parceiro, resolve as duas pontas.
- O trecho do `i(` começa um caractere depois do parêntese de abrir e termina um antes do de fechar. Se isso der menos que nada, como em `()`, devolva um trecho exclusivo vazio.

## Reading: Substantivos para os verbos
Os objetos de texto são uma das coisas que o Vim acrescentou; o Vi não tinha nenhum. Eles completam a gramática da parte 3: os operadores são verbos, os movimentos dizem "daqui até lá", e os objetos dizem "esta coisa". O `ci"` é o comando de que as pessoas mais sentem falta quando largam o Vim, porque funciona de qualquer ponto de dentro da string.

As regras parecem arbitrárias até você tentar editar código com elas. O `aw` pega os brancos depois de uma palavra para apagar a palavra e deixar a frase com os espaços certos. O `a"` pega os brancos pelo mesmo motivo. O `i{` deixa de fora uma chave de fechar sozinha na linha para o `di{` esvaziar um bloco sem juntar as chaves.

Cada objeto aqui é conferido com todo caso que o Vim rodou nos textos de exemplo do curso, inclusive os estranhos: um cursor sobre uma aspa, uma contagem maior que o aninhamento, um parágrafo no fim do arquivo.

## Rules
- `i` é o objeto; `a` acrescenta o entorno: brancos, aspas, parênteses ou linhas em branco.
- `iw` sobre brancos pega os brancos; `aw` pega os brancos depois da palavra, ou antes quando não há depois.
- As aspas formam pares desde o começo da linha, e a barra invertida escapa.
- Os parênteses se aninham, atravessam linhas, e uma contagem sai mais níveis; fora de qualquer par, vale o próximo.
- Um parêntese de fechar sozinho na linha fica fora de `i(`, `i[`, `i{` e `i<`.
