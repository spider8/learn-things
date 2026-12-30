# Gap buffer
concept: um array só, com um buraco onde se digita, para digitar não custar nada
role: o buffer do Emacs

Inserir no meio de uma string copia tudo o que vem depois. Digitar um parágrafo no meio de um arquivo longo copiaria o resto do arquivo uma vez por tecla. Um **gap buffer** guarda um trecho vazio, o buraco, bem onde as edições acontecem: digitar preenche o buraco uma célula por vez, e o resto do texto não se mexe.

`chars` guarda o texto e o buraco num array só, uma unidade da string por célula: um emoji, de `length` 2, ocupa duas células. O buraco vai de `gapStart` até `gapEnd`, sem o fim, e as células dele guardam `''`. Um buffer novo tem o buraco depois do texto, com `capacity` células. `moveGap(at)` move o buraco para ele começar em `at`: os caracteres que estão no caminho são copiados para o outro lado dele, um a um. `insert` move o buraco e o preenche. `delete` move o buraco para `from` e o alarga por cima dos caracteres apagados, sem copiar nada.

Quando o buraco é pequeno demais para uma inserção, o array precisa crescer, e crescer **em proporção**: no mínimo dobrar, e mais quando só o texto inserido já é maior do que isso, para que digitar um texto longo copie cada caractere só um número fixo de vezes, na média. `length` e `slice` pulam o buraco: a posição `i` do texto é `chars[i]` antes do buraco e `chars[i + tamanho do buraco]` depois dele.

Os testes desenham o array com o buraco sombreado, depois de cada passo.

## Hints
- `length` é `chars.length` menos o tamanho do buraco, `gapEnd - gapStart`.
- Para mover o buraco uma célula à esquerda: `gapStart--`, `gapEnd--`, e o caractere no novo `gapStart` vai para o novo `gapEnd`. Para a direita, o contrário. Repita até `gapStart` ser `at`.
- Com o buraco cheio, `gapStart` e `gapEnd` são a mesma célula. Esvazie a célula de onde o caractere sai antes de escrevê-lo no lugar novo, ou você o apaga.
- Para crescer, refaça `chars` como a parte antes de `gapEnd`, depois as células vazias novas, depois a parte a partir de `gapEnd`, e some as células novas ao `gapEnd`.
- `text.split('')` corta a string unidade por unidade; `for (const ch of text)` e `Array.from` cortam por code point e dariam uma célula só a um emoji.
- No `slice`, o tamanho do buraco é o mesmo para toda posição: calcule uma vez só.

## Reading: Onde você digita a seguir
Um gap buffer aposta na proximidade: a próxima edição vai ser perto da última. Isso quase sempre vale quando uma pessoa digita. O Emacs guarda o texto num gap buffer desde os anos 1980, e muitos outros editores também.

Mover o cursor não custa nada, porque o buraco só se move quando uma edição acontece noutro lugar, e aí custa a distância. Um localizar e substituir no arquivo inteiro move o buraco de um achado ao seguinte, uma vez.

O que um gap buffer não responde é onde começa a linha 500: isso ainda pede percorrer o texto contando quebras. A quarta peça resolve isso para qualquer estrutura.

O array de strings desta peça é bom de ler e caro de guardar. Cada célula gasta 8 bytes só para dizer que letra está nela, então 1 MB de texto ocupa uns 8 MB. O Emacs faz a mesma coisa com um array de bytes: o buraco, as duas marcas e as contas são iguais, e cada letra sem acento ocupa um byte.

## Rules
- O buraco vai de `chars[gapStart]` até `chars[gapEnd - 1]`, e as células dele guardam `''`.
- Toda edição acontece no buraco: mova-o antes.
- `delete` só alarga o buraco.
- Um buraco cheio faz o array no mínimo dobrar.
