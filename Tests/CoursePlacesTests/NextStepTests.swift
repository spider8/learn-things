import Foundation
import LearnCore
import PieceCore
import Testing
@testable import PieceUI
@testable import TCPUI

/// O resumo dos testes depois que a peça passa: o que ele diz e para onde o botão leva.
@MainActor
struct NextStepTests {
    private static func model(_ language: AppLanguage = .en) throws -> TCPUI.CourseModel {
        try LabPiecesTests.withSolutions {
            try TCPUI.CourseModel(language: language, route: "network", launch: $0, study: .none(.tcp))
        }
    }

    private static func step(after id: String, in model: TCPUI.CourseModel) throws -> (text: String, button: PieceAction?) {
        let checkpoint = try #require(model.allCheckpoints.first { $0.id == id })
        return try #require(CheckpointSession(checkpoint: checkpoint, app: model).nextStep)
    }

    @Test func theNextPieceOfThePart() throws {
        let model = try Self.model()
        let pieces = model.parts[0].book.checkpoints
        let step = try Self.step(after: pieces[0].id, in: model)
        #expect(step.text.contains(pieces[1].title))
        try #require(step.button).perform()
        #expect(model.route == .checkpoint(pieces[1].id))
    }

    /// Só com a última peça resolvida, o resumo dizia que a parte estava completa.
    @Test(arguments: AppLanguage.allCases)
    func theLastPieceDoesNotFinishAPartWithHoles(language: AppLanguage) throws {
        let model = try Self.model(language)
        let part = model.parts[0]
        let last = try #require(part.book.checkpoints.last)
        for hole in part.book.checkpoints.prefix(2) { model.progress.update(hole.id) { $0.solved = false } }
        let step = try Self.step(after: last.id, in: model)
        #expect(step.text.contains("2"))
        #expect(step.text != part.finished)
        try #require(step.button).perform()
        #expect(model.route == .checkpoint(part.book.checkpoints[0].id))

        model.progress.update(part.book.checkpoints[0].id) { $0.solved = true }
        let one = try Self.step(after: last.id, in: model)
        #expect(one.text.contains(part.book.checkpoints[1].title))
    }

    @Test func aFinishedPartLeadsToTheNextOneAndTheLastToTheLab() throws {
        let model = try Self.model()
        let required = model.parts.filter { !$0.isOptional }
        for (part, next) in zip(required, required.dropFirst()) {
            let step = try Self.step(after: try #require(part.book.checkpoints.last).id, in: model)
            #expect(step.text == part.finished)
            try #require(step.button).perform()
            #expect(model.route == .reading(try #require(next.readings.first).id))
        }

        let last = try #require(required.last)
        let end = try Self.step(after: try #require(last.book.checkpoints.last).id, in: model)
        #expect(end.text == last.finished)
        #expect(end.button?.title == last.lab?.title)
    }

    /// As peças opcionais do TCP não puxam ninguém para elas; quem as acaba vai ver a última na rede.
    @Test func theOptionalPartEndsInTheBottleneck() throws {
        let model = try Self.model()
        let extra = try #require(model.parts.last)
        #expect(extra.isOptional && !model.requiredPieces.contains { extra.book.checkpoint(id: $0.id) != nil })
        let step = try Self.step(after: try #require(extra.book.checkpoints.last).id, in: model)
        #expect(step.text == extra.finished)
        try #require(step.button).perform()
        #expect(model.route == .network && model.lab.scenario == .gargalo && model.lab.myPieces)
    }

    /// O veredito é do código testado: trocado o código inteiro, ele sai da tela.
    @Test func restoringTheCodeForgetsTheRun() async throws {
        let model = try Self.model()
        let piece = try #require(model.allCheckpoints.first)
        let session = CheckpointSession(checkpoint: piece, app: model)
        session.runTests()
        while session.running { try await Task.sleep(for: .milliseconds(50)) }
        #expect(session.allPassed)
        session.resetToStarter()
        #expect(!session.allPassed && !session.finishedOnce && session.results.isEmpty)
        #expect(model.progress.progress(piece.id).solved, "resolvida continua resolvida")
    }
}
