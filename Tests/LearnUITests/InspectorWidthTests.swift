import AppKit
import SwiftUI
@testable import LearnUI
import Testing

/// O painel que o app fechou por falta de largura volta com ela; o que o aluno fechou, não.
@MainActor @Suite(.serialized) struct InspectorWidthTests {
    private struct Screen: View {
        @AppStorage(SettingsKey.showInspector) var shown = true
        var body: some View { Color.clear.responsiveInspector(isPresented: $shown) }
    }

    @MainActor private final class Stage {
        let name = NSTemporaryDirectory() + "inspector-\(UUID().uuidString)"
        let defaults: UserDefaults
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1400, height: 400), styleMask: .borderless, backing: .buffered, defer: false)

        @MainActor init() {
            defaults = UserDefaults(suiteName: name)!
            window.isReleasedWhenClosed = false
            open()
        }

        @MainActor func open() {
            window.contentView = NSHostingView(rootView: Screen().defaultAppStorage(defaults))
            window.orderFrontRegardless()
            settle()
        }

        @MainActor func resize(_ width: CGFloat) {
            window.setContentSize(NSSize(width: width, height: 400))
            settle()
        }

        @MainActor private func settle() {
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: .now + 0.15)
        }

        var shown: Bool { defaults.object(forKey: SettingsKey.showInspector) as? Bool ?? true }

        @MainActor func close() {
            window.close()
            defaults.removePersistentDomain(forName: name)
        }
    }

    @Test func comesBackWithTheWidth() {
        let stage = Stage()
        defer { stage.close() }
        #expect(stage.shown)
        stage.resize(800)
        #expect(!stage.shown)
        // Outro curso abre na mesma janela estreita.
        stage.open()
        #expect(!stage.shown)
        stage.resize(1400)
        #expect(stage.shown)
    }

    @Test func staysClosedWhenTheStudentClosedIt() {
        let stage = Stage()
        defer { stage.close() }
        stage.defaults.set(false, forKey: SettingsKey.showInspector)
        stage.open()
        stage.resize(800)
        stage.resize(1400)
        #expect(!stage.shown)
    }
}
