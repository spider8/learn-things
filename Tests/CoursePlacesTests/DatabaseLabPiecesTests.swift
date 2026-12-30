import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// O Banco de bolso abre o motor uma vez com as peças do aluno. Uma peça que passa de novo, com
/// outro código, tem de chegar à próxima tela do laboratório: antes, a Queda de energia seguia
/// com a peça antiga enquanto a faixa já dizia que a nova estava em uso.
@MainActor
struct DatabaseLabPiecesTests {
    @Test func aChangedPieceReopensTheLabOnItsNextScreen() async throws {
        let suite = NSTemporaryDirectory() + "DatabaseLabPiecesTests-\(UUID().uuidString)"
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

        // Mexer no código da recuperação sem passar nos testes não chega ao laboratório: ele segue
        // com a última versão que passou.
        let recovery = try #require(model.allCheckpoints.first { $0.id == "recovery" })
        let edited = recovery.solution + "\n// mexi\n"
        model.progress.update(recovery.id) { $0.code = edited }
        await lab.loadIfNeeded()
        #expect(lab.generation == opened, "uma edição que ainda não passou reabriu o motor")

        // Passou de novo: a versão nova entra na próxima tela.
        model.progress.update(recovery.id) { $0.record(run: edited, passed: 3, total: 3, allPassed: true) }
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1, "a peça mudou e o motor seguiu com a antiga")
        await lab.loadIfNeeded()
        #expect(lab.generation == opened + 1)
    }
}
