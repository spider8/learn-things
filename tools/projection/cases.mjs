// Os testes dos 13 checkpoints do curso de projeção, uma vez só para os dois idiomas.
// `node tools/projection/tests.mjs` escreve o tests.ts de cada checkpoint a partir daqui.
//
// Um teste é test(nome em inglês, nome em português, passos). Um passo é:
//   [expressão, esperado]                    uma conferência; o rótulo é a própria expressão
//   [expressão, esperado, [en, pt]]          com uma frase antes do rótulo
//   'const rota = …'                         uma linha de preparo, copiada como está e mostrada na tela
// Os esperados são contas feitas à mão, com até seis casas: nunca a saída da referência.

const test = (en, pt, steps) => ({ en, pt, steps });

const SAME = '{ width: 640, height: 400 }';
const WIDE = '{ width: 1000, height: 400 }';
const TALL = '{ width: 320, height: 600 }';

export const cases = {
  plane: [
    test('A panel of the same size changes nothing', 'Um painel do mesmo tamanho não muda nada', [
      [`P.toPanel([100, 50], VIEW, ${SAME})`, '[100, 50]'],
      [`P.toDrawing([100, 50], VIEW, ${SAME})`, '[100, 50]'],
    ]),
    test('A panel twice as large: only the scale', 'Um painel com o dobro do tamanho: só a escala', [
      ['P.toPanel([100, 50], VIEW, { width: 1280, height: 800 })', '[200, 100]'],
      ['P.toPanel([640, 400], VIEW, { width: 1280, height: 800 })', '[1280, 800]'],
    ]),
    test('A wide panel leaves a margin on each side', 'Um painel largo deixa uma margem de cada lado', [
      [`P.toPanel([0, 0], VIEW, ${WIDE})`, '[180, 0]', ['scale 1, 360 left over, 180 per side', 'escala 1, sobram 360, 180 de cada lado']],
      [`P.toPanel([320, 200], VIEW, ${WIDE})`, '[500, 200]'],
      [`P.toPanel([640, 400], VIEW, ${WIDE})`, '[820, 400]'],
    ]),
    test('A tall panel leaves a margin above and below', 'Um painel alto deixa uma margem em cima e embaixo', [
      [`P.toPanel([0, 0], VIEW, ${TALL})`, '[0, 200]', ['scale 0.5, 400 left over, 200 above', 'escala 0,5, sobram 400, 200 em cima']],
      [`P.toPanel([100, 100], VIEW, ${TALL})`, '[50, 250]'],
      [`P.toPanel([640, 400], VIEW, ${TALL})`, '[320, 400]'],
    ]),
    test('Back from the panel to the drawing', 'Do painel de volta ao desenho', [
      [`P.toDrawing([500, 200], VIEW, ${WIDE})`, '[320, 200]'],
      [`P.toDrawing([50, 250], VIEW, ${TALL})`, '[100, 100]'],
      [`P.toDrawing([90, 200], VIEW, ${WIDE})`, '[-90, 200]', ['a click on the margin falls outside the drawing', 'um clique na margem cai fora do desenho']],
      [`P.toDrawing([910, 200], VIEW, ${WIDE})`, '[730, 200]', ['on the right margin, past the 640', 'na margem direita, além dos 640']],
    ]),
    test('There and back lands on the same point', 'Ida e volta chega ao mesmo ponto', [
      'const panel = { width: 900, height: 700 };',
      ['P.toDrawing(P.toPanel([123, 45], VIEW, panel), VIEW, panel)', '[123, 45]'],
      ['P.toPanel(P.toDrawing([450, 350], VIEW, panel), VIEW, panel)', '[450, 350]'],
    ]),
    test('Another viewBox', 'Outro viewBox', [
      'const view = { width: 200, height: 100 };',
      ['P.toPanel([10, 10], view, { width: 400, height: 400 })', '[20, 120]', ['scale 2, 200 left over above and below', 'escala 2, sobram 200 em cima e embaixo']],
      ['P.toDrawing([20, 120], view, { width: 400, height: 400 })', '[10, 10]'],
    ]),
    test('The points it receives stay as they were', 'Os pontos que recebe ficam como estavam', [
      'const p = [100, 50], q = [500, 200];',
      [`P.toPanel(p, VIEW, ${WIDE})`, '[280, 50]'],
      [`P.toDrawing(q, VIEW, ${WIDE})`, '[320, 200]'],
      ['p', '[100, 50]', ['the point after toPanel(p, …)', 'o ponto depois de toPanel(p, …)']],
      ['q', '[500, 200]', ['the point after toDrawing(q, …)', 'o ponto depois de toDrawing(q, …)']],
    ]),
    test('Sizes and points with fractions', 'Tamanhos e pontos com fração', [
      [`P.toPanel([-20.5, 410.25], VIEW, ${WIDE})`, '[159.5, 410.25]', ['a point outside the drawing goes to the margin', 'um ponto fora do desenho vai para a margem']],
      ['P.toPanel([100, 100], VIEW, { width: 320.64, height: 600.4 })', '[50.1, 250.1]', ['scale 0.501, 400 left over, 200 above', 'escala 0,501, sobram 400, 200 em cima']],
      ['P.toDrawing([50.1, 250.1], VIEW, { width: 320.64, height: 600.4 })', '[100, 100]'],
      ['P.toDrawing([1250, 1.25], VIEW, { width: 1600, height: 1000 })', '[500, 0.5]'],
      ['P.toPanel([0.5, 0.25], { width: 1.5, height: 1 }, { width: 3, height: 2 })', '[1, 0.5]'],
      ['P.toDrawing([1, 0.5], { width: 1.5, height: 1 }, { width: 3, height: 2 })', '[0.5, 0.25]'],
    ]),
  ],

  line: [
    test('The step from A to B', 'O passo de A até B', [
      ['P.subtract([7, 6], [3, 3])', '[4, 3]'],
      ['P.subtract([300, 160], [60, 90])', '[240, 70]'],
    ]),
    test('The order matters', 'A ordem importa', [
      ['P.subtract([3, 3], [7, 6])', '[-4, -3]', ['from B back to A', 'de B de volta a A']],
      ['P.subtract([5, 5], [5, 5])', '[0, 0]'],
    ]),
    test('Pythagoras', 'Pitágoras', [
      ['P.lengthOf([4, 3])', '5'],
      ['P.lengthOf([-4, -3])', '5', ['a length is never negative', 'um comprimento nunca é negativo']],
      ['P.lengthOf([1, 1])', '1.414214'],
    ]),
    test('Only across, only down', 'Só para o lado, só para baixo', [
      ['P.lengthOf([-12, 0])', '12'],
      ['P.lengthOf([0, 9])', '9'],
      ['P.lengthOf([0, 0])', '0'],
    ]),
    test('The length of a segment', 'O comprimento de um segmento', [
      ['P.lengthOf(P.subtract([7, 6], [3, 3]))', '5'],
      ['P.lengthOf(P.subtract([300, 160], [60, 90]))', '250'],
    ]),
    test('Three components', 'Três componentes', [
      ['P.subtract([4, 6, 9], [1, 2, 3])', '[3, 4, 6]'],
      ['P.lengthOf([2, 3, 6])', '7', ['4 + 9 + 36 = 49', '4 + 9 + 36 = 49']],
    ]),
    test('The points stay where they were', 'Os pontos ficam onde estavam', [
      'const a = [3, 3], b = [7, 6];',
      ['P.subtract(b, a)', '[4, 3]'],
      ['[a, b]', '[[3, 3], [7, 6]]', ['a and b after the call', 'a e b depois da chamada']],
      ['P.lengthOf(b)', '9.219544', ['the root of 49 + 36', 'a raiz de 49 + 36']],
      ['b', '[7, 6]', ['b after lengthOf(b)', 'b depois de lengthOf(b)']],
    ]),
    test('Fractions, negatives and longer lists', 'Frações, negativos e listas mais longas', [
      ['P.subtract([0.5, -2.25, 1200], [1.25, -4, 200])', '[-0.75, 1.75, 1000]'],
      ['P.subtract([5, 6, 7, 8, 9], [1, 1, 1, 1, 1])', '[4, 5, 6, 7, 8]', ['any number of components', 'qualquer quantidade de componentes']],
      ['P.lengthOf([0.3, 0.4])', '0.5'],
      ['P.lengthOf([600, 800])', '1000'],
      ['P.lengthOf([1, 1, 1, 1, 1, 1, 1, 1, 1])', '3', ['the root of nine ones', 'a raiz de nove vezes 1']],
    ]),
  ],

  motion: [
    test('The two ends', 'As duas pontas', [
      ['P.lerp(10, 30, 0)', '10'],
      ['P.lerp(10, 30, 1)', '30'],
    ]),
    test('In between', 'No meio do caminho', [
      ['P.lerp(10, 30, 0.5)', '20'],
      ['P.lerp(10, 30, 0.25)', '15'],
    ]),
    test('Going down', 'Descendo', [
      ['P.lerp(30, 10, 0.25)', '25'],
      ['P.lerp(-4, 4, 0.75)', '2'],
    ]),
    test('Past the ends', 'Além das pontas', [
      ['P.lerp(10, 30, 1.5)', '40', ['t is not clamped', 't não é limitado']],
      ['P.lerp(10, 30, -0.5)', '0'],
    ]),
    test('A point', 'Um ponto', [
      ['P.lerpPoint([0, 0], [8, 4], 0.25)', '[2, 1]'],
      ['P.lerpPoint([60, 90], [300, 160], 0.5)', '[180, 125]'],
    ]),
    test('Three coordinates', 'Três coordenadas', [
      ['P.lerpPoint([0, 0, 0], [2, 4, 8], 0.5)', '[1, 2, 4]'],
      ['P.lerpPoint([1, 1, 1], [1, 1, 9], 0.75)', '[1, 1, 7]'],
    ]),
    test('Back in time', 'De volta no tempo', [
      'const a = [60, 90], b = [300, 160];',
      ['P.lerpPoint(a, b, 0.75)', '[240, 142.5]'],
      ['P.lerpPoint(a, b, 0.25)', '[120, 107.5]', ['an earlier t, asked afterwards', 'um t anterior, pedido depois']],
      ['[a, b]', '[[60, 90], [300, 160]]', ['a and b after the calls', 'a e b depois das chamadas']],
      'const first = P.lerpPoint(a, b, 0.5);',
      'P.lerpPoint(a, b, 0);',
      ['first', '[180, 125]', ['the first answer, after the second call', 'a primeira resposta, depois da segunda chamada']],
    ]),
    test('A point past the ends', 'Um ponto além das pontas', [
      ['P.lerpPoint([0, 0], [8, 4], 1.5)', '[12, 6]'],
      ['P.lerpPoint([0, 0], [8, 4], -0.5)', '[-4, -2]'],
      ['P.lerpPoint([3, 5], [8, 4], 0)', '[3, 5]'],
      ['P.lerpPoint([3, 5], [8, 4], 1)', '[8, 4]'],
    ]),
    test('Fractions and negatives', 'Frações e negativos', [
      ['P.lerp(0.5, -1.1, 0.25)', '0.1', ['0.5 − 1.6 × 0.25', '0,5 − 1,6 × 0,25']],
      ['P.lerpPoint([-0.5, 0.25], [1.5, -0.75], 0.75)', '[1, -0.5]'],
    ]),
  ],

  axes: [
    test('Degrees into radians', 'Graus em radianos', [
      ['P.radians(180)', '3.141593', ['half a turn is π', 'meia volta é π']],
      ['P.radians(90)', '1.570796'],
      ['P.radians(30)', '0.523599'],
    ]),
    test('Zero, a whole turn and backward', 'Zero, uma volta inteira e para trás', [
      ['P.radians(0)', '0'],
      ['P.radians(360)', '6.283185'],
      ['P.radians(-90)', '-1.570796'],
    ]),
    test('The drawn X axis, at 30°', 'O eixo X do desenho, a 30°', [
      ['P.direction(30)', '[0.866025, 0.5]', ['√3/2 across, ½ down', '√3/2 para o lado, ½ para baixo']],
    ]),
    test('The drawn Y axis, at 150°', 'O eixo Y do desenho, a 150°', [
      ['P.direction(150)', '[-0.866025, 0.5]'],
    ]),
    test('The Z axis points up', 'O eixo Z aponta para cima', [
      ['P.direction(-90)', '[0, -1]'],
      ['P.direction(270)', '[0, -1]', ['120° after 150°', '120° depois de 150°']],
    ]),
    test('Across and down', 'Para o lado e para baixo', [
      ['P.direction(0)', '[1, 0]'],
      ['P.direction(90)', '[0, 1]', ['on screen, 90° points down', 'na tela, 90° aponta para baixo']],
      ['P.direction(180)', '[-1, 0]'],
    ]),
    test('Every step has length 1', 'Todo passo tem comprimento 1', [
      ['P.direction(45)', '[0.707107, 0.707107]'],
      ['P.lengthOf(P.direction(73))', '1'],
      ['P.lengthOf(P.direction(200))', '1'],
    ]),
    test('Any angle, not only the whole ones', 'Qualquer ângulo, não só os inteiros', [
      ['P.radians(22.5)', '0.392699'],
      ['P.radians(1)', '0.017453'],
      ['P.radians(720)', '12.566371', ['two turns are 4π', 'duas voltas são 4π']],
      ['P.direction(22.5)', '[0.92388, 0.382683]'],
      ['P.direction(405)', '[0.707107, 0.707107]', ['a turn and 45°', 'uma volta e mais 45°']],
    ]),
  ],

  iso: [
    test('X alone: right and down', 'Só X: para a direita e para baixo', [
      ['P.projectIso([40, 0, 0])', '[34.641016, 20]'],
      ['P.projectIso([1, 0, 0])', '[0.866025, 0.5]'],
    ]),
    test('Y alone: left and down', 'Só Y: para a esquerda e para baixo', [
      ['P.projectIso([0, 40, 0])', '[-34.641016, 20]'],
    ]),
    test('X and Y together: the sideways steps cancel', 'X e Y juntos: os passos para os lados se cancelam', [
      ['P.projectIso([40, 40, 0])', '[0, 40]', ['+34.64 − 34.64 across, 20 + 20 down', '+34,64 − 34,64 para os lados, 20 + 20 para baixo']],
    ]),
    test('Z goes up and leaves u alone', 'Z sobe e não mexe em u', [
      ['P.projectIso([0, 0, 10])', '[0, -10]'],
      ['P.projectIso([40, 40, 15])', '[0, 25]'],
      ['P.projectIso([40, 40, 60])', '[0, -20]', ['more Z, same u', 'mais Z, o mesmo u']],
    ]),
    test('All three at once', 'Os três de uma vez', [
      ['P.projectIso([10, 2, 5])', '[6.928203, 1]'],
      ['P.projectIso([-2, 0, -5])', '[-1.732051, 4]'],
    ]),
    test('Origin and scale, one at a time', 'Origem e escala, uma de cada vez', [
      ['P.isoToScreen([40, 40, 15], [0, 0, 0], 1, [0, 0])', '[0, 25]', ['no center, scale 1, origin 0: the same as projectIso', 'sem centro, escala 1, origem 0: igual a projectIso']],
      ['P.isoToScreen([40, 40, 15], [0, 0, 0], 1, [320, 110])', '[320, 135]', ['the origin moves the result', 'a origem desloca o resultado']],
      ['P.isoToScreen([40, 40, 15], [0, 0, 0], 4, [320, 110])', '[320, 210]', ['the scale stretches the distance to the origin', 'a escala estica a distância até a origem']],
      ['P.isoToScreen([0, 0, 0], [0, 0, 0], 7, [320, 110])', '[320, 110]', ['the scale never moves the origin', 'a escala nunca desloca a origem']],
    ]),
    test('The center leaves before the projection', 'O centro sai antes da projeção', [
      ['P.isoToScreen([40, 40, 0], [40, 40, 0], 4, [320, 110])', '[320, 110]', ['the center lands on the origin', 'o centro cai na origem']],
      ['P.isoToScreen([50, 40, 0], [40, 40, 0], 4, [320, 110])', '[354.641016, 130]'],
      ['P.isoToScreen([10, 0, 0], [0, 10, 0], 2, [0, 0])', '[34.641016, 0]'],
      ['P.isoToScreen([40, 40, 15], [40, 40, 5], 4, [320, 110])', '[320, 70]', ['the center has a height too: 10 above it, times 4', 'o centro também tem altura: 10 acima dele, vezes 4']],
    ]),
    test('Fractions and negatives', 'Frações e negativos', [
      ['P.projectIso([0.5, 0.25, 0.1])', '[0.216506, 0.275]'],
      ['P.isoToScreen([-1.5, 2.5, 0.5], [0.5, -1.5, -0.25], 0.5, [-10.5, 0.25])', '[-13.098076, 0.375]', ['the point minus the center is (−2, 4, 0.75)', 'o ponto menos o centro é (−2, 4, 0,75)']],
    ]),
    test('The point and the center stay where they were', 'O ponto e o centro ficam onde estavam', [
      'const point = [50, 40, 0], center = [40, 40, 0];',
      ['P.isoToScreen(point, center, 4, [320, 110])', '[354.641016, 130]'],
      ['[point, center]', '[[50, 40, 0], [40, 40, 0]]', ['both lists after the call', 'as duas listas depois da chamada']],
    ]),
  ],

  diamond: [
    test('Four corners on the floor', 'Quatro cantos no chão', [
      ['P.square(100)', '[[0, 0, 0], [100, 0, 0], [100, 100, 0], [0, 100, 0]]'],
    ]),
    test('The side changes the size, not the order', 'O lado muda o tamanho, não a ordem', [
      ['P.square(7)[2]', '[7, 7, 0]'],
      ['P.square(0.5)[3]', '[0, 0.5, 0]'],
      ['P.square(7).length', '4', ['closing does not repeat the first corner', 'fechar não repete o primeiro canto']],
    ]),
    test('Each corner is one side away from the next', 'Cada canto fica a um lado do seguinte', [
      'const corners = P.square(2);',
      ['[0, 1, 2, 3].map(i => P.lengthOf(P.subtract(corners[(i + 1) % 4] ?? [], corners[i] ?? [])))', '[2, 2, 2, 2]', ['a diagonal would measure 2.83', 'uma diagonal mediria 2,83']],
    ]),
    test('The edges of a quadrilateral', 'As arestas de um quadrilátero', [
      ['P.ringEdges(4)', '[[0, 1], [1, 2], [2, 3], [3, 0]]'],
    ]),
    test('Triangle and pentagon', 'Triângulo e pentágono', [
      ['P.ringEdges(3)', '[[0, 1], [1, 2], [2, 0]]'],
      ['P.ringEdges(5)[4]', '[4, 0]', ['the last edge returns to corner 0', 'a última aresta volta ao canto 0']],
      ['P.ringEdges(5).length', '5'],
    ]),
    test('The diamond on screen', 'O losango na tela', [
      ['P.square(100).map(corner => P.projectIso(corner))', '[[0, 0], [86.60254, 50], [0, 100], [-86.60254, 50]]'],
    ]),
    test('The outline visits every corner once', 'O contorno passa uma vez por cada canto', [
      ['P.ringEdges(4).map(edge => edge[0])', '[0, 1, 2, 3]', ['where each edge starts', 'onde cada aresta começa']],
      ['P.ringEdges(4).map(edge => edge[1])', '[1, 2, 3, 0]', ['where each edge ends', 'onde cada aresta termina']],
    ]),
  ],

  box: [
    test('Eight corners: the base and the base lifted', 'Oito cantos: a base e a base erguida', [
      ['P.box(2, 3, 5).vertices', '[[0, 0, 0], [2, 0, 0], [2, 3, 0], [0, 3, 0], [0, 0, 5], [2, 0, 5], [2, 3, 5], [0, 3, 5]]'],
    ]),
    test('Height zero: top and base coincide', 'Altura zero: tampo e base coincidem', [
      'const flat = P.box(4, 4, 0).vertices;',
      ['flat.slice(4)', '[[0, 0, 0], [4, 0, 0], [4, 4, 0], [0, 4, 0]]'],
      ['flat.length', '8', ['the eight corners are still there', 'os oito cantos continuam lá']],
      ['P.box(4, 4, 0).faces.length', '6', ['and so are the six faces', 'e as seis faces também']],
    ]),
    test('Lifting changes z and nothing else', 'Erguer muda z e mais nada', [
      'const corners = P.box(2, 3, 5).vertices;',
      ['[0, 1, 2, 3].map(i => P.subtract(corners[i + 4] ?? [], corners[i] ?? []))', '[[0, 0, 5], [0, 0, 5], [0, 0, 5], [0, 0, 5]]'],
    ]),
    test('Base and top', 'A base e o tampo', [
      ['P.box(2, 3, 5).faces[0]', '[0, 3, 2, 1]', ['seen from below, the base runs backward', 'vista por baixo, a base anda ao contrário']],
      ['P.box(2, 3, 5).faces[1]', '[4, 5, 6, 7]'],
    ]),
    test('The four walls', 'As quatro paredes', [
      ['P.box(2, 3, 5).faces.slice(2)', '[[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]'],
    ]),
    test('Each corner belongs to three faces', 'Cada canto pertence a três faces', [
      'const shape = P.box(1, 1, 1);',
      ['shape.faces.length', '6'],
      ['[0, 1, 2, 3, 4, 5, 6, 7].map(corner => shape.faces.filter(face => face.includes(corner)).length)', '[3, 3, 3, 3, 3, 3, 3, 3]'],
    ]),
    test('Every face looks outward', 'Toda face olha para fora', [
      'const shape = P.box(2, 3, 5), middle = [1, 1.5, 2.5];',
      'const outward = face => { const [a, b, c] = face.map(i => shape.vertices[i]); return P.dot(P.faceNormal(a, b, c), P.subtract(a, middle)) > 0; };',
      ['shape.faces.map(outward)', '[true, true, true, true, true, true]', ['the normal of each face points away from the middle', 'a normal de cada face aponta para longe do meio']],
    ]),
    test('Sizes with fractions', 'Tamanhos com fração', [
      ['P.box(0.5, 1.5, 2.5).vertices.slice(1, 3)', '[[0.5, 0, 0], [0.5, 1.5, 0]]'],
      ['P.box(0.5, 1.5, 2.5).vertices[6]', '[0.5, 1.5, 2.5]', ['the corner opposite the origin', 'o canto oposto à origem']],
    ]),
  ],

  visibility: [
    test('Dot product', 'Produto escalar', [
      ['P.dot([1, 2, 3], [4, 5, 6])', '32', ['4 + 10 + 18', '4 + 10 + 18']],
      ['P.dot([1, 0, 0], [0, 1, 0])', '0', ['perpendicular', 'perpendiculares']],
      ['P.dot([0, 0, 2], [0, 0, -3])', '-6', ['opposite', 'opostos']],
    ]),
    test('Cross product', 'Produto vetorial', [
      ['P.cross([1, 0, 0], [0, 1, 0])', '[0, 0, 1]'],
      ['P.cross([0, 1, 0], [1, 0, 0])', '[0, 0, -1]', ['swapping the two flips the result', 'trocar os dois vira o resultado']],
      ['P.cross([1, 2, 3], [4, 5, 6])', '[-3, 6, -3]'],
    ]),
    test('The cross product is perpendicular to both', 'O produto vetorial é perpendicular aos dois', [
      'const a = [2, -1, 4], b = [3, 5, -2];',
      ['[P.dot(P.cross(a, b), a), P.dot(P.cross(a, b), b)]', '[0, 0]'],
      ['P.cross([2, 0, 0], [0, 3, 0])', '[0, 0, 6]', ['its length is the area between them', 'o comprimento é a área entre os dois']],
    ]),
    test('The normal of the top points up', 'A normal do tampo aponta para cima', [
      ['P.faceNormal([0, 0, 5], [2, 0, 5], [2, 3, 5])', '[0, 0, 6]'],
    ]),
    test('The opposite order flips the normal', 'A ordem inversa vira a normal', [
      ['P.faceNormal([2, 3, 5], [2, 0, 5], [0, 0, 5])', '[0, 0, -6]'],
      ['P.faceNormal([0, 0, 0], [0, 3, 0], [2, 3, 0])', '[0, 0, -6]', ['the base, seen from below', 'a base, vista por baixo']],
    ]),
    test('Facing, turned away and edge-on', 'De frente, de costas e de perfil', [
      ['P.isFacing([0, 0, 6], [1, 1, 1])', 'true'],
      ['P.isFacing([0, 0, -6], [1, 1, 1])', 'false'],
      ['P.isFacing([1, -1, 0], [1, 1, 1])', 'false', ['edge-on: the product is zero', 'de perfil: o produto é zero']],
      ['P.isFacing([0.1, 0.2, -0.3], [1, 1, 1])', 'false', ['edge-on too: what is left over is only rounding', 'também de perfil: o que sobra é só arredondamento']],
      ['P.isFacing([0, 0, 0.001], [1, 1, 1])', 'true', ['a tiny face turned to the eye still faces it', 'uma face minúscula virada para o olho continua de frente']],
    ]),
    test('The answer depends on where the eye is', 'A resposta depende de onde o olho está', [
      ['P.isFacing([2, 0, 0], [-3, 4, 5])', 'false', ['the eye is on the other side of the wall', 'o olho está do outro lado da parede']],
      ['P.isFacing([0, 0, -6], [1, 1, -1])', 'true', ['the base, with the eye below the floor', 'a base, com o olho abaixo do chão']],
    ]),
    test('A box seen from above shows three faces', 'Uma caixa vista de cima mostra três faces', [
      'const shape = P.box(2, 3, 5);',
      'const seen = face => { const [a, b, c] = face.map(i => shape.vertices[i]); return P.isFacing(P.faceNormal(a, b, c), [1, 1, 1]); };',
      ['shape.faces.map(seen)', '[false, true, false, true, true, false]', ['the top and the two walls on the eye side', 'o tampo e as duas paredes do lado do olho']],
    ]),
    test('Farthest first', 'O mais distante primeiro', [
      ['P.paintOrder([30, 80, 50])', '[1, 2, 0]'],
      ['P.paintOrder([5])', '[0]'],
      ['P.paintOrder([])', '[]'],
    ]),
    test('A tie keeps the original order', 'O empate mantém a ordem original', [
      'const depths = [10, 20, 10, 20];',
      ['P.paintOrder(depths)', '[1, 3, 0, 2]'],
      ['depths', '[10, 20, 10, 20]', ['the list after the call', 'a lista depois da chamada']],
    ]),
    test('Products with fractions', 'Produtos com fração', [
      ['P.dot([0.5, 2, 1], [1, 0.25, -1.5])', '-0.5', ['0.5 + 0.5 − 1.5', '0,5 + 0,5 − 1,5']],
      ['P.cross([0.5, 0, 2], [0, 1.5, 0])', '[-3, 0, 0.75]'],
      ['P.faceNormal([-1, -0.5, 0], [1, -0.5, 0], [-1, 0.5, 0.5])', '[0, -1, 2]', ['the edges are (2, 0, 0) and (0, 1, 0.5)', 'as arestas são (2, 0, 0) e (0, 1, 0,5)']],
    ]),
    test('The lengths take part in the sign', 'Os comprimentos participam do sinal', [
      ['P.isFacing([1, -1, 0], [4, 3, 0])', 'true', ['4 − 3 is positive', '4 − 3 é positivo']],
      ['P.isFacing([3, -1, 0], [1, 2, 1])', 'true', ['3 − 2 is positive', '3 − 2 é positivo']],
      ['P.isFacing([0, 0, 6], [0, 0, 0.4])', 'true', ['an eye very close to the top', 'um olho muito perto do tampo']],
      ['P.isFacing([0, 0, 6], [3, 4, 0])', 'false', ['the eye at the height of the top sees it edge-on', 'o olho na altura do tampo o vê de perfil']],
    ]),
    test('Many depths, some behind the eye', 'Muitas profundidades, algumas atrás do olho', [
      ['P.paintOrder([-1, 2.5, 2.25, 0, -3, 12, 1, 0.5, 100])', '[8, 5, 1, 2, 6, 7, 3, 0, 4]'],
    ]),
  ],

  light: [
    test('Length 1', 'Comprimento 1', [
      ['P.normalize([3, 0, 4])', '[0.6, 0, 0.8]'],
      ['P.normalize([0, 0, -2])', '[0, 0, -1]'],
      ['P.normalize([0.3, 0, 0.4])', '[0.6, 0, 0.8]', ['shorter than 1, it grows', 'menor que 1, ele cresce']],
    ]),
    test('No direction, no division by zero', 'Sem direção, sem divisão por zero', [
      ['P.normalize([0, 0, 0])', '[0, 0, 0]'],
      ['P.shade([0, 0, 0], [0, 0, 1], 0.2)', '0.2', ['a face with no normal gets the ambient share', 'uma face sem normal fica com a parcela ambiente']],
    ]),
    test('Facing the light', 'De frente para a luz', [
      ['P.shade([0, 0, 1], [0, 0, 1], 0.2)', '1'],
      ['P.shade([0, 0, 1], [0, 0, 1], 0)', '1'],
    ]),
    test('Turned away: only the ambient share', 'De costas: só a parcela ambiente', [
      ['P.shade([0, 0, 1], [0, 0, -1], 0.2)', '0.2', ['never darker than the ambient light', 'nunca mais escuro que a luz ambiente']],
      ['P.shade([0, 0, 1], [1, 0, 0], 0.2)', '0.2', ['edge-on to the light', 'de perfil para a luz']],
      ['P.shade([0, 0, 1], [0, 0, -1], 0)', '0'],
    ]),
    test('At 60°: half of the direct share', 'A 60°: metade da parcela direta', [
      ['P.shade([0, 0, 1], [0, 0.866025, 0.5], 0.2)', '0.6', ['0.2 + 0.8 × 0.5', '0,2 + 0,8 × 0,5']],
      ['P.shade([0, 0, 1], [0, 1, 1], 0)', '0.707107'],
    ]),
    test('A wall lit from the side', 'Uma parede iluminada de lado', [
      ['P.shade([1, 0, 0], [1, 0, 0], 0.2)', '1', ['the light comes straight at the wall', 'a luz vem de frente para a parede']],
      ['P.shade([0, 1, 0], [0, 0.866025, 0.5], 0.2)', '0.89282', ['30° from the normal: 0.2 + 0.8 × 0.866', 'a 30° da normal: 0,2 + 0,8 × 0,866']],
      ['P.shade([-1, 0, 0], [1, 0, 1], 0.2)', '0.2', ['the opposite wall gets only the ambient share', 'a parede oposta fica só com a parcela ambiente']],
    ]),
    test('Longer vectors, the same tone', 'Vetores mais longos, o mesmo tom', [
      ['P.shade([0, 0, 5], [0, 0, 9], 0.2)', '1'],
      ['P.shade([0, 0, 40], [0, 8.66025, 5], 0.2)', '0.6'],
    ]),
    test('The vector stays as it was', 'O vetor fica como estava', [
      'const v = [3, 0, 4];',
      'P.normalize(v);',
      ['v', '[3, 0, 4]', ['v after the call', 'v depois da chamada']],
      'const zero = [0, 0, 0];',
      ['P.normalize(zero) === zero', 'false', ['a copy, not the same list', 'uma cópia, não a mesma lista']],
      ['P.shade([0, 0, 1], [0, 0, -1], 1)', '1', ['all ambient: every face at full brightness', 'tudo ambiente: toda face com o brilho máximo']],
    ]),
    test('Vectors that point down, or in between', 'Vetores que apontam para baixo ou no meio', [
      ['P.normalize([1, 2, 2])', '[0.333333, 0.666667, 0.666667]'],
      ['P.shade([0, 0, -1], [0, 0, -1], 0.2)', '1', ['a base lit from below', 'uma base iluminada por baixo']],
      ['P.shade([0.6, 0, 0.8], [0, -0.6, 0.8], 0.2)', '0.712', ['0.2 + 0.8 × 0.64', '0,2 + 0,8 × 0,64']],
    ]),
  ],

  camera: [
    test('Facing the Y axis, at floor level', 'De frente para o eixo Y, na altura do chão', [
      ['P.cameraBasis(0, 0)', '{ right: [1, 0, 0], up: [0, 0, 1], forward: [0, -1, 0] }'],
    ]),
    test('A quarter turn', 'Um quarto de volta', [
      ['P.cameraBasis(90, 0)', '{ right: [0, -1, 0], up: [0, 0, 1], forward: [-1, 0, 0] }'],
    ]),
    test('From straight above', 'Bem de cima', [
      ['P.cameraBasis(0, 90)', '{ right: [1, 0, 0], up: [0, -1, 0], forward: [0, 0, -1] }', ['no special case and no NaN', 'sem caso especial e sem NaN']],
    ]),
    test('The isometric view', 'A vista isométrica', [
      ['P.cameraBasis(45, 35.26439)', '{ right: [0.707107, -0.707107, 0], up: [-0.408248, -0.408248, 0.816497], forward: [-0.57735, -0.57735, -0.57735] }'],
    ]),
    test('Three directions of length 1, perpendicular to each other', 'Três direções de comprimento 1, perpendiculares entre si', [
      'const basis = P.cameraBasis(20, 50);',
      ['[P.lengthOf(basis.right), P.lengthOf(basis.up), P.lengthOf(basis.forward)]', '[1, 1, 1]'],
      ['[P.dot(basis.right, basis.up), P.dot(basis.up, basis.forward), P.dot(basis.forward, basis.right)]', '[0, 0, 0]'],
    ]),
    test('A point seen from the camera', 'Um ponto visto da câmera', [
      'const basis = P.cameraBasis(0, 0);',
      ['P.toCamera([3, 4, 5], [0, 10, 0], basis)', '[3, 5, 6]', ['3 to the right, 5 up, 6 ahead', '3 à direita, 5 acima, 6 à frente']],
      ['P.toCamera([0, 20, 0], [0, 10, 0], basis)', '[0, 0, -10]', ['behind the camera the depth is negative', 'atrás da câmera a profundidade é negativa']],
      ['P.toCamera([0, 10, 0], [0, 10, 0], basis)', '[0, 0, 0]'],
    ]),
    test('The camera recovers the isometric drawing', 'A câmera recupera o desenho isométrico', [
      'const k = Math.sqrt(1.5);',
      'const seen = point => { const [x, y] = P.toCamera(point, [0, 0, 0], P.cameraBasis(45, 35.26439)); return [k * x, -k * y]; };',
      ['seen([40, 40, 15])', '[0, 25]', ['√1.5 × (x, −y) is projectIso', '√1,5 × (x, −y) é projectIso']],
      ['seen([40, 0, 0])', '[34.641016, 20]'],
    ]),
    test('The sphere: the equator', 'A esfera: o equador', [
      ['P.sphere(0, 0)', '[1, 0, 0]'],
      ['P.sphere(Math.PI / 2, 0)', '[0, 1, 0]'],
      ['P.sphere(Math.PI / 6, 0)', '[0.866025, 0.5, 0]', ['30° east', '30° leste']],
    ]),
    test('The sphere: latitude and the pole', 'A esfera: a latitude e o polo', [
      ['P.sphere(0, Math.PI / 3)', '[0.5, 0, 0.866025]', ['at 60° the parallel has half the radius', 'a 60° o paralelo tem metade do raio']],
      ['P.sphere(1.2, Math.PI / 2)', '[0, 0, 1]'],
      ['P.sphere(-2, Math.PI / 2)', '[0, 0, 1]', ['at the pole every longitude is the same point', 'no polo toda longitude é o mesmo ponto']],
      ['P.lengthOf(P.sphere(1.1, -0.7))', '1'],
    ]),
    test('The eye moves, the point moves the other way', 'O olho anda, o ponto vai para o outro lado', [
      'const basis = P.cameraBasis(0, 0);',
      ['P.toCamera([3, 4, 5], [2, 10, 0], basis)', '[1, 5, 6]', ['the eye 2 to the right: 3 − 2 across', 'o olho 2 à direita: 3 − 2 para o lado']],
      ['P.toCamera([3, 4, 5], [2, 10, 1], basis)', '[1, 4, 6]', ['the eye 1 higher: 5 − 1 up', 'o olho 1 acima: 5 − 1 de altura']],
      ['P.toCamera([1.5, -2, 0.5], [10, 3, 4], P.cameraBasis(90, 0))', '[5, -3.5, 8.5]', ['the point minus the eye is (−8.5, −5, −3.5)', 'o ponto menos o olho é (−8,5, −5, −3,5)']],
      ['P.toCamera([0, 0, 0], [-1, -2, -3], basis)', '[1, 3, -2]', ['an eye with negative coordinates', 'um olho com coordenadas negativas']],
    ]),
    test('All the way around, and from below', 'A volta inteira, e por baixo', [
      ['P.cameraBasis(-90, 0)', '{ right: [0, 1, 0], up: [0, 0, 1], forward: [1, 0, 0] }'],
      ['P.cameraBasis(210, -30)', '{ right: [-0.866025, 0.5, 0], up: [-0.25, -0.433013, 0.866025], forward: [0.433013, 0.75, 0.5] }', ['below the floor the camera looks up', 'abaixo do chão a câmera olha para cima']],
      ['P.cameraBasis(22.5, 0).right', '[0.92388, -0.382683, 0]'],
      ['P.cameraBasis(450, 0).right', '[0, -1, 0]', ['a turn and 90°', 'uma volta e mais 90°']],
    ]),
    test('The sphere: west, south and both angles at once', 'A esfera: oeste, sul e os dois ângulos juntos', [
      ['P.sphere(-Math.PI / 2, 0)', '[0, -1, 0]', ['90° west', '90° oeste']],
      ['P.sphere(0, -Math.PI / 6)', '[0.866025, 0, -0.5]', ['30° south', '30° sul']],
      ['P.sphere(Math.PI / 3, Math.PI / 4)', '[0.353553, 0.612372, 0.707107]'],
    ]),
  ],

  perspective: [
    test('The focal length', 'A distância focal', [
      ['P.focalLength(400, Math.PI / 2)', '200', ['a 90° field: tan 45° is 1', 'campo de 90°: tan 45° é 1']],
      ['P.focalLength(400, Math.PI / 3)', '346.410162'],
      ['P.focalLength(800, Math.PI / 2)', '400'],
    ]),
    test('A narrower field, a longer focal length', 'Campo mais estreito, distância focal maior', [
      ['P.focalLength(400, Math.PI / 6)', '746.410162'],
      ['P.focalLength(400, P.radians(90))', '200', ['the field of view arrives in radians', 'o campo de visão chega em radianos']],
    ]),
    test('Orthographic: the depth stays out', 'Ortográfica: a profundidade fica de fora', [
      ['P.projectOrtho([10, 5, 100], 2, [320, 200])', '[340, 190]'],
      ['P.projectOrtho([10, 5, 900], 2, [320, 200])', '[340, 190]', ['nine times as far, the same place', 'nove vezes mais longe, o mesmo lugar']],
    ]),
    test('Camera Y goes up, screen V goes down', 'O Y da câmera sobe, o V da tela desce', [
      ['P.projectOrtho([0, 10, 50], 1, [320, 200])', '[320, 190]'],
      ['P.projectPerspective([0, 10, 100], 200, [320, 200])', '[320, 180]'],
    ]),
    test('Perspective: divide by the depth', 'Perspectiva: dividir pela profundidade', [
      ['P.projectPerspective([10, 0, 100], 200, [320, 200])', '[340, 200]', ['200 × 10 / 100', '200 × 10 / 100']],
      ['P.projectPerspective([10, 0, 200], 200, [320, 200])', '[330, 200]', ['twice the depth, half the offset', 'o dobro da profundidade, metade do afastamento']],
    ]),
    test('On the image plane nothing changes size', 'No plano de imagem nada muda de tamanho', [
      ['P.projectPerspective([30, -40, 200], 200, [0, 0])', '[30, 40]', ['depth equal to the focal length', 'profundidade igual à distância focal']],
      ['P.projectPerspective([0, 0, 37], 123, [320, 200])', '[320, 200]', ['on the camera axis: the center', 'no eixo da câmera: o centro']],
    ]),
    test('From field of view to screen', 'Do campo de visão à tela', [
      'const focal = P.focalLength(400, P.radians(90));',
      ['P.projectPerspective([100, 0, 400], focal, [320, 200])', '[370, 200]'],
      ['P.projectPerspective([100, 200, 400], focal, [320, 200])', '[370, 100]'],
    ]),
    test('Fractions and negatives', 'Frações e negativos', [
      ['P.focalLength(401, Math.PI / 2)', '200.5'],
      ['P.projectOrtho([-10, -5.5, 100], 0.5, [-3.5, 0.25])', '[-8.5, 3]'],
      ['P.projectPerspective([-0.5, 0.25, 2], 100.5, [10.5, -4])', '[-14.625, -16.5625]', ['100.5 × 0.5 / 2 is 25.125', '100,5 × 0,5 / 2 é 25,125']],
      ['P.projectPerspective([1, 0, 0.5], 600, [0, 0])', '[1200, 0]', ['depth below 1 makes it larger', 'profundidade abaixo de 1 aumenta']],
    ]),
  ],

  clip: [
    test('All in front: left as it is', 'Inteiro à frente: fica como está', [
      ['P.clipSegment([0, 0, 2], [4, 2, 6], 1)', '[[0, 0, 2], [4, 2, 6]]'],
      ['P.clipSegment([1, 1, 1], [2, 2, 5], 1)', '[[1, 1, 1], [2, 2, 5]]', ['on the plane counts as in front', 'em cima do plano conta como à frente']],
      ['P.clipSegment([0, 0, 1], [5, 0, 1], 1)', '[[0, 0, 1], [5, 0, 1]]', ['lying on the plane: nothing to divide', 'deitado sobre o plano: nada a dividir']],
    ]),
    test('All behind: nothing to draw', 'Inteiro atrás: nada a desenhar', [
      ['P.clipSegment([0, 0, -3], [1, 1, 0.5], 1)', 'null'],
      ['P.clipPolygon([[0, 0, -3], [1, 1, 0.5], [2, 0, 0]], 1)', '[]'],
      ['P.clipPolygon([[0, 0, 1], [1, 1, 4.5], [2, 0, 4]], 1)', '[[0, 0, 1], [1, 1, 4.5], [2, 0, 4]]', ['the same face, 4 farther ahead: all of it', 'a mesma face, 4 mais à frente: ela inteira']],
    ]),
    test('Crossing: it ends at the intersection', 'Atravessa: termina na interseção', [
      ['P.clipSegment([0, 0, -1], [6, 3, 2], 1)', '[[4, 2, 1], [6, 3, 2]]', ['two thirds of the way from a to b', 'a dois terços do caminho de a até b']],
    ]),
    test('The ends keep their order', 'As pontas mantêm a ordem', [
      ['P.clipSegment([6, 3, 2], [0, 0, -1], 1)', '[[6, 3, 2], [4, 2, 1]]'],
      ['P.clipSegment([0, 0, 0], [0, 8, 4], 2)', '[[0, 4, 2], [0, 8, 4]]', ['another near plane', 'outro plano próximo']],
      ['P.clipSegment([0, 8, 4], [0, 2, 1], 2)', '[[0, 8, 4], [0, 4, 2]]', ['the end at depth 1 is behind this plane', 'a ponta na profundidade 1 está atrás deste plano']],
    ]),
    test('One corner behind: the triangle gains a corner', 'Um canto atrás: o triângulo ganha um canto', [
      ['P.clipPolygon([[0, 0, 3], [4, 0, 3], [2, 0, -1]], 1)', '[[0, 0, 3], [4, 0, 3], [3, 0, 1], [1, 0, 1]]'],
    ]),
    test('Two corners behind: a smaller triangle', 'Dois cantos atrás: um triângulo menor', [
      ['P.clipPolygon([[0, 0, 3], [4, 0, -1], [-4, 0, -1]], 1)', '[[0, 0, 3], [2, 0, 1], [-2, 0, 1]]'],
    ]),
    test('All in front: the same polygon', 'Inteiro à frente: o mesmo polígono', [
      ['P.clipPolygon([[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]], 1)', '[[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]]'],
    ]),
    test('Corners exactly on the plane stay', 'Cantos exatamente sobre o plano ficam', [
      ['P.clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 6]], 1)', '[[0, 0, 1], [4, 0, 1], [4, 3, 6]]', ['on the plane counts as in front', 'em cima do plano conta como à frente']],
    ]),
    test('A face against another near plane', 'Uma face contra outro plano próximo', [
      ['P.clipPolygon([[0, 0, 4], [4, 0, 4], [2, 0, 0]], 2)', '[[0, 0, 4], [4, 0, 4], [3, 0, 2], [1, 0, 2]]'],
      ['P.clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 1.5]], 2)', '[]', ['in front of the eye, but closer than the plane', 'à frente do olho, mas mais perto que o plano']],
    ]),
    test('Clip first, divide afterwards', 'Recortar primeiro, dividir depois', [
      'const visible = P.clipSegment([0, 0, -1], [6, 3, 2], 1) ?? [];',
      ['visible.map(point => P.projectPerspective(point, 200, [320, 200]))', '[[1120, -200], [920, -100]]', ['every depth is at least 1 when the division happens', 'toda profundidade vale pelo menos 1 na hora da divisão']],
    ]),
    test('A near plane at 0.5', 'Um plano próximo em 0,5', [
      ['P.clipSegment([0, 0, 0.25], [1, 0, 0.75], 0.5)', '[[0.5, 0, 0.5], [1, 0, 0.75]]'],
      ['P.clipPolygon([[0, 0, 0.75], [1, 0, 0.75], [0.5, 0, 0.25]], 0.5)', '[[0, 0, 0.75], [1, 0, 0.75], [0.75, 0, 0.5], [0.25, 0, 0.5]]'],
    ]),
    test('Corner 0 behind, and a face with six corners', 'O canto 0 atrás, e uma face de seis cantos', [
      ['P.clipPolygon([[2, 0, -1], [0, 0, 3], [4, 0, 3]], 1)', '[[1, 0, 1], [0, 0, 3], [4, 0, 3], [3, 0, 1]]', ['the edge 0 → 1 comes first, and its corner too', 'a aresta 0 → 1 vem primeiro, e o canto dela também']],
      ['P.clipPolygon([[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]], 1)', '[[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]]'],
    ]),
    test('What it receives is not cut', 'O que ela recebe não é cortado', [
      'const a = [0, 0, -1], b = [6, 3, 2], face = [[0, 0, 3], [4, 0, -1], [-4, 0, -1]];',
      ['P.clipSegment(a, b, 1)', '[[4, 2, 1], [6, 3, 2]]'],
      ['[a, b]', '[[0, 0, -1], [6, 3, 2]]', ['the two ends after the call: the camera may move back', 'as duas pontas depois da chamada: a câmera pode recuar']],
      ['P.clipPolygon(face, 1)', '[[0, 0, 3], [2, 0, 1], [-2, 0, 1]]'],
      ['face', '[[0, 0, 3], [4, 0, -1], [-4, 0, -1]]', ['the face after the call', 'a face depois da chamada']],
    ]),
  ],

  signal: [
    test('The length of the route', 'O comprimento da rota', [
      ['P.pathLength([[0, 0, 0], [30, 0, 0], [30, 40, 0]])', '70'],
      ['P.pathLength([[0, 0, 0], [2, 3, 6]])', '7', ['measured in the world, in three dimensions', 'medido no mundo, em três dimensões']],
      ['P.pathLength([[5, 5, 5]])', '0'],
    ]),
    test('The distance picks the stretch', 'A distância escolhe o trecho', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.pointAt(route, 15)', '[15, 0, 0]'],
      ['P.pointAt(route, 30)', '[30, 0, 0]', ['exactly at the corner', 'exatamente na esquina']],
      ['P.pointAt(route, 50)', '[30, 20, 0]', ['30 on the first stretch, 20 on the second', '30 no primeiro trecho, 20 no segundo']],
    ]),
    test('Before the start and past the end', 'Antes do começo e depois do fim', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.pointAt(route, 70)', '[30, 40, 0]'],
      ['P.pointAt(route, 999)', '[30, 40, 0]'],
      ['P.pointAt(route, -5)', '[0, 0, 0]'],
    ]),
    test('A route up in the air, away from the origin', 'Uma rota no alto, longe da origem', [
      'const route = [[5, 5, 10], [5, 5, 30]];',
      ['P.pointAt(route, 5)', '[5, 5, 15]', ['a quarter of the way up', 'um quarto da subida']],
      ['P.pointAt(route, -5)', '[5, 5, 10]', ['the first point of the route, not of the world', 'o primeiro ponto da rota, não o do mundo']],
    ]),
    test('Constant speed, around the corner too', 'Velocidade constante, também na esquina', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.signal(route, 10, 1.5).position', '[15, 0, 0]'],
      ['P.signal(route, 10, 2.5).position', '[25, 0, 0]'],
      ['P.signal(route, 10, 3.5).position', '[30, 5, 0]', ['one more second, ten more units', 'um segundo a mais, dez unidades a mais']],
    ]),
    test('Arriving lights the destination', 'A chegada acende o destino', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.signal(route, 10, 6.9).lit', '0'],
      ['P.signal(route, 10, 7)', '{ position: [30, 40, 0], lit: 1 }', ['70 units at 10 per second', '70 unidades a 10 por segundo']],
    ]),
    test('The way back, and around again', 'A volta, e de novo', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.signal(route, 10, 9)', '{ position: [30, 20, 0], lit: 1 }'],
      ['P.signal(route, 10, 14)', '{ position: [0, 0, 0], lit: 0 }', ['back at the start, which lights up in turn', 'de volta ao começo, que acende por sua vez']],
      ['P.signal(route, 10, 15.5).position', '[15, 0, 0]'],
      ['P.signal(route, 10, 29.5)', '{ position: [15, 0, 0], lit: 0 }', ['two full round trips are 28 s', 'duas idas e voltas completas são 28 s']],
    ]),
    test('Negative seconds count as zero', 'Segundos negativos valem como zero', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.signal(route, 10, -3)', '{ position: [0, 0, 0], lit: 0 }'],
      ['P.signal(route, 10, -9)', '{ position: [0, 0, 0], lit: 0 }'],
      ['P.signal([[5, 5, 10], [5, 5, 30]], 10, -3)', '{ position: [5, 5, 10], lit: 0 }', ['another route: its first point', 'outra rota: o primeiro ponto dela']],
    ]),
    test('The same second, the same answer', 'O mesmo segundo, a mesma resposta', [
      'const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];',
      ['P.signal(route, 10, 9).position', '[30, 20, 0]'],
      ['P.signal(route, 10, 3).position', '[30, 0, 0]', ['an earlier second, asked afterwards', 'um segundo anterior, pedido depois']],
      ['P.signal(route, 10, 9).position', '[30, 20, 0]'],
    ]),
    test('Routes that would divide by zero', 'Rotas que dividiriam por zero', [
      ['P.pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 5)', '[5, 0, 0]', ['a stretch of length zero', 'um trecho de comprimento zero']],
      ['P.pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 0)', '[0, 0, 0]'],
      ['P.signal([[1, 2, 3]], 10, 4)', '{ position: [1, 2, 3], lit: 0 }', ['a route with a single point', 'uma rota de um ponto só']],
    ]),
    test('Short stretches and negative coordinates', 'Trechos curtos e coordenadas negativas', [
      ['P.pathLength([[0, 0, 0], [0.5, 0, 0], [0.5, 0.25, 0]])', '0.75'],
      ['P.pointAt([[0, 0, 0], [0.5, 0, 0], [0.5, 10, 0]], 0.25)', '[0.25, 0, 0]', ['inside a stretch shorter than 1', 'dentro de um trecho menor que 1']],
      ['P.pointAt([[-10, 0, 0], [10, 0, 0]], 5)', '[-5, 0, 0]'],
      ['P.signal([[-10, 0, 0], [10, 0, 0]], 2.5, 2)', '{ position: [-5, 0, 0], lit: 0 }', ['2.5 per second for 2 s', '2,5 por segundo durante 2 s']],
    ]),
    test('A route that ends where it started', 'Uma rota que termina onde começou', [
      'const loop = [[0, 0, 0], [10, 0, 0], [10, 10, 0], [0, 10, 0], [0, 0, 0]];',
      ['P.pathLength(loop)', '40'],
      ['P.pointAt(loop, 35)', '[0, 5, 0]', ['halfway along the last stretch', 'no meio do último trecho']],
      ['P.signal(loop, 10, 3.5)', '{ position: [0, 5, 0], lit: 0 }'],
      ['P.signal(loop, 10, 4.5)', '{ position: [0, 5, 0], lit: 1 }', ['5 past the end, on the way back', '5 depois do fim, já na volta']],
    ]),
  ],
};
