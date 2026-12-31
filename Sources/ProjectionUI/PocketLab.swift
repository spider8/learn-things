import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import ProjectionCore

/// The pocket projector's state. The guided path and the free lab keep separate scenes: advancing
/// through the stages doesn't touch the board the learner left in the lab, and vice versa.
@MainActor
@Observable
final class PocketLab {
    var guided = LabScene()
    var free = LabScene.board
    /// The checkpoints whose pieces the learner sent back to the reference, even though already solved.
    var forced: Set<String> = []
    /// The guided path's bets: the card id and the chosen option.
    var answers: [String: Int] = [:]
    /// The learner has been to the globe and come back: the camera stage now shows the return question.
    var returned = false

    var drawing: Drawing?
    /// The same frame with the reference pieces, when any of the learner's is in use.
    var expected: Drawing?
    var failure: String?
    var playing = false
    var reduced = false
    var overlay = false
    var speed = 1.0

    func scene(guided: Bool) -> LabScene { guided ? self.guided : free }

    /// The closure changes a copy, and the scene is written afterward. With `edit(&self.guided)`,
    /// reading the lab inside it (a view `step`, for example) was double access to the same scene,
    /// and Swift crashed the app. In there the lab still shows the scene from before the change.
    func change(guided: Bool, _ edit: (inout LabScene) -> Void) {
        var scene = scene(guided: guided)
        edit(&scene)
        if guided { self.guided = scene } else { free = scene }
    }

    // Only what the learner chose is saved. On return, the engine rebuilds the geometry.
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
        // The free lab is always the board: a saved scene from another stage doesn't count.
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

    /// A solved piece toggles between the learner's and the reference one.
    func toggleReference(_ id: String) {
        if forced.remove(id) == nil { forced.insert(id) }
    }

    /// Opens a stage of the guided path.
    func go(to next: Int) {
        playing = false
        // Whoever went past the camera without betting carries on with the isometric view.
        if guided.camera.isTilted { guided.camera.look(.isometric) }
        guided.enter(next)
        hideAnswer()
    }

    /// The path's arrows. On the globe they walk through the stages, and both ends go back to the board.
    func move(by delta: Int) {
        let stage = guided.globe.stage
        guard stage > 0 else { return go(to: guided.step + delta) }
        playing = false
        if (1...4).contains(stage + delta) { guided.globe.stage = stage + delta } else { leaveGlobe() }
    }

    /// A card's bet. The drawing shows the answer as soon as it's placed.
    func answer(_ card: String, _ option: Int) {
        answers[card] = option
        switch card {
        case "iso": guided.tilt.y = LabScene.Tilt().y
        case "box": guided.volume.height = 0
        case "camera": guided.camera.look(.isometric)
        default: break
        }
    }

    /// Redoing the bet hides the answer again, on the card and in the drawing.
    func guessAgain(_ card: String) {
        answers[card] = nil
        hideAnswer()
    }

    /// Three stages start with the scene that answers the card's question. Until the bet, they
    /// start somewhere else.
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
        // The globe always starts the same way; the board scene stays untouched underneath.
        guided.globe = LabScene.Globe()
        guided.globe.stage = 1
    }

    func leaveGlobe() {
        playing = false
        guided.globe.stage = 0
        returned = true
    }

    /// The paths from A to B and from the map to the globe use normalized t.
    func frameStep(for scene: LabScene) -> Double {
        1 / (60 * duration(for: scene))
    }

    private func duration(for scene: LabScene) -> Double {
        if scene.globe.stage == 4 { return 6 }
        return scene.step == 3 ? 4 : 1
    }

    /// The clock advances `seconds`. Each scene reads time its own way; none depends on how many
    /// frames were drawn.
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

    /// Playing again after reaching the end starts over from zero.
    func rewindIfDone(guided: Bool) {
        change(guided: guided) { scene in
            if scene.globe.stage == 4, scene.globe.t >= 1 { scene.globe.t = 0 }
            if scene.globe.stage == 0, scene.step == 3, scene.plane.t >= 1 { scene.plane.t = 0 }
        }
    }
}
