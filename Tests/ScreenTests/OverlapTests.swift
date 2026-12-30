import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import ParsersUI
@testable import SQLUI

/// Um texto por cima de outro, ou um controle por cima de um texto, em qualquer tela, com a letra normal e a grande.
/// O `ScreenTests` só vê queda; a pilha que subia sobre a mensagem de erro e os controles sobre a legenda passavam.
///
/// Os retângulos vêm da árvore de acessibilidade, cortados pela rolagem em que cada um está: o que rolou para fora
/// não cobre nada. `COURSE=` e `ROUTE=` restringem, como lá.
@Suite(.serialized) struct OverlapTests {
    @Test(.timeLimit(.minutes(30)), arguments: ScreenTests.ids)
    func nothingCoversATextOnAnyScreen(_ course: String) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "cobre-\(course)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let result = await #expect(processExitsWith: .exitCode(ScreenTests.finished)) { [course = course as String, log = log as String] in
            freopen(log, "w", stderr)
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated { OverlapWalk.run(course) }
                exit(ScreenTests.finished)
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
            try await Task.sleep(for: .seconds(1700))
        }
        let lines = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n")
        if result == nil { Issue.record("\(course): o processo parou em \(lines.suffix(4).joined(separator: "\n"))") }
        let covered = lines.filter { $0.hasPrefix("COBRE") }
        #expect(covered.isEmpty, "\(covered.joined(separator: "\n"))")
        print(lines.last { $0.hasPrefix("FIM") } ?? "sem fim")
    }
}

@MainActor private enum OverlapWalk {
    @Observable final class Letter { var scale: CGFloat = 1 }

    private struct Root: View {
        let content: AnyView
        let letter: Letter
        let language: AppLanguage
        let settings: UserDefaults

        var body: some View {
            content
                .defaultAppStorage(settings)
                .environment(\.textScale, letter.scale)
                .environment(\.appLanguage, language)
                .environment(\.locale, language.locale)
                .environment(\.accessibilityEnabled, true)
        }
    }

    private struct Piece {
        let name: String
        let frame: NSRect
        var text: String { name.trimmingCharacters(in: ["«", "»"]) }
    }

    static func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        Watchdog.shared.pet()
    }

    static func run(_ id: String) {
        let app = NSApplication.shared
        _ = app.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let entry = ScreenTests.courses.first { $0.id.rawValue == id }!
        let only = ProcessInfo.processInfo.environment["ROUTE"]?.split(separator: ",").map(String.init)
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let suite = "cobre-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        // O português é o mais comprido dos dois; o inglês tem a mesma tela.
        let language = AppLanguage.pt
        let host = entry.open(language, nil, launch, .none(entry.id))
        let root = (host as? SQLHost).map { AnyView(SQLUI.ContentView().environment($0.navigator).environment($0.app)) } ?? host.makeRoot()
        // A Bancada na técnica que estoura a pilha: é onde a pilha e a mensagem de erro dividem o lugar.
        (host as? ParsersHost)?.app.bench.options.technique = .descent
        let letter = Letter()
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1060, height: 732), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Root(content: root, letter: letter, language: language, settings: settings))
        window.orderBack(nil)
        var seen = Set<String>(), looked = 0
        let start = ContinuousClock.now
        for place in entry.places(language) where only?.contains(place.route) ?? true {
            host.open(route: place.route, anchor: nil)
            for size in [NSSize(width: 1060, height: 732), NSSize(width: 1440, height: 900)] {
                window.setContentSize(size)
                for scale in [1, 1.5, 2] as [CGFloat] {
                    letter.scale = scale
                    let title = "\(place.route) a \(scale)× em \(Int(size.width))"
                    say("· \(title)")
                    for _ in 0..<6 {
                        window.contentView?.layoutSubtreeIfNeeded()
                        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
                    }
                    looked += 1
                    for (a, b) in overlaps(pieces(window.contentView!, in: window.convertToScreen(window.contentView!.frame))) {
                        let pair = "\(place.route) \(a.name) | \(b.name)"
                        if seen.insert(pair).inserted { say("COBRE \(title): \(a.name) \(a.frame.integral) | \(b.name) \(b.frame.integral)") }
                    }
                }
            }
        }
        say("FIM \(id): \(looked) telas olhadas em \(ContinuousClock.now - start)")
    }

    private static func pieces(_ node: Any, in clip: NSRect) -> [Piece] {
        let node = node as AnyObject
        let role = node.accessibilityRole?() as NSAccessibility.Role?
        let frame = node.accessibilityFrame?() as NSRect? ?? .zero
        if role == .scrollBar { return [] }
        if let role, [.staticText, .button, .radioButton, .checkBox, .slider, .popUpButton, .textField].contains(role) {
            let shown = frame.intersection(clip)
            guard shown.width > 1, shown.height > 1 else { return [] }
            let name = role == .staticText ? ChapterWalk.text(node, "accessibilityValue") : ChapterWalk.name(node)
            return [Piece(name: "«\(name.prefix(50))»".replacing("\n", with: " "), frame: shown)]
        }
        let inside = role == .scrollArea ? frame.intersection(clip) : clip
        return (node.accessibilityChildren?() ?? []).flatMap { pieces($0, in: inside) }
    }

    /// Dois retângulos que se cruzam em mais de um terço da altura do menor. Menos que isso é entrelinha.
    private static func overlaps(_ pieces: [Piece]) -> [(Piece, Piece)] {
        var found: [(Piece, Piece)] = []
        for (i, a) in pieces.enumerated() {
            for b in pieces[(i + 1)...] {
                let common = a.frame.intersection(b.frame)
                guard common.width > 6, common.height > min(a.frame.height, b.frame.height) / 3, a.name != b.name,
                      // Um botão transparente em cima do que ele nomeia ("quadro 1" sobre o 1) não cobre nada.
                      !a.name.contains(b.text), !b.name.contains(a.text) else { continue }
                found.append((a, b))
            }
        }
        return found
    }
}
