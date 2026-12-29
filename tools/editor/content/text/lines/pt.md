# Linhas
concept: o texto guardado como um array de linhas, a estrutura mais simples que um editor pode usar
role: o primeiro buffer

Um editor lê um arquivo para a memória, muda o texto lá, e grava de volta. Antes de qualquer tecla fazer alguma coisa, duas coisas precisam valer: abrir um arquivo e gravar sem mudar nada devolve o mesmo texto, com ou sem a quebra do fim, e toda edição cai onde o cursor diz.

Comece pelo arquivo, que chega aqui já decodificado numa string: os bytes ficam com quem lê e grava no disco. `openText` o separa em texto e num indicador que diz se ele terminava com uma quebra de linha, e `saveText` junta os dois de volta. Um arquivo vazio, um arquivo sem quebra no fim e um arquivo que é só um `\n` precisam sobreviver à ida e à volta.

Depois o buffer. `LineBuffer` guarda o texto como um array de strings, uma por linha, sem as quebras: `'um\ndois'` vira `['um', 'dois']`, e o texto vazio é `['']`, uma linha vazia. As posições contam o texto do jeito que o `slice` de uma string conta: cada quebra vale um caractere. Escreva `length`, `slice(from, to)`, `insert(at, text)` e `delete(from, to)`. Uma inserção com quebra divide a linha, e uma remoção que atravessa uma quebra junta duas linhas.

Toda estrutura desta parte segue esse mesmo contrato, e por isso o editor roda em qualquer uma delas. O último teste roda o editor inteiro no seu `LineBuffer`, com os casos de operadores e de modo Inserção que o Vim rodou.

## Hints
- Em `openText`, `content.endsWith('\n')` decide, e `content.slice(0, -1)` tira o último caractere.
- Ache primeiro a linha e a coluna de uma posição: percorra as linhas subtraindo `line.length + 1` (a linha e a quebra dela) enquanto a posição passar do fim da linha. Todo método precisa disso.
- Em `insert`, monte o texto novo da linha (`antes + text + depois`) e divida em `'\n'`. `splice(row, 1, ...partes)` põe uma linha ou várias no lugar da antiga.
- Em `delete`, a linha de `from` e a linha de `to` viram uma: o começo da primeira mais o fim da última. O `splice` tira as linhas do meio.

## Reading: Por que linhas primeiro
A maioria dos editores simples guarda um array de linhas, e o Kilo também, o editor de mil linhas em C de onde este curso tira o laço: um array de linhas, cada uma com os caracteres dela. Desenhar a tela é fácil, porque a tela também é feita de linhas. Descer é `row + 1`.

O custo aparece nas linhas longas e nas edições que atravessam linhas. Digitar uma letra refaz a string da linha dela, o que vai bem numa linha de 80 caracteres e mal numa linha só de um megabyte. Juntar duas linhas move no array todas as linhas que vêm depois.

As duas próximas peças guardam o texto numa sequência só, e as linhas viram uma pergunta que a quarta peça responde: onde começa a linha mil?

## Rules
- `openText` e `saveText` desfazem um ao outro: nenhum caractere some ou sobra.
- O texto vazio é uma linha vazia.
- Uma quebra vale uma posição, entre duas linhas.
- `insert` divide as linhas nas quebras dele; `delete` junta as linhas das pontas.
