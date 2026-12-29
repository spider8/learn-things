# Cursor
concept: h j k l 0 ^ $ gg G, a coluna desejada, e onde o cursor pode ficar
role: os primeiros movimentos

No modo Normal o cursor fica **sobre** um caractere, nunca depois do último: em `abc` ele pode estar na coluna 0, 1 ou 2, e numa linha vazia só na coluna 0. Todo movimento mantém isso, e todo movimento responde do mesmo jeito: aonde o cursor vai, e que tipo de trecho ele cobre se houver um operador esperando. Os tipos importam a partir da parte 3; aqui, `h l 0 ^` são `exclusive`, `$` é `inclusive`, e `j k gg G` são `linewise`.

Escreva `cursorMotion(doc, pos, m)`. `m.key` é o movimento, `m.count` a contagem digitada antes dele (`null` quando não há), `m.want` a coluna desejada e `m.op` o operador que espera, se houver. Devolva `{ to, kind, want, ok: true }`, ou `null` quando o movimento não pode andar: `h` na coluna 0, `l` no último caractere, `j` na última linha, `k` na primeira, e `$` com contagem maior que 1 na última linha. Uma contagem anda tantas vezes, até onde der: `5l` perto do fim da linha para no último caractere.

A **coluna desejada** é o que faz `j` passar por uma linha curta e voltar à mesma coluna: descer da coluna 4 por `ab` cai na coluna 1, mas o `j` seguinte volta à coluna 4. `j` e `k` mantêm `m.want` e caem nela ou no último caractere da linha; todo outro movimento faz da própria coluna a nova desejada, menos o `$`, que pede o fim da linha seja qual for o tamanho dela: o `want` dele é `Infinity`. `0` vai para a coluna 0, `^` para o primeiro caractere que não é espaço nem tabulação (numa linha só de brancos, o último caractere), e `$` para o último caractere, com a contagem descendo linhas antes (`2$`). `gg` e `G` vão para a primeira e a última linha, ou para a linha da contagem, no primeiro não branco.

Um operador muda duas respostas. `dl` no último caractere ainda precisa pegá-lo, então com um operador o `l` para ali como `inclusive` em vez de falhar; e `dh` na coluna 0 não faz nada sem ser um erro, então o `h` devolve um movimento que não anda. O `dd`, o `cc` e o `yy` não passam por esta peça: o movimento de linha deles, que o Vim chama de `_`, vem pronto com o editor.

O que vem pronto para esta peça:

```ts
type Pos = { row: number; col: number };
type Kind =
  | 'exclusive'
  | 'inclusive'
  | 'linewise';
type Motion = {
  to: Pos; kind: Kind;
  want: number; ok: boolean;
};
type MotionContext = {
  key: string;
  count: number | null;
  want: number;
  op: string | null;
  arg: string | null;
  last: { key: string; ch: string }
    | null;
};
```

- `row` e `col` contam de 0. `arg` e `last` são para as buscas da peça 10: aqui chegam `null`.
- `doc.lineCount()`: quantas linhas o texto tem.
- `doc.line(row)`: o texto da linha, sem a quebra.
- `doc.lineLength(row)`: o tamanho da linha.
- `doc.firstNonBlank(row)`: a coluna do primeiro caractere que não é espaço nem tabulação; numa linha só de brancos, o tamanho dela.

## Hints
- `doc.lineLength(row)`, `doc.lineCount()` e `doc.firstNonBlank(row)` respondem a toda pergunta aqui. O último caractere de uma linha é `lineLength - 1`, e uma linha vazia não tem nenhum: limite a 0.
- Em `j` e `k`, a coluna é `Math.min(want, lineLength - 1)`, no mínimo 0, e o `want` devolvido é o `m.want` sem mudança.
- O `firstNonBlank` de uma linha só de espaços é o tamanho dela: limite ao último caractere, como o Vim faz.
- Com contagem, `G` vai para a linha `count - 1`, mas nunca depois da última.

## Reading: Um cursor que se lembra
O Vim guarda a coluna desejada num campo chamado `w_curswant`, e todo movimento ou a mantém ou a muda. Sem ela, descer por uma linha em branco deixaria o cursor preso na coluna 0 pelo resto do arquivo. O Vim a mede na tela, e esta peça conta caracteres: numa linha com tabulação, o `j` dele cai em outro lugar.

A coluna infinita do `$` vem do próprio Vim: depois de `$`, o `j` vai para o fim de toda linha em que cair, curta ou longa. Experimente no Editor de bolso, no texto de exemplo.

Os tipos na resposta são o que vai deixar um `d` só funcionar com todo movimento na parte 3. `dj` apaga duas linhas inteiras porque `j` é por linha, e `d$` leva o último caractere porque `$` é inclusivo.

## Rules
- No modo Normal o cursor fica sobre um caractere, e na coluna 0 de uma linha vazia.
- Um movimento que não pode andar devolve `null`; uma contagem anda até onde der.
- `j` e `k` mantêm a coluna desejada; os outros movimentos a mudam, e o `$` a põe em `Infinity`.
- `h l 0 ^` são exclusivos, `$` é inclusivo, `j k gg G` são por linha.
- Com um operador, `l` no último caractere é inclusivo, e `h` na coluna 0 não falha.
