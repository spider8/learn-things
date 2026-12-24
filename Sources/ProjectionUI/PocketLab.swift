import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import ProjectionCore

/// O estado do Projetor de bolso. O percurso guiado e o laboratório livre guardam cenas
/// separadas: avançar nas etapas não mexe na placa que o aluno deixou no laboratório, e vice-versa.
@MainActor
@Observable
final class PocketLab {
    var guided = LabScene()
    var free = LabScene.board
    /// Os checkpoints cujas peças o aluno mandou voltar à referência, mesmo já resolvidos.
    var forced: Set<String> = []
    /// As apostas do percurso guiado: o id do cartão e a opção escolhida.
    var answers: [String: Int] = [:]
    /// O aluno já foi ao globo e voltou: a etapa da câmera passa a mostrar a pergunta de volta.
    var returned = false

    var drawing: Drawing?
    /// O mesmo quadro com as peças de referência, quando alguma do aluno está em uso.
    var expected: Drawing?
    var failure: String?
    var playing = false
    var reduced = false
    var overlay = false
    var speed = 1.0

    func scene(guided: Bool) -> LabScene { guided ? self.guided : free }

    /// A closure muda uma cópia, e a cena é gravada depois. Com `edit(&self.guided)`, ler o
    /// laboratório dentro dela (um `step` da view, por exemplo) era acesso duplo à mesma cena, e o
    /// Swift derrubava o app. Lá dentro o laboratório ainda mostra a cena de antes da mudança.
    func change(guided: Bool, _ edit: (inout LabScene) -> Void) {
        var scene = scene(guided: guided)
        edit(&scene)
        if guided { self.guided = scene } else { free = scene }
    }

    // Só o que o aluno escolheu é gravado. Ao voltar, o motor refaz a geometria.
    func save(to store: PieceProgressStore) {
        func value(_ scene: LabScene) -> JSONValue? {
            (try? JSONEncoder().encode(scene)).flatMap { try? JSONDecoder().decode(JSONValue.self, from: $0) }
        }
        if let guided = value(guided) { store.setExtra("guided", guided) }
        if let free = value(free) { store.setExtra("free", free) }
        store.setExtra("reference", .array(forced.sorted().map { .string($0) }))
        store.setExtra("answers", .object(answers.mapValues { .number(Double($0)) }))
        store.setExtra("returned", .bool(returned))
    }

    func load(from store: PieceProgressStore) {
        func scene(_ key: String) -> LabScene? {
            guard let value = store.extra(key), let data = try? JSONEncoder().encode(value),
                  let scene = try? JSONDecoder().decode(LabScene.self, from: data), scene.isValid else { return nil }
            return scene
        }
        guided = scene("guided") ?? LabScene()
        // O laboratório livre é sempre a placa: uma cena gravada de outra etapa não vale.
        free = scene("free").flatMap { $0.step == 13 ? $0 : nil } ?? .board
        forced = Set(store.extra("reference")?.array?.compactMap(\.string) ?? [])
        answers = (store.extra("answers").flatMap { value -> [String: Int]? in
            guard case .object(let object) = value else { return nil }
            return object.compactMapValues { $0.int }.filter { (0...2).contains($0.value) }
        }) ?? [:]
        returned = store.extra("returned")?.bool ?? false
        playing = false
        hideAnswer()
    }

    func reset() {
        guided = LabScene()
        free = .board
        forced.removeAll()
        answers.removeAll()
        returned = false
        playing = false
        overlay = false
        drawing = nil
        expected = nil
        failure = nil
    }

    /// Uma peça resolvida alterna entre a do aluno e a de referência.
    func toggleReference(_ id: String) {
        if forced.remove(id) == nil { forced.insert(id) }
    }

    /// Abre uma etapa do percurso guiado.
    func go(to next: Int) {
        playing = false
        // Quem passou pela câmera sem apostar segue com a vista isométrica.
        if guided.camera.isTilted { guided.camera.look(.isometric) }
        guided.enter(next)
        hideAnswer()
    }

    /// As setas do percurso. No globo elas andam pelos estágios, e as duas pontas voltam à placa.
    func move(by delta: Int) {
        let stage = guided.globe.stage
        guard stage > 0 else { return go(to: guided.step + delta) }
        playing = false
        if (1...4).contains(stage + delta) { guided.globe.stage = stage + delta } else { leaveGlobe() }
    }

    /// A aposta de um cartão. O desenho mostra a resposta assim que ela é feita.
    func answer(_ card: String, _ option: Int) {
        answers[card] = option
        switch card {
        case "iso": guided.tilt.y = LabScene.Tilt().y
        case "box": guided.volume.height = 0
        case "camera": guided.camera.look(.isometric)
        default: break
        }
    }

    /// Refazer a aposta esconde a resposta outra vez, no cartão e no desenho.
    func guessAgain(_ card: String) {
        answers[card] = nil
        hideAnswer()
    }

    /// Três etapas começam com a cena que responde a pergunta do cartão. Até a aposta, elas
    /// começam noutro lugar.
    private func hideAnswer() {
        switch guided.step {
        case 5 where answers["iso"] == nil && guided.tilt.y == LabScene.Tilt().y: guided.tilt.y = 0
        case 7 where answers["box"] == nil && guided.volume.height == 0: guided.volume.height = 60
        case 10 where answers["camera"] == nil && guided.camera.elevation == LabScene.isoElevation: guided.camera.tilt()
        default: break
        }
    }

    func enterGlobe() {
        playing = false
        // O globo começa sempre do mesmo jeito; a cena da placa fica intocada por baixo.
        guided.globe = LabScene.Globe()
        guided.globe.stage = 1
    }

    func leaveGlobe() {
        playing = false
        guided.globe.stage = 0
        returned = true
    }

    /// Os percursos de A a B e do mapa ao globo usam t normalizado.
    func frameStep(for scene: LabScene) -> Double {
        1 / (60 * duration(for: scene))
    }

    private func duration(for scene: LabScene) -> Double {
        if scene.globe.stage == 4 { return 6 }
        return scene.step == 3 ? 4 : 1
    }

    /// O relógio anda `seconds`. Cada cena lê o tempo à sua maneira; nenhuma depende de quantos
    /// quadros foram desenhados.
    func advance(_ seconds: Double, guided: Bool) {
        change(guided: guided) { scene in
            if scene.globe.stage == 4 {
                scene.globe.t = min(1, max(0, scene.globe.t + seconds / duration(for: scene)))
                if scene.globe.t >= 1 { playing = false }
            } else if scene.step == 3 {
                scene.plane.t = min(1, max(0, scene.plane.t + seconds / duration(for: scene)))
                if scene.plane.t >= 1 { playing = false }
            } else if scene.step == 13 {
                let period = LabScene.signalPeriod
                scene.time = (scene.time + seconds).truncatingRemainder(dividingBy: period)
                if scene.time < 0 { scene.time += period }
            }
        }
    }

    /// Tocar de novo depois de chegar ao fim recomeça do zero.
    func rewindIfDone(guided: Bool) {
        change(guided: guided) { scene in
            if scene.globe.stage == 4, scene.globe.t >= 1 { scene.globe.t = 0 }
            if scene.globe.stage == 0, scene.step == 3, scene.plane.t >= 1 { scene.plane.t = 0 }
        }
    }
}
