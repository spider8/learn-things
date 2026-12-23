import AppKit
import CodeCore
import Foundation
import LearnCore
import LearnUI
import ParsersCore
import PieceCore
import SQLCore
import SwiftUI
import Testing
@testable import CodeUI
@testable import DatabaseUI
@testable import GoUI
@testable import ParsersUI
@testable import PieceUI
@testable import SQLUI
@testable import ShellUI
@testable import TCPUI

/// O que as telas dizem do código que está no editor, que não é o mesmo que "já foi resolvido", e para
/// onde levam o próximo e o anterior.
@MainActor @Suite(.serialized) struct ExerciseStateTests {
    private func codeApp(_ spec: CourseSpec) throws -> CodeUI.CourseModel {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return try CodeUI.CourseModel(spec: spec, language: .pt, route: nil, launch: launch, study: .none(spec.id))
    }

    private func tcp() throws -> TCPUI.CourseModel {
        try LabPiecesTests.withSolutions {
            try TCPUI.CourseModel(language: .pt, route: "network", launch: $0, study: .none(.tcp))
        }
    }

    @Test func restoredCodeIsNotCalledSolved() throws {
        let app = try codeApp(.shell)
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.course.exercises.first)
        app.progress.update(exercise.id) { $0.solved = true; $0.passed = 1; $0.total = 1; $0.code = exercise.solution }
        let session = ExerciseSession(exercise: exercise, app: app)
        #expect(session.codeState == .solvedBefore)
        session.resetToStarter()
        #expect(session.codeState == .solvedBefore)
        #expect(app.progress.progress(exercise.id).solved, "continua contando no progresso")
        app.progress.update(exercise.id) { $0.solved = false }
        #expect(session.codeState == .untested)
    }

    @Test func aPieceChangedAfterPassingIsAnEarlierVersion() throws {
        let app = try tcp()
        defer { withExtendedLifetime(app) {} }
        let piece = try #require(app.allCheckpoints.first)
        app.progress.update(piece.id) { $0.solved = true; $0.code = piece.solution; $0.passingCode = piece.solution }
        #expect(app.status(piece) == .mine)
        #expect(CheckpointSession(checkpoint: piece, app: app).codeState == .solved)

        let session = CheckpointSession(checkpoint: piece, app: app)
        session.resetToStarter()
        #expect(session.codeState == .solvedBefore)
        #expect(app.status(piece) == .mineEarlier)
        #expect(app.status(piece).isMine, "o laboratório segue com a versão que passou")
        #expect(app.progress.progress(piece.id).solved)
    }

    @Test func neighborsCrossTheParts() throws {
        let app = try tcp()
        defer { withExtendedLifetime(app) {} }
        let pieces = app.allCheckpoints
        let readings = app.parts.flatMap(\.readings)
        #expect(app.parts.count > 1)
        #expect(pieces.dropLast().map { app.checkpoint(after: $0)?.id } == pieces.dropFirst().map(\.id))
        #expect(pieces.dropFirst().map { app.checkpoint(before: $0)?.id } == pieces.dropLast().map(\.id))
        #expect(readings.dropLast().map { app.reading(after: $0)?.id } == readings.dropFirst().map(\.id))
        #expect(app.checkpoint(before: pieces[0]) == nil && app.checkpoint(after: pieces[pieces.count - 1]) == nil)
        #expect(app.reading(before: readings[0]) == nil && app.reading(after: readings[readings.count - 1]) == nil)
        #expect(CheckpointSession(checkpoint: try #require(app.parts[0].book.checkpoints.last), app: app).nextCheckpoint?.id
                == app.parts[1].book.checkpoints.first?.id)
    }

    /// Acertar o último exercício de um capítulo leva à leitura do seguinte, até ela ser feita.
    @Test func theLastExerciseOfAChapterLeadsToTheNextReading() throws {
        let app = try codeApp(.go)
        defer { withExtendedLifetime(app) {} }
        let chapter = try #require(app.course.chapters.first { $0.exercises.count > 1 && app.nextChapter(after: $0) != nil })
        let next = try #require(app.nextChapter(after: chapter))
        let last = ExerciseSession(exercise: try #require(chapter.exercises.last), app: app)
        if app.progress.isRead(next.id) { app.progress.toggleRead(next.id) }
        #expect(last.nextReading?.id == next.id)
        #expect(last.successText.contains(next.title))
        #expect(ExerciseSession(exercise: chapter.exercises[0], app: app).nextReading == nil)
        app.progress.toggleRead(next.id)
        #expect(last.nextReading == nil)
    }

    /// Estreito, o painel mostra o passo que falhou: a rolagem até ele, pedida antes de a largura
    /// assentar, parava depois do fim do conteúdo, e o detalhe ficava vazio.
    @Test(.timeLimit(.minutes(3))) func theNarrowPanelShowsTheFailingStep() async throws {
        let app = try tcp()
        defer { withExtendedLifetime(app) {} }
        let session = CheckpointSession(checkpoint: app.allCheckpoints[0], app: app)
        session.code = session.checkpoint.starter
        session.runTests()
        while session.running { try await Task.sleep(for: .milliseconds(50)) }
        session.selectedTest = 1

        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 400, height: 340), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: PieceUI.TestPanel(session: session) { _ in })
        window.setContentSize(NSSize(width: 400, height: 340))
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
        for _ in 0..<20 { try await Task.sleep(for: .milliseconds(50)); window.contentView?.layoutSubtreeIfNeeded() }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        let found = scrolls(try #require(window.contentView))
        #expect(found.count == 1, "a lista virou um menu; sobra a dos passos")
        let steps = try #require(found.first), content = try #require(steps.documentView)
        #expect(steps.documentVisibleRect.minY <= max(0, content.frame.height - steps.documentVisibleRect.height) + 1)
    }

    /// Sair da revisão sem resposta guarda o que se escreveu, sem tocar no código salvo do exercício.
    @Test func aPendingReviewKeepsItsDraft() throws {
        let app = try codeApp(.shell)
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.course.exercises.first { !$0.hints.isEmpty })
        app.progress.update(exercise.id) { $0.code = "salvo"; $0.solved = true }
        func run() -> ReviewRun { ReviewRun(item: exercise.id, finish: { _ in }, back: {}) }

        let session = ExerciseSession(exercise: exercise, app: app)
        session.beginReview(run())
        #expect(session.code == exercise.starter)
        session.code = "rascunho"
        session.showNextHint()
        session.hideHints()
        session.endReview()
        #expect(session.code == "salvo")

        // Outra sessão, como depois de reabrir o app: o rascunho vem do progresso gravado.
        let saved = try JSONDecoder().decode(CodeUI.ExerciseProgress.self, from: JSONEncoder().encode(app.progress.progress(exercise.id)))
        #expect(saved.review?.code == "rascunho" && saved.code == "salvo")
        let again = ExerciseSession(exercise: exercise, app: app)
        let second = run()
        again.beginReview(second)
        #expect(again.code == "rascunho" && second.usedHints)

        second.giveUp()
        again.endReview()
        #expect(again.code == "salvo")
        again.beginReview(run())
        #expect(again.code == exercise.starter, "com o resultado, a próxima revisão começa do zero")
    }

    private func parsers() throws -> ParsersUI.CourseModel {
        // Com `test`, o progresso fica numa pasta temporária.
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return try ParsersUI.CourseModel(language: .pt, launch: launch, study: .none(.parsers))
    }

    @Test func aPendingParsersReviewKeepsItsDraft() throws {
        let app = try parsers()
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.book.exercises.first { !$0.hints.isEmpty })
        app.progress.update(exercise.id) { $0.code = "salvo"; $0.solved = true }
        let session = ParsersUI.ExerciseSession(exercise: exercise, app: app)
        try keepsItsDraft(
            starter: exercise.starter, begin: session.beginReview, end: session.endReview,
            code: { session.code }, write: { session.code = $0 }, hint: { session.showNextHint(); session.hideHints() },
            saved: { let p = app.progress.progress(exercise.id); return (p.code, p.review) })
        session.cancelPending()
    }

    @Test func aPendingSQLReviewKeepsItsDraft() throws {
        let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.book.exercises.first { !$0.hints.isEmpty })
        app.progress.update(exercise.id) { $0.code = "salvo"; $0.solved = true }
        let session = SQLUI.ExerciseSession(exercise: exercise, app: app)
        try keepsItsDraft(
            starter: exercise.starter, begin: session.beginReview, end: session.endReview,
            code: { session.code }, write: { session.code = $0 }, hint: { session.showNextHint(); session.hideHints() },
            saved: { let p = app.progress.progress(exercise.id); return (p.code, p.review) })
    }

    private func keepsItsDraft(
        starter: String, begin: (ReviewRun) -> Void, end: () -> Void, code: () -> String,
        write: (String) -> Void, hint: () -> Void, saved: () -> (code: String?, review: ReviewDraft?)
    ) throws {
        func run() -> ReviewRun { ReviewRun(item: "x", finish: { _ in }, back: {}) }
        begin(run())
        #expect(code() == starter)
        write("rascunho")
        hint()
        end()
        #expect(code() == "salvo" && saved().code == "salvo")
        #expect(saved().review == ReviewDraft(code: "rascunho", hintsShown: 0, usedHints: true))
        let second = run()
        begin(second)
        #expect(code() == "rascunho" && second.usedHints)
        second.giveUp()
        end()
        #expect(code() == "salvo" && saved().review == nil)
        begin(run())
        #expect(code() == starter, "com o resultado, a próxima revisão começa do zero")
        end()
    }

    /// O progresso gravado antes de haver rascunho abre como antes, e o rascunho vai e volta.
    @Test func progressWithoutADraftStillOpens() throws {
        let old = Data(#"{"exercises":{"x":{"code":"meu","solved":true,"passed":2,"total":2,"hintsShown":1,"sawSolution":false}}}"#.utf8)
        let draft = ReviewDraft(code: "r", hintsShown: 1, usedHints: true)

        var code = try JSONDecoder().decode(CodeUI.SavedState.self, from: old)
        var sql = try JSONDecoder().decode(SQLUI.SavedState.self, from: old)
        var parsers = try JSONDecoder().decode(ParsersCore.SavedState.self, from: old)
        #expect(code.exercises["x"]?.code == "meu" && code.exercises["x"]?.review == nil)
        #expect(sql.exercises["x"]?.code == "meu" && sql.exercises["x"]?.review == nil)
        #expect(parsers.exercises["x"]?.code == "meu" && parsers.exercises["x"]?.review == nil)

        code.exercises["x"]?.review = draft
        sql.exercises["x"]?.review = draft
        parsers.exercises["x"]?.review = draft
        #expect(try JSONDecoder().decode(CodeUI.SavedState.self, from: JSONEncoder().encode(code)).exercises["x"]?.review == draft)
        #expect(try JSONDecoder().decode(SQLUI.SavedState.self, from: JSONEncoder().encode(sql)).exercises["x"]?.review == draft)
        #expect(try JSONDecoder().decode(ParsersCore.SavedState.self, from: JSONEncoder().encode(parsers)).exercises["x"]?.review == draft)
    }

    /// Uma correção do SQL ainda em andamento não segura a sessão, que cairia ao procurar o app.
    @Test func aSQLGradingDoesNotOutliveItsSession() async throws {
        weak var gone: SQLUI.ExerciseSession?
        let (stream, sink) = AsyncStream.makeStream(of: SQLCore.TestOutcome.self)
        do {
            let app = try SQLUI.CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql))
            let session = SQLUI.ExerciseSession(exercise: try #require(app.book.exercises.first), app: app)
            session.follow(stream, grading: Task { nil }, language: .pt)
            gone = session
            try await Task.sleep(for: .milliseconds(50))
            #expect(gone != nil && !session.finishedOnce)
            withExtendedLifetime(app) {}
        }
        #expect(gone == nil)
        sink.finish()
        try await Task.sleep(for: .milliseconds(50))
    }

    /// A rodada agendada pela edição (650 ms) não sobrevive à sessão nem ao app.
    @Test func aScheduledRunDiesWithItsSession() async throws {
        weak var gone: ParsersUI.ExerciseSession?
        do {
            let app = try parsers()
            app.progress.autoRun = true
            let session = ParsersUI.ExerciseSession(exercise: try #require(app.book.exercises.first), app: app)
            session.code += "\n"
            gone = session
            withExtendedLifetime(app) {}
        }
        #expect(gone == nil)
        try await Task.sleep(for: .milliseconds(900))
    }

    @Test(.timeLimit(.minutes(3))) func parsersForgetsTheRunWithTheCode() async throws {
        let app = try parsers()
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.book.exercises.first)
        let session = ParsersUI.ExerciseSession(exercise: exercise, app: app)
        session.loadSolution()
        session.runTests()
        while !session.finishedOnce { try await Task.sleep(for: .milliseconds(20)) }
        #expect(session.allPassed)
        session.resetToStarter()
        #expect(!session.finishedOnce && !session.allPassed && session.testedCode == nil)
        #expect(app.progress.progress(exercise.id).code == exercise.starter)
    }
}
