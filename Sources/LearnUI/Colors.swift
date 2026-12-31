import AppKit
import SwiftUI

public extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    /// One color per appearance. Without the high contrast version, the regular one applies.
    static func adaptive(dark: NSColor, light: NSColor, darkHC: NSColor? = nil, lightHC: NSColor? = nil) -> NSColor {
        NSColor(name: nil) { appearance in
            switch appearance.bestMatch(from: [.darkAqua, .aqua, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua]) {
            case .accessibilityHighContrastDarkAqua: darkHC ?? dark
            case .accessibilityHighContrastAqua: lightHC ?? light
            case .darkAqua: dark
            default: light
            }
        }
    }

    static func adaptive(dark: UInt32, light: UInt32, darkHC: UInt32? = nil, lightHC: UInt32? = nil) -> NSColor {
        adaptive(dark: NSColor(hex: dark), light: NSColor(hex: light),
                 darkHC: darkHC.map { NSColor(hex: $0) }, lightHC: lightHC.map { NSColor(hex: $0) })
    }

    /// Veil over the background: white in dark, black in light, stronger with high contrast.
    static func veil(_ alpha: CGFloat, highContrast: CGFloat) -> NSColor {
        adaptive(dark: NSColor(white: 1, alpha: alpha), light: NSColor(white: 0, alpha: alpha * 0.9),
                 darkHC: NSColor(white: 1, alpha: highContrast), lightHC: NSColor(white: 0, alpha: highContrast))
    }

    /// The opposite of the veil: darkens in both appearances, for what sits sunken in a card.
    static func well(dark: CGFloat, light: CGFloat) -> NSColor {
        adaptive(dark: NSColor(white: 0, alpha: dark), light: NSColor(white: 0, alpha: light))
    }
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    static func adaptive(dark: UInt32, light: UInt32, darkHC: UInt32? = nil, lightHC: UInt32? = nil) -> Color {
        Color(nsColor: .adaptive(dark: dark, light: light, darkHC: darkHC, lightHC: lightHC))
    }
}
