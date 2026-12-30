import Foundation
import LearnCore
import PieceCore
import Testing
@testable import PieceUI
@testable import ProjectionCore
@testable import ProjectionUI

/// O Projetor de bolso por trás da tela: as rotas, o que é gravado e volta, a ida ao globo e a
/// volta, o relógio e de quem é cada peça.
@MainActor
@Suite(.serialized)
struct ProjectorTests {
    /// O curso com o progresso num arquivo temporário, como com `-test` na linha de comando.
    private static func course(route: String, _ arguments: [String: Any] = ["test": "starter"]) throws -> CourseModel {
        let suite = NSTemporaryDirectory() + "ProjectorTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for (key, value) in arguments { defaults.set(value, forKey: key) }
        return try CourseModel(language: .pt, route: route, launch: LaunchOptions(defaults: defaults), study: .none(.projection))
    }

    private static func store() -> PieceProgressStore {
        PieceProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("projector-\(UUID().uuidString).json"))
    }

    @Test func routesRoundTripAndUnknownOnesFallBack() throws {
        for key in ["welcome", "guide", "pocket", "checkpoint:iso", "reading:globe", "reading:see-camera"] {
            #expect(Route(key: key)?.key == key)
        }
        #expect(Route(key: "nowhere") == nil)
        // Os modelos ficam em variáveis até o fim do teste: o progresso agenda gravações que ainda
        // olham para eles.
        let lost = [try Self.course(route: "checkpoint:nope"), try Self.course(route: "reading:nope")]
        #expect(lost.map(\.route) == [.overview, .overview])
        // Abrir um checkpoint com `-test` roda os testes dele em segundo plano; aqui a rota é
        // trocada depois, e nada fica rodando quando o teste acaba.
        let model = try Self.course(route: "welcome")
        model.route = .checkpoint("signal")
        #expect(model.currentCheckpoint?.number == 13)
        #expect(model.currentPart == .board)
        #expect(model.allCheckpoints.count == 13)
        #expect(Set(model.allReadings.map(\.id)).contains("globe"))
    }

    @Test func theGuidedPathStartsAtAnEmptyPlaneAndTheLabAtTheBoard() throws {
        let model = try Self.course(route: "welcome")
        let lab = model.lab
        #expect(lab.guided.step == 1 && lab.guided.plane.a.isEmpty && lab.guided.volume.height == 0)
        #expect(lab.free == .board && lab.free.step == 13)
        #expect(LabScene().isValid && LabScene.board.isValid)
    }

    @Test func viewAndStepArgumentsOpenAStepAndAGlobeStage() throws {
        let ninth = try Self.course(route: "welcome", ["test": "starter", "view": "9"])
        #expect(ninth.lab.guided.step == 9 && ninth.route == .guide)
        let globe = try Self.course(route: "welcome", ["test": "starter", "view": "10", "step": 3])
        #expect(globe.lab.guided.step == 10 && globe.lab.guided.globe.stage == 3)
        let beyond = try Self.course(route: "welcome", ["test": "starter", "view": "40"])
        #expect(beyond.lab.guided.step == 1)
    }

    @Test func enteringAStepTurnsOnWhatEarlierStepsBuilt() {
        var scene = LabScene()
        scene.enter(8)
        #expect(!scene.volume.cull && scene.volume.style == 0)
        scene.enter(10)
        #expect(scene.volume.cull && scene.volume.style == 3)
        scene.pick.part = 5
        scene.enter(11)
        #expect(scene.pick.part == 1)
        scene.enter(99)
        #expect(scene.step == 13 && scene.isValid)
        scene.camera.perspective = true
        scene.enter(10)
        #expect(!scene.camera.perspective)
    }

    /// O globo é um extra que se abre por um botão: a seta da etapa 10 leva à 11.
    @Test func theArrowsNeverDetourToTheGlobeAndWalkItsStages() {
        let lab = PocketLab()
        lab.go(to: 10)
        lab.move(by: 1)
        #expect(lab.guided.step == 11 && lab.guided.globe.stage == 0)
        lab.move(by: -1)
        lab.enterGlobe()
        for stage in 2...4 {
            lab.move(by: 1)
            #expect(lab.guided.globe.stage == stage)
        }
        lab.move(by: 1)
        #expect(lab.guided.step == 10 && lab.guided.globe.stage == 0 && lab.returned)
        lab.enterGlobe()
        lab.move(by: -1)
        #expect(lab.guided.step == 10 && lab.guided.globe.stage == 0)
    }

    /// A cena de três etapas responde a pergunta do cartão: ela só aparece depois da aposta.
    @Test func theDrawingHidesTheAnswerUntilTheGuess() {
        let lab = PocketLab()
        lab.go(to: 5)
        #expect(lab.guided.tilt.y == 0)
        lab.answer("iso", 1)
        #expect(lab.guided.tilt.y == 40)
        lab.go(to: 7)
        #expect(lab.guided.volume.height == 60)
        lab.answer("box", 0)
        #expect(lab.guided.volume.height == 0)
        lab.go(to: 10)
        #expect(lab.guided.camera.elevation == 20)
        // Quem segue sem apostar não leva a vista trocada para as outras etapas.
        lab.go(to: 11)
        #expect(lab.guided.camera.elevation == LabScene.isoElevation)
        lab.go(to: 10)
        lab.answer("camera", 1)
        #expect(lab.guided.camera.azimuth == 45 && lab.guided.camera.elevation == LabScene.isoElevation)
        // Depois da aposta, voltar à etapa não muda mais nada.
        let answered = lab.guided
        lab.go(to: 10)
        #expect(lab.guided == answered)
        // Responder de novo esconde a resposta outra vez.
        lab.guessAgain("camera")
        #expect(lab.answers["camera"] == nil && lab.guided.camera.elevation == 20)
        lab.go(to: 7)
        lab.guessAgain("box")
        #expect(lab.answers["box"] == nil && lab.guided.volume.height == 60)
    }

    @Test func theGlobeUsesItsOwnClock() {
        let lab = PocketLab()
        lab.go(to: 10)
        lab.enterGlobe()
        lab.guided.globe.stage = 4
        let delta = lab.frameStep(for: lab.guided)
        lab.advance(1.0 / 60, guided: true)
        #expect(abs(delta - 1.0 / 360) < 1e-12)
        #expect(abs(lab.guided.globe.t - delta) < 1e-12)
        lab.leaveGlobe()
        lab.go(to: 11)
        #expect(lab.guided.step == 11 && lab.guided.globe.stage == 0)
    }

    /// Uma closure de `change` que lê o laboratório lê a mesma cena que está mudando. Com o acesso
    /// exclusivo do Swift isso derruba o processo, por isso o teste roda num processo à parte.
    @Test func readingTheLabInsideAChangeDoesNotCrash() async {
        await #expect(processExitsWith: .success) {
            await MainActor.run {
                let lab = PocketLab()
                for guided in [true, false] {
                    let step = lab.scene(guided: guided).step
                    lab.change(guided: guided) { scene in
                        if lab.scene(guided: guided).step == step { scene.plane.a = [200, 120] }
                    }
                    precondition(lab.scene(guided: guided).plane.a == [200, 120])
                }
            }
        }
    }

    @Test func theSceneSurvivesSavingAndLoading() {
        let store = Self.store()
        let lab = PocketLab()
        lab.guided.enter(10)
        lab.guided.camera.azimuth = 110
        lab.guided.camera.target = [20, -35]
        lab.guided.plane.a = [200, 120]
        lab.free.time = 3.25
        lab.free.camera.perspective = true
        lab.forced = ["iso", "box"]
        lab.answers = ["iso": 0, "plane": 2, "camera": 1]
        lab.enterGlobe()
        lab.guided.globe.stage = 3
        lab.leaveGlobe()
        lab.save(to: store)

        let again = PocketLab()
        again.load(from: store)
        #expect(again.guided == lab.guided)
        #expect(again.free == lab.free)
        #expect(again.forced == lab.forced && again.answers == lab.answers && again.returned)
    }

    /// Um arquivo de progresso mexido à mão não derruba o laboratório: o que não vale é ignorado.
    @Test func aSavedSceneOutOfRangeIsIgnored() {
        let store = Self.store()
        let lab = PocketLab()
        lab.guided.enter(5)
        lab.guided.camera.zoom = 400
        lab.free.enter(4)
        lab.save(to: store)
        store.setExtra("answers", .object(["iso": .number(7), "box": .number(1)]))
        let again = PocketLab()
        again.load(from: store)
        #expect(again.guided == LabScene())
        #expect(again.free == .board)
        #expect(again.answers == ["box": 1])
    }

    /// Ir ao globo e voltar deixa a placa como estava: a câmera, o instante e o código do aluno.
    @Test func goingToTheGlobeAndBackKeepsTheBoard() throws {
        let model = try Self.course(route: "welcome", ["test": "solution"])
        #expect(model.minePieces.count == 13)
        let lab = model.lab
        lab.guided.enter(10)
        lab.guided.camera.azimuth = -75
        lab.guided.camera.elevation = 62
        lab.guided.time = 3.5
        let before = lab.guided
        let pieces = model.labPieces

        lab.enterGlobe()
        #expect(lab.guided.globe.stage == 1 && !lab.returned)
        lab.guided.globe.stage = 4
        lab.guided.globe.longitude = 140
        lab.guided.globe.t = 0.6
        lab.leaveGlobe()

        var after = lab.guided
        #expect(after.globe.stage == 0 && lab.returned)
        after.globe = before.globe
        #expect(after == before)
        #expect(model.labPieces == pieces)
        // Uma segunda visita recomeça o globo do início, sem herdar a anterior.
        lab.enterGlobe()
        #expect(lab.guided.globe.t == 0 && lab.guided.globe.longitude == 0)
    }

    @Test func aSolvedPieceCanGoBackToTheReference() throws {
        let model = try Self.course(route: "pocket", ["test": "solution"])
        #expect(model.labPieces.count == 13)
        #expect(model.pieces(for: model.lab.guided).map { $0.file.name } == ["plane"])
        #expect(model.pieces(for: model.lab.free).count == 13)
        model.lab.toggleReference("iso")
        #expect(model.labPieces.count == 12 && !model.labPieces.contains { $0.file.name == "iso" })
        model.lab.toggleReference("iso")
        #expect(model.labPieces.count == 13)
        // Sem nada resolvido, tudo é referência.
        let fresh = try Self.course(route: "pocket")
        #expect(fresh.labPieces.isEmpty)
    }

    /// O relógio anda pelo tempo passado, não pelo número de quadros: 60 ou 120 quadros por
    /// segundo chegam ao mesmo instante.
    @Test func theClockDoesNotDependOnTheFrameRate() {
        func after(frames: Int, seconds: Double, _ prepare: (PocketLab) -> Void) -> LabScene {
            let lab = PocketLab()
            prepare(lab)
            for _ in 0..<frames { lab.advance(seconds / Double(frames), guided: false) }
            return lab.free
        }
        let slow = after(frames: 60, seconds: 3) { _ in }
        let fast = after(frames: 360, seconds: 3) { _ in }
        #expect(abs(slow.time - 3) < 1e-9 && abs(fast.time - slow.time) < 1e-9)
        // A viagem de ida e volta recomeça no fim do período.
        #expect(abs(after(frames: 100, seconds: LabScene.signalPeriod + 1) { _ in }.time - 1) < 1e-9)

        let lab = PocketLab()
        lab.guided.enter(3)
        lab.playing = true
        lab.advance(10, guided: true)
        #expect(lab.guided.plane.t == 1 && !lab.playing)
        lab.rewindIfDone(guided: true)
        #expect(lab.guided.plane.t == 0)
        lab.enterGlobe()
        lab.guided.globe.stage = 4
        lab.playing = true
        lab.advance(3, guided: true)
        #expect(lab.guided.globe.t == 0.5 && lab.playing)
        lab.advance(-1.5, guided: true)
        #expect(lab.guided.globe.t == 0.25)
    }

    @Test func resettingProgressClearsTheLab() throws {
        let model = try Self.course(route: "pocket", ["test": "solution"])
        model.lab.guided.enter(7)
        model.lab.answers = ["box": 1]
        model.lab.forced = ["iso"]
        model.resetProgress()
        #expect(model.lab.guided == LabScene() && model.lab.answers.isEmpty && model.lab.forced.isEmpty)
        #expect(model.minePieces.isEmpty && model.route == .overview)
    }

    /// O passo que projeta um ponto leva o ponto e o que cada peça devolveu: é o que o desenho ao
    /// lado do teste mostra. Sem a foto no passo, a tela não desenha nada.
    @Test func theIsometricStepsCarryWhatThePictureDraws() async throws {
        let iso = try #require(checkpoint("iso", .pt))
        let wrong = iso.solution.replacingOccurrences(of: "/ 2 - z]", with: "/ 2 + z]")
        let runs = try #require(await results(iso, wrong, language: .pt))
        let step = try #require(runs.first { $0.outcome != .passed }?.steps.last)
        let mine = try #require(IsoPicture.seen(step.snap))
        #expect(mine.point == [0, 0, 10] && mine.value == [0, 10])
        #expect(IsoPicture.seen(step.ref)?.value == [0, -10])
        #expect(IsoPicture.seen(nil) == nil && IsoPicture.seen(.object(["point": .array([.number(1)])])) == nil)
    }
}
