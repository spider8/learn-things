@testable import LearnUI
import AppKit
import SwiftUI
import Testing

@MainActor @Suite struct ReadingOutlineTests {
    @Test func theOutlineFollowsTheOpenReading() {
        let headings = ["Um", "Dois", "Três"]
        let place = ReadingPlace()
        ReadingPlace.Open.shared.place = place
        defer { ReadingPlace.Open.shared.place = nil }
        #expect(ReadingPlace.current(of: headings) == nil)
        place.mark("Um", passed: true)
        place.mark("Dois", passed: true)
        #expect(ReadingPlace.current(of: headings) == "Dois")
        place.mark("Dois", passed: false)
        #expect(ReadingPlace.current(of: headings) == "Um")
        // Another open reading doesn't inherit this one's section.
        ReadingPlace.Open.shared.place = ReadingPlace()
        #expect(ReadingPlace.current(of: headings) == nil)
    }
}

@MainActor @Suite struct ContrastTests {
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func theQuietestTextReadsOnTheWindowAndOnCards(_ name: NSAppearance.Name) throws {
        try #require(NSAppearance(named: name)).performAsCurrentDrawingAppearance {
            func rgb(_ color: NSColor) -> NSColor { color.usingColorSpace(.sRGB)! }
            func luminance(_ color: NSColor) -> Double {
                func part(_ v: CGFloat) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
                return 0.2126 * part(color.redComponent) + 0.7152 * part(color.greenComponent) + 0.0722 * part(color.blueComponent)
            }
            let window = rgb(.windowBackgroundColor), veil = rgb(NSColor(Theme.fill))
            let card = window.blended(withFraction: veil.alphaComponent, of: veil.withAlphaComponent(1))!
            for back in [window, card] {
                let pair = [luminance(rgb(NSColor(Theme.tertiary))), luminance(rgb(back))].sorted()
                #expect((pair[1] + 0.05) / (pair[0] + 0.05) >= 4.5)
            }
        }
    }
}
