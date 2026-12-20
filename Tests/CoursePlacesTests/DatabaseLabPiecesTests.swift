import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// O Banco de bolso abre o motor uma vez com as peças do aluno. Uma peça resolvida ou mudada
/// depois disso tem de chegar à próxima tela do laboratório: antes, a Queda de energia seguia com
/// a peça antiga enquanto a faixa já dizia que a nova estava em uso.
@MainActor
struct DatabaseLabPiecesTests {
    @Test func aChangedPieceReopensTheLabOnItsNextScreen() async throws {
        let suite = "DatabaseLabPiecesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("database/crash", forKey: "route")
        defaults.set("solution", forKey: "test")
        let launch = LaunchOptions(defaults: defaults)
        let model = try CourseModel(language: .en, route: "crash", launch: launch, study: .none(.database))
        let lab = model.lab
        #expect(lab.myPieces)

        await lab.loadIfNeeded()
        let opened = lab.generation
        await lab.loadIfNeeded()
        #expect(lab.generation == opened, "nada mudou, e o motor não deve reabrir")

        // Uma linha a mais no código da recuperação, como se o aluno tivesse mexido nela.
        let recovery = try #require(model.allCheckpoints.first { $0.id == "recovery" })
        model.progress.update(recovery.id) { $0.code = ($0.code ?? recovery.solution) + "\n// mexi\n" }
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1, "a peça mudou e o motor seguiu com a antiga")
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1)
    }
}
