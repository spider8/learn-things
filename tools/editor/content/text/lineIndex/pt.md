# Índice das linhas
concept: onde cada linha começa, atualizado a cada edição em vez de contado de novo
role: linhas sobre qualquer buffer

Um gap buffer e uma piece table guardam o texto como uma sequência só, mas o editor pensa em linhas: o cursor é uma linha e uma coluna, e `j` vai para a próxima linha. Contar quebras desde o começo a cada tecla deixaria o cursor mais lento quanto mais para baixo no arquivo ele estivesse. O **índice das linhas** guarda o começo de cada linha num array ordenado, `starts`, e o conserta a cada edição.

Em `'um\ndois\n\ntres'`, `starts` é `[0, 3, 8, 9]`: a linha 0 começa em 0, e cada quebra começa uma linha logo depois dela. Escreva `count`, `start(row)` e `rowOf(offset)`, que diz em que linha cai uma posição. `rowOf` precisa ser uma **busca binária**: o array está ordenado, e um teste conta quantas vezes ela lê o array em cem mil linhas.

Depois, as edições. Um `insert` em `at` empurra o começo de toda linha depois da linha de `at` pelo tamanho inserido, e cada quebra no texto inserido acrescenta um começo. Um `delete` de `from` a `to` tira as linhas cujo começo cai no trecho apagado, porque elas perderam a quebra que vinha antes, e puxa de volta os começos depois dele.

O editor guarda um índice das linhas ao lado do buffer em que roda, seja qual for, e depois desta peça o cursor anda pelo seu índice.

## Hints
- No construtor, ponha `i + 1` para cada `'\n'` na posição `i`.
- Em `rowOf`, guarde `lo` e `hi` sobre as linhas. A resposta é a última linha cujo começo está na posição ou antes dela: se `starts[mid] <= offset`, a resposta é `mid` ou depois.
- Em `insert`, calcule a linha de `at` antes de mudar qualquer coisa. Empurre as linhas depois dela, e então faça o `splice` dos começos novos logo depois dessa linha: eles já estão em ordem.
- Em `delete`, as linhas que somem são as que começam depois de `from` e no máximo em `to`.

## Reading: Duas perguntas, um array
Todo movimento faz uma de duas perguntas: onde esta linha começa, e em que linha está esta posição. Com `starts`, a primeira é ler o array e a segunda uma busca binária, umas 17 comparações para cem mil linhas.

Atualizar o array a cada edição ainda custa uma passada pelas linhas depois da edição. O VS Code evita até isso guardando a contagem de linhas dentro dos nós da árvore de pedaços dele. O Vim guarda as linhas em blocos, arrumados numa árvore também, e pula para uma linha sem contar.

Para este curso um array ordenado basta: é simples de conferir, e os testes podem compará-lo depois de cada edição.

## Rules
- `starts[0]` é sempre 0, e `starts` está sempre em ordem.
- `rowOf` é uma busca binária pelo último começo na posição ou antes dela.
- Uma inserção empurra os começos seguintes e acrescenta um por quebra.
- Uma remoção tira os começos de dentro do trecho apagado e puxa os seguintes de volta.
