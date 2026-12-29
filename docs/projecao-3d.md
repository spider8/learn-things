# Projeção 3D

O curso `projection` ("Projeção 3D" / "3D Projection"): o aluno escreve, peça por peça em
TypeScript, um motor pequeno que transforma pontos 3D em desenhos SVG. Começa com a área de
desenho vazia e um clique que marca um ponto; termina orbitando uma placa com CPU e RAM enquanto
um sinal viaja de uma à outra.

É um curso de peças, como o Navegador e o Editor de texto: `ProjectionCore` (motor, sem
interface), `ProjectionUI` (telas) e o que eles dividem com os outros em `PieceCore`/`PieceUI`.
O que custou tempo aqui está em `docs/gotchas/projection.md`.

## Como cada etapa ensina

Toda etapa segue a mesma ordem, e o texto e a tela a respeitam:

1. um problema que se vê no desenho;
2. uma aposta, antes de mexer em qualquer controle (o cartão **Sua aposta**);
3. os controles, para conferir;
4. a conta com os números que o aluno escolheu (o painel das contas);
5. só então o nome da técnica e o pedido da função.

Nada aparece na tela antes de ter sido construído ou apresentado numa etapa anterior. A matriz
só é nomeada na etapa 5, depois de cada um dos seis pesos ter sido explicado como seta.

## A sequência

Treze checkpoints em cinco partes. A cena é uma só e vai sendo completada: o ponto da etapa 1 é
o A da etapa 2, a caixa da etapa 7 é a que ganha luz na 9 e câmera na 10. A altura escolhida
acompanha a caixa. Se ela ainda estiver achatada, as etapas 8 a 10 usam 70 unidades de altura
para que as paredes fiquem visíveis.

| # | id | Parte | O que o aluno escreve | A prova na tela |
|---|---|---|---|---|
| 1 | `plane` | Um ponto na tela | `toPanel`, `toDrawing` | o anel da ida e volta cai sobre P com qualquer tamanho de janela |
| 2 | `line` | | `subtract`, `lengthOf` | o passo para o lado, o para baixo e o segmento com o comprimento |
| 3 | `motion` | | `lerp`, `lerpPoint` | P anda de A até B pela barra e pelo relógio, e volta |
| 4 | `axes` | Inclinação do plano | `radians`, `direction` | os três vãos entre os eixos marcam 120° com os eixos do chão a 30° |
| 5 | `iso` | | `projectIso`, `isoToScreen` | (40, 40, 15) cai em (0; 25); as setas de X e de Y se cancelam na horizontal |
| 6 | `diamond` | | `square`, `ringEdges` | o losango fecha; trocar dois índices cruza o contorno |
| 7 | `box` | Enxergar volume | `box` | com altura 0 a tampa cai sobre a base (rótulos 0/4…); subindo, doze arestas |
| 8 | `visibility` | | `dot`, `cross`, `faceNormal`, `isFacing`, `paintOrder` | sobram 9 arestas; a face invertida some; a barra dividida deixa de cobrir o cubo |
| 9 | `light` | | `normalize`, `shade` | girar a luz muda os tons; girar a vista não muda nenhum |
| 10 | `camera` | Câmera e perspectiva | `cameraBasis`, `toCamera`, `sphere` | a câmera a 45° e 35,264° cai sobre o contorno tracejado da isométrica |
| 11 | `perspective` | | `focalLength`, `projectOrtho`, `projectPerspective` | a caixa duas vezes mais longe fica com a metade do tamanho |
| 12 | `clip` | | `clipSegment`, `clipPolygon` | a aresta termina no plano próximo e a face ganha um canto |
| 13 | `signal` | A placa | `pathLength`, `pointAt`, `signal` | a RAM acende em 4,28 s com qualquer câmera |

A etapa 10 oferece, num botão, o extra **Do mapa ao globo**: quatro estágios que reaplicam as peças
3, 4, 8 e 10 e não contam como checkpoint. Ela guarda a cena da placa por baixo: ao voltar, a
câmera, o instante e o código do aluno estão como ele deixou.

## Convenções de matemática

- **Desenho.** viewBox de 640 × 400 (`VIEW`). `u` cresce para a direita, `v` cresce para baixo.
- **Painel.** `toPanel` encaixa o desenho inteiro sem deformar: a escala é a menor das razões
  entre painel e desenho, e a sobra vira duas margens iguais. `toDrawing` desfaz na ordem inversa.
- **Mundo.** Como é desenhado na parte 2: X desce para a direita, Y desce para a esquerda, Z
  sobe. Este trio é de **mão esquerda**. Não é um defeito a corrigir: é a consequência de v
  crescer para baixo e de X ficar à direita no desenho.
- **Isométrica.** `u = (x - y) * Math.sqrt(3) / 2`, `v = (x + y) / 2 - z`. Por unidade, X soma
  (√3/2, ½), Y soma (−√3/2, ½) e Z soma (0, −1). `isoToScreen` tira o centro, projeta, amplia
  e só então soma a origem da tela.
- **30° e 35,264°.** 30° é o ângulo dos eixos do chão no desenho. A câmera que produz esse
  desenho está a 45° de órbita e a asin(1/√3) ≈ 35,264° de elevação, e o desenho ainda é
  ampliado por √1,5 ≈ 1,2247 (`ISO_AZIMUTH`, `ISO_ELEVATION`, `ISO_STRETCH` em `draw.ts`).
- **Câmera.** `cameraBasis(azimute, elevação)` em graus. O azimute gira em torno de Z a partir
  do eixo Y, em direção a X; a elevação sobe a partir do chão, de 0° a 90°.
  `right = [cos a, −sin a, 0]`, `up = [−sin a·sin e, −cos a·sin e, cos e]`,
  `forward = [−sin a·cos e, −cos a·cos e, −sin e]`. Os três saem direto de senos e cossenos, sem
  produto vetorial com um "alto" fixo: olhar de cima (90°) não é caso especial.
  Olho = alvo − frente × distância + direita × deslocamento lateral.
- **Espaço da câmera.** `toCamera` devolve `[x, y, profundidade]`: x para a direita, y para
  cima, profundidade positiva para a frente.
- **Projeções.** Ortográfica: `u = cx + escala * x`, `v = cy - escala * y`. Perspectiva:
  `f = (viewportHeight / 2) / Math.tan(fovY / 2)` com `fovY` em radianos, `u = cx + f * x / d`,
  `v = cy - f * y / d`. O `−` em `v` é o encontro do y da câmera (para cima) com o v da tela
  (para baixo).
- **Plano próximo.** Profundidade 10 na cena. Segmentos e polígonos são recortados no espaço da
  câmera, antes da divisão. Antes da etapa 12 o que tem um canto atrás do plano não é desenhado.
- **Visibilidade.** A normal de uma face é `(B − A) × (C − A)`; a face aparece quando
  `dot(normal, paraOlho) > 1e-9`. Vista de fora, toda face da caixa lista os cantos no mesmo
  sentido de giro.
- **Ordem de pintura.** `paintOrder(profundidades)` vai do mais distante ao mais próximo, com
  empate estável. Cenas suportadas: caixas convexas que não se atravessam, torres com níveis
  declarados (o chão primeiro, depois cada torre de baixo para cima) e câmera acima do chão.
  O contraexemplo da etapa 8, uma barra comprida com um cubo na frente de uma ponta, mostra onde
  a ordem pelo centro falha e como dividir a peça resolve.
- **Luz.** Direcional mais ambiente: `ambiente + (1 − ambiente) * max(0, dot(n̂, l̂))`, com os
  dois vetores normalizados antes. A luz gira em volta da cena com elevação fixa de 50°.
- **Sinal.** Rota de 137 unidades a 32 por segundo: chegada em 4,28125 s, ida e volta em
  8,5625 s. `signal(rota, velocidade, segundos)` depende só do tempo da simulação.
- **Tolerância.** Os testes comparam com `TOLERANCE = 1e-6` (`near` em `testkit.ts`).

### O globo e a troca de mão

As coordenadas geográficas (Greenwich, leste, norte) formam um trio de mão direita, e
`sphere(λ, φ) = [cos φ cos λ, cos φ sin λ, sin φ]` as usa assim. A placa é de mão esquerda.
Nenhuma função de câmera dá ao mesmo tempo a isométrica do curso e os vetores da aula do globo
(direita = (0, 1, 0), cima = (0, 0, 1), paraObservador = (1, 0, 0)). A ponte é trocar as duas
primeiras componentes: `globeView` chama a `cameraBasis(λ₀, φ₀)` do aluno e troca x com y. Com
isso `paraObservador` é o próprio `sphere(λ₀, φ₀)`.

- Tela: `u = cx + R * dot(p, direita)`, `v = cy − R * dot(p, cima)`.
- Visibilidade: `cosc = dot(p, paraObservador)`, igual a
  `sen φ₀ sen φ + cos φ₀ cos φ cos Δλ`. Aparece quando `cosc ≥ 0`, depois de `horizon` limpar o
  número: preso entre −1 e 1, e um resíduo menor que 1e-9 vira zero.
- A = (30° L, 0°) e B = (150° L, 0°) caem no mesmo pixel, (cx + 50, cy) com R = 100; o cosc de
  um é +√3/2 e o do outro, −√3/2.
- Transição (`transition`): t = 0 é o mapa, t = 1 é o globo, com a câmera parada. Na frente,
  `lerp(mapa, globo, t)`. Atrás, duas regras lado a lado: "Um prazo só" some com o ponto
  quando t ≥ 0,01; "Um prazo por ponto" dá a cada ponto o prazo `1 + cosc`, leva-o até a borda (a
  distância R do centro, na direção da posição plana) na fração `t / prazo` e some com ele
  quando `t ≥ prazo`. O antípoda tem prazo zero e nunca entra na divisão; um ponto plano bem no
  centro usa a direção +u.

### Referências e escolhas da demonstração

As experiências de `svg-do-zero.html` inspiraram a construção por etapas e as contas ao vivo.
A placa, a luz e o relógio vêm do estudo de `motor-interativo.html`. Como em `estudo-dilum.md`,
as medidas e as cores aqui são escolhas da demonstração.

O laço dos pontos terrestres de [DottedMap.tsx no commit estudado](https://github.com/spider8/dotted-map/blob/f3683d97cd82f973dc9c0065de608a1ea6d3aced/src/DottedMap.tsx#L269-L345)
pinta círculos no Canvas 2D. A variante `fix/smooth-transition` em `2177cb0` e a demonstração
`construindo-o-globo-v2.html` motivaram o percurso até a borda. O curso compara apenas as
regras do hemisfério traseiro. Mantém a interpolação da frente em todo o intervalo, inclusive
nos extremos em que o componente usa atalhos. Usa uma nuvem sintética e compartilha a base
da câmera entre as duas vistas. O mapa tem 48 unidades por radiano e o raio é limitado a 130
na comparação para caber em cada metade. O desenho em tela e o SVG recebem a mesma geometria.
Nenhum desses materiais externos precisa estar instalado.

## Contratos das peças

A fonte da verdade é `Resources/projection/js/pieces.ts`, cortada por marcadores
`Checkpoint N`. Pontos são listas comuns (`number[]`); os tipos estão em `kernel.ts`.

| Peça | Entrada → saída |
|---|---|
| `toPanel(p, view, panel)`, `toDrawing(q, view, panel)` | ponto e dois tamanhos `{width, height}` → ponto |
| `subtract(b, a)`, `lengthOf(v)` | listas de qualquer tamanho → lista; lista → número |
| `lerp(a, b, t)`, `lerpPoint(p, q, t)` | números → número; listas → lista |
| `radians(graus)`, `direction(graus)` | número → número; número → `[cos, sin]` |
| `projectIso(ponto)`, `isoToScreen(ponto, centro, escala, origem)` | `[x, y, z]` → `[u, v]` |
| `square(lado)`, `ringEdges(n)` | → quatro cantos no chão; → `[[0, 1], …, [n − 1, 0]]` |
| `box(largura, profundidade, altura)` | → `{vertices, faces}`: 8 cantos (base 0 a 3, tampa 4 a 7) e 6 faces por índices |
| `dot`, `cross`, `faceNormal(a, b, c)`, `isFacing(normal, paraOlho)`, `paintOrder(profundidades)` | → número, vetor, vetor, booleano, índices |
| `normalize(v)`, `shade(normal, paraLuz, ambiente)` | → vetor de comprimento 1 (o nulo fica nulo); → brilho de `ambiente` a 1 |
| `cameraBasis(azimute, elevação)`, `toCamera(ponto, olho, base)`, `sphere(λ, φ)` | → `{right, up, forward}`; → `[x, y, profundidade]`; radianos → vetor unitário |
| `focalLength(altura, fovY)`, `projectOrtho(p, escala, centro)`, `projectPerspective(p, f, centro)` | → número; ponto da câmera → `[u, v]` |
| `clipSegment(a, b, próximo)`, `clipPolygon(pontos, próximo)` | → duas pontas ou `null`; → os cantos que sobram |
| `pathLength(rota)`, `pointAt(rota, distância)`, `signal(rota, velocidade, segundos)` | → número; → ponto; → `{position, lit}` |

Cada checkpoint declara, no `checkpoint.json`, o que já existe, o que o aluno implementa (com a
assinatura), as entradas e saídas e a mudança na tela que prova o resultado. As peças de depois
usam as de antes: `isoToScreen` chama `projectIso` e `subtract`, `box` chama `square` e
`ringEdges`, o recorte chama `lerp`, o sinal chama `lerpPoint` e `lengthOf`.

## Do código do aluno à tela

- O TypeScript do aluno roda no JavaScriptCore, sem verificação de tipos (o `sucrase` só tira
  as anotações), na fila serial do `PieceRunner` e com o limite de tempo do `Watchdog`.
- `ProjectionEngine` carrega `kernel`, `pieces`, `reference`, `testkit` e por cima a cena:
  `draw`, `flat`, `solid`, `globe`, `scene`. As peças do aluno entram no lugar das de referência,
  só as funções que o checkpoint declara.
- O Swift manda um `LabScene` (números e chaves) e recebe um `Drawing`: formas explícitas
  (`line`, `area`, `dot`, `text`), a cor do papel e as contas (`trace`). Nenhum código do aluno
  roda no contexto da interface, e não há DOM em lugar nenhum.
- Um quadro só chega à tela e ao SVG depois de `Drawing.isValid`: coordenadas finitas e dentro de
  um limite, contagem de pontos certa para cada forma, textos simples. Um `NaN` vira `null` no
  JSON e o quadro inteiro é recusado, com a mensagem na tela.
- Na cena, só o caminho que a etapa ensina passa pelas peças do aluno. A decoração (pontas de
  seta, grade, rótulos, miniaturas) usa as contas do app (`V` em `draw.ts`): uma peça errada
  estraga o que ela calcula, e não o resto do desenho.
- Quando há peça do aluno em uso, o projetor desenha também o quadro de referência. O painel
  das contas mostra a primeira linha em que os dois divergem, e as contas vêm na ordem do
  caminho do ponto (Local → Mundo → Câmera → Projeção → Tela → Painel): a seção da primeira
  diferença aponta a transformação que errou.
- Nos testes da isométrica, o passo que projeta um ponto guarda o ponto e o que a peça devolveu
  (`pictured` em `testkit.ts`). A tela do checkpoint desenha as três setas, o lugar esperado e o
  ponto do aluno, e diz se a primeira diferença está em `u` ou em `v` (`IsoPicture`).

## O Projetor de bolso

Duas telas sobre o mesmo motor, com cenas separadas e gravadas no progresso. A Visão geral
(`projection/welcome`) é a dos outros cursos de peças e leva às duas:

- **Percurso guiado** (`projection/guide`): a etapa atual, o cartão de aposta
  (`Resources/projection/<idioma>/guide.json`), os controles daquela etapa e os botões para ler
  a explicação, escrever a peça e seguir.
- **Projetor de bolso** (`projection/pocket`): a placa inteira desde o começo, com as peças de
  referência. Cada peça que o aluno resolve entra no lugar da de referência (a última versão
  que passou em todos os testes), e o painel deixa trocar uma por outra.

Em ambas: clique num vértice ou numa face para seguir as contas; arraste para orbitar, Shift e
arraste para deslizar de lado, pinça para o zoom; setas, `+` e `−`, `1` de cima, `2` de lado,
`3` isométrica, `0` restaura; ortográfica ou perspectiva, campo de visão e distância; camadas
(grade, eixos, vértices, rótulos, normais, faces, contornos, luz); relógio com pausa, velocidade,
quadro a quadro e "reduzir movimento"; contorno tracejado do que a referência desenha e as
peças do aluno não; exportação do
quadro como SVG, sempre na paleta clara.

O relógio anda pelo tempo que passou, não por quadro desenhado. Mudar a câmera não toca no
instante nem no estado do sinal.

## Como conferir

| O quê | Como |
|---|---|
| Soluções passam, códigos iniciais falham numa conferência | `node tools/projection/check.mjs` |
| Cada resposta errada plausível é pega | `node tools/projection/wrong.mjs` (`Tests/ProjectionCoreTests/WrongAnswers.json`) |
| Os `tests.ts` batem com a fonte | `node tools/projection/tests.mjs --check` (a fonte é `cases.mjs`) |
| Olhar todas as cenas sem abrir o app | `node tools/projection/render.mjs <pasta> [en\|pt] [dark]` grava um SVG e as contas de cada cena |
| Tudo acima e o resto | `swift test --filter ProjectionCoreTests` |

Os testes do Swift: `CheckpointTests` (soluções, códigos iniciais, respostas erradas, nos dois
idiomas), `ContentParityTests` (mesma forma e nenhuma sobra de idioma, cartões de aposta
inclusive), `EngineTests` (isométrica, caixa, câmera, perspectiva, recorte, validação do
desenho, primeira divergência, sinal, todas as cenas), `GlobeTests` (projeção e visibilidade em
separado, borda, polo, fórmula por extenso, transição) e `LabTests` (rotas, gravação, ida ao
globo e volta, relógio, de quem é cada peça). Os esperados são contas feitas à mão ou
propriedades que valem para qualquer câmera; nenhum sai da referência.

Para abrir numa tela: `-route projection/guide -view 9` abre o percurso na etapa 9;
`-view 10 -step 3` abre o estágio 3 do globo; `-route projection/pocket -test solution` abre o
projetor com as soluções como peças do aluno; `-route projection/checkpoint:iso -test starter`
roda os testes do código inicial.

## Limites conhecidos

- A ordem de pintura é a do pintor, por peça. Caixas que se atravessam, ou uma câmera abaixo do
  chão, saem com a ordem errada; a elevação vai de 0° a 90° por isso.
- O sinal é desenhado por cima de tudo, como os rótulos: continua à vista mesmo com a CPU na
  frente dele.
- Na etapa 9 a vista gira por uma conta do app (a cena roda em torno de Z antes da isométrica):
  é uma prévia da câmera, que o aluno só escreve na etapa 10.
- O zoom por rolagem do mouse não existe; há a pinça do trackpad, o controle e as teclas.
