import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLCore
@testable import SQLUI

/// As telas do curso numa janela fora da vista, com o servidor dos testes atrás.
@MainActor private final class LiveScreen {
    let app: SQLUI.CourseModel
    let navigator: SQLUI.Navigator
    let window: NSWindow
    private let suite = "LiveScreenTests-\(UUID().uuidString)"

    init(_ route: Route, size: NSSize = NSSize(width: 1060, height: 732)) throws {
        // Sem isto o SwiftUI não monta a árvore de acessibilidade, e a tela não tem texto para ler.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        app = try CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql), db: DatabaseService(ready: DatabaseTests.shared, language: .pt))
        navigator = Navigator(start: route, goReplacesAnchor: true)
        window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -6000, y: 0), size: size), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SQLUI.ContentView().defaultAppStorage(UserDefaults(suiteName: suite)!)
            .environment(app).environment(navigator).environment(\.appLanguage, .pt).environment(\.accessibilityEnabled, true)
            // Fora da vista a janela não recebe os quadros de uma animação, e a rolagem animada não anda.
            .environment(\._accessibilityReduceMotion, true))
        window.setContentSize(size)
        window.orderBack(nil)
    }

    func close() {
        window.contentView = nil
        window.close()
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func wait(_ seconds: Double, until done: () -> Bool = { false }) async throws {
        for _ in 0..<Int(seconds * 20) where !done() {
            try await Task.sleep(for: .milliseconds(50))
            window.contentView?.layoutSubtreeIfNeeded()
        }
    }

    /// O que está escrito na tela, de cima a baixo.
    var words: [String] { window.contentView.map(Self.read) ?? [] }

    private static func read(_ node: Any) -> [String] {
        let node = node as AnyObject
        let own = ["accessibilityLabel", "accessibilityValue", "accessibilityTitle"].compactMap { name -> String? in
            guard node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue() else { return nil }
            return (found as? NSAttributedString)?.string ?? found as? String
        }
        return own.filter { !$0.isEmpty } + (node.accessibilityChildren?() ?? []).flatMap(read)
    }

    /// Onde aparece o número de um passo, que na janela estreita vem com o nome da sessão ("t4, A").
    func frame(of text: String) -> NSRect? {
        func find(_ node: Any) -> NSRect? {
            let node = node as AnyObject
            for name in ["accessibilityLabel", "accessibilityValue"] {
                if node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue(),
                   let said = (found as? NSAttributedString)?.string ?? found as? String, said == text || said.hasPrefix(text + ","), let frame = node.accessibilityFrame?() as NSRect? {
                    return window.convertFromScreen(frame)
                }
            }
            for child in node.accessibilityChildren?() ?? [] { if let frame = find(child) { return frame } }
            return nil
        }
        return window.contentView.flatMap(find)
    }

    func photo(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["FIGURES"], let view = window.contentView,
              let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: picture)
        try picture.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: name + ".png"))
    }
}

extension DatabaseTests {
    /// Voltar ao capítulo com o Editor no meio de uma consulta: o cartão que se roda sozinho entra na fila, e diz isso.
    @MainActor @Test(arguments: ["c18-x1", "c18-x2", "c06-x1"]) func aCardInLineSaysItIsWaiting(_ id: String) async throws {
        let screen = try LiveScreen(.editor)
        defer { screen.close() }
        let blocks = screen.app.guide.chapters.flatMap(\.sections).flatMap(\.blocks)
        let example = try #require(blocks.lazy.compactMap { if case .example(let e) = $0, e.id == id { e } else { nil } }.first)
        screen.app.progress.setExampleCode(id, "UPDATE contas SET saldo = 3;", original: example.sql)
        defer { screen.app.progress.setExampleCode(id, example.sql, original: example.sql) }
        try await screen.wait(1)
        let busy = Task { try await screen.app.db.run(QueryTicket(), in: .editor) { c in try c.execNow("SELECT pg_sleep(8)") } }
        try await screen.wait(0.5)
        screen.navigator.go(.chapter(String(id.prefix(3))), anchor: id)
        try await screen.wait(4)
        try screen.photo("espera-\(id)")
        #expect(screen.words.contains("aguardando outra consulta") && screen.words.contains("Interromper"), "\(id): \(screen.words)")
        _ = try await busy.value
    }

    /// Do quarto passo em diante, na janela mínima, o roteiro andava embaixo da borda.
    @MainActor @Test func theScenarioKeepsTheCurrentStepInView() async throws {
        let screen = try LiveScreen(.concurrency)
        defer { screen.close() }
        let lab = screen.app.concurrencyLab
        try await screen.wait(1)
        while lab.cursor < lab.entries.count {
            lab.step()
            try await screen.wait(10) { lab.canStep || lab.isFinished }
            try await screen.wait(0.8)
            let step = try #require(screen.frame(of: "t\(lab.cursor)"), "o passo t\(lab.cursor) não está na tela")
            // A barra de baixo cobre os últimos 50 pt; a do título, os primeiros.
            let place = "t\(lab.cursor) em \(step)"
            #expect(step.minY > 50 && step.maxY < 690, "\(place)")
        }
        try screen.photo("concorrencia-fim")
        #expect(lab.cursor > 5)
        await lab.finish()
        try Self.shared.reset()
    }

    /// Um ALTER ROLE no modo livre vale para o servidor inteiro, como no Editor, e só o Editor dizia.
    @MainActor @Test func theFreeModeSaysWhatChangedOnTheServer() async throws {
        let lab = try ConcurrencyLab(language: .pt, content: ConcurrencyContent.load(from: ResourceLocator.content(.pt)))
        lab.bind(DatabaseService(ready: Self.shared, language: .pt))
        lab.mode = .free
        func run(_ side: ConcurrencySide, _ sql: String) async throws -> Set<ServerState.Kind> {
            lab.run(side, sql)
            for _ in 0..<400 where lab.isBusy(side) { try await Task.sleep(for: .milliseconds(25)) }
            try await Task.sleep(for: .milliseconds(400))
            return try #require(lab.entries.last).serverChanges
        }
        #expect(try await run(.a, "SELECT 1;") == [])
        #expect(try await run(.a, "CREATE ROLE estagio;") == [.role])
        #expect(try await run(.b, "ALTER SYSTEM SET work_mem = '8MB';") == [.setting])
        // Numa transação, os outros só veem no COMMIT.
        #expect(try await run(.a, "BEGIN;") == [])
        #expect(try await run(.a, "ALTER ROLE estagio LOGIN;") == [])
        #expect(try await run(.b, "SELECT 1;") == [])
        #expect(try await run(.a, "COMMIT;") == [.role])
        await lab.finish()
        try Self.shared.reset()
    }

    /// O Verificar roda numa cópia, que leva embora o que a resposta mudou no servidor: não há o que restaurar.
    @MainActor @Test func aCheckedAnswerSaysItRanOnACopy() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.id == "c27-e1" })
        let db = DatabaseService(ready: Self.shared, language: .pt), path = Self.searchPath(forChapter: "c27")
        func checked(_ code: String) async throws -> ScriptRun {
            try #require(try await db.grade { c in try GuideGrader.check(c, exercise, code: code, searchPath: path, language: .pt) }.user)
        }
        let raw = try await checked("ALTER SYSTEM SET work_mem = '8MB';\n" + exercise.solution)
        #expect(raw.mode == .raw && raw.inCopy && raw.serverChanges.contains(.setting))
        let undone = try await checked(exercise.solution)
        #expect(undone.mode == .rollback && !undone.inCopy && undone.serverChanges.isEmpty)
        await db.resetStore()
    }
}
