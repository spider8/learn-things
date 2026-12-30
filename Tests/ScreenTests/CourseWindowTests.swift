import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLUI

extension CourseHost {
    /// O curso sem ligar o servidor dele, para as telas abrirem sem PostgreSQL.
    @MainActor var withoutServer: any CourseHost {
        (self as? SQLHost).map { SQLHost(app: $0.app, navigator: $0.navigator, startsServer: false) } ?? self
    }
}

/// Um split view por curso derrubava o app: numa troca que começava antes de a anterior acabar, o AppKit tirava da barra
/// de ferramentas uma divisória que não chegou a registrar.
@Suite(.serialized) @MainActor struct CourseWindowTests {
    @Observable final class Shown {
        var host: (any CourseHost)?
    }

    struct Root: View {
        let shown: Shown
        let settings: UserDefaults

        var body: some View {
            CourseWindow(shown.host) { part in
                if case .screen = part { AnyView(Text(verbatim: "Boas-vindas")) } else { AnyView(EmptyView()) }
            }
            .defaultAppStorage(settings)
            .environment(\.appLanguage, .pt)
        }
    }

    @Test(.timeLimit(.minutes(3))) func everyCourseOpensInTheSameSplitView() async throws {
        _ = NSApplication.shared
        let suite = NSTemporaryDirectory() + "janela-\(UUID().uuidString)", settings = UserDefaults(suiteName: suite)!
        defer { settings.removePersistentDomain(forName: suite) }
        settings.set(true, forKey: SettingsKey.showInspector)
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let shown = Shown()
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1240, height: 800), styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = NSHostingView(rootView: Root(shown: shown, settings: settings))
        view.sceneBridgingOptions = [.toolbars, .title]
        window.contentView = view
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }

        func splits() async throws -> [ObjectIdentifier] {
            for _ in 0..<20 {
                window.contentView?.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            return Self.splits(in: view).map(ObjectIdentifier.init)
        }

        let first = try await splits()
        #expect(!first.isEmpty)
        for entry in ScreenTests.courses {
            shown.host = entry.open(.pt, nil, launch, .none(entry.id)).withoutServer
            #expect(try await splits() == first, "\(entry.id.rawValue) trocou o split view")
            #expect(Self.inspector(in: view)?.isCollapsed == false, "\(entry.id.rawValue) abriu sem o painel")
            shown.host = nil
            #expect(try await splits() == first, "as Boas-vindas trocaram o split view")
            #expect(Self.inspector(in: view)?.isCollapsed != false, "as Boas-vindas não têm painel")
            #expect(settings.bool(forKey: SettingsKey.showInspector), "a escolha do aluno vale no próximo curso")
        }
    }

    private static func inspector(in view: NSView) -> NSSplitViewItem? {
        splits(in: view).compactMap { $0.delegate as? NSSplitViewController }.flatMap(\.splitViewItems).first { $0.behavior == .inspector }
    }

    /// Os split views da moldura. O curso pode ter os dele dentro da tela.
    private static func splits(in view: NSView) -> [NSSplitView] {
        if let split = view as? NSSplitView, split.delegate is NSSplitViewController { return [split] + split.arrangedSubviews.flatMap(splits) }
        return view.subviews.flatMap(splits)
    }
}
