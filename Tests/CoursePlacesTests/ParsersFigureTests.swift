import AppKit
import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import ParsersCore
@testable import ParsersUI

/// The figures of the Parsers guide, drawn as the chapter draws them.
@MainActor struct ParsersFigureTests {
    private static func demos(_ language: AppLanguage) throws -> [GuideDemo] {
        try Guide.load(from: ParsersCore.ResourceLocator.directory(for: language)).chapters.flatMap(\.blocks).compactMap {
            if case .demo(let demo) = $0 { demo } else { nil }
        }
    }

    private static func model(_ language: AppLanguage) throws -> CourseModel {
        let defaults = try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "parsers-figures-\(UUID().uuidString)"))
        return try CourseModel(language: language, launch: LaunchOptions(defaults: defaults), study: .none(.parsers))
    }

    /// The name shows up in the inspector's "Interactive" list; without it, the id would show.
    @Test(arguments: AppLanguage.allCases)
    func everyFigureHasAName(_ language: AppLanguage) throws {
        let demos = try Self.demos(language)
        #expect(Set(demos.map(\.id)).count == demos.count)
        for demo in demos where demo.id != "pick-chips" {
            #expect(DemoView.name(of: demo, language: language) != demo.id, "\(demo.id) has no name in the list of figures")
        }
    }

    /// With `FIGURES=<pasta>`, saves the pictures. `ONLY=<ids>` picks the figures, and
    /// `STEPS=<n,n>` the steps.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FIGURES"] != nil))
    func photographFigures() async throws {
        let environment = ProcessInfo.processInfo.environment
        let folder = URL(fileURLWithPath: environment["FIGURES"]!)
        let only = environment["ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        let steps = environment["STEPS"].map { $0.split(separator: ",").map { Int($0) } } ?? [nil]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for language in AppLanguage.allCases {
            let model = try Self.model(language)
            for demo in try Self.demos(language) where only?.contains(demo.id) ?? true {
                for (width, dark, scale) in [(780, true, 1), (388, language == .pt, 1), (780, false, 1.5)] as [(CGFloat, Bool, CGFloat)] {
                    for step in steps {
                        let name = "\(demo.id)-\(language.rawValue)-\(Int(width))\(scale > 1 ? "-big" : "")\(step.map { "-s\($0)" } ?? "").png"
                        let view = DemoView(demo: demo).environment(model)
                            .environment(\.appLanguage, language).environment(\.textScale, scale).environment(\.figureStep, step)
                        try await Self.photograph(view, width: width, dark: dark).write(to: folder.appending(path: name))
                    }
                }
            }
        }
    }

    /// With `FIGURES=<pasta>`, the "What to return" tables at panel width, in `exemplos-<id>`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FIGURES"] != nil))
    func photographExampleTables() async throws {
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["FIGURES"]!)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for language in AppLanguage.allCases {
            let model = try Self.model(language)
            for exercise in model.book.exercises where !exercise.examples.isEmpty {
                for scale in [1, 1.5] as [CGFloat] {
                    let view = ExampleTable(examples: exercise.examples, open: exercise.examples.count - 1)
                        .environment(model).environment(\.appLanguage, language).environment(\.textScale, scale)
                    let name = "exemplos-\(exercise.id)-\(language.rawValue)\(scale > 1 ? "-big" : "").png"
                    try await Self.photograph(view, width: 300, dark: scale == 1).write(to: folder.appending(path: name))
                }
            }
        }
    }

    private static func photograph(_ view: some View, width: CGFloat, dark: Bool) async throws -> Data {
        let host = NSHostingView(rootView: view.frame(width: width).padding(12).background(dark ? Color(hex: 0x1E1E1E) : .white))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 24, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
            window.setContentSize(host.fittingSize)
        }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }
}
