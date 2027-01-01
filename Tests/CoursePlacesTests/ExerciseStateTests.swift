import AppKit
import CodeCore
import Foundation
import LearnCore
import LearnUI
import ParsersCore
import PieceCore
import SQLCore
import SwiftUI
import TestWindows
import Testing
@testable import CodeUI
@testable import DatabaseUI
@testable import GoUI
@testable import ParsersUI
@testable import PieceUI
@testable import RustUI
@testable import SQLUI
@testable import ShellUI
@testable import TCPUI

/// What the screens say about the code in the editor, which isn't the same as "already solved", and
/// where next and previous lead.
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

    /// On reopening, the header and the panel start from the same saved result.
    @Test func reopeningShowsTheSavedRun() throws {
        let app = try codeApp(.go)
        defer { withExtendedLifetime(app) {} }
        let exercise = try #require(app.course.exercises.first { $0.kind != .predict })
        let session = ExerciseSession(exercise: exercise, app: app)
        #expect(session.savedRun == nil)
        session.code = exercise.starter + "\n"
        app.progress.update(exercise.id) { $0.passed = 1; $0.total = 3 }
        #expect(session.savedRun?.passed == 1 && session.savedRun?.total == 3)
        session.resetToStarter()
        #expect(session.savedRun == nil, "the starting code is not what ran")

        let tcp = try tcp()
        defer { withExtendedLifetime(tcp) {} }
        let piece = try #require(tcp.allCheckpoints.first)
        tcp.progress.update(piece.id) { $0.code = piece.solution; $0.passingCode = nil; $0.passed = 2; $0.total = 5 }
        #expect(CheckpointSession(checkpoint: piece, app: tcp).savedRun?.passed == 2)
        tcp.progress.update(piece.id) { $0.passingCode = piece.solution }
        #expect(CheckpointSession(checkpoint: piece, app: tcp).savedRun?.passed == 5, "this code has already passed everything")
    }

    /// On the last exercise, whatever was left behind; on Welcome, the chapter that was left unread.
    @Test func whatWasLeftBehindIsOffered() throws {
        let app = try codeApp(.go)
        defer { withExtendedLifetime(app) {} }
        let exercises = app.course.exercises
        for exercise in exercises { app.progress.update(exercise.id) { $0.solved = true } }
        let last = ExerciseSession(exercise: try #require(exercises.last), app: app)
        #expect(last.nextExercise == nil && last.pendingExercise == nil)
        app.progress.update(exercises[4].id) { $0.solved = false }
        #expect(last.pendingExercise == exercises[4])

        let chapters = app.course.chapters
        let target = try #require(chapters[3].exercises.first)
        app.progress.update(exercises[4].id) { $0.solved = true }
        app.progress.update(target.id) { $0.solved = false; $0.code = nil }
        for chapter in chapters where !app.progress.isRead(chapter.id) { app.progress.toggleRead(chapter.id) }
        #expect(app.nextReading == nil)
        app.progress.toggleRead(chapters[3].id)
        #expect(app.nextReading == chapters[3])
        app.progress.toggleRead(chapters[1].id)
        #expect(app.nextReading == chapters[1])
        app.progress.update(target.id) { $0.code = "x" }
        #expect(app.nextReading == nil, "whoever already touched the exercise stays on it")
    }

    /// With no warnings in the new run, their row leaves the list, and the panel goes back to the first test.
    @Test func theWarningsSelectionLeavesWithTheWarnings() async throws {
        let app = try codeApp(.rust)
        defer { withExtendedLifetime(app) {} }
        await app.findToolchain()
        guard app.runner != nil else { return }
        let session = ExerciseSession(exercise: try #require(app.course.exercise(id: "placar-fechado")), app: app)
        func run(_ code: String) async throws {
            session.code = code
            session.runTests()
            while session.running { try await Task.sleep(for: .milliseconds(50)) }
        }
        try await run(session.exercise.solution + "\nfn _sobra() { let parado = 1; }\n")
        #expect(!session.warnings.isEmpty)
        session.selection = .warnings
        try await run(session.exercise.solution)
        #expect(session.warnings.isEmpty && session.selection == .test(0))
    }

    @Test func aRuleWordIsCodeUnlessItIsAPhrase() {
        #expect("as".ruleMarkdown == "`as`" && "set -euo pipefail".ruleMarkdown == "`set -euo pipefail`")
        #expect("a segunda chamada de enfatizar".ruleMarkdown == "a segunda chamada de enfatizar")
        #expect("divide(…) in hours_and_minutes".ruleMarkdown == "divide(…) in hours_and_minutes")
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
        #expect(app.status(piece).isMine, "the lab goes on with the version that passed")
        #expect(app.progress.progress(piece.id).solved)
    }

    @Test func neighborsCrossTheParts() throws {
        let app = try tcp()
        defer { withExtendedLifetime(app) {} }
        #expect(app.parts.count > 1)
        let lastPiece = try #require(app.parts[0].book.checkpoints.last)
        let nextReading = try #require(app.parts[1].readings.first)
        let steps = try #require(CourseSteps(app.path, at: Checkpoint.route(lastPiece.id)))
        #expect(steps.next?.key == Reading.route(nextReading.id), "the next part's reading cannot be skipped")
        app.open(step: Reading.route(nextReading.id))
        #expect(app.route == .reading(nextReading.id))
    }

    /// Passing the last exercise of a chapter leads to the next chapter's reading, until it's done.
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

    /// When narrow, the panel shows the failed step: the scroll to it, requested before the width
    /// settled, stopped past the end of the content, and the detail came up empty.
    @Test(.timeLimit(.minutes(3))) func theNarrowPanelShowsTheFailingStep() async throws {
        let app = try tcp()
        defer { withExtendedLifetime(app) {} }
        let session = CheckpointSession(checkpoint: app.allCheckpoints[0], app: app)
        session.code = session.checkpoint.starter
        session.runTests()
        while session.running { try await Task.sleep(for: .milliseconds(50)) }
        session.selectedTest = 1

        let window = OffscreenWindow(NSSize(width: 400, height: 340), styleMask: .borderless)
        window.contentView = NSHostingView(rootView: PieceUI.TestPanel(session: session) { _ in })
        window.setContentSize(NSSize(width: 400, height: 340))
        window.orderBack(nil)
        defer { window.close() }
        for _ in 0..<20 { try await Task.sleep(for: .milliseconds(50)); window.contentView?.layoutSubtreeIfNeeded() }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        let found = scrolls(try #require(window.contentView))
        #expect(found.count == 1, "the list became a menu; the one of steps is left")
        let steps = try #require(found.first), content = try #require(steps.documentView)
        #expect(steps.documentVisibleRect.minY <= max(0, content.frame.height - steps.documentVisibleRect.height) + 1)
    }

    /// Leaving a review without answering keeps what was written, without touching the exercise's saved code.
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

        // Another session, as after reopening the app: the draft comes from the saved progress.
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
        #expect(again.code == exercise.starter, "with the result, the next review starts from zero")
    }

    private func parsers() throws -> ParsersUI.CourseModel {
        // With `test`, progress goes to a temporary folder.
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
        #expect(code() == starter, "with the result, the next review starts from zero")
        end()
    }

    /// Getting a prediction wrong reveals the answer: getting it right on a retry solves it, but
    /// not as a first try.
    @Test func aPredictionAnsweredAfterTheAnswerIsNotAFirstTry() throws {
        let log = StudyLog(url: LearnResources.temporary("study-\(UUID().uuidString).json"))
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: .shell, language: .pt, route: nil, launch: launch, study: CourseStudy(course: .shell, recorder: log))
        let predictions = app.course.exercises.filter { $0.kind == .predict }
        let first = try #require(predictions.first), second = try #require(predictions.dropFirst().first)
        func answer(_ exercise: CodeCore.Exercise, right: Bool) throws -> CodeUI.ExerciseSession {
            let session = app.session(exercise), prediction = try #require(exercise.prediction)
            session.choice = right ? prediction.answer : prediction.options.first { $0.id != prediction.answer }?.id
            session.answer()
            return session
        }

        let missed = try answer(first, right: false)
        #expect(!missed.progress.solved)
        #expect(missed.verdict?.title == "Não foi dessa vez." && missed.verdict?.answer?.hasPrefix("A resposta é: ") == true)
        missed.answerAgain()
        #expect(try answer(first, right: true).progress.solved)
        #expect(missed.sawAnswer)
        #expect(missed.verdict?.title == "Acertou, depois de ver a resposta." && missed.verdict?.answer == nil)
        #expect(log.entry(.shell, first.id)?.help == .solution)

        let known = try answer(second, right: true)
        known.answerAgain()
        #expect(known.progress.solved && !known.sawAnswer, "answering again what was already right changes nothing")
        #expect(log.entry(.shell, second.id)?.help == StudyHelp.none)
        withExtendedLifetime(app) {}
    }

    /// Progress saved before drafts existed opens as before, and the draft survives the round trip.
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

    /// A SQL grading still in progress doesn't hold on to the session, which would crash looking for the app.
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

    /// The run scheduled by an edit (650 ms) doesn't outlive the session or the app.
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
