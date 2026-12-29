import AppKit
import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLCore
@testable import SQLUI

/// Os desenhos do guia do SQL e a árvore do plano no veredito. Não sobe o PostgreSQL.
@MainActor struct GuideDrawingTests {
    @Test(arguments: AppLanguage.allCases)
    func everyDrawingIsUsedOnce(_ language: AppLanguage) throws {
        let guide = try Guide.load(from: ResourceLocator.content(language))
        let ids = guide.chapters.flatMap(\.sections).flatMap(\.blocks).compactMap { block -> String? in
            if case .drawing(let id, _, _) = block { id } else { nil }
        }
        #expect(ids.sorted() == SQLFigures.all.ids.sorted())
        // Duas figuras com o mesmo id: a primeira aparece nos dois capítulos, e a outra em nenhum.
        #expect(Set(ids).count == ids.count)
    }

    /// Com `FIGURES=<pasta>`, grava as fotos. `ONLY=<ids>` escolhe os desenhos, e `STEPS=<n,n>`, os passos.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FIGURES"] != nil))
    func photographDrawings() async throws {
        let environment = ProcessInfo.processInfo.environment
        let folder = URL(fileURLWithPath: environment["FIGURES"]!)
        let only = environment["ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        let steps = environment["STEPS"].map { $0.split(separator: ",").map { Int($0) } } ?? [nil]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for language in AppLanguage.allCases {
            let guide = try Guide.load(from: ResourceLocator.content(language))
            let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.id == "c15-e14" })
            let verdict = GuideVerdict(ok: false, reason: language.t("Not yet: the plan should not contain \"Hash Join\".", "Ainda não: o plano não deveria conter \"Hash Join\"."),
                                       user: ScriptRun(), plan: Plan(json: Self.plan))
            var views: [(name: String, view: AnyView)] = [
                ("plan-verdict", AnyView(GuideVerdictBanner(verdict: verdict, exercise: exercise, explainKey: "") {
                    .sql(verdict, exercise: exercise, code: "", line: nil, language: language)
                })),
                ("plan-verdict-ok", AnyView(GuideVerdictBanner(verdict: GuideVerdict(ok: true, reason: "", plan: verdict.plan), exercise: exercise, explainKey: "") {
                    .sql(verdict, exercise: exercise, code: "", line: nil, language: language)
                })),
            ]
            for block in guide.chapters.flatMap(\.sections).flatMap(\.blocks) {
                guard case .drawing(let id, let title, let caption) = block else { continue }
                views.append((id, AnyView(GuideDrawingView(id: id, number: 2, title: title, caption: caption))))
            }
            for (name, view) in views where only?.contains(name) ?? true {
                for (width, dark, scale) in [(780, true, 1), (388, language == .pt, 1), (780, false, 1.5)] as [(CGFloat, Bool, CGFloat)] {
                    for step in steps {
                        let file = "\(name)-\(language.rawValue)-\(Int(width))\(scale > 1 ? "-big" : "")\(dark ? "" : "-light")\(step.map { "-s\($0)" } ?? "").png"
                        let shot = view.environment(\.appLanguage, language).environment(\.textScale, scale).environment(\.figureStep, step)
                        try await Self.photograph(shot, width: width, dark: dark).write(to: folder.appending(path: file))
                    }
                }
            }
        }
    }

    private static let plan = """
    [{"Plan": {"Node Type": "Limit", "Plans": [{"Node Type": "Sort", "Plans": [
      {"Node Type": "Aggregate", "Strategy": "Hashed", "Plans": [
        {"Node Type": "Hash Join", "Join Type": "Inner", "Plans": [
          {"Node Type": "Nested Loop", "Join Type": "Inner", "Plans": [
            {"Node Type": "Seq Scan", "Relation Name": "clientes_g", "Alias": "c"},
            {"Node Type": "Index Scan", "Relation Name": "pedidos_g", "Alias": "p", "Index Name": "pedidos_g_cliente_id_idx"}
          ]},
          {"Node Type": "Hash", "Plans": [{"Node Type": "Seq Scan", "Relation Name": "produtos", "Alias": "produtos"}]}
        ]}
      ]}
    ]}]}}]
    """

    private static func photograph(_ view: some View, width: CGFloat, dark: Bool) async throws -> Data {
        let host = NSHostingView(rootView: view.frame(width: width).padding(12).background(dark ? Color(hex: 0x1E1E1E) : .white))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 24, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        for _ in 0..<3 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
            window.setContentSize(host.fittingSize)
        }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }
}
