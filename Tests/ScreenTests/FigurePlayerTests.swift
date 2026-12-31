import AppKit
import LearnCore
import SwiftUI
import TestWindows
import Testing
@testable import LearnUI

/// A figure's transport at every width where the button label can appear or disappear. A
/// `ControlGroup` measures one point more after it is created: when the switch recreated it, at one
/// exact width the two forms alternated endlessly, and with the page around them macOS crashed the
/// app.
@Suite(.serialized) struct FigurePlayerTests {
    @MainActor private final class Passes { var count = 0 }

    /// Counts the layout passes that reach what is inside it.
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
            // With a title bar: in a window without one the controls don't change size.
            let window = OffscreenWindow(NSSize(width: width, height: 160), styleMask: [.titled])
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
