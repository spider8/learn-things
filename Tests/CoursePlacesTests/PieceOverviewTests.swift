import AppKit
import Foundation
import LearnCore
import PieceCore
import SwiftUI
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import PieceUI
@testable import ProjectionUI
@testable import TCPUI

/// The Overview of the piece courses: where to go next, who each piece belongs to, and the legend.
@MainActor @Suite(.serialized) struct PieceOverviewTests {
    private static func courses() throws -> [any PieceCourse] {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        return [
            try TCPUI.CourseModel(language: .pt, route: "welcome", launch: launch, study: .none(.tcp)),
            try DatabaseUI.CourseModel(language: .pt, route: "welcome", launch: launch, study: .none(.database)),
            try EditorUI.CourseModel(language: .pt, route: "welcome", launch: launch, study: .none(.editor)),
            try BrowserUI.CourseModel(language: .pt, route: "welcome", launch: launch, study: .none(.browser)),
            try ProjectionUI.CourseModel(language: .pt, route: "welcome", launch: launch, study: .none(.projection)),
        ]
    }

    /// The main card went straight to the first piece, without going through the readings before it.
    @Test func resumeIsTheFirstUndoneItemInSidebarOrder() throws {
        for app in try Self.courses() {
            defer { withExtendedLifetime(app) {} }
            let course = app.study.course
            app.progress.resetAll()
            let part = try #require(app.parts.first { !$0.isOptional })
            guard case .reading(let first, let piece) = app.resume else { Issue.record("\(course): não começa por uma leitura"); continue }
            #expect(first.id == part.readings.first?.id, "\(course)")
            #expect(piece.id == part.book.checkpoints.first?.id, "\(course)")

            // Whoever already wrote in the next piece stays on it.
            app.progress.update(piece.id) { $0.code = "x" }
            guard case .piece(let open) = app.resume else { Issue.record("\(course): larga a peça começada"); continue }
            #expect(open.id == piece.id)

            app.progress.update(piece.id) { $0.code = nil }
            for reading in part.readings { app.progress.markRead(reading.id) }
            guard case .piece(let next) = app.resume else { Issue.record("\(course): leituras feitas"); continue }
            #expect(next.id == piece.id)

            for piece in app.requiredPieces { app.progress.update(piece.id) { $0.solved = true } }
            #expect(app.resume == nil, "\(course)")
            app.progress.resetAll()
        }
    }

    /// Pieces solved in the other language showed up only in the count at the top: "3 built" and,
    /// on the map, "0 are yours".
    @Test func piecesSolvedInTheOtherLanguageAreCounted() throws {
        for app in try Self.courses() {
            defer { withExtendedLifetime(app) {} }
            app.progress.resetAll()
            let pieces = app.requiredPieces
            app.progress.update(pieces[0].id) { $0.solved = true; $0.code = "a"; $0.passingCode = "a" }
            app.progress.update(pieces[1].id) { $0.solved = true }
            let count = app.ownership(of: pieces)
            #expect(count.mine == 1 && count.elsewhere == 1, "\(app.study.course)")
            #expect(PieceMapHeader.text(count, of: 13, noun: "peças", .pt) == "1 de 13 peças são suas · mais 1 em inglês")
            #expect(PieceMapHeader.text((0, 2), of: 13, noun: "pieces", .en) == "0 of 13 pieces are yours · 2 more in Portuguese")
            #expect(PieceMapHeader.text((3, 0), of: 13, noun: "peças", .pt) == "3 de 13 peças são suas")
            app.progress.resetAll()
        }
    }

    /// "The engine is yours" showed up with all the pieces stored in the other language.
    @Test func aFinishedCourseInTheOtherLanguageIsNotYoursYet() {
        #expect(LabPieces.solved(all: 12, elsewhere: 0, .en) == nil)
        #expect(LabPieces.solved(all: 12, elsewhere: 12, .en) == "You solved all 12 pieces in Portuguese, and their code is saved there. Switch the app back to use it.")
        #expect(LabPieces.solved(all: 12, elsewhere: 3, .pt)?.contains("3 delas em inglês") == true)
        #expect(LabPieces.solved(all: 12, elsewhere: 1, .pt)?.contains("uma delas em inglês") == true)
    }

    /// In the minimum window with large text, the legend asked for more width than the page, and
    /// the whole page came out clipped on both sides.
    @Test(arguments: AppLanguage.allCases)
    func theLegendFitsTheSmallestWindow(language: AppLanguage) {
        let view = NSHostingView(rootView: StatusLegend().environment(\.textScale, 1.5).environment(\.appLanguage, language)
            .frame(maxWidth: 404))
        #expect(view.fittingSize.width <= 404)
        let ideal = NSHostingController(rootView: StatusLegend().environment(\.textScale, 1.5).environment(\.appLanguage, language))
        #expect(ideal.sizeThatFits(in: CGSize(width: 404, height: 2000)).width <= 404)
    }

    /// Projection opened on the guided path, instead of the Overview the other courses have.
    @Test func projectionHasAnOverviewAndTheGuidedPathApart() throws {
        let places = ProjectionCourse.places(.pt)
        #expect(places.first { $0.route == "welcome" }?.title == "Visão geral")
        #expect(places.first { $0.route == "guide" }?.title == "Percurso guiado")
        let app = try #require(try Self.courses().last as? ProjectionUI.CourseModel)
        defer { withExtendedLifetime(app) {} }
        #expect(app.route == .overview)
        let piece = app.allCheckpoints[4]
        try #require(app.extraAction(for: piece)).perform()
        #expect(app.route == .guide && app.lab.guided.step == piece.number)
    }
}

/// "Índice compartilhado" at 150% came out as "compartilhad/o": the longest word always fits on the
/// card's line.
@Test(arguments: [CGFloat(1), 1.25, 1.5]) @MainActor func noTitleOfTheMapBreaksInsideAWord(_ scale: CGFloat) {
    let titles = ["Uma página", "Índice compartilhado", "Reassembler", "O índice composto"]
    for width in stride(from: CGFloat(320), through: 1100, by: 20) {
        let columns = PieceTitle.columns(for: titles, in: width, scale: scale)
        let cell = (width - CGFloat(columns - 1) * 8) / CGFloat(columns)
        for title in titles {
            let size = PieceTitle.size(title, cell: cell, scale: scale)
            let font = NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
            let word = title.split(separator: " ").map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max()!
            #expect(word <= cell - 28 - 18 * min(scale, 1.3), "\(title) em \(width) a \(scale)")
            #expect(size >= 11, "\(title) em \(width) a \(scale): \(size)")
        }
    }
    #expect(PieceTitle.columns(for: titles, in: 900, scale: 1) == 4)
}
