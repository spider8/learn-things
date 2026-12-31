import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore

/// As contas do motor, conferidas contra valores feitos à mão e contra propriedades que valem
/// para qualquer câmera. Nenhum esperado aqui sai da referência: a referência é que é posta à prova.

private let tolerance = 1e-9

private func numbers(_ expression: String, mine: [MinePiece] = []) async throws -> [Double] {
    let value = try await engine.evaluate(expression, mine: mine)
    return try #require(value.array?.compactMap(\.number) ?? value.number.map { [$0] }, "\(expression) → \(value)")
}

private func close(_ a: [Double], _ b: [Double], _ tolerance: Double = tolerance) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= tolerance }
}

private func mistaken(_ id: String, _ find: String, _ replace: String) throws -> [MinePiece] {
    let checkpoint = try #require(checkpoint(id, .en))
    #expect(checkpoint.solution.contains(find), "\(id): a solução não tem \(find)")
    return [MinePiece(file: SourceFile(name: id, code: checkpoint.solution.replacingOccurrences(of: find, with: replace)), names: checkpoint.pieces)]
}

// MARK: Isométrica e caixa

@Test func isometricUnitExampleAndHeightOnlyMovesV() async throws {
    #expect(close(try await numbers("projectIso([40, 40, 15])"), [0, 25]))
    #expect(close(try await numbers("projectIso([40, 0, 0])"), [20 * 3.0.squareRoot(), 20]))
    #expect(close(try await numbers("projectIso([0, 40, 0])"), [-20 * 3.0.squareRoot(), 20]))
    let column = try await numbers("[0, 15, 60, -7].map(z => projectIso([12, -31, z])[0])")
    let sameU = column.allSatisfy { abs($0 - column[0]) <= tolerance }
    #expect(sameU, "\(column)")
}

@Test func boxOfZeroHeightHasItsTopOnItsBottom() async throws {
    let flat = try await numbers("box(100, 60, 0).vertices.flat()")
    #expect(Array(flat[0..<12]) == Array(flat[12..<24]))
    var scene = LabScene()
    scene.enter(7)
    let labels = try await engine.frame(scene, mine: [], language: .en).shapes.compactMap(\.text)
    let merged = ["0/4", "1/5", "2/6", "3/7"].allSatisfy { labels.contains($0) }
    #expect(merged, "\(labels)")
    scene.volume.height = 40
    let apart = try await engine.frame(scene, mine: [], language: .en).shapes.compactMap(\.text)
    let separate = (0...7).allSatisfy { apart.contains(String($0)) }
    #expect(separate, "\(apart)")
}

// MARK: Câmera

/// A câmera isométrica do curso reproduz o desenho da parte 2: 45° de órbita, asin(1/√3) de
/// elevação e a ampliação de √1,5.
@Test func isometricCameraReproducesTheIsometricDrawing() async throws {
    let points = "[[40, 40, 15], [100, 0, 0], [-30, 55, 70], [0, 0, 100]]"
    let drawn = try await numbers("\(points).map(p => projectIso(p)).flat()")
    let seen = try await numbers("""
        \(points).map(p => projectOrtho(toCamera(p, [0, 0, 0], cameraBasis(ISO_AZIMUTH, ISO_ELEVATION)), ISO_STRETCH, [0, 0])).flat()
        """)
    #expect(close(drawn, seen, 1e-9))
    #expect(abs(LabScene.isoElevation - 35.264389682754654) < 1e-12)
}

@Test func cameraBasisIsOrthonormalIncludingStraightDown() async throws {
    for (azimuth, elevation) in [(45.0, LabScene.isoElevation), (0, 90), (-130, 0), (210, 67)] {
        let grams = try await numbers("""
            (() => { const b = cameraBasis(\(azimuth), \(elevation)); const v = [b.right, b.up, b.forward];
              return v.flatMap(a => v.map(c => dot(a, c))); })()
            """)
        #expect(close(grams, [1, 0, 0, 0, 1, 0, 0, 0, 1]), "azimute \(azimuth), elevação \(elevation)")
    }
    // De cima, a direita continua sendo uma direção de verdade: a base não degenera.
    #expect(close(try await numbers("cameraBasis(0, 90).right"), [1, 0, 0]))
    #expect(close(try await numbers("cameraBasis(0, 90).forward"), [0, 0, -1]))
}

@Test func turningTheCameraChangesVisibleFacesAndKeepsWorldMeasures() async throws {
    func facesDrawn(_ azimuth: Double) async throws -> Set<Int> {
        var scene = LabScene()
        scene.enter(10)
        scene.camera.azimuth = azimuth
        let frame = try await engine.frame(scene, mine: [], language: .en)
        return Set(frame.shapes.compactMap { $0.pick?.kind == .face && $0.pick?.part == 0 ? $0.pick?.index : nil })
    }
    let front = try await facesDrawn(45), back = try await facesDrawn(225)
    #expect(front.count == 3 && back.count == 3)
    #expect(front.intersection(back) == [1], "só a tampa aparece dos dois lados")

    // As distâncias entre pontos no espaço da câmera são as do mundo, para qualquer câmera.
    let world = try await numbers("lengthOf(subtract([70, -20, 35], [-10, 40, 5]))")
    for (azimuth, elevation) in [(45.0, 35.0), (200, 80), (-75, 5)] {
        let seen = try await numbers("""
            (() => { const b = cameraBasis(\(azimuth), \(elevation)); const eye = [300, -120, 90];
              return lengthOf(subtract(toCamera([70, -20, 35], eye, b), toCamera([-10, 40, 5], eye, b))); })()
            """)
        #expect(close(seen, world))
    }
}

// MARK: Perspectiva e recorte

@Test func doublingDepthHalvesTheOffsetOnlyInPerspective() async throws {
    let focal = try await numbers("focalLength(400, radians(90))")
    #expect(close(focal, [200]))
    let near = try await numbers("projectPerspective([30, 12, 100], 200, [320, 200])")
    let far = try await numbers("projectPerspective([30, 12, 200], 200, [320, 200])")
    #expect(close(near, [380, 176]) && close(far, [350, 188]))
    #expect(abs((near[0] - 320) - 2 * (far[0] - 320)) <= tolerance)
    let flatNear = try await numbers("projectOrtho([30, 12, 100], 1.5, [320, 200])")
    let flatFar = try await numbers("projectOrtho([30, 12, 200], 1.5, [320, 200])")
    #expect(close(flatNear, [365, 182]) && close(flatNear, flatFar))
}

@Test func anEdgeThroughTheNearPlaneEndsAtTheCrossing() async throws {
    // De profundidade −2 a 6 com o plano em 2: metade do caminho.
    let cut = try await numbers("clipSegment([0, 0, -2], [8, 4, 6], 2).flat()")
    #expect(close(cut, [4, 2, 2, 8, 4, 6]))
    #expect(try await engine.evaluate("clipSegment([0, 0, -2], [8, 4, 1], 2)") == .null)
    // Um triângulo com um canto atrás vira um quadrilátero, e nenhum canto fica atrás do plano.
    let kept = try await numbers("clipPolygon([[0, 0, -2], [8, 0, 6], [0, 8, 6]], 2).flat()")
    #expect(kept.count == 12)
    let inFront = stride(from: 2, to: 12, by: 3).allSatisfy { kept[$0] >= 2 - tolerance }
    #expect(inFront, "\(kept)")
}

/// Com a câmera dentro da placa, tudo o que chega ao desenho passou pelo recorte: nenhuma
/// coordenada fora da validação, e o SVG exportado é um XML que abre.
@Test func noInvalidCoordinateReachesTheDrawingOrTheSVG() async throws {
    var scene = LabScene.board
    scene.camera.perspective = true
    for (distance, elevation) in [(40.0, 5.0), (60, 12), (120, 0), (40, 90)] {
        scene.camera.distance = distance
        scene.camera.elevation = elevation
        let frame = try await engine.frame(scene, mine: [], language: .pt)
        #expect(frame.isValid)
        #expect(!frame.shapes.isEmpty)
        let svg = frame.svg
        #expect(!svg.lowercased().contains("nan") && !svg.contains("inf"))
        #expect(XMLParser(data: Data(svg.utf8)).parse(), "o SVG não é um XML válido")
    }
}

@Test func invalidShapesAreRejected() throws {
    func drawing(_ shape: String) throws -> Drawing {
        try JSONDecoder().decode(Drawing.self, from: Data("{\"paper\":0,\"shapes\":[\(shape)],\"trace\":[]}".utf8))
    }
    #expect(try drawing(#"{"kind":"dot","points":[[1,2]],"fill":255,"radius":4}"#).isValid)
    #expect(try !drawing(#"{"kind":"dot","points":[[1e9,2]],"fill":255,"radius":4}"#).isValid)
    #expect(try !drawing(#"{"kind":"area","points":[[1,2],[3,4]],"fill":255}"#).isValid)
    #expect(try !drawing(#"{"kind":"line","points":[[1,2],[3]],"stroke":255}"#).isValid)
    #expect(try !drawing(#"{"kind":"text","points":[[1,2]],"fill":255}"#).isValid)
    // NaN vira null no JSON, e null não é um número: o quadro inteiro não decodifica.
    #expect(throws: (any Error).self) { try drawing(#"{"kind":"dot","points":[[null,2]],"fill":255,"radius":4}"#) }
}

/// Uma peça que divide antes de recortar manda um canto para o infinito: nada é desenhado, e a
/// tela diz por quê.
@Test func aPieceThatBreaksGeometryStopsTheFrame() async throws {
    let mine = try mistaken("perspective", "const depth = p[2];", "const depth = 0;")
    var scene = LabScene.board
    scene.camera.perspective = true
    await #expect(throws: EngineFailure.self) { try await engine.frame(scene, mine: mine, language: .en) }
    let thrown = try mistaken("light", "const size = lengthOf(v);", "const size = lengthOf(v); throw new Error('boom');")
    do {
        _ = try await engine.frame(.board, mine: thrown, language: .en)
        Issue.record("a peça lançou e o quadro saiu assim mesmo")
    } catch {
        #expect(String(describing: error).contains("boom"))
    }
}

/// O aviso diz qual peça quebrou, com o título dela, em cada jeito de quebrar.
@Test(arguments: [
    ("light", "const size = lengthOf(v);", "const size = lengthOf(v); throw new Error('boom');", "boom"),
    ("light", "const size = lengthOf(v);", "const size = lengthOf(v); nada();", "não existe nada com o nome \"nada\""),
    ("light", "const size = lengthOf(v);", "return undefined; const size = 1;", "undefined"),
    ("perspective", "const depth = p[2];", "const depth = NaN;", "NaN"),
    ("perspective", "const depth = p[2];", "const depth = 0;", "`projectPerspective`"),
    ("light", "const size = lengthOf(v);", "while (true) {} const size = 1;", "demorou demais"),
])
func theWarningNamesThePiece(id: String, find: String, replace: String, reason: String) async throws {
    let piece = try #require(checkpoint(id, .pt))
    let code = piece.solution.replacingOccurrences(of: find, with: replace)
    #expect(code != piece.solution)
    // Uma peça certa antes da quebrada: o aviso não pode culpar a primeira da lista.
    let right = try #require(checkpoint("axes", .pt))
    let mine = [MinePiece(file: SourceFile(name: right.id, code: right.solution), names: right.pieces, title: right.title),
                MinePiece(file: SourceFile(name: id, code: code), names: piece.pieces, title: piece.title)]
    var scene = LabScene.board
    scene.camera.perspective = true
    do {
        _ = try await engine.frame(scene, mine: mine, language: .pt)
        Issue.record("a peça quebrou e o quadro saiu assim mesmo")
    } catch {
        let words = String(describing: error)
        #expect(words.contains(piece.title), "\(words)")
        #expect(!words.contains(right.title), "\(words)")
        #expect(words.contains(reason.replacingOccurrences(of: "`", with: "")), "\(words)")
    }
    // Consertada a peça, o desenho volta.
    let fixed = [MinePiece(file: SourceFile(name: id, code: piece.solution), names: piece.pieces, title: piece.title)]
    #expect(try await engine.frame(scene, mine: fixed, language: .pt).isValid)
}

// MARK: Onde a primeira diferença aparece

@Test func theFirstDivergencePointsAtTheTransformation() async throws {
    var scene = LabScene()
    scene.enter(7)
    scene.volume.height = 50
    let expected = try await engine.frame(scene, mine: [], language: .en)
    #expect(expected.firstDivergence(from: expected) == nil)

    // Z com o sinal trocado: Local e Mundo batem, a conta que diverge é o v da isométrica.
    let sign = try await engine.frame(scene, mine: try mistaken("iso", "/ 2 - z]", "/ 2 + z]"), language: .en)
    let first = try #require(sign.firstDivergence(from: expected))
    #expect(first.section == "Isometric" && first.label == "v")
    // A sobreposição mostra só o que a referência desenha e o aluno não.
    #expect(expected.shapes(missingFrom: expected).isEmpty)
    #expect(!expected.shapes(missingFrom: sign).isEmpty)

    // Na câmera, graus tratados como radianos estragam a base antes de tudo o mais.
    scene.enter(10)
    let reference = try await engine.frame(scene, mine: [], language: .en)
    let degrees = try await engine.frame(scene, mine: try mistaken("axes", "const angle = radians(degrees);", "const angle = degrees;"), language: .en)
    #expect(try #require(degrees.firstDivergence(from: reference)).section == "Camera")
}

// MARK: Sinal

/// `g * (π / 180)` passa nos testes da peça e difere da referência na última casa: a tela tem de
/// dizer que o desenho é o mesmo, em qualquer ângulo.
@Test func roundingIsNotADifferentDrawing() async throws {
    let mine = try mistaken("axes", "(degrees * Math.PI) / 180", "degrees * (Math.PI / 180)")
    var scene = LabScene.board
    scene.camera.perspective = true
    var differed = false
    for (azimuth, elevation) in [(22.6, 24.1), (25.3, 47.23), (-176.5, 20.5), (-6.84, 24.4)] {
        (scene.camera.azimuth, scene.camera.elevation) = (azimuth, elevation)
        let reference = try await engine.frame(scene, mine: [], language: .en)
        let drawing = try await engine.frame(scene, mine: mine, language: .en)
        let angles = "[radians(\(azimuth)), radians(\(elevation))]"
        let mineAngles = try await engine.evaluate(angles, mine: mine), theirs = try await engine.evaluate(angles)
        differed = differed || mineAngles != theirs
        #expect(drawing.firstDivergence(from: reference) == nil)
        #expect(drawing.looksLike(reference))
        #expect(reference.shapes(missingFrom: drawing).isEmpty)
    }
    #expect(differed, "sem diferença de arredondamento, o teste não prova nada")
    let reference = try await engine.frame(scene, mine: [], language: .en)
    scene.camera.azimuth += 0.1
    #expect(try await !engine.frame(scene, mine: [], language: .en).looksLike(reference))
}

/// Na isométrica as três faces visíveis empatam em profundidade, e a última casa decimal decidia a
/// ordem de pintura: uma peça certa, escrita em outra ordem, era acusada de desenhar outra coisa.
@Test(arguments: [
    ("axes", "(degrees * Math.PI) / 180", "degrees * (Math.PI / 180)"),
    ("axes", "(degrees * Math.PI) / 180", "(degrees / 360) * 2 * Math.PI"),
    ("axes", "(degrees * Math.PI) / 180", "Math.PI / (180 / degrees)"),
    ("visibility", "a[0] * b[0] + a[1] * b[1] + a[2] * b[2]", "a[2] * b[2] + a[1] * b[1] + a[0] * b[0]"),
])
func anotherOrderOfTheSameMathDrawsTheSame(id: String, find: String, replace: String) async throws {
    let mine = try mistaken(id, find, replace)
    for step in 7...13 {
        var scene = LabScene()
        scene.enter(step)
        for turn in [0.0, 30, 45, 90] {
            scene.volume.turn = turn
            for perspective in [false, true] where step >= 11 || !perspective {
                scene.camera.perspective = perspective
                let reference = try await engine.frame(scene, mine: [], language: .pt)
                let drawing = try await engine.frame(scene, mine: mine, language: .pt)
                #expect(drawing.looksLike(reference), "etapa \(step), giro \(turn), perspectiva \(perspective)")
                #expect(drawing.trace == reference.trace, "etapa \(step), giro \(turn), perspectiva \(perspective)")
            }
        }
    }
}

/// A folga é a do arredondamento, e não a de um erro: cada conta errada continua acusada na etapa 11.
@Test(arguments: [
    ("axes", "(degrees * Math.PI) / 180", "degrees"),
    ("axes", "(degrees * Math.PI) / 180", "(degrees * Math.PI) / 360"),
    ("axes", "(degrees * Math.PI) / 180", "(degrees * 3.14) / 180"),
    ("axes", "(degrees * Math.PI) / 180", "-(degrees * Math.PI) / 180"),
    ("visibility", "a[0] * b[0] + a[1] * b[1] + a[2] * b[2]", "a[0] * b[0] + a[1] * b[1] - a[2] * b[2]"),
])
func wrongMathStillDrawsSomethingElse(id: String, find: String, replace: String) async throws {
    let mine = try mistaken(id, find, replace)
    var scene = LabScene()
    scene.enter(11)
    let reference = try await engine.frame(scene, mine: [], language: .pt)
    if let drawing = try? await engine.frame(scene, mine: mine, language: .pt) {
        #expect(!drawing.looksLike(reference))
    }
}

@Test func theSignalDependsOnlyOnSimulationTime() async throws {
    #expect(close(try await numbers("pathLength(ROUTE)"), [137]))
    #expect(abs(LabScene.signalPeriod - 8.5625) < 1e-12)
    func lit(_ time: Double, _ edit: (inout LabScene) -> Void = { _ in }) async throws -> (String, [Double]) {
        var scene = LabScene.board
        scene.time = time
        edit(&scene)
        let frame = try await engine.frame(scene, mine: [], language: .en)
        let rows = try #require(frame.trace.first { $0.title == "Signal" }).rows
        let position = try await numbers("signal(ROUTE, SIGNAL_SPEED, \(time)).position")
        return (try #require(rows.last).value, position)
    }
    // A chegada é em 137 / 32 = 4,28125 s, com qualquer câmera.
    for edit: (inout LabScene) -> Void in [{ _ in }, { $0.camera.azimuth = -120; $0.camera.elevation = 8 }, { $0.camera.perspective = true; $0.camera.distance = 90 }] {
        #expect(try await lit(4.28, edit).0 == "CPU")
        #expect(try await lit(4.29, edit).0 == "RAM")
    }
    // Voltar ao mesmo instante devolve o mesmo estado, e o mesmo quadro.
    var scene = LabScene.board
    scene.time = 2
    let before = try await engine.frame(scene, mine: [], language: .en)
    scene.time = 6.5
    _ = try await engine.frame(scene, mine: [], language: .en)
    scene.time = 2
    #expect(try await engine.frame(scene, mine: [], language: .en) == before)
    #expect(close(try await lit(2).1, [0, 3, 0]))
    #expect(close(try await lit(LabScene.signalPeriod + 2).1, [0, 3, 0]))
}

// MARK: Todas as cenas

@Test(arguments: AppLanguage.allCases)
func everyStepAndStageDraws(language: AppLanguage) async throws {
    for dark in [false, true] {
        for step in 1...13 {
            var scene = LabScene()
            scene.enter(step)
            scene.plane.a = [200, 120]
            scene.plane.b = [440, 280]
            let frame = try await engine.frame(scene, mine: [], language: language, dark: dark)
            #expect(!frame.shapes.isEmpty && !frame.trace.isEmpty, "etapa \(step)")
        }
        for stage in 1...4 {
            var scene = LabScene()
            scene.enter(10)
            scene.globe.stage = stage
            scene.globe.t = 0.3
            let frame = try await engine.frame(scene, mine: [], language: language, dark: dark)
            #expect(frame.shapes.count > 5 && !frame.trace.isEmpty, "estágio \(stage)")
        }
    }
}

/// O percurso começa com a área de desenho vazia: só a grade, e nenhuma conta.
@Test func theGuidedPathStartsEmpty() async throws {
    var scene = LabScene()
    let start = try await engine.frame(scene, mine: [], language: .pt)
    #expect(start.trace.isEmpty)
    let noPoint = start.shapes.allSatisfy { $0.kind != .dot }
    #expect(noPoint)
    scene.layers.grid = false
    #expect(try await engine.frame(scene, mine: [], language: .pt).shapes.isEmpty)
}

@Test func theStudentsPiecesReplaceOnlyWhatTheyDeclare() async throws {
    let solved = allCheckpoints(.en).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }
    for scene in [LabScene.board, { var s = LabScene(); s.enter(10); s.globe.stage = 3; return s }()] {
        let mine = try await engine.frame(scene, mine: solved, language: .en)
        let reference = try await engine.frame(scene, mine: [], language: .en)
        #expect(mine == reference)
    }
    // Um arquivo sem a função que o checkpoint declara não leva o crédito da referência.
    let missing = [MinePiece(file: SourceFile(name: "iso", code: "function projectIso(p) { return [0, 0]; }"), names: ["projectIso", "isoToScreen"])]
    await #expect(throws: (any Error).self) { try await engine.frame(.board, mine: missing, language: .en) }
}

@Test func theWholeBoardFitsInBothInitialViews() async throws {
    var scene = LabScene.board
    for perspective in [false, true] {
        scene.camera.perspective = perspective
        let frame = try await engine.frame(scene, mine: [], language: .pt)
        let faces = frame.shapes.filter { $0.pick?.kind == .face && $0.pick?.part == 0 }
        #expect(faces.count == 3)
        for p in faces.flatMap(\.points) {
            #expect((0...640).contains(p[0]) && (0...400).contains(p[1]))
        }
    }
}

@Test func theRaisedBoxKeepsItsHeightThroughTheCameraLesson() async throws {
    var scene = LabScene()
    scene.enter(7)
    scene.volume.height = 43
    for step in 7...10 {
        scene.enter(step)
        let frame = try await engine.frame(scene, mine: [], language: .en)
        let local = try #require(frame.trace.first { $0.title == "Local · Box" })
        #expect(local.rows.first?.value == "(100, 100, 43)")
    }
}

// MARK: Os números sobre o desenho

/// O lugar de um texto na tela, com a mesma medida que o motor usa.
private func place(_ mark: Mark) -> CGRect {
    let half = Double((mark.text ?? "").count) * 3.6
    return CGRect(x: mark.points[0][0] - half, y: mark.points[0][1] - 6, width: half * 2, height: 12)
}

/// Com duas peças na cena, só a escolhida mostra os números dela, uma vez cada um.
@Test(arguments: [false, true])
func onlyThePickedPieceShowsItsNumbers(split: Bool) async throws {
    var scene = LabScene()
    scene.enter(8)
    scene.volume.cull = true
    scene.volume.filled = true
    scene.volume.pair = true
    scene.volume.split = split
    scene.layers.grid = false
    let frame = try await engine.frame(scene, mine: [], language: .pt)
    let badges = split ? 5 : 2
    // Os selos da ordem vêm antes dos números dos vértices.
    let numbers = frame.shapes.filter { $0.kind == .text }.compactMap(\.text).dropFirst(badges)
    #expect(!numbers.isEmpty && Set(numbers).count == numbers.count, "\(numbers)")

    // Sem esconder as faces de costas, uma face pintada esconde do mesmo jeito o que está atrás dela.
    scene.volume.cull = false
    let whole = try await engine.frame(scene, mine: [], language: .pt)
    let corners = { (frame: Drawing) in frame.shapes.filter { $0.pick?.kind == .vertex }.count }
    #expect(corners(whole) == corners(frame))
}

/// O brilho de uma face e o número de um canto nunca se encostam: "7" ao lado de "0,35" se lia 70,35.
@Test func noNumberTouchesAnotherInTheLightStep() async throws {
    var scene = LabScene()
    scene.enter(9)
    scene.volume.style = 3
    for turn in stride(from: -180.0, through: 180, by: 5) {
        scene.volume.turn = turn
        let frame = try await engine.frame(scene, mine: [], language: .pt)
        let texts = frame.shapes.filter { $0.kind == .text && $0.text != "luz" }
        for (i, a) in texts.enumerated() {
            for b in texts[(i + 1)...] {
                #expect(!place(a).intersects(place(b)), "\(turn)°: \(a.text ?? "") sobre \(b.text ?? "")")
            }
        }
    }
}

/// Da etapa 9 em diante também há mais de uma peça: os números de 0 a 7 não podem aparecer duas vezes.
@Test(arguments: 9...11)
func laterStepsNumberOnlyThePickedPiece(step: Int) async throws {
    var scene = LabScene()
    scene.enter(step)
    let frame = try await engine.frame(scene, mine: [], language: .pt)
    let numbers = frame.shapes.filter { $0.kind == .text }.compactMap(\.text).filter { $0.count == 1 && Int($0) != nil }
    #expect(numbers.count > 5 && Set(numbers).count == numbers.count, "\(numbers)")
}

/// A placa quase encosta na borda de baixo: os números dos cantos dela ficam inteiros no desenho.
@Test(arguments: [-1, 2, 6])
func theBoardNumbersStayInsideTheDrawing(vertex: Int) async throws {
    var scene = LabScene.board
    scene.layers.vertices = true
    scene.pick.part = 0
    scene.pick.vertex = vertex
    let frame = try await engine.frame(scene, mine: [], language: .pt)
    let numbers = frame.shapes.filter { $0.kind == .text && Int($0.text ?? "") != nil }
    #expect(Set(numbers.compactMap(\.text)).isSuperset(of: ["1", "2", "3", "6"]))
    for number in numbers {
        #expect(CGRect(x: 0, y: 0, width: 640, height: 400).contains(place(number)), "\(number.text ?? "")")
    }
}

/// O canto A cabe no quadro da vista de lado em toda a faixa do controle, e os nomes não se cobrem.
@Test(arguments: [-2.0, -1.2, 0.5, 4])
func theClippedCornerStaysInItsFrame(depth: Double) async throws {
    var scene = LabScene()
    scene.enter(12)
    scene.clip.depth = depth
    let frame = try await engine.frame(scene, mine: [], language: .pt)
    let names = frame.shapes.filter { ["A", "B", "C"].contains($0.text) }
    #expect(names.prefix(3).allSatisfy { CGRect(x: 14, y: 40, width: 292, height: 326).contains(place($0)) })
    for (i, a) in names.enumerated() {
        for b in names[(i + 1)...] { #expect(!place(a).intersects(place(b))) }
    }
}

/// Um número negativo depois de um sinal vai entre parênteses: 23 − (−66,9), e não 23 − −66,9.
@Test func theMathNeverPutsTwoSignsTogether() async throws {
    var scenes: [LabScene] = []
    for step in 1...13 {
        var scene = LabScene()
        scene.enter(step)
        scene.plane.a = [440, -8]
        scene.plane.b = [200, 280]
        scene.volume.turn = 75
        scene.camera.azimuth = 110
        scene.clip.depth = -1.2
        scene.clip.enabled = true
        scenes.append(scene)
    }
    for stage in 1...4 {
        var scene = LabScene()
        scene.enter(10)
        scene.globe.stage = stage
        scene.globe.site = 2
        scenes.append(scene)
    }
    for scene in scenes {
        for row in try await engine.frame(scene, mine: [], language: .pt).trace.flatMap(\.rows) {
            #expect(!row.value.contains(/[−+×] −/), "etapa \(scene.step): \(row.value)")
        }
    }
}

/// As miniaturas da etapa da câmera saem da frente da caixa quando ela anda para um lado.
@Test(arguments: [0.0, 60, 100, 140, -60, -100, -140])
func theSmallViewsStayClearOfTheBox(pan: Double) async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.camera.pan = pan
    let frame = try await engine.frame(scene, mine: [], language: .en)
    let titles = frame.shapes.filter { ["From above", "Elevation"].contains($0.text) }
    #expect(titles.count == 2)
    let corners = frame.shapes.filter { $0.pick?.kind == .vertex }.map { CGPoint(x: $0.points[0][0], y: $0.points[0][1]) }
    #expect(corners.count > 8)
    for title in titles {
        let view = CGRect(x: title.points[0][0] - 8, y: title.points[0][1] - 15, width: 152, height: 162)
        #expect(!corners.contains { view.contains($0) }, "deslocamento \(pan)")
    }
}

/// Na miniatura vista de cima, o nome do olho não cobre o ponto dele, nenhuma das duas setas nem a caixa.
@Test(arguments: [0.0, 40, 80, 140, -40, -80, -140])
func theEyeNameLeavesItsArrowsInSight(pan: Double) async throws {
    for (azimuth, elevation) in [(45.0, 35.3), (0, 10), (120, 60), (200, 20), (300, 45)] {
        var scene = LabScene()
        scene.enter(10)
        (scene.camera.pan, scene.camera.azimuth, scene.camera.elevation) = (pan, azimuth, elevation)
        let shapes = try await engine.frame(scene, mine: [], language: .pt).shapes
        let title = try #require(shapes.firstIndex { $0.text == "De cima" }), end = try #require(shapes.firstIndex { $0.text == "Elevação" })
        let small = shapes[title..<end], name = try #require(small.first { $0.text == "olho" })
        let frame = CGRect(x: shapes[title].points[0][0] - 8, y: shapes[title].points[0][1] - 15, width: 152, height: 162)
        #expect(frame.contains(place(name)), "\(pan), \(azimuth)°")
        for shape in small where shape.kind != .text {
            for (from, to) in zip(shape.points, shape.points.dropFirst() + shape.points.prefix(1)) {
                for t in stride(from: 0.0, through: 1, by: 0.05) {
                    let at = CGPoint(x: from[0] + (to[0] - from[0]) * t, y: from[1] + (to[1] - from[1]) * t)
                    #expect(!place(name).contains(at), "\(pan), \(azimuth)°: \(shape.kind) em \(at)")
                }
            }
        }
    }
}

/// A etapa 11 herda a câmera da 10. Com ela deslocada, a vista de lado ia para cima da caixa da pergunta.
@Test(arguments: [0.0, 40, 82, 120, -40, -82, -120])
func theSideViewLeavesTheFarBoxInSight(pan: Double) async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.camera.pan = pan
    scene.enter(11)
    let shapes = try await engine.frame(scene, mine: [], language: .pt).shapes
    let title = try #require(shapes.first { $0.text == "De lado" })
    let view = CGRect(x: title.points[0][0] - 8, y: title.points[0][1] - 16, width: 286, height: 138)
    let corners = shapes.filter { $0.pick?.kind == .vertex }.map { CGPoint(x: $0.points[0][0], y: $0.points[0][1]) }
    #expect(corners.count > 8)
    #expect(corners.filter { view.contains($0) }.isEmpty, "deslocamento \(pan)")
}

/// Sem o recorte, as contas dizem que um canto atrás do olho foi dividido, e não chamam de visível
/// a aresta inteira.
@Test func theMathWarnsAboutACornerBehindTheEye() async throws {
    var scene = LabScene()
    scene.enter(12)
    scene.clip.depth = -1.17
    let off = try await engine.frame(scene, mine: [], language: .pt).trace.flatMap(\.rows)
    #expect(off.contains { $0.value == "inválido: um canto atrás do olho foi dividido" })
    #expect(!off.contains { $0.label == "parte visível" || $0.label == "t" })
    scene.clip.enabled = true
    let on = try await engine.frame(scene, mine: [], language: .pt).trace.flatMap(\.rows)
    #expect(!on.contains { $0.value.hasPrefix("inválido") })
    #expect(on.contains { $0.label == "parte visível" } && on.contains { $0.label == "t" })
}
