import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import GoUI
@testable import ParsersUI
@testable import ProjectionUI
@testable import RustUI
@testable import ShellUI
@testable import SQLUI
@testable import TCPUI

/// Todas as telas de todos os cursos, inteiras, com a barra lateral e o painel, na janela mínima e em
/// cada tamanho de texto. O Navegador de bolso caía ao aumentar o texto, e nenhum teste montava uma tela.
///
/// Cada curso roda num processo só dele. Uma `precondition` do SwiftUI derruba o processo, e um processo que
/// some no meio não deixa resumo: aqui a queda, ou um fim antes da hora com código 0, é a falha do curso, com
/// a última tela aberta. `COURSE=`, `ROUTE=` e `SCREENS=<pasta>` restringem e fotografam.
@Suite(.serialized) struct ScreenTests {
    static let courses = [TCPCourse.entry, SQLCourse.entry, ParsersCourse.entry, RustCourse.entry, GoCourse.entry, ShellCourse.entry,
                          DatabaseCourse.entry, EditorCourse.entry, BrowserCourse.entry, ProjectionCourse.entry]
    static let ids = courses.map(\.id.rawValue).filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    }
    /// O que o processo devolve quando chega ao fim. Não é 0: um laço de eventos que para também sai com 0.
    static let finished: Int32 = 33

    @Test(.timeLimit(.minutes(30)), arguments: ids)
    func everyScreenOpensAtEveryTextSize(_ course: String) async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "telas-\(course)-\(UUID().uuidString).txt").path
        defer { try? FileManager.default.removeItem(atPath: log) }
        let result = await #expect(processExitsWith: .exitCode(Self.finished)) { [course = course as String, log = log as String] in
            freopen(log, "w", stderr)
            await ScreenWalk.run(course)
            exit(ScreenTests.finished)
        }
        let told = (try? String(contentsOfFile: log, encoding: .utf8)) ?? ""
        if result == nil {
            Issue.record("\(course): o processo parou em \(told.split(separator: "\n").suffix(4).joined(separator: "\n"))")
        }
        #expect(!told.contains("SEM PAINEL"))
        for slow in told.split(separator: "\n").filter({ $0.hasPrefix("LENTA") }) { print(slow) }
        print(told.split(separator: "\n").last { $0.hasPrefix("FIM") } ?? "sem fim")
    }
}

@MainActor private enum ScreenWalk {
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
        }
    }

    static func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        Watchdog.shared.pet()
    }

    static func run(_ id: String) async {
        _ = NSApplication.shared
        let entry = ScreenTests.courses.first { $0.id.rawValue == id }!
        let only = ProcessInfo.processInfo.environment["ROUTE"]?.split(separator: ",").map(String.init)
        let photos = ProcessInfo.processInfo.environment["SCREENS"]
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        // O painel da direita sempre aberto: foi nele que o app caiu, e uma largura de passagem o fecharia para o resto
        // da rodada, e das seguintes, nas preferências do processo de testes.
        let suite = "telas-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        var opened = 0
        let start = ContinuousClock.now
        for language in AppLanguage.allCases {
            let host = entry.open(language, nil, launch, .none(entry.id))
            let root = (host as? SQLHost).map { AnyView(SQLUI.ContentView().environment($0.navigator).environment($0.app)) } ?? host.makeRoot()
            let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1060, height: 732), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.orderBack(nil)
            func show(_ route: String, _ scale: CGFloat) async {
                for _ in 0..<2 {
                    window.contentView?.layoutSubtreeIfNeeded()
                    try? await Task.sleep(for: .milliseconds(5))
                }
                opened += 1
                guard let photos, let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                try? await Task.sleep(for: .milliseconds(500))
                view.cacheDisplay(in: view.bounds, to: image)
                let name = "\(id)-\(route)-\(language.rawValue)-\(scale).png".replacing(":", with: "_").replacing("/", with: "_")
                try? image.representation(using: .png, properties: [:])?.write(to: URL(filePath: photos).appending(path: name))
            }
            // Uma vez com cada tamanho já escolhido, e outra trocando o tamanho com a tela aberta.
            for scales in [[1, 1.3, 1.25, 1.5, 2, 1], [1.25], [1.5], [2]] as [[CGFloat]] {
                let letter = Letter()
                letter.scale = scales[0]
                window.contentView = NSHostingView(rootView: Root(content: root, letter: letter, language: language, settings: settings))
                window.setContentSize(NSSize(width: 1060, height: 732))
                for place in entry.places(language) where only?.contains(place.route) ?? true {
                    let read = place.route.hasPrefix("chapter:") || place.route.hasPrefix("reading:") || place.route.hasPrefix("exercise:") || place.route.hasPrefix("checkpoint:")
                    // Os capítulos e os exercícios são centenas e têm a mesma moldura: abrem uma vez, trocando de tamanho.
                    if read, scales.count == 1 { continue }
                    let clock = ContinuousClock.now
                    say("\(language.rawValue) \(place.route) a \(letter.scale)×, ao abrir")
                    settings.set(true, forKey: SettingsKey.showInspector)
                    host.open(route: place.route, anchor: nil)
                    for scale in read ? [1.3, 1.5, 2] : scales {
                        say("\(language.rawValue) \(place.route) a \(scale)×")
                        letter.scale = scale
                        await show(place.route, scale)
                    }
                    if !settings.bool(forKey: SettingsKey.showInspector) { say("SEM PAINEL \(language.rawValue) \(place.route)") }
                    #expect(host.location == place.route)
                    let took = ContinuousClock.now - clock
                    if took > .seconds(3) { say("LENTA \(id) \(language.rawValue) \(place.route): \(took)") }
                }
            }
            window.contentView = nil
            window.close()
            withExtendedLifetime(host) {}
        }
        say("FIM \(id): \(opened) telas em \(ContinuousClock.now - start)")
    }
}

/// Encerra o processo quando a thread principal passa um minuto sem dizer nada: um layout que gira para sempre não termina
/// sozinho, e o teste esperaria com ele.
final class Watchdog: @unchecked Sendable {
    static let shared = Watchdog()
    static let stuck: Int32 = 34
    private let lock = NSLock()
    private var last = ContinuousClock.now

    private init() {
        Thread.detachNewThread { [self] in
            while true {
                Thread.sleep(forTimeInterval: 2)
                if lock.withLock({ ContinuousClock.now - last }) > .seconds(60) {
                    FileHandle.standardError.write(Data("TRAVOU aqui, há mais de um minuto\n".utf8))
                    exit(Self.stuck)
                }
            }
        }
    }

    func pet() { lock.withLock { last = .now } }
}
