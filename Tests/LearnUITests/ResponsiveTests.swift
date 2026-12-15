import CoreGraphics
import LearnUI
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
        // A primeira caberia inteira na metade dela, mas a segunda precisa de 350 para a maior palavra.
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
