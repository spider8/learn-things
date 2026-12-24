# Trechos
concept: de um movimento ao texto em que um operador trabalha: exclusivo, inclusivo, por linha, e os dois ajustes do Vim
role: onde um comando termina

Um operador trabalha no texto entre o cursor e aonde o movimento vai, mas "entre" precisa de uma resposta precisa, e o tipo do movimento a dá. Um movimento **exclusivo** deixa o fim de fora: `dw` apaga até o começo da próxima palavra, sem incluí-lo. Um movimento **inclusivo** pega o último caractere: `de` apaga o fim da palavra também. Um movimento **por linha** pega linhas inteiras, esteja o cursor onde estiver nelas: `dj` apaga esta linha e a próxima.

Escreva `operatorRange(doc, from, m, op)`, em que `m` é o movimento e `op` é `'d'`, `'c'` ou `'y'`. Ordene as duas pontas primeiro, já que `db` anda para trás. Devolva `{ kind: 'lines', first, last, start }` para linhas inteiras, ou `{ kind: 'chars', start, end }` com o `end` de fora, como no `slice`. O `end` de um movimento inclusivo é uma coluna depois do último caractere dele. Numa linha vazia não há último caractere, e um movimento inclusivo que fica nela, como em `d$`, dá um trecho vazio, com o `end` igual ao `start`. `start` é a ponta de antes, e é onde o cursor vai depois de um `y`.

O Vim ajusta dois casos. O primeiro está no `:help exclusive`: um movimento exclusivo que termina na **coluna 0 de uma linha seguinte** para no fim da linha de cima, e a quebra não é apagada. É o que acontece com `db` na coluna 0: ele apaga a palavra da linha de cima, e as duas linhas continuam separadas. Se o trecho também começa no primeiro não branco ou antes, ele vira por linha, e é assim que `dw` numa linha vazia leva a linha inteira. O segundo é a regra do Vi, no `:help d`: um `d` que atravessa várias linhas, começa no primeiro não branco ou antes e termina no fim de uma linha (ou com só brancos depois) apaga as linhas inteiras.

Nenhum dos dois é o que segura o `dw` na última palavra de uma linha. Esse movimento nem chega à linha de baixo: com um operador esperando, a caminhada da peça 9 para no fim da linha.

Um trecho exclusivo sem nada dentro, com o cursor e o fim no mesmo lugar, não é trecho nenhum: devolva `null`, e nada é apagado (o `c` ainda entra no modo Inserção). Isso acontece com `dh` na coluna 0.

O que vem pronto para esta peça:

```ts
type Range =
  | { kind: 'chars';
      start: Pos; end: Pos }
  | { kind: 'lines';
      first: number; last: number;
      start: Pos };
```

- `before(a, b)` e `samePos(a, b)` comparam duas posições.
- `doc.firstNonBlank(row)`, `doc.lineLength(row)` e `doc.line(row)`, como na peça 6.
- `Pos` e `Motion` são os da peça 6.

## Hints
- `before(a, b)` e `samePos(a, b)` comparam posições; troque as pontas quando o movimento andou para trás.
- "Começa no primeiro não branco ou antes" é `start.col <= doc.firstNonBlank(start.row)`; calcule antes de mudar qualquer coisa.
- Na regra da coluna 0, o fim vira `{ row: end.row - 1, col: doc.lineLength(end.row - 1) }`.
- Num fim inclusivo, `end.col + 1`, mas nunca depois de `doc.lineLength(end.row)`: um movimento inclusivo numa linha vazia não pega nada.
- Na regra do Vi, teste o resto da linha do fim com `/^[ \t]*$/.test(doc.line(end.row).slice(end.col))`, e só quando `op` é `'d'`.

## Reading: Exclusivo, inclusivo, por linha
Todo movimento do Vim tem um dos três tipos, e o `:help motion.txt` diz qual: `w` exclusivo, `e` inclusivo, `j` por linha. O tipo é uma propriedade do movimento, e não do operador, e é isso que deixa qualquer operador aceitar qualquer movimento.

Os dois ajustes existem porque a regra pura dá respostas que as pessoas não querem. Sem o primeiro, `db` no começo de uma linha apagaria a quebra e puxaria a linha para cima. Sem a regra do Vi, `d3w` no começo de `um dois`, com `tres` na linha seguinte e mais texto depois, deixaria uma linha vazia no lugar das duas. Os dois vêm do Vi, e o `o_v`, que força um tipo, existe para quando eles atrapalham.

O último teste desta peça roda casos de operadores gravados do Vim de verdade, e cada um desses ajustes aparece neles.

## Rules
- Exclusivo deixa o fim de fora; inclusivo o pega; por linha pega linhas inteiras.
- As pontas ficam em ordem: `start` é a de antes.
- Um trecho exclusivo que termina na coluna 0 de uma linha seguinte termina no fim da linha de cima, e vira por linha se começa no recuo.
- Um `d` em várias linhas do recuo até o fim de uma linha pega as linhas inteiras.
- Um trecho exclusivo vazio é `null`.
