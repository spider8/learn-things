## Dos elementos às caixas

O DOM é a página como o autor a escreveu. O layout precisa de outra coisa: uma árvore de **caixas**, cada uma com um lugar e um tamanho. A maioria dos elementos ganha uma caixa, mas as duas árvores não são iguais. Um elemento com `display: none` não ganha caixa nenhuma, e nada dentro dele ganha. Um `<br>` vira uma caixa de um tipo próprio. E o layout às vezes cria caixas que não pertencem a elemento nenhum.

Toda caixa tem as mesmas quatro camadas, de dentro para fora: o **conteúdo**, onde vão o texto ou os filhos; o **preenchimento** (padding), que leva o fundo; a **borda**; e a **margem**, que é transparente e afasta as outras caixas. `width` e `height` são o tamanho só do conteúdo, e assim um `div` com `width: 200px; padding: 10px; border: 5px solid` ocupa 230 pixels de largura. Essa era a regra do CSS1, e quando ela confundiu gente demais o CSS3 acrescentou `box-sizing: border-box`, para a largura incluir o preenchimento e a borda. O curso fica com a regra original.

## O fluxo normal

Sem floats nem posicionamento, as caixas se arrumam no **fluxo normal**, e nele só há duas direções. Caixas de **bloco** se empilham de cima para baixo, cada uma tão larga quanto o conteúdo do pai, a menos que diga outra coisa. Caixas **em linha** correm da esquerda para a direita dentro de linhas, e as linhas se empilham dentro do bloco.

Um bloco que só tem conteúdo em linha é um bloco de texto, e as linhas dele são a próxima peça do curso. Um bloco que só tem blocos é uma coluna deles. Um bloco não pode ter os dois lado a lado, e por isso, quando a página os mistura, como em `<div>texto<p>parágrafo</p>mais</div>`, o layout embrulha cada trecho de conteúdo em linha num **bloco anônimo**. O `div` fica então com três blocos: um anônimo com "texto", o `p` e outro anônimo com "mais". Um bloco anônimo herda o que o pai passa adiante, a fonte e a cor, e não tem margem, preenchimento nem borda próprios.

## Para onde vão os espaços

O HTML é cheio de espaços que ninguém quer mostrar: a quebra de linha e a indentação entre `</p>` e `<p>`. O CSS tem uma regra que some com a maior parte deles. Dentro de um bloco de texto, toda sequência de espaços, tabulações e quebras de linha vira um espaço; um espaço logo depois de outro espaço some, mesmo quando os dois estão em elementos diferentes; e os espaços do começo e do fim do bloco também vão embora, assim como os de antes de uma quebra forçada. Um trecho de conteúdo em linha que só tem espaços, entre dois blocos, não gera bloco anônimo nenhum.

## Larguras descem, alturas sobem

O layout de um bloco anda em duas direções ao mesmo tempo. A **largura** vem de cima: um bloco com `width: auto` pega a largura do conteúdo do pai, menos as próprias margens, bordas e preenchimento. Um bloco com largura fixa deixa uma sobra, e as margens `auto` dividem essa sobra, e é assim que `margin: 0 auto` centraliza um bloco.

A **altura** vem de baixo: um bloco tem a altura dos filhos empilhados, a menos que `height` diga outra coisa. Por isso o layout desce a árvore com as larguras e volta com as alturas, e a altura de um pai só se sabe depois que todos os filhos estão no lugar.

## Por que as margens colapsam

Parágrafos têm margem em cima e embaixo, `1em` cada uma na folha do navegador. Se dois parágrafos seguidos somassem as margens, o espaço entre eles seria o dobro do espaço acima do primeiro. A tipografia quer um espaço de parágrafo só, e por isso o CSS faz as margens verticais que se encostam **colapsarem** numa só: vence a maior. Com margens negativas, somam-se a maior positiva e a mais negativa.

As margens se encostam em mais lugares que entre irmãos. A margem de cima de um pai encosta na margem de cima do primeiro filho quando nada as separa: nem borda, nem preenchimento, nem texto antes do filho. Aí as duas colapsam, e a margem do filho parece sair do pai, uma surpresa clássica quando a margem de um título empurra a seção inteira para baixo. O mesmo vale para a margem de baixo e o último filho, quando a altura do pai é `auto`. Um bloco **vazio**, sem conteúdo, borda, preenchimento nem altura, deixa as próprias margens de cima e de baixo se encostarem, e as margens dos dois lados colapsam através dele.

O elemento raiz é a exceção: as margens do `html` nunca colapsam com as dos filhos. Margens horizontais nunca colapsam.

## O que o curso deixa de fora

Os floats, que tiram uma caixa do fluxo e deixam o texto contorná-la, e o posicionamento (`relative`, `absolute`, `fixed`, `sticky`). Flexbox e grid, contextos de formatação mais novos, com algoritmos próprios. `min-width`, `max-width`, `overflow` e `box-sizing`. Cada um muda onde as caixas vão parar, mas nenhum muda a forma do trabalho: montar a árvore de caixas, descer com as larguras, subir com as alturas.
