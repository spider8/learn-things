import AppKit
import SwiftUI
@testable import LearnUI
import TestWindows
import Testing

/// The panel the app closed for lack of width comes back with it; the one the learner closed doesn't.
@MainActor @Suite(.serialized) struct InspectorWidthTests {
    private struct Screen: View {
        @AppStorage(SettingsKey.showInspector) var shown = true
        var body: some View { Color.clear.responsiveInspector(isPresented: $shown) }
    }

    @MainActor private final class Stage {
        let name = NSTemporaryDirectory() + "inspector-\(UUID().uuidString)"
        let defaults: UserDefaults
        let window = OffscreenWindow(NSSize(width: 1400, height: 400), styleMask: .borderless)

        @MainActor init() {
            defaults = UserDefaults(suiteName: name)!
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
        // Another course opens in the same narrow window.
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
