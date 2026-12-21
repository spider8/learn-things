# Palavras
concept: w b e ge e W B E gE: três classes de caracteres, caminhadas que atravessam linhas, e o cw
role: os movimentos que todo mundo usa

Para o Vim, uma linha é feita de sequências de caracteres da mesma **classe**. Os brancos (espaço e tabulação) são a classe 0. Os caracteres de palavra (letras, dígitos, `_` e letras acentuadas como `ç`) são a classe 2. Todo o resto, a pontuação, é a classe 1. Uma **palavra** é uma sequência da classe 1 ou da classe 2, então `foo.bar` são três palavras: `foo`, `.` e `bar`. Uma **PALAVRA**, para `W B E gE`, só conhece brancos e o resto, então `foo.bar` é uma PALAVRA só. O fim de uma linha conta como branco.

Escreva primeiro `charClass(ch, big)`. Depois as quatro caminhadas, que são traduções de quatro funções do `src/textobject.c` do Vim, cada uma andando um `Walker` `count` vezes e devolvendo `false` quando saiu do texto. As do Vim têm mais dois parâmetros, que nenhum comando do curso usa e ficaram de fora:

- `forwardWord` (o `fwd_word` do Vim, para o `w`): pula o resto da sequência atual, depois pula os brancos, parando numa linha vazia, que conta como palavra. Com `eol`, usado quando um operador espera, a última palavra para no fim da linha dela em vez de passar para a seguinte.
- `backWord` (`bck_word`, para o `b`): volta um passo, volta pelos brancos (parando numa linha vazia), depois volta pela sequência, e anda um passo para a frente de novo, para o primeiro caractere dela.
- `endWord` (`end_word`, para o `e`): anda um passo. Se ainda está na mesma sequência, vai até o fim dela; senão pula os brancos e vai até o fim da sequência seguinte. Depois volta um passo, para o último caractere. Com `stop`, que o `cw` usa, um cursor que já está no último caractere de uma palavra fica ali. Com `empty`, que os objetos de texto da peça 14 usam, a caminhada para numa linha vazia em vez de atravessá-la.
- `backEndWord` (`bckend_word`, para o `ge`): volta pela sequência atual, depois volta pelos brancos; cai no último caractere da palavra anterior.

Um `Walker` é uma posição que anda um caractere por vez e pode ficar no fim de uma linha, o lugar depois do último caractere, onde `w.char()` é `''`. `w.inc()` devolve 0 quando andou dentro da linha, 2 quando caiu no fim da linha, 1 quando pulou para a linha seguinte e -1 quando não havia para onde ir; `w.dec()` devolve 0, 1 (pulou de volta para o fim da linha de cima) ou -1.

Por último, `wordMotion` monta os movimentos: `w W` são exclusivos, `e E ge gE` inclusivos, `b B` exclusivos. Duas exceções do Vim moram aqui. O `cw` numa palavra muda até o fim dela, como o `ce` (com `stop`, então no último caractere muda só aquele). E um movimento que termina no fim de uma linha volta um caractere e vira inclusivo, e é assim que `dw` na última palavra de uma linha a apaga sem levar a quebra.

O `ok` de cada movimento é o que a caminhada dele devolveu. Quando é `false`, o editor apita e larga o comando, mas o cursor fica aonde a caminhada chegou: `w` na última palavra do texto termina no último caractere dela. A exceção são o `w` e o `e` (e o `W` e o `E`) com um operador esperando: eles sempre respondem `ok: true`, e por isso `dw` nessa última palavra a apaga. Já `db` no começo do texto falha.

O que vem pronto para esta peça:

- `new Walker(doc, pos)` cria o `Walker`. `w.row`, `w.col` e `w.pos` dizem onde ele está, e `w.doc` é o documento em que anda.
- `doc.lineCount()`: quantas linhas o texto tem. `doc.isEmptyLine(row)`: a linha não tem caractere nenhum.
- `before(a, b)`: a posição `a` vem antes de `b`. `isBlank(ch)`: `ch` é espaço ou tabulação.
- `Pos`, `Motion` e `MotionContext` são os da peça 6.

## Hints
- `charClass`: `''`, `' '`, `'\t'` são 0; com `big` todo o resto é 1; senão teste o código do caractere para `0-9`, `A-Z`, `a-z`, `_` e qualquer coisa de `0xC0` para cima (as letras acentuadas), que são 2.
- Cada caminhada guarda a classe em que começou: `const start = cls()`. "Pular a sequência" é `while (cls() === start) w.inc()`; "pular os brancos" é `while (cls() === 0)`.
- Uma linha vazia é `w.col === 0 && w.doc.isEmptyLine(w.row)`. `forwardWord` e `backWord` param nela; `endWord` só com `empty`.
- Em `forwardWord`, o primeiro `inc()` que pula de linha estando na última linha do texto quer dizer que não há próxima palavra: devolva `false`. Com `eol`, qualquer pulo para a linha seguinte na última contagem termina a caminhada com `true`.
- Em `wordMotion`, o `cw` vira `ce` só quando o cursor está sobre um não branco. Depois, se o walker andou para a frente e está onde `w.char()` é `''`, volte uma coluna e faça o movimento inclusivo.

## Reading: O que o Vim chama de palavra
O `:help word` define numa frase: uma sequência de letras, dígitos e sublinhados, ou uma sequência de outros caracteres não brancos. O que conta como letra abaixo do código 256 vem da opção `iskeyword`, e é por isso que o `w` para em lugares diferentes em tipos de arquivo diferentes. Este curso fixa em letras, dígitos, `_` e tudo de `0xC0` para cima. Isso está certo para as letras acentuadas e é uma aproximação para o resto: o Vim põe as aspas curvas, os travessões e o `…` junto da pontuação, e dá classes próprias aos emojis e aos caracteres chineses.

As caminhadas são traduções próximas do código do Vim, com valores de retorno e tudo, porque é nos casos de borda que um editor que parece o Vim deixa de se comportar como ele: uma palavra no fim do arquivo, uma linha vazia entre dois parágrafos, uma contagem que fica sem palavras. Os dois últimos testes rodam movimentos de palavra gravados do Vim de verdade, sozinhos e com operadores, nos textos de exemplo do curso.

O `cw` é uma exceção que vem do Vi. Mudar uma palavra era para mudar a palavra, e não a palavra e o espaço depois dela, então o `cw` se comporta como o `ce`, e o `:help cw` documenta isso.

## Rules
- Brancos são a classe 0, pontuação a 1, caracteres de palavra a 2; para PALAVRAS, só brancos e o resto.
- O fim de uma linha conta como branco, e uma linha vazia conta como palavra.
- `w` e `b` são exclusivos; `e` e `ge` são inclusivos.
- `cw` sobre um não branco é `ce`.
- `ok` diz se a caminhada tinha para onde ir; `w` e `e` com um operador sempre dão certo.
- Um movimento que cai no fim de uma linha volta um passo e vira inclusivo.
