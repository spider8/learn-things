## Dos elementos às caixas

O DOM é a página como o autor a escreveu. O layout precisa de outra coisa: uma árvore de **caixas**, cada uma com um lugar e um tamanho. A maioria dos elementos ganha uma caixa, mas as duas árvores não são iguais. Um elemento com `display: none` não ganha caixa nenhuma, e nada dentro dele ganha. Um `<br>` vira uma caixa de um tipo próprio. E o layout às vezes cria caixas que não pertencem a elemento nenhum.

Toda caixa tem as mesmas quatro camadas, de dentro para fora: o **conteúdo**, onde vão o texto ou os filhos; o **preenchimento** (padding), um respiro em volta do conteúdo; a **borda**; e a **margem**, que afasta as outras caixas. O fundo pinta o conteúdo e o preenchimento e passa por baixo da borda, o que só se nota quando ela tem falhas, como uma tracejada. A margem é sempre transparente.

`width` e `height` são o tamanho só do conteúdo. Um `div` com `width: 200px; padding: 10px; border: 5px solid` ocupa 5 + 10 + 200 + 10 + 5 = 230 pixels de largura. Essa é a regra original do CSS, chamada `content-box`. Uma propriedade mais nova, `box-sizing: border-box`, faz a largura incluir o preenchimento e a borda: a mesma caixa ocupa 200, e o conteúdo encolhe para 170. Muitas folhas ligam essa regra para a página inteira, porque com ela uma caixa de `width: 100%` com preenchimento ainda cabe no pai. O curso fica com a regra original.

```figure box-model
As quatro camadas de uma caixa. Mude cada uma e veja a soma: com `content-box`, `width: 200px` ocupa 230; com `border-box`, 200, e quem encolhe é o conteúdo.
```

## Quem manda no arranjo dos filhos

Sem floats nem posicionamento, as caixas se arrumam no **fluxo normal**, e o arranjo dos filhos de um bloco depende do que ele tem dentro. Uma região em que as caixas seguem um mesmo conjunto de regras se chama **contexto de formatação**, e o fluxo normal tem dois.

No **contexto de bloco**, as caixas se empilham de cima para baixo, cada uma tão larga quanto o conteúdo do pai, a menos que diga outra coisa. No **contexto em linha**, as caixas correm da esquerda para a direita dentro de linhas, e as linhas se empilham. Um bloco que só tem blocos arruma os filhos do primeiro jeito, como uma coluna. Um bloco que só tem texto e elementos em linha usa o segundo, e as linhas dele são o assunto da próxima leitura.

Um bloco não pode ter os dois lado a lado. Quando a página os mistura, como em `<div>texto<p>parágrafo</p>mais</div>`, o layout embrulha cada trecho de conteúdo em linha num **bloco anônimo**. O `div` fica com três blocos empilhados: um anônimo com "texto", em `y = 8`, o `p`, em 42, e outro anônimo com "mais", em 76. Um bloco anônimo herda o que o pai passa adiante, a fonte e a cor, e não tem margem, preenchimento nem borda próprios.

A mistura também aparece do lado contrário: um bloco dentro de um elemento em linha, como o cartão inteiro que é um link em `<a>veja <div>cartão</div> aqui</a>`. O CSS 2.1 (§9.2.1.1) manda partir a caixa do `<a>` em duas, uma antes e outra depois do bloco, e cada metade vai para um bloco anônimo. No WebKit esse trecho são três linhas empilhadas, com 54 pixels de altura. O curso não faz essa divisão: nele o `div` fica dentro da linha, e o texto corre todo numa linha só, de 18.

Um bloco pode ainda abrir um contexto de bloco **novo**. As regras lá dentro são as mesmas, mas a fronteira é fechada: as margens dos filhos não saem, e os floats não vazam. `display: flow-root` existe só para isso; `overflow: hidden`, um float e `inline-block` fazem o mesmo de passagem. Flexbox e grid são contextos com outras regras: os filhos deles não se empilham, e as margens não colapsam.

## Para onde vão os espaços

O HTML é cheio de espaços que ninguém quer mostrar: a quebra de linha e a indentação entre `</p>` e `<p>`. O CSS tem uma regra que some com a maior parte deles. Dentro de um bloco de texto, toda sequência de espaços, tabulações e quebras de linha vira um espaço; um espaço logo depois de outro espaço some, mesmo quando os dois estão em elementos diferentes; e os espaços do começo e do fim do bloco também vão embora, assim como os de antes de uma quebra forçada.

Um trecho de conteúdo em linha que só tem espaços, entre dois blocos, não gera bloco anônimo nenhum. Se gerasse, cada quebra de linha entre dois parágrafos viraria uma linha vazia na página.

```figure dom-to-boxes
A árvore da página e a das caixas. Há nós sem caixa, como o espaço entre tags e o `display: none`, e caixas sem nó, as anônimas.
```

## A largura vem do pai, e uma soma tem de fechar

O layout de um bloco anda em duas direções, e a **largura** vem de cima. Ela se mede contra o **bloco contêiner**, que no fluxo normal é a área de conteúdo do bloco em volta. É dele que saem as larguras `auto` e as porcentagens: `width: 50%` dentro de um conteúdo de 744 pixels dá 372.

Sete medidas têm de somar a largura do contêiner (CSS 2.1, §10.3.3): margem esquerda, borda, preenchimento, largura, preenchimento, borda e margem direita. Os valores pedidos quase nunca somam isso, e a regra diz qual deles cede. Numa janela de 800 pixels, o `body` tem 784 de conteúdo, e uma caixa sem borda nem preenchimento dentro dele fica assim:

- `width: auto`: a largura cede e vira 784.
- `width: 300px; margin: 0 auto`: as margens dividem a sobra de 484, com 242 cada uma. A caixa fica no centro, em `x = 250`.
- `width: 300px; margin-left: auto`: a margem da esquerda leva os 484. A caixa encosta à direita, em `x = 492`.
- `width: 300px`, sem `auto`: nenhum valor está livre, e a soma dá 300. A especificação diz que há **restrições demais** e ignora a margem da direita, que passa a valer 484. A caixa fica à esquerda, em `x = 8`.
- `width: 900px; margin: 0 auto`: não cabe. As margens `auto` valem 0, e a caixa começa em `x = 8` e transborda 116 para a direita, em vez de ficar centrada com 58 para cada lado.

```figure width-equation
A soma sempre fecha em 784. Escolha a regra, mude o `width` e veja qual termo cede para isso.
```

## A altura vem dos filhos

A **altura** vem de baixo: um bloco tem a altura dos filhos empilhados, a menos que `height` diga outra coisa. A ordem não tem escolha. Só com a largura se sabe em quantas linhas um texto quebra, e só com as linhas se sabe a altura dele. Por isso o layout desce a árvore com as larguras e volta com as alturas, e a altura de um pai só se conhece depois que todos os filhos estão no lugar.

```figure widths-down-heights-up
A largura de cada caixa sai do pai, na descida; a altura sai dos filhos, na volta. Estreite a janela: mudam as larguras, depois as linhas e só então as alturas.
```

Essa ordem explica por que `height: 100%` parece não funcionar. A altura do pai espera a do filho, e a porcentagem do filho espera a do pai. A especificação corta o círculo: quando a altura do contêiner depende do conteúdo, uma altura em porcentagem vale `auto` (§10.5). Numa janela de 600 pixels de altura, um `div` com `height: 100%` e uma linha de texto fica com 18. Com `height: 100%` também no `html` e no `body`, cada porcentagem tem de onde sair, e ele fica com 600.

Cada caixa é visitada uma vez na descida e uma na volta, e assim o custo do fluxo de bloco cresce na mesma proporção que o número de caixas. Flexbox e tabelas medem os filhos antes de repartir o espaço, às vezes mais de uma vez, e aninhados repetem essa medida a cada nível. É um dos motivos de os motores guardarem o resultado de cada medida.

## Por que as margens colapsam

Parágrafos têm margem em cima e embaixo, `1em` cada uma na folha do navegador. Se dois parágrafos seguidos somassem as margens, o espaço entre eles seria o dobro do espaço acima do primeiro. O CSS evita isso: as margens verticais que se encostam **colapsam** numa só. Duas margens se encostam quando estão no mesmo contexto de bloco e nada fica entre elas, nem uma linha de texto, nem preenchimento, nem borda (CSS 2.1, §8.3.1).

A margem que resulta é a maior positiva somada à mais negativa. Com blocos de 18 pixels de altura e o primeiro em `y = 8`, margens de 20 e 30 dão um vão de 30, e o segundo bloco começa em `y = 56`, não em 76. Com 20 e −10, o vão é de 10. Com −20 e −10, só o −20 conta, e o segundo bloco sobe para `y = 6` e cobre o primeiro.

A conta é sobre o conjunto inteiro das margens que se encostam, porque de par em par ela erra. Com 20, −10 e 30, os dois primeiros dariam 10, e 10 com 30 daria 30; o certo é 30 − 10 = 20. É por isso que um motor carrega dois números enquanto desce a página, a maior positiva e a mais negativa, e só os soma quando chega a hora de pôr o bloco no lugar.

## A margem que escapa do pai

As margens se encostam em mais lugares que entre irmãos. A margem de cima de um pai encosta na do primeiro filho quando nada as separa, e a do filho parece sair do pai. Ponha um filho com `margin-top: 30px` numa `section` sem borda: `body`, `section` e filho começam todos em `y = 30`. É o que acontece quando a margem de um título empurra a seção inteira para baixo, fundo incluído.

Qualquer coisa entre as duas serve de parede. Com `border-top: 1px solid` na `section`, ela volta para `y = 8` e o filho fica em 39, com a margem dentro. `display: flow-root` faz o mesmo sem gastar o pixel, porque margens não atravessam a fronteira de um contexto: a `section` em 8, o filho em 38. O mesmo vale para a margem de baixo e o último filho, quando a altura do pai é `auto`.

Um bloco **vazio**, sem conteúdo, borda, preenchimento nem altura, deixa as próprias margens de cima e de baixo se encostarem, e as dos dois lados colapsam através dele. Um vazio com margens de 10 e 40, entre um bloco com 20 embaixo e outro com 30 em cima, junta as quatro numa só, de 40.

```figure margin-collapse
Margens que se encostam viram uma só. Ponha 1 pixel de borda no pai e a margem do filho deixa de escapar.
```

O elemento raiz é a exceção: as margens do `html` nunca colapsam com as dos filhos. Margens horizontais nunca colapsam.

## O que o curso deixa de fora

Os floats, que tiram uma caixa do fluxo e deixam o texto contorná-la, e o posicionamento (`relative`, `absolute`, `fixed`, `sticky`). Flexbox e grid, com os contextos e os algoritmos deles. `min-width`, `max-width`, `overflow`, `box-sizing` e `flow-root`. A divisão de um elemento em linha em volta de um bloco. Cada um muda onde as caixas vão parar, mas nenhum muda a forma do trabalho: montar a árvore de caixas, descer com as larguras, subir com as alturas.
