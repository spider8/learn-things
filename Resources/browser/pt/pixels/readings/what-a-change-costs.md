## Dezesseis milésimos de segundo

Até aqui a página foi montada uma vez, do texto aos pixels. Uma página de verdade não para: um menu abre, um contador muda, um cartão desliza. Cada mudança precisa aparecer na tela, e a tela se redesenha 60 vezes por segundo. São 1000 / 60 = 16,7 milissegundos por **quadro**, e o navegador precisa de uma parte deles para o trabalho dele. O guia de desempenho do Chrome recomenda deixar o seu código em 10. Quem passa do prazo perde o quadro, e o movimento engasga.

Refazer o caminho inteiro a cada mudança seria simples e caro. O que decide o custo é até onde a mudança volta.

## Três caminhos de volta

O caminho tem etapas em ordem: estilo, layout, pintura e, no fim, a **composição**, em que a GPU junta as camadas na tela. Uma mudança entra em uma delas e refaz dali para a frente.

- **Reflow**, ou refazer o layout: `width`, `font-size`, `display` ou um texto novo mudam o tamanho de alguma coisa. O navegador refaz o layout, e depois a pintura e a composição.
- **Repaint**, ou só pintar de novo: `color` e `background-color` mudam a tinta e nenhum tamanho. O layout anterior continua valendo.
- **Só compor**: `transform` e `opacity`, numa caixa que já tem uma camada da GPU, mudam onde a imagem pronta vai parar, ou quanto se vê dela.

```figure change-cost
Cada quadradinho é um resultado do motor do curso para a página do WorldWideWeb, aceso quando a mudança o deixa diferente. Mudar a largura refaz quase tudo; mudar a cor pula o layout; mover com `transform` só recompõe.
```

O WebKit tem um nome para cada caminho. Quando o estilo de um elemento muda, ele compara o velho com o novo e chega a um valor do enum `DifferenceResult`: `Equal`, `RecompositeLayer`, `Repaint`, `Layout` e alguns no meio. É esse valor que diz quais etapas rodam.

Repare no caso do texto. O título cresceu, e só uma das caixas mudou, mas o layout teve de rodar para descobrir isso. O que a figura mostra é o que saiu diferente, e um navegador sempre faz um pouco mais: ele não sabe a resposta antes da conta.

## Sujar e limpar

Um script que muda dez estilos não dispara dez layouts. Cada mudança só **suja** o que tocou: a caixa ganha a marca de que o layout dela está velho, e as caixas em volta ganham a marca de que há algo velho dentro delas. Nada é recalculado nessa hora.

No fim do quadro, o navegador desce da raiz só pelos ramos marcados e refaz o que está neles, uma vez, com todas as mudanças juntas. Uma caixa sem marca, e que recebeu a mesma largura de antes, guarda o resultado antigo. É a ideia do `make`, o programa que recompila só os arquivos que dependem do que mudou.

O estrago anda em duas direções. A largura desce, e mudar a do pai suja os filhos. A altura sobe, e um parágrafo que ganha uma linha empurra todos os irmãos de baixo e estica o pai. Uma caixa com `contain: strict` corta isso, porque promete que nada de dentro muda o tamanho dela.

## Uma pergunta que custa um layout

Esperar o fim do quadro só funciona se ninguém perguntar antes. Se o script muda um estilo e em seguida lê `offsetHeight`, a resposta depende da mudança, e o navegador tem de refazer o layout na hora, no meio do script. É o **layout forçado**. Este laço aumenta cada parágrafo em 10 pixels:

```ts
for (const p of paragrafos) {
  const altura = p.offsetHeight;
  p.style.height = altura + 10 + 'px';
}
```

Cada volta lê e escreve. A leitura da segunda volta encontra o layout sujo pela escrita da primeira, e a da terceira, pela da segunda. São tantos layouts quantos parágrafos. O conserto é separar os dois: ler todas as alturas e só depois escrever.

```ts
const alturas = paragrafos.map(p => p.offsetHeight);
paragrafos.forEach((p, i) => {
  p.style.height = alturas[i] + 10 + 'px';
});
```

```figure forced-layout
Ler depois de escrever obriga o navegador a refazer o layout na hora. Com as leituras antes, as cinco mudanças esperam juntas por um layout só.
```

Medido no WebKit de um Mac com M4 Pro, o primeiro laço levou 20 ms com 1.000 parágrafos, mais que um quadro inteiro, e o segundo levou 2. Com 2.000, foram 70 contra 4. O dobro de parágrafos custou mais que o triplo no primeiro, porque há o dobro de layouts e cada um percorre uma lista duas vezes maior: o custo cresce com o quadrado.

Também forçam o layout `offsetWidth`, `getBoundingClientRect()`, `scrollTop`, `getComputedStyle` quando se lê um tamanho dele, e `focus()`. Nenhum é proibido. O problema é a alternância.

## Por que o curso refaz tudo

O Navegador de bolso não tem marcas. Quando você muda a largura da janela, ele volta ao texto da página e refaz tudo, do tokenizador à pintura. Para a página do WorldWideWeb isso leva 0,6 ms no mesmo Mac, bem dentro do quadro, e deixa cada peça ser uma função simples, que recebe a etapa anterior inteira e devolve a dela.

O preço aparece com o tamanho. Uma página cem vezes maior levaria perto de 60 ms, quase quatro quadros, para cada letra digitada nela. Para não refazer tudo, `layoutBlock` guardaria em cada caixa a largura com que foi chamada e a altura a que chegou, e voltaria na primeira linha quando a largura fosse a mesma e nada dentro estivesse marcado. Boa parte da dificuldade de um motor de verdade está aí: não em calcular o layout, e sim em saber quando o antigo ainda serve.
