# Operadores
concept: d c y e p P: mudar um trecho, encher o registrador, e colar de volta
role: os verbos

Com o trecho da peça anterior, os operadores são curtos. `d` apaga o trecho, `c` também apaga e o editor entra no modo Inserção, e `y` não muda nada. Os três põem o que o trecho tinha no **registrador sem nome**, com um indicador que diz se eram caracteres ou linhas inteiras: `{ text, linewise }`. `p` e `P` colam o registrador de volta.

Escreva `applyOperator(doc, op, range)`, que devolve o cursor e o registrador. Para caracteres, o texto é `slice(start, end)` e o cursor vai para `start`. Para linhas, o texto são as linhas com uma quebra depois de cada uma, `'um\n'` para uma linha, e apagá-las leva as quebras delas também: a linha de depois sobe, ou, nas últimas linhas do arquivo, vai embora a quebra de antes delas. O cursor vai para o primeiro não branco da linha que fica no lugar delas. O `cc` apaga o texto das linhas mas deixa uma linha vazia para digitar. O `y` de linhas deixa o cursor onde o trecho começava.

Dois casos de borda vêm do Vim. Num buffer vazio `d` e `c` não fazem nada e devolvem `register: null`, o que deixa o registrador como estava. E um trecho inclusivo numa linha vazia não tem caractere nenhum: `d` não faz nada (`null`), enquanto `c` e `y` pegam o texto vazio.

Depois, `put(doc, cursor, register, above, count)`. O texto é o registrador repetido `count` vezes. Linhas vão para baixo da linha do cursor com `p` e para cima com `P`, e o cursor vai para o primeiro não branco da primeira linha colada. Caracteres vão depois do cursor com `p` e antes dele com `P`; numa linha vazia, na coluna 0 dos dois jeitos. O cursor termina no último caractere colado, a não ser que o texto atravesse linhas, e aí ele fica no começo do que foi colado. Um registrador vazio não cola nada.

O que vem pronto para esta peça:

```ts
type Register = {
  text: string; linewise: boolean;
};
```

- `doc.length`: quantos caracteres o texto tem. `doc.lineCount()`: quantas linhas.
- `doc.offset(pos)`, `doc.lineStart(row)` e `doc.lineEnd(row)`, como na peça 7.
- `doc.buffer.slice(from, to)`: o texto entre duas posições, com `to` de fora.
- `doc.insert(at, text)` e `doc.delete(from, to)`, como na peça 7.
- `firstNonBlankFixed(doc, row)`: a coluna do primeiro não branco, ou a do último caractere numa linha só de brancos.
- `Pos` é o da peça 6, e `Range` o da peça 12.

## Hints
- `doc.lineStart(row)` e `doc.lineEnd(row)` dão as posições de uma linha sem a quebra dela; `doc.buffer.slice(from, to)` lê o texto entre posições.
- Para apagar as linhas de `first` a `last` com as quebras: se há uma linha depois delas, apague até `doc.lineStart(last + 1)`; senão, se há uma antes, apague a partir de `doc.lineEnd(first - 1)`; senão, só o texto delas, o que deixa uma linha vazia.
- O cursor depois do `dd` e depois de colar linhas vem do `firstNonBlankFixed`, chamado com a linha em que ele fica depois de o texto mudar.
- Colar linhas depois da última linha: insira em `doc.length` uma quebra seguida do texto sem a última quebra dele.

## Reading: Um registrador
O Vim tem dezenas de registradores: `"a` a `"z` para você dar nome, `"0` com a última cópia, `"1` a `"9` com as últimas remoções de uma linha ou mais (as menores vão para o `"-`), `"+` para a área de transferência do sistema. Todos funcionam do mesmo jeito, e o registrador sem nome `""` é o que todo `d`, `c`, `y` e `p` usa se ninguém disser outro. Este curso fica só com ele.

O indicador `linewise` é o que faz `ddp` trocar duas linhas e `yyP` duplicar uma: um registrador de linhas é colado como linhas, entre duas linhas, seja qual for a coluna do cursor. Um registrador de caracteres é colado dentro da linha.

`x`, `X`, `D`, `C`, `s`, `S` e `Y` são todos `d`, `c` ou `y` com um movimento fixo, de que o leitor de comandos da peça 11 cuida, então vêm de graça.

## Rules
- `d` apaga, `c` apaga e entra no modo Inserção, `y` só copia; os três enchem o registrador.
- Linhas vão para o registrador com uma quebra depois de cada uma, e são apagadas com as quebras delas.
- `cc` deixa uma linha vazia; `dd` leva o cursor ao primeiro não branco da linha que fica no lugar.
- `p` cola depois (linhas embaixo), `P` antes (linhas em cima); a contagem repete o texto.
- Um buffer vazio nunca muda com `d` ou `c`, e um registrador vazio não cola nada.
