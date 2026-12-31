import Foundation
import LearnCore
import PieceCore
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import PieceUI
@testable import TCPUI

/// Em Minhas peças, o laboratório usa de cada peça a última versão que passou em todos os testes,
/// e não o código do editor. Antes, bastava a peça ter passado uma vez: depois disso o laboratório
/// rodava o que estivesse no editor, e mexer na peça quebrava o laboratório no meio do caminho.
@MainActor
struct LabPiecesTests {
    /// `-test solution` no laboratório: as soluções como peças do aluno e Minhas peças ligado, com o
    /// progresso num arquivo temporário.
    static func withSolutions<T>(_ make: (LaunchOptions) throws -> T) throws -> T {
        let suite = NSTemporaryDirectory() + "LabPiecesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("solution", forKey: "test")
        return try make(LaunchOptions(defaults: defaults))
    }

    /// Roda os testes da peça com `code` pelo mesmo caminho da tela do checkpoint.
    private static func run(_ code: String, in session: CheckpointSession) async throws {
        session.code = code
        session.runTests()
        // Sem prazo de relógio: com todas as suítes na máquina a rodada só demora mais, e quem corta um
        // laço sem fim é o Watchdog do rodador.
        while session.running { try await Task.sleep(for: .milliseconds(50)) }
    }

    private static func labCode(_ id: String, _ pieces: [MinePiece]) -> String? {
        pieces.first { $0.file.name == id }?.file.code
    }

    /// Resolver, quebrar no editor e resolver de outro jeito, numa peça do curso.
    private static func breakAndFix(_ course: any PieceCourse, piece id: String? = nil, lab: () -> [MinePiece]) async throws {
        let piece = try #require(course.allCheckpoints.first { id == nil || $0.id == id })
        let session = CheckpointSession(checkpoint: piece, app: course)

        try await run(piece.solution, in: session)
        #expect(session.allPassed)
        #expect(labCode(piece.id, lab()) == piece.solution)

        // O código inicial compila e falha: o laboratório segue com a versão que passou.
        try await run(piece.starter, in: session)
        #expect(!session.allPassed, "\(piece.id): o código inicial passou nos testes")
        #expect(course.progress.progress(piece.id).code == piece.starter)
        #expect(labCode(piece.id, lab()) == piece.solution, "\(piece.id): o laboratório pegou o código que falha")
        #expect(course.progress.progress(piece.id).solved)

        // Outra versão que passa entra no lugar da anterior.
        let other = piece.solution + "\n// outra versão\n"
        try await run(other, in: session)
        #expect(session.allPassed)
        #expect(labCode(piece.id, lab()) == other)
    }

    @Test func databaseLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try DatabaseUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.database))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func browserLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try BrowserUI.CourseModel(language: .pt, route: "pocket", launch: $0, study: .none(.browser))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func editorLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try EditorUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.editor))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func networkKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try TCPUI.CourseModel(language: .en, route: "network", launch: $0, study: .none(.tcp))
        }
        let first = try #require(model.book.checkpoints.first)
        try await Self.breakAndFix(model, piece: first.id) { model.lab.mine }
        #expect(model.lab.files.contains { $0.name == first.id })
        #expect(model.lab.isMine(try #require(first.pieces.first)))
    }

    /// Um progresso de antes de `passingCode`: a peça resolvida entra no laboratório se o código
    /// gravado passa agora; se não passa, fica a referência até passar de novo.
    @Test func solvedPiecesFromOldProgressAreConfirmedByTheirTests() async throws {
        let model = try Self.withSolutions {
            try DatabaseUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.database))
        }
        let checkpoints = model.allCheckpoints
        let passes = try #require(checkpoints.first)
        let fails = checkpoints[1]
        model.progress.update(passes.id) { $0.passingCode = nil }
        model.progress.update(fails.id) {
            $0.code = fails.starter
            $0.passingCode = nil
        }
        #expect(model.progress.progress(passes.id).needsPassingCheck)
        #expect(Self.labCode(passes.id, model.minePieces) == nil, "sem conferir, nada entra")

        #expect(await model.confirmSolvedPieces())
        #expect(Self.labCode(passes.id, model.minePieces) == passes.solution)
        #expect(Self.labCode(fails.id, model.minePieces) == nil)
        #expect(model.progress.progress(fails.id).solved, "a peça continua resolvida no progresso")
        #expect(await model.confirmSolvedPieces() == false, "a que passou não roda de novo")
    }

    /// Resolver em português e abrir os Desafios em inglês: a tela dizia que nenhuma peça tinha passado.
    @Test func challengesSayWhereThePiecesSolvedInTheOtherLanguageAre() throws {
        let model = try Self.withSolutions {
            try TCPUI.CourseModel(language: .en, route: "challenges", launch: $0, study: .none(.tcp))
        }
        let pieces = model.allCheckpoints.filter { $0.part == "tcp" }
        for piece in pieces { model.progress.update(piece.id) { $0 = CheckpointProgress() } }
        for piece in pieces.suffix(2) { model.progress.update(piece.id) { $0.solved = true } }
        #expect(model.ownership(of: pieces) == (0, 2))
        #expect(ChallengesView.note(mine: [], elsewhere: 2, .en).hasPrefix("The 2 pieces you solved are saved in Portuguese"))
        #expect(ChallengesView.note(mine: [], elsewhere: 1, .pt).hasPrefix("A peça que você resolveu está guardada em inglês"))
        #expect(LabPieces.note(mine: [], of: 16, elsewhere: 8, split: "2 in the stack, 5 in HTTP, 1 optional", lab: "the network", .en)
            .hasPrefix("The 8 pieces you solved (2 in the stack, 5 in HTTP, 1 optional) are saved in Portuguese"))
        // Os desafios vencidos lá só entram na frase quando há algum.
        for language in AppLanguage.allCases {
            let clause = language.t("the challenges you won", "os desafios que venceu")
            #expect(!ChallengesView.note(mine: [], elsewhere: 2, language).contains(clause))
            #expect(ChallengesView.note(mine: [], elsewhere: 2, wonElsewhere: true, language).contains(clause))
        }
        #expect(ChallengesView.note(mine: [], elsewhere: 0, .en).hasPrefix("None of your pieces passes"))
        #expect(ChallengesView.note(mine: ["TCPSender"], elsewhere: 1, .en).hasSuffix("One more is saved in Portuguese: switch the app back to use it."))
    }
}
