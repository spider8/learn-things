import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore

/// Do mapa ao globo: a projeção e a visibilidade são conferidas em separado, porque dois lugares
/// diferentes podem cair no mesmo pixel e só a visibilidade os distingue.

private let tolerance = 1e-9
private let half3 = 3.0.squareRoot() / 2

private func numbers(_ expression: String) async throws -> [Double] {
    let value = try await engine.evaluate(expression)
    return try #require(value.array?.compactMap(\.number) ?? value.number.map { [$0] }, "\(expression) → \(value)")
}

private func close(_ a: [Double], _ b: [Double], _ tolerance: Double = tolerance) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= tolerance }
}

/// A vista do globo com centro em (λ₀, φ₀), raio 100 e centro da tela em (320, 200).
private func view(_ longitude: Double = 0, _ latitude: Double = 0) -> String {
    "globeView(\(longitude), \(latitude), [320, 200], 100)"
}

private func place(_ longitude: Double, _ latitude: Double) -> String {
    "sphere(radians(\(longitude)), radians(\(latitude)))"
}

@Test func theInitialViewHasTheVectorsOfTheLesson() async throws {
    #expect(close(try await numbers("\(view()).right"), [0, 1, 0]))
    #expect(close(try await numbers("\(view()).up"), [0, 0, 1]))
    #expect(close(try await numbers("\(view()).toEye"), [1, 0, 0]))
    // Para qualquer centro, o vetor para o observador é o próprio lugar do centro da vista.
    for (longitude, latitude) in [(30.0, 0.0), (-100, 45), (170, -80)] {
        #expect(close(try await numbers("\(view(longitude, latitude)).toEye"), try await numbers(place(longitude, latitude))))
    }
}

@Test func thirtyAndOneFiftyDegreesProjectToTheSamePixel() async throws {
    #expect(close(try await numbers("onGlobe(\(view()), \(place(30, 0)))"), [370, 200]))
    #expect(close(try await numbers("onGlobe(\(view()), \(place(150, 0)))"), [370, 200]))
}

@Test func thirtyAndOneFiftyDegreesDifferOnlyInVisibility() async throws {
    #expect(close(try await numbers("dot(\(place(30, 0)), \(view()).toEye)"), [half3]))
    #expect(close(try await numbers("dot(\(place(150, 0)), \(view()).toEye)"), [-half3]))
}

@Test func ninetyDegreesIsOnTheRimAndOneEightyIsHiddenAtTheCenter() async throws {
    for longitude in [90.0, -90] {
        let at = try await numbers("onGlobe(\(view()), \(place(longitude, 0)))")
        #expect(abs(hypot(at[0] - 320, at[1] - 200) - 100) <= tolerance)
        // O resíduo de cos 90° vira zero, e o lugar sobre a borda conta como visível.
        #expect(try await numbers("horizon(dot(\(place(longitude, 0)), \(view()).toEye))") == [0])
    }
    #expect(close(try await numbers("onGlobe(\(view()), \(place(180, 0)))"), [320, 200]))
    #expect(close(try await numbers("horizon(dot(\(place(180, 0)), \(view()).toEye))"), [-1]))
    #expect(try await numbers("[horizon(1.0000000001), horizon(-1.0000000001), horizon(-3e-17), horizon(4e-12)]") == [1, -1, 0, 0])
}

@Test func thePoleIsOnePointForAnyLongitude() async throws {
    let pole = try await numbers(place(0, 90))
    #expect(close(pole, [0, 0, 1]))
    for longitude in [-180.0, -37, 90, 163] {
        #expect(close(try await numbers(place(longitude, 90)), pole))
        #expect(close(try await numbers("onGlobe(\(view(20, 10)), \(place(longitude, 90)))"), try await numbers("onGlobe(\(view(20, 10)), \(place(0, 90)))")))
    }
}

/// O produto escalar com o vetor do observador e a fórmula por extenso são o mesmo número, com a
/// vista girada para qualquer lado.
@Test func theDotProductMatchesTheExpandedFormulaAfterTurning() async throws {
    let radians = Double.pi / 180
    for (lambda0, phi0) in [(0.0, 0.0), (40, 25), (-150, -60), (90, 89)] {
        for (lambda, phi) in [(30.0, 0.0), (150, 0), (-46.6, -23.5), (10, 80), (-170, -5)] {
            let expanded = sin(phi0 * radians) * sin(phi * radians)
                + cos(phi0 * radians) * cos(phi * radians) * cos((lambda - lambda0) * radians)
            let dotted = try await numbers("dot(\(place(lambda, phi)), \(view(lambda0, phi0)).toEye)")
            #expect(close(dotted, [expanded], 1e-12), "vista (\(lambda0), \(phi0)), lugar (\(lambda), \(phi))")
        }
    }
}

// MARK: A transição

private func transition(flat: String = "[120, 80]", globe: String = "[400, 260]", cosc: Double, t: Double, rim: Bool) -> String {
    "transition(\(flat), \(globe), \(cosc), [320, 200], 100, \(t), \(rim))"
}

@Test func frontPointsInterpolateAndBothEndsAreExact() async throws {
    for rim in [false, true] {
        #expect(close(try await numbers(transition(cosc: 0.4, t: 0, rim: rim)), [120, 80]))
        #expect(close(try await numbers(transition(cosc: 0.4, t: 1, rim: rim)), [400, 260]))
        #expect(close(try await numbers(transition(cosc: 0.4, t: 0.25, rim: rim)), [190, 125]))
        // No instante zero o mapa está inteiro, inclusive o lado de trás e o antípoda.
        #expect(close(try await numbers(transition(cosc: -0.5, t: 0, rim: rim)), [120, 80]))
        #expect(close(try await numbers(transition(cosc: -1, t: 0, rim: rim)), [120, 80]))
    }
}

@Test func theStudiedVersionDropsTheBackSideAlmostAtOnce() async throws {
    #expect(close(try await numbers(transition(cosc: -0.5, t: 0.005, rim: false)), [120, 80]))
    #expect(try await engine.evaluate(transition(cosc: -0.5, t: 0.01, rim: false)) == .null)
    #expect(try await engine.evaluate(transition(cosc: -0.001, t: 0.5, rim: false)) == .null)
}

/// Na variante local, um lugar com cosc = −0,5 tem prazo 0,5: está na metade do caminho até a
/// borda em t = 0,25 e some em t = 0,5.
@Test func theLocalVariantWalksToTheRimByItsDeadline() async throws {
    // O ponto plano está à esquerda do centro, a 200 de distância: a borda fica em (220, 200).
    let flat = "[120, 200]"
    #expect(close(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.25, rim: true)), [170, 200]))
    #expect(close(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.4999, rim: true)), [219.98, 200], 1e-6))
    #expect(try await engine.evaluate(transition(flat: flat, cosc: -0.5, t: 0.5, rim: true)) == .null)
    #expect(try await engine.evaluate(transition(flat: flat, cosc: -0.5, t: 0.9, rim: true)) == .null)
    // Voltar o tempo refaz o mesmo caminho: a posição só depende de t.
    let forward = try await numbers(transition(flat: flat, cosc: -0.5, t: 0.1, rim: true))
    _ = try await numbers(transition(flat: flat, cosc: -0.5, t: 0.45, rim: true))
    #expect(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.1, rim: true)) == forward)
}

@Test func theAntipodeAndTheCenterNeverDivideByZero() async throws {
    // Antípoda: prazo zero. Some logo depois de zero, sem dividir por ele.
    #expect(try await engine.evaluate(transition(cosc: -1, t: 1e-9, rim: true)) == .null)
    #expect(try await engine.evaluate(transition(cosc: -1.0000001, t: 0.3, rim: true)) == .null)
    // Um ponto plano bem no centro não tem direção até a borda: vale a direção +u.
    let centered = try await numbers(transition(flat: "[320, 200]", cosc: -0.5, t: 0.25, rim: true))
    #expect(close(centered, [370, 200]))
    let finite = centered.allSatisfy { $0.isFinite }
    #expect(finite)
}

/// Entrar no globo e voltar não toca na cena da placa: a câmera, o instante e a etapa ficam.
@Test func globeFramesLeaveTheBoardSceneAlone() async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.camera.azimuth = 110
    scene.time = 3.25
    let board = try await engine.frame(scene, mine: [], language: .en)
    var globe = scene
    globe.globe.stage = 3
    globe.globe.longitude = 80
    _ = try await engine.frame(globe, mine: [], language: .en)
    globe.globe.stage = 0
    #expect(try await engine.frame(globe, mine: [], language: .en).shapes == board.shapes)
}

@Test func bothPanelsTraceTheChosenPointWithoutMixingTheirMaps() async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.globe.stage = 4
    scene.globe.zoom = 2.5
    let frame = try await engine.frame(scene, mine: [], language: .en)
    let paths = frame.shapes.filter { $0.kind == .line && $0.dashed == true && $0.width == 2 }
    #expect(paths.count == 2)
    for (index, path) in paths.enumerated() {
        let center = index == 0 ? 165.0 : 475.0
        #expect(close(path.points[0], [center + 48 * .pi / 6, 212]))
        #expect(close(path.points[1], [center + 65, 212]))
    }
    #expect(frame.shapes.filter { $0.kind == .dot }.allSatisfy { (0...640).contains($0.points[0][0]) })
}
