<h1 align="center">Projeção 3D do zero</h1>

<p align="center"><em>de um ponto na tela vazia a uma placa que você orbita</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso em que você escreve em TypeScript, peça por peça, um pequeno motor que transforma pontos 3D em desenhos SVG:<br>
a vista isométrica, a caixa e as faces que aparecem, a luz, a câmera, a perspectiva, o recorte e um sinal que atravessa uma placa.<br>
Cada etapa começa com algo para ver e uma aposta para fazer, e só dá nome à técnica depois da conta.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
  <img src="https://img.shields.io/badge/sa%C3%ADda-SVG-FFB13B?logo=svg&logoColor=white" alt="Saída em SVG">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![Projetor de bolso: uma placa com CPU e RAM na vista isométrica, os controles de câmera e de luz embaixo e as contas do vértice escolhido no painel da direita](../../screenshots/pt-BR/projection.png)

## O que tem dentro

- **13 checkpoints em cinco partes, com 125 testes.** São 31 funções ao todo, de `toPanel` a `signal`, escritas dentro do app. As peças que você ainda não escreveu são as de referência, então toda cena funciona desde o primeiro minuto.
- **Um percurso guiado**, com uma cena por checkpoint: marcar um ponto, inclinar os eixos, erguer uma caixa, girar a luz, andar em volta com a câmera. Cada etapa tem uma aposta para fazer antes de mexer nos controles, e a conta com os números que você escolheu.
- **Projetor de bolso:** a placa pronta, com CPU, RAM e o sinal entre as duas. Orbite, clique num vértice ou numa face para seguir os números, troque peças e exporte o quadro em SVG.
- **Do mapa ao globo:** quatro estágios, abertos na etapa da câmera, que reaproveitam as suas peças numa esfera.
- **17 capítulos** que explicam o porquê com contas feitas passo a passo, de *Um ponto são dois números* a *Um sinal que depende só do relógio*.
- **44 figuras** nos capítulos: gire um ponto e leia os senos e cossenos, chegue perto ou estreite o campo de visão, corte uma face no plano próximo, preencha um buffer de profundidade pixel a pixel.
- **101 respostas erradas:** erros plausíveis, cada um pego por pelo menos um teste, nos dois idiomas.
- **Inglês e português do Brasil:** enunciados, dicas, testes, capítulos e apostas existem nos dois.

Não é preciso saber álgebra linear para começar. A matriz só ganha nome na etapa 5, depois de cada um dos seis pesos dela ter sido uma seta na tela.

## As peças

As peças de depois usam as de antes: `isoToScreen` chama `projectIso` e `subtract`, o recorte chama `lerp`, e o sinal chama `lerpPoint` e `lengthOf`. A cena é uma só e vai crescendo, então cada peça tem uma prova na tela:

| # | Peça | O que você escreve | A prova na tela |
| --- | --- | --- | --- |
| 1 | `toPanel`, `toDrawing` | encaixar um desenho de 640 × 400 num painel de qualquer tamanho, e levar um clique de volta ao desenho | o anel da ida e volta cai sobre P com qualquer tamanho de janela |
| 2 | `subtract`, `lengthOf` | o passo de um ponto a outro e o comprimento dele | o passo para o lado, o vertical e o segmento |
| 3 | `lerp`, `lerpPoint` | a posição entre dois valores em qualquer instante | P vai de A até B pela barra e pelo relógio, e volta |
| 4 | `radians`, `direction` | um passo de comprimento 1 em qualquer ângulo | com os eixos do chão a 30°, os três vãos marcam 120° |
| 5 | `projectIso`, `isoToScreen` | um ponto do mundo, com três números, até um ponto da tela | (40, 40, 15) cai em (0, 25): os passos de X e de Y para os lados se cancelam |
| 6 | `square`, `ringEdges` | os cantos de um quadrado no chão e a ordem que os liga | o losango fecha; trocar dois índices cruza o contorno |
| 7 | `box` | oito cantos e seis faces por índices | com altura 0 a tampa cai sobre a base; erguida, a caixa tem doze arestas |
| 8 | `dot`, `cross`, `faceNormal`, `isFacing`, `paintOrder` | quais faces olham para o olho, e a ordem de pintar as partes | sobram nove arestas, e a barra dividida em quatro deixa de cobrir o cubo |
| 9 | `normalize`, `shade` | o tom de uma face pelo ângulo da luz | girar a luz muda os tons; girar a vista não muda nenhum |
| 10 | `cameraBasis`, `toCamera`, `sphere` | quem olha, em três direções, e cada ponto como essa câmera o vê | a 45° e 35,264° a caixa cai sobre o contorno tracejado da isométrica |
| 11 | `focalLength`, `projectOrtho`, `projectPerspective` | do espaço da câmera à tela, com ou sem profundidade | a caixa duas vezes mais longe fica com a metade do tamanho |
| 12 | `clipSegment`, `clipPolygon` | cortar arestas e faces no plano próximo, antes de dividir | a aresta termina no plano, e a face ganha um canto |
| 13 | `pathLength`, `pointAt`, `signal` | a posição do sinal em qualquer segundo, e o chip que ele acende | a RAM acende em 4,28 s com qualquer câmera |

## Visão geral

O curso abre no mapa do seu projetor: as treze peças nas cinco partes, cada uma marcada como sua, começada ou ainda a de referência. Acima do mapa, um cartão leva ao primeiro capítulo por ler ou à próxima peça; abaixo dele ficam o percurso guiado, na etapa em que você parou, as cinco partes e o Projetor de bolso. Escolher uma peça mostra, no painel da direita, o que você escreve nela, o capítulo, quantos testes passam e um botão que abre a etapa dela no percurso guiado.

![Visão geral: o mapa das treze peças em cinco partes, os cartões que começam o curso acima dele e a peça escolhida no painel](../../screenshots/pt-BR/courses/projection/overview.png)

## O percurso guiado

Toda etapa segue a mesma ordem: um problema que se vê no desenho, uma aposta, os controles para conferir, a conta com os seus números e só então o nome da técnica e a função a escrever. **Escrever a peça** abre o checkpoint, e **Ler a explicação**, o capítulo dele.

![Etapa 5 do percurso guiado: a seta X levando o ponto até P, o cartão de aposta à espera da resposta e, no painel, a soma que leva o ponto à tela](../../screenshots/pt-BR/courses/projection/path.png)

A altura que você dá à caixa na etapa 7 acompanha a caixa na luz da etapa 9 e na câmera da etapa 10. Duas miniaturas nos cantos da etapa da câmera mostram a cena de cima, com o olho e a direção para onde ele olha, e de lado, com a elevação.

![Etapa 10: a caixa com luz vista pela câmera, as miniaturas de cima e de lado, e o painel com o olho, os três produtos escalares e as direções da câmera](../../screenshots/pt-BR/courses/projection/camera.png)

Na etapa 11, duas caixas iguais ficam a profundidades diferentes. Na projeção ortográfica as duas medem o mesmo na tela, porque a profundidade não entra na conta. Mude para **Perspectiva**, e o painel mostra a divisão que encolhe a de longe.

![Etapa 11 na projeção ortográfica: duas caixas, a 376,5 e a 474,6 de profundidade, que medem os mesmos 85,7 na tela](../../screenshots/pt-BR/courses/projection/perspective.png)

## Checkpoints

O checkpoint abre com o enunciado e o código inicial num editor de TypeScript com sugestões depois do ponto. O enunciado diz o que já existe, as funções a escrever com as entradas e saídas, e o que vai mudar na tela. **Testar** (⌘↩) roda todos os testes; o que falha mostra o valor esperado e o obtido. No checkpoint da isométrica o teste também é um desenho: as setas do ponto, o lugar onde a soma termina, onde a sua peça o pôs, e se a primeira diferença está em `u` ou em `v`.

![O checkpoint da isométrica com o código inicial: o primeiro teste falha, e o desenho mostra a seta X, o lugar esperado e o ponto que a peça devolveu](../../screenshots/pt-BR/courses/projection/checkpoint.png)

Cada checkpoint tem três dicas, que aparecem uma de cada vez, e a solução fica atrás de uma confirmação. O painel da direita alterna entre **Leitura**, com a ideia por trás da peça e as regras dela em poucas linhas, e **Enunciado**. Quando um teste falha ou o arquivo não compila, **Explicar** pergunta ao modelo do próprio Mac o que deu errado. O cubo na barra de ferramentas abre a cena daquela etapa.

![O checkpoint do recorte com a solução: os 13 testes passam, do segmento inteiro à frente ao recorte antes da divisão](../../screenshots/pt-BR/courses/projection/clipping.png)

## Projetor de bolso

O laboratório abre com a placa inteira. Arraste para orbitar, Shift e arraste para deslizar de lado, pinça para o zoom; as setas, `+` e `−` fazem o mesmo pelo teclado, e `1`, `2`, `3` e `0` levam à vista de cima, à de lado, à isométrica e à inicial. Os controles escolhem entre ortográfica e perspectiva, o campo de visão, a distância, a pintura (arame, uma cor, três tons ou luz) e as camadas: grade, eixos, vértices, rótulos, normais, faces, contornos e luz.

Clique num vértice, e o painel o acompanha da caixa dele até o painel de desenho, uma transformação de cada vez: local, mundo, câmera, projeção, tela, painel. O sinal tem um relógio com pausa, velocidade e avanço quadro a quadro. Mexer na câmera não toca nele, porque o sinal anda no mundo: 137 unidades, a 32 por segundo.

![Projetor de bolso com as peças do aluno: todos os checkpoints resolvidos, e o painel diz que o desenho e as contas são os mesmos da referência](../../screenshots/pt-BR/courses/projection/pocket-mine.png)

Cada peça sua que passa em todos os testes entra no lugar da de referência, na última versão que passou, e o painel troca qualquer uma de volta para comparar. Quando a sua e a de referência discordam, o painel aponta a primeira linha da conta em que elas se separam, o que dá nome à transformação que errou, e um contorno marca no desenho o que a referência desenha e a sua não. Uma peça que devolve uma coordenada inválida para o quadro e mostra uma mensagem, em vez de um desenho quebrado.

**Exportar SVG** salva o quadro atual num arquivo, sempre na paleta clara.

### Do mapa ao globo

Num globo visto de frente para Greenwich, 30° leste e 150° leste sobre o equador caem no mesmo pixel. A experiência parte daí e passa por quatro estágios: longitude e latitude viram uma direção, a esfera vai à tela com dois produtos escalares, o sinal de um terceiro esconde o lado de trás, e o mapa plano se fecha em globo. Ela não pede peça nova: roda com `radians`, `direction`, `dot`, `sphere`, `cameraBasis` e `lerp`. A placa espera por baixo, do jeito que você a deixou.

![Estágio 3 de Do mapa ao globo: A e B no mesmo pixel, e o painel com o cosseno que os separa, 0,866 na frente e −0,866 atrás](../../screenshots/pt-BR/courses/projection/globe.png)

## Capítulos

| Parte | Capítulos |
| --- | --- |
| 1. Um ponto na tela | *Um ponto são dois números*, *De A até B*, *Um ponto entre dois pontos* |
| 2. Inclinação do plano | *Três eixos numa tela plana*, *Somar três setas*, *Pontos e a ordem que os liga* |
| 3. Enxergar volume | *Oito cantos, seis faces*, *O que está de frente para o olho*, *Um tom para cada face* |
| 4. Câmera e perspectiva | *Girar um ponto*, *Uma câmera são três direções*, *Do mapa ao globo*, *Dividir pela profundidade*, *O que fica à frente da câmera*, *Um número por pixel*, *Quatro números e uma divisão* |
| 5. A placa | *Um sinal que depende só do relógio* |

## O que fica de fora

O motor pinta partes inteiras da mais distante à mais próxima, o algoritmo do pintor, então caixas que se atravessam saem na ordem errada, e a câmera fica sempre acima do chão. A etapa 8 mostra um caso em que ordenar pelo centro falha e como dividir a parte resolve. Motores maiores guardam a profundidade de cada pixel. O capítulo *Um número por pixel* mostra como, com uma figura para preencher, mas este motor não tem buffer de profundidade, texturas nem sombras projetadas.

## Como é conferido

Os valores esperados nos testes são contas feitas à mão ou propriedades que valem para qualquer câmera; nenhum sai da referência. O `swift test` confere, em inglês e em português, que:

- a solução de cada checkpoint passa em todos os testes, e o código inicial falha numa conferência, não numa exceção nem por tempo;
- cada uma das 101 respostas erradas falha em pelo menos um teste, entre elas o Z invertido, graus usados como radianos, cantos na ordem errada e a divisão antes do recorte;
- a câmera a 45° e 35,264° reproduz o desenho isométrico, olhar direto para baixo funciona, e dobrar a profundidade divide o tamanho por dois só na perspectiva;
- no globo, o produto escalar bate com a fórmula por extenso, e nem o antípoda nem o centro dividem por zero;
- nenhuma coordenada inválida chega ao desenho ou ao SVG, e o sinal depende só do tempo da simulação;
- os números das figuras saem das peças de referência ou da fórmula refeita no teste;
- os dois idiomas têm os mesmos checkpoints, capítulos e apostas, sem português no texto em inglês e sem inglês na prosa em português.

```bash
swift test --filter ProjectionCoreTests
```

Os testes dos checkpoints também rodam no Node, contra a solução e o código inicial, e as respostas erradas também:

```bash
node tools/projection/check.mjs
```

```bash
node tools/projection/wrong.mjs
```

O `render.mjs` desenha todas as cenas sem abrir o app, com um SVG e um arquivo de texto com as contas para cada uma:

```bash
node tools/projection/render.mjs build/projection pt
```

## Como é construído

- [`Resources/projection`](../../../Resources/projection): os enunciados, os códigos iniciais, os testes, os capítulos e as apostas em `en/` e `pt/`, e em `js/` as peças de referência e as cenas.
- [`Sources/ProjectionCore`](../../../Sources/ProjectionCore) roda as peças e confere cada quadro antes de ele chegar à tela; [`Sources/ProjectionUI`](../../../Sources/ProjectionUI) tem a Visão geral, o percurso guiado, o Projetor de bolso e o painel dele.
- [`Sources/PieceCore`](../../../Sources/PieceCore) e [`Sources/PieceUI`](../../../Sources/PieceUI) são divididos com os cursos de TCP, Banco de dados, Editor de texto e Navegador: o TypeScript sem os tipos rodando no JavaScriptCore, com um prazo por teste, e a tela do checkpoint.
- [`tools/projection`](../../../tools/projection): os scripts em Node acima. Os arquivos `tests.ts` são gerados a partir de `cases.mjs`.
- [`docs/3d-projection.md`](../../3d-projection.md): as notas de projeto, com as convenções de matemática e o contrato de cada peça.
