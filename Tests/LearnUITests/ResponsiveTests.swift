import AppKit
import SwiftUI
@testable import LearnUI
import Testing

@Suite struct FlexColumnsTests {
    private func close(_ a: [CGFloat], _ b: [CGFloat]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 0.01 }
    }

    @Test func spareWidthIsSharedByNaturalWidth() {
        #expect(close(FlexColumns.widths(minimums: [20, 20], naturals: [50, 150], available: 400), [100, 300]))
    }

    @Test func shortColumnsStayWholeWhenASentenceWraps() {
        let widths = FlexColumns.widths(minimums: [30, 60], naturals: [80, 900], available: 400)
        #expect(close(widths, [80, 320]))
    }

    @Test func neverBelowTheLongestWord() {
        #expect(FlexColumns.widths(minimums: [100, 200], naturals: [300, 300], available: 150) == [100, 200])
        // The first would fit whole in its half, but the second needs 350 for its longest word.
        let widths = FlexColumns.widths(minimums: [40, 350], naturals: [180, 800], available: 400)
        #expect(widths[0] >= 40 && widths[1] >= 350)
        #expect(abs(widths.reduce(0, +) - 400) < 0.01)
    }

    @Test func widthsFillTheSpaceWheneverTheyFit() {
        for available in stride(from: CGFloat(260), through: 1600, by: 20) {
            let widths = FlexColumns.widths(minimums: [40, 120, 90], naturals: [60, 700, 240], available: available)
            #expect(abs(widths.reduce(0, +) - available) < 0.01)
        }
    }
}

@Suite struct DiagramFitTests {
    private let natural = CGSize(width: 600, height: 300)

    @Test func growsWithTheSpaceUpToTheLimit() {
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 780, height: 0)) == 1.3)
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 3000, height: 0)) == 1.6)
    }

    @Test func heightLimitsGrowthButDoesNotShrink() {
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 1200, height: 360)) == 1.2)
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 1200, height: 100)) == 1)
    }

    @Test func stopsShrinkingWhereTextIsStillReadable() {
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 540, height: 0)) == 0.9)
        #expect(DiagramFit.zoom(natural: natural, in: CGSize(width: 200, height: 0)) == 0.85)
        // When short by a few points, the drawing shrinks instead of scrolling.
        #expect(DiagramFit.zoom(natural: CGSize(width: 424, height: 232), in: CGSize(width: 350, height: 0), readable: 10 / 12, upTo: 1) == CGFloat(350) / 424)
    }
}

@Suite struct PaneTests {
    @Test func heightFollowsTheWindowBetweenItsLimits() {
        let pane = Pane(size: CGSize(width: 1000, height: 1200))
        #expect(pane.height(0.5, atLeast: 240) == 600)
        #expect(pane.height(0.5, atLeast: 240, upTo: 400) == 400)
        #expect(Pane(size: CGSize(width: 500, height: 300)).height(0.5, atLeast: 240) == 240)
    }

    @Test func widthKeepsTheMargins() {
        #expect(Pane(size: CGSize(width: 900, height: 600)).width(upTo: 1240) == 820)
        #expect(Pane(size: CGSize(width: 2000, height: 600)).width(upTo: 1240) == 1240)
    }
}

@Suite struct CodeFitTests {
    @Test func shrinksToTheBoxAndStopsAtTheFloor() {
        #expect(CodeFit.fontSize(full: 13, textWidth: 500, available: 0) == 13)
        #expect(CodeFit.fontSize(full: 13, textWidth: 500, available: 600) == 13)
        #expect(CodeFit.fontSize(full: 20, textWidth: 500, available: 450) == 18)
        #expect(CodeFit.fontSize(full: 20, textWidth: 500, available: 100) == 20 * 0.77)
        #expect(CodeFit.fontSize(full: 11, textWidth: 500, available: 100) == 10)
    }

    /// At the middle width, the text at the chosen size does fit.
    @Test func theShrunkCodeFits() {
        let code = "TCP [50000 → 80, seq, ack, janela, flags | 24 bytes]   segmento"
        func width(_ size: CGFloat) -> CGFloat {
            (code as NSString).size(withAttributes: [.font: NSFont.monospacedSystemFont(ofSize: size, weight: .regular)]).width
        }
        let full = width(16)
        for available in stride(from: full * 0.8, to: full, by: 7) {
            #expect(width(CodeFit.fontSize(full: 16, textWidth: full, available: available)) <= available)
        }
    }
}

@Suite struct TableCellTests {
    /// "RECOVER" in serif is wider than in monospaced, and it broke in the middle.
    @Test func theMinimumHoldsTheWordInTheFontOfTheCell() throws {
        for size in [14.96, 22.44] as [CGFloat] {
            let bold = NSFont.systemFont(ofSize: size, weight: .bold)
            let serif = try #require(bold.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) })
            for word in ["RECOVER", "ByteStream", "WWW"] {
                let width = (word as NSString).size(withAttributes: [.font: serif]).width
                #expect(MarkdownText.cellMinimum("o \(word)", size: size, design: .serif, header: false) >= width)
            }
        }
    }
}

@Suite @MainActor struct ReadingPlaceTests {
    @Test func theOtherLanguageOpensAtTheSameSection() {
        let place = ReadingPlace()
        let pt = ["A janela", "O RTO", "Sondagem"], en = ["The window", "The RTO", "Probing"]
        #expect(place.heading(of: pt, in: en) == nil)
        place.mark("A janela", passed: true)
        place.mark("O RTO", passed: true)
        #expect(place.heading(of: pt, in: en) == "The RTO")
        place.mark("O RTO", passed: false)
        #expect(place.heading(of: pt, in: en) == "The window")
        #expect(place.heading(of: pt, in: []) == nil)
    }
}

@Suite @MainActor struct CappedWidthTests {
    private func width(_ limit: CGFloat) -> CGFloat {
        NSHostingView(rootView: CappedWidth(limit: limit) { Text("Um título de leitura bem comprido").lineLimit(1) }).fittingSize.width
    }

    @Test func capsAtTheLimitAndNeverGrowsPastTheText() {
        #expect(width(80) == 80)
        #expect(width(2000) < 400)
    }
}
