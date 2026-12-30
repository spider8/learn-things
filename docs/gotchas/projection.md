# Gotchas do curso de projeção

O que custou tempo no curso "Projeção 3D" (um motor que leva pontos 3D a desenhos SVG) e a regra
que evita repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos. O spec é
`docs/projecao-3d.md`.

## A matemática

- **A placa desenhada é de mão esquerda, e o globo é de mão direita.** X desce para a direita, Y
  desce para a esquerda e Z sobe: com v para baixo, esse trio é de mão esquerda. As coordenadas
  geográficas (Greenwich, leste, norte) são de mão direita. Não existe uma `cameraBasis` que dê
  ao mesmo tempo a isométrica do curso e os vetores da aula do globo. A primeira versão
  escondia isso trocando x com y da base em silêncio, só para a placa, e o texto chamava o mundo
  de "destro". Hoje a `cameraBasis` do aluno é a da placa, e a troca das duas primeiras
  componentes acontece num lugar só, com nome: `globeView` em `globe.ts`. Ao mexer em qualquer
  conta de câmera, rode `isometricCameraReproducesTheIsometricDrawing` e
  `theInitialViewHasTheVectorsOfTheLesson`: as duas convenções têm de continuar valendo juntas.
- **30° não é a elevação da câmera.** 30° é o ângulo dos eixos do chão no desenho. A câmera que
  produz o desenho está a asin(1/√3) ≈ 35,264°, a 45° de órbita, e o resultado é ampliado por
  √1,5. As três constantes moram em `draw.ts` (`ISO_*`) e em `LabScene` (`isoElevation`); o
  texto das leituras cita os mesmos números.
- **A base da câmera sai de senos e cossenos, não de um produto vetorial com o "alto" do
  mundo.** Com o produto vetorial, olhar direto para baixo dá o vetor nulo e a vista de cima
  some. Por isso a elevação vai até 90° sem caso especial.
- **A ordem de pintura é por peça, com torres e níveis.** Ordenar todas as caixas pelo centro
  falha de um jeito que se vê: os contatos baixos ao lado da CPU eram cobertos pela parede dela.
  A regra é o chão primeiro, depois cada torre da mais distante à mais próxima, de baixo para
  cima (`paintSequence`). O que fica sobre o tampo de uma peça (trilhas, contatos, furos) é
  desenho plano pintado junto com ela, e não uma caixa. Uma peça nova na placa precisa da torre
  e do nível certos, ou de ser um desenho plano.
- **`cos 90°` não é zero.** Dá 6 × 10⁻¹⁷, às vezes negativo. Um lugar sobre a borda do globo
  piscava. Toda comparação de `cosc` passa antes por `horizon`.
- **Divisão por zero na transição do globo.** O antípoda tem prazo `1 + cosc = 0`, e um ponto
  plano bem no centro não tem direção até a borda. `transition` trata os dois antes de dividir;
  há um teste para cada um.

## A cena

- **Só o caminho ensinado passa pelas peças do aluno.** Pontas de seta, grade, miniaturas e
  rótulos usam `V` (as contas do app em `draw.ts`). Quando a decoração chamava as peças, um
  `subtract` errado entortava as setas e o aluno não sabia onde olhar.
- **A cena guiada e a do laboratório livre são separadas.** `PocketLab.guided` e `PocketLab.free`.
  Com uma cena só, avançar no percurso desfazia a placa que o aluno tinha deixado no projetor.
- **Dentro de `lab.change { scene in … }`, leia `scene`, e não `step`, `stage` ou `lab`.** O
  `change` passava a própria cena à closure, e ler o laboratório ali era acesso duplo ao mesmo
  valor: o Swift abortava, e um clique nas etapas 1 a 3 ou uma pinça fechavam o app. Hoje a closure
  recebe uma cópia, gravada no fim (teste: `readingTheLabInsideAChangeDoesNotCrash`), e o que se lê
  do laboratório ali dentro é a cena de antes.
- **Entrar numa etapa liga o que as anteriores construíram** (`LabScene.enter`): da 9 em diante
  as faces de costas somem, da 10 em diante a pintura é a de luz. Sem isso, quem pula direto
  para a câmera vê uma caixa de arame e não entende a etapa.
- **O `step:` do `Slider` desenha uma marca por passo.** Com 360 passos (a órbita, de −180° a
  180°) as marcas viram uma segunda trilha embaixo do controle. O valor é arredondado no
  `Binding`, e o `Slider` não recebe `step:`.
- **A comparação com a referência contorna só o que difere.** Sobrepor o quadro de referência
  inteiro cobria a placa de tracejado, mesmo com tudo certo. `Drawing.shapes(missingFrom:)` dá
  as formas que a referência desenha e o aluno não.
- **O que vem do JavaScript é validado antes de virar forma.** `Drawing.isValid` recusa o quadro
  inteiro. Não tente consertar uma forma inválida no Swift: a mensagem na tela é o que leva o
  aluno à peça.
- **Um `CourseModel` aberto num checkpoint com `-test` roda os testes em segundo plano**, e a
  `CheckpointSession` guarda o curso com `unowned`. Num teste, o modelo que sai de escopo antes
  de a rodada acabar derruba o processo inteiro ("unowned reference … already destroyed"), e o
  erro aparece em outro teste. Abra em `welcome` e troque a rota depois.

- **Toda comparação da cena passa por `settled`.** Na isométrica as três faces visíveis empatam em profundidade, e
  `(degrees / 360) * 2 * Math.PI` difere da referência na última casa: a ordem de pintura mudava e uma peça certa era
  acusada na etapa 11. `anotherOrderOfTheSameMathDrawsTheSame` cobre as formas equivalentes, e
  `wrongMathStillDrawsSomethingElse`, as erradas. Conta nova que compara números entra arredondada.
- **Quem lança no desenho pode não ser a peça culpada.** Uma peça devolve `undefined` e a seguinte lança ao lê-lo. O
  motor desenha de novo conferindo o que cada peça devolve e nomeia a primeira que devolveu algo que não serve.
- **"Laboratório" não diz onde.** O texto cita a etapa N do percurso guiado ou o Projetor de bolso, e o atalho da
  leitura (`practice(for:)`) abre a mesma tela. O globo é um extra da etapa 10.

## O conteúdo

- **`tests.ts` é gerado.** A fonte dos testes dos treze checkpoints, nos dois idiomas, é
  `tools/projection/cases.mjs`; `node tools/projection/tests.mjs` escreve os 26 arquivos e
  `--check` acusa quem foi editado à mão. Os esperados são contas feitas à mão, não a saída da
  referência.
- **A tela do checkpoint só desenha figura em passo que tem foto.** O `TestPanel` procura o
  último passo com `snap`; um teste só de `t.expect` não tem nenhum, e o desenho da isométrica
  existia no código e nunca apareceu. O gerador embrulha os passos de `projectIso` em
  `pictured(t, ponto, valor)`, que guarda a foto no passo em curso. Um desenho novo para outro
  checkpoint precisa do mesmo, e de ser visto na tela.
- **Uma resposta errada que passa é um teste que falta.** "O ponto sobre o plano é jogado fora"
  (`>` no lugar de `>=`) passava em tudo até existir o caso de um segmento deitado sobre o
  plano próximo. Ao acrescentar uma peça, escreva os enganos em `WrongAnswers.json` antes de dar
  os testes por prontos e rode `node tools/projection/wrong.mjs`.
- **O tom que aparece não é o tom de `shade`.** Na luz calculada, `solid.ts` multiplica o
  resultado por 1,15 antes de pintar. O número do painel é o de `shade`; a cor na tela é 15% mais
  clara. Um texto que cite a cor final precisa dizer isso.
- **Um termo por coisa:** a face de cima é "tampo" e "top", a de baixo é "base" nos dois idiomas;
  90° é "ângulo reto" e "right angle"; u e v são os números da tela e só valem da etapa 5 em diante.
- **O polígono recortado pode repetir um canto.** Com um canto sobre o plano e o vizinho atrás, a
  referência guarda o canto e também a interseção, que cai no mesmo lugar. No desenho não se vê;
  não escreva um teste que exija ou proíba a repetição.
- **Os cartões de aposta (`guide.json`) têm a mesma resposta nos dois idiomas**, e o teste de
  paridade confere. Não troque a ordem das opções num idioma só.
- **Para olhar as cenas sem abrir o app:** `node tools/projection/render.mjs <pasta>` grava um
  SVG e um `.txt` com as contas de cada cena. O `sips` converte para PNG, mas não desenha
  `paint-order`: por isso o texto sai em dois elementos, o contorno e a letra.
- **Um texto só cita o que o aluno já viu.** "Versão estudada", "variante local" e "dotted-map" eram
  nomes do estudo que originou a comparação do globo, e apareciam no desenho e na aposta. O nome diz o
  que a coisa faz: "um prazo só" e "um prazo por ponto". A origem fica no spec.
- **Vermelho no desenho é um erro à vista, não uma opção desligada.** A etapa 12 pintava o triângulo
  de vermelho com o recorte desligado mesmo com todos os cantos à frente do plano.
- **Rótulo não mora em cima da aresta que ele nomeia, e texto usa tom mais escuro que o traço.** A
  cor que serve para uma linha não dá 4,5:1 como letra no papel claro. Depois de mexer numa cena,
  desenhe todas com o `render.mjs`, nos dois idiomas e nas duas aparências: o rótulo que cabe em
  inglês pode bater numa aresta em português.
- **A linha do nome de uma peça também ocupa lugar.** Na etapa 13 ela riscava o número 4, e só a foto
  do app mostrou: o `render.mjs` não desenhava a órbita inicial com os vértices ligados.
- **Antes de desenhar uma vista, confira que coordenada ela mostra.** O texto dizia "de lado", mas a
  proporção é sobre x, que só se vê de cima.
- **As figuras das leituras não rodam as peças do aluno.** As contas delas estão em `FigureMath.swift`, e o
  `FigureMathTests` compara cada uma com a peça de referência. Uma figura nova entra nos dois.
- **O roxo do curso é quase o `TokenPalette.keyword`.** Numa figura que usa o `figureAccent`, a segunda cor é
  `TokenPalette.op`: com o roxo das palavras-chave, P e a perna vertical pareciam a mesma coisa.
- **Uma figura com dois quadros tem até 424 pt.** Acima disso ela rola de lado na janela mínima.
- **A cena inicial não pode responder a aposta.** A etapa 5 mostrava P no lugar certo, a 7 começava com
  a altura em 0 e a 10 com a elevação de 35,3° escrita na miniatura e no controle. Hoje
  `PocketLab.hideAnswer` abre essas três noutro estado, e `answer` mostra a resposta no desenho assim
  que o aluno aposta. Uma etapa nova passa por `lab.go(to:)`, e não por `guided.enter`, que não esconde nada.
- **Número sobre o desenho reserva o lugar dele.** `taken`, em `solid.ts`, guarda os brilhos e os selos já
  escritos, e cada número de vértice procura um vão livre ou some. Sem isso "7" ao lado de "0,35" se lia
  70,35. Um texto novo na cena entra em `taken` antes de `drawVertices`.
- **Teste de que a entrada não muda confere a entrada antes de tudo.** Com o resultado conferido
  primeiro, uma conta errada reprovava o teste sem que o valor do ponto aparecesse.
- **O título da etapa e a aposta fazem a mesma pergunta.** O título é o `concept` do `checkpoint.json` e a
  aposta mora em `guide.json`: ao mudar um, releia o outro, nos dois idiomas.
- **O preparo de um teste aparece como passo.** `tests.mjs` escreve um `t.do` para cada linha de preparo
  de `cases.mjs`. Sem ele o aluno lia `flat.slice(4)` sem saber o que era `flat`.
- **Número depois de sinal passa por `sketch.after`,** que põe o negativo entre parênteses. E número de
  controle usa `AppLanguage.number`: o `formatted()` escreve o menos com hífen, diferente do das contas.
- **Comentário de `pieces.ts` tem até 78 colunas, sem contar o `en: `.** A folha da solução quebra o
  que passa disso, e a sobra fica sem o `//`.
- **As fotos das etapas 5, 7 e 10 com `-test starter` saem antes da aposta,** com a cena que esconde a
  resposta. A legenda do README tem de descrever essa cena, ou a foto é tirada depois de apostar.
- **Vista reta é o pior caso de uma silhueta.** Com a órbita em 0° ou 90°, cantos da mesma vertical chegam com
  x a 1e−15 um do outro, a ordem por x os embaralha e o contorno perdia um canto. A figura do pintor deixava de
  marcar um erro de 132 unidades. `FigureMath.hull` arredonda antes de ordenar, e o teste gira de 15 em 15 graus.
- **O que uma figura prevê se confere por outro caminho.** O pintor prevê onde a pintura erra só com as
  silhuetas, e o teste mede a profundidade ponto a ponto. Foi essa comparação que achou o canto perdido.
- **O quanto a direita da câmera sobe não é o quanto o horizonte entorta.** O primeiro é asin(sen a · sen e), e o
  que se vê na tela é atan(sen a · tan e): 24,1° e 26,6° na isométrica.
- **O marcador de uma seção é guardado pela posição do `##`.** Texto novo numa leitura que já existe entra dentro
  das seções dela; um `##` no meio leva o marcador do aluno para outro assunto.
- **`onDrag: condição ? nil : funcao` dentro de uma cena derruba o diagnóstico do compilador.** Ele só diz "failed to
  produce diagnostic". Tire a escolha para um `let` com o tipo escrito.
- **Uma caixa pode ser cortada pelo plano próximo sem que nenhuma aresta dela passe por ali.** Se ela é maior que a
  abertura, quem corta as arestas são os quatro lados. `Frustum.crosses` olha a profundidade e a largura, e não as arestas.
- **`WeightMatrix` com três colunas não cabe em 388 pt na letra normal.** Ela tenta três tamanhos com `ViewThatFits`; uma
  tabela mais larga precisa de uma grade própria, como a de `matrix-chain`.
- **Uma perspectiva até `far` = 1000 não cabe em escala.** Com f = 200 o tronco tem 3200 de largura no fundo, e um ponto
  perto do olho fica a poucos pontos do eixo. As figuras param a cena na profundidade 400.
- **Na placa, `up` da câmera é "alto" em português.** "Cima" é direção na tela ou a vista de cima.
- **O olho de um teste de câmera precisa das três coordenadas diferentes de zero.** Com o olho em `(0, 10, 0)`, só a frente
  o enxerga: quem esquecia de tirá-lo na direita e no alto passava em tudo. O mesmo vale para ângulos só positivos e
  números só inteiros: cada etapa tem agora um caso com fração, um com negativo e um além da volta inteira.
- **Uma rota de teste não pode seguir em linha reta.** Com os trechos alinhados, pular o primeiro dá o mesmo ponto.
- **Olhando a prumo, o horizonte não tem ângulo.** O `atan2` de dois erros de arredondamento dá qualquer valor: a reta saía a
  45° com "horizonte reto" escrito embaixo. O desenho e o rótulo chamam a mesma `horizonSlope`, que ali devolve zero.
- **"Não altera o que recebe" também precisa conferir a resposta.** O código inicial não altera nada e passava no teste
  sem escrever uma linha. O teste pede primeiro o valor certo e depois as listas; o `CheckpointTests` não aceita mais nenhum
  teste que o código inicial passe.
- **Guarde a primeira resposta e chame de novo.** Quem devolve sempre a mesma lista, reescrita, acerta cada chamada sozinha
  e estraga a anterior. Só se vê com as duas na mão.
