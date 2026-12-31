import Foundation
import LearnCore
import LearnUI
import PieceUI
import Testing
@testable import ProjectionUI

/// The text of each reading cites a stage of the guided path: its shortcut opens that same stage.
@MainActor @Test(arguments: AppLanguage.allCases) func eachReadingOpensTheStepItsTextNames(_ language: AppLanguage) throws {
    var launch = LaunchOptions(defaults: UserDefaults())
    launch.test = "nenhum"
    let index = try #require(CoursePlacesTests.courses.firstIndex { $0.entry.id == .projection })
    let entry = CoursePlacesTests.courses[index].entry
    let host = try #require(entry.open(language, "welcome", launch, .none(entry.id)) as? ProjectionHost)
    let app = host.app, named = language == .pt ? /[Ee]tapa (\d+) do percurso guiado/ : /[Ss]tep (\d+) of the guided path/
    var checked = 0
    for reading in app.parts.flatMap(\.readings) {
        app.route = .overview
        let practice = try #require(app.practice(for: reading), "\(reading.id)")
        practice.perform()
        if reading.id == "globe" {
            #expect(app.route == .guide && app.lab.guided.globe.stage == 1)
            app.lab.leaveGlobe()
        } else if let step = reading.text.firstMatch(of: named)?.output.1 {
            #expect(app.route == .guide && app.lab.guided.step == Int(step), "\(reading.id): etapa \(step)")
            checked += 1
        }
        #expect(reading.text.firstMatch(of: /\blaborat[óo]rio\b|\blab\b/) == nil, "\(reading.id)")
    }
    #expect(checked >= 10, "\(checked)")
}
