import AppKit
import LearnCore
import SwiftUI
import Testing
@testable import LearnUI

/// O transporte de uma figura em toda largura em que o rótulo do botão pode aparecer ou sumir. Um `ControlGroup` mede um
/// ponto a mais depois de criado: quando a troca o recriava, numa largura exata as duas formas se revezavam sem parar, e
/// com a página em volta o macOS derrubava o app.
@Suite(.serialized) struct FigurePlayerTests {
    @MainActor private final class Passes { var count = 0 }

    /// Conta as passadas de layout que chegam ao que está dentro dela.
    private struct Counted: Layout {
        let passes: Passes

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            MainActor.assumeIsolated { passes.count += 1 }
            return subviews[0].sizeThatFits(proposal)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: .init(bounds.size))
        }
    }

    @Test(.timeLimit(.minutes(5)), arguments: [1, 1.3, 1.5], AppLanguage.allCases)
    @MainActor func settlesAtEveryWidth(_ scale: Double, _ language: AppLanguage) async {
        _ = NSApplication.shared
        for width in 240...350 {
            // Com barra de título: numa janela sem ela os controles não mudam de medida.
            let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: width, height: 160), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let passes = Passes()
            window.contentView = NSHostingView(rootView: ScrollView {
                Counted(passes: passes) { FigureSteps(notes: (1...13).map { "\($0)" }) { Text("\($0)") } }
                    .frame(width: CGFloat(width))
                    .environment(\.textScale, scale)
                    .environment(\.appLanguage, language)
            })
            window.orderBack(nil)
            for _ in 0..<10 {
                window.contentView?.layoutSubtreeIfNeeded()
                try? await Task.sleep(for: .milliseconds(5))
            }
            #expect(passes.count < 40, "\(width) pt")
            window.close()
        }
    }
}
