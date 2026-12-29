import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLUI

/// O capítulo 17 de SQL inteiro, de cima a baixo, com os botões, as escolhas e os passos de cada figura apertados no
/// lugar, dentro da página. O app parou duas vezes por mais de um minuto com ele aberto. O tempo de cada toque vai para
/// o registro antes e depois: se um deles travar, a falha diz qual. `CHAPTER=c14` escolhe outro.
@Suite(.serialized) struct ChapterWalkTests {
    @Test(.timeLimit(.minutes(20)), .enabled(if: ScreenTests.ids.contains("sql")), arguments: AppLanguage.allCases)
    func nothingInTheChapterStalls(_ language: AppLanguage) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "capitulo-\(language.rawValue)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let code = language.rawValue
        let result = await #expect(processExitsWith: .exitCode(ScreenTests.finished)) { [code = code as String, log = log as String] in
            freopen(log, "w", stderr)
            // Fora de uma tarefa do ator principal, para o laço de dentro atender as `.task` das telas.
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated { ChapterWalk.run(AppLanguage(rawValue: code)!) }
                exit(ScreenTests.finished)
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
            try await Task.sleep(for: .seconds(1100))
        }
        let told = (try? String(contentsOfFile: log, encoding: .utf8)) ?? ""
        let lines = told.split(separator: "\n")
        if result == nil { Issue.record("o processo parou em \(lines.suffix(4).joined(separator: "\n"))") }
        let slow = lines.filter { $0.hasPrefix("LENTO") }
        #expect(slow.isEmpty, "\(slow.joined(separator: "\n"))")
        print(lines.last { $0.hasPrefix("FIM") } ?? "sem fim")
        if let folder = ProcessInfo.processInfo.environment["SCREENS"] { try told.write(toFile: folder + "/capitulo-\(code).txt", atomically: true, encoding: .utf8) }
    }
}

@MainActor private enum ChapterWalk {
    static func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        Watchdog.shared.pet()
    }

    static func run(_ language: AppLanguage) {
        let app = NSApplication.shared
        _ = app.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let host = SQLCourse.entry.open(language, nil, launch, .none(.sql)) as! SQLHost
        let chapter = ProcessInfo.processInfo.environment["CHAPTER"] ?? "c17"
        host.open(route: SQLCourse.entry.places(language).map(\.route).first { $0.contains(chapter) }!, anchor: nil)
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1240, height: 860), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let suite = "capitulo-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        window.contentView = NSHostingView(rootView: SQLUI.ContentView().defaultAppStorage(settings).environment(host.navigator).environment(host.app)
            .environment(\.appLanguage, language).environment(\.locale, language.locale).environment(\.accessibilityEnabled, true))
        window.setContentSize(NSSize(width: 1240, height: 860))
        window.orderBack(nil)
        let root = window.contentView!
        var touches = 0, worst: (Duration, String) = (.zero, ""), used: [String: Int] = [:]
        let start = ContinuousClock.now

        func timed(_ what: String, _ act: () -> Void) {
            say("· \(what)")
            let took = ContinuousClock().measure {
                act()
                for _ in 0..<3 {
                    root.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
                }
            }
            say("  \(took)")
            touches += 1
            if took > worst.0 { worst = (took, what) }
            if took > .seconds(2) { say("LENTO \(what): \(took)") }
        }

        timed("abrir") {}
        for _ in 0..<40 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
        guard let page = scrolls(root).max(by: { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }) else { say("sem página"); return }
        var y: CGFloat = 0
        while y < (page.documentView?.frame.height ?? 0) {
            timed("rolar até \(Int(y))") {
                page.contentView.scroll(to: NSPoint(x: 0, y: y))
                page.reflectScrolledClipView(page.contentView)
            }
            // Cada controle à vista, algumas vezes: escolhas, passos, deslizantes. O que abre outra tela fica de fora.
            for _ in 0..<60 {
                let controls = read(page).filter { seen($0, in: page) }
                guard let pick = controls.map({ ($0, name($0)) }).filter({ used[$0.1, default: 0] < limit($0.1) }).first else { break }
                used[pick.1, default: 0] += 1
                timed("\(Int(y)): \(pick.1)") {
                    let node = pick.0
                    if [.slider, .incrementor].contains(node.accessibilityRole?() as NSAccessibility.Role?) {
                        _ = used[pick.1]! % 3 == 0 ? node.accessibilityPerformDecrement?() : node.accessibilityPerformIncrement?()
                    } else {
                        _ = node.accessibilityPerformPress?()
                    }
                }
                if host.location?.contains(chapter) != true { say("saiu para \(host.location ?? "nada") com \(pick.1)"); return }
            }
            // Uma medida que troca o arranjo, que troca a medida, só gira em certas larguras.
            for width in stride(from: 1060, through: 1460, by: 100) {
                timed("\(Int(y)): janela a \(width) pt") { window.setContentSize(NSSize(width: CGFloat(width), height: 860)) }
            }
            timed("\(Int(y)): janela a 1240 pt") { window.setContentSize(NSSize(width: 1240, height: 860)) }
            y += page.contentView.bounds.height * 0.6
        }
        // De volta, que foi quando o app parou: a coluna é preguiçosa e refaz a conta das alturas de baixo para cima.
        let length = Int(y)
        while y > 0 {
            y = max(0, y - page.contentView.bounds.height * 0.6)
            timed("subir até \(Int(y))") {
                page.contentView.scroll(to: NSPoint(x: 0, y: y))
                page.reflectScrolledClipView(page.contentView)
            }
        }
        say("FIM \(chapter) \(language.rawValue): \(touches) toques, \(used.count) controles, \(length) pt, em \(ContinuousClock.now - start); o pior, \(worst.0) em \(worst.1)")
    }

    /// Os passos vão até o fim; o resto, três vezes.
    static func limit(_ name: String) -> Int { name.contains("Next step") || name.contains("Próximo passo") ? 14 : 3 }

    static func scrolls(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrolls) }

    static func text(_ node: AnyObject, _ name: String) -> String {
        guard node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue() else { return "" }
        return (found as? NSAttributedString)?.string ?? "\(found)"
    }

    static func name(_ node: AnyObject) -> String {
        let label = text(node, "accessibilityLabel")
        return "\((node.accessibilityRole?() as NSAccessibility.Role?)?.rawValue ?? "?") \(label.isEmpty ? text(node, "accessibilityTitle") : label)"
    }

    static func seen(_ node: AnyObject, in page: NSScrollView) -> Bool {
        guard let frame = node.accessibilityFrame?() as NSRect?, let window = page.window else { return false }
        return window.convertToScreen(page.convert(page.bounds, to: nil)).insetBy(dx: 0, dy: 40).contains(NSPoint(x: frame.midX, y: frame.midY))
    }

    static func read(_ node: Any) -> [AnyObject] {
        let node = node as AnyObject
        let role = node.accessibilityRole?() as NSAccessibility.Role?
        if role == .scrollBar { return [] }
        if let role, [.button, .radioButton, .checkBox, .slider, .incrementor].contains(role) { return node.isAccessibilityEnabled?() == true ? [node] : [] }
        return (node.accessibilityChildren?() ?? []).flatMap(read)
    }
}
