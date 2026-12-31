import AppKit
import SwiftUI

/// Colors and types common to the courses. Each color has light, dark and high-contrast versions;
/// text goes above 4.5:1 on the window and card backgrounds in both appearances. What a course has
/// of its own (the accent color, the rail, the screen title) lives in an extension in its
/// `Theme.swift`; a value only goes in here if it is the same in every course that uses it.
public enum Theme {
    public static let text = Color.adaptive(dark: 0xECECEE, light: 0x1D1D1F, darkHC: 0xFFFFFF, lightHC: 0x000000)
    public static let prose = Color.adaptive(dark: 0xE4E4E6, light: 0x2C2C2E, darkHC: 0xFFFFFF, lightHC: 0x000000)
    public static let secondary = Color.adaptive(dark: 0xB0B0B5, light: 0x636366, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
    /// For what accompanies a main text: units, separators, line numbers. Fainter than `secondary`:
    /// text that informs something goes in that one.
    public static let tertiary = Color.adaptive(dark: 0x98989D, light: 0x6B6B70, darkHC: 0xB0B0B5, lightHC: 0x545458)
    public static let link = Color.adaptive(dark: 0x7DB2FF, light: 0x0058C7, darkHC: 0xA8CBFF, lightHC: 0x003F99)
    /// Opaque background of the code editor and the line number margin.
    public static let panel = Color.adaptive(dark: 0x1A1A1C, light: 0xFFFFFF)
    /// Backgrounds that may land on the translucent panel: a veil, not an opaque color.
    public static let fill = Color(nsColor: .veil(0.05, highContrast: 0.1))
    /// The chosen row in a list inside the panel, in the sidebar's neutral gray.
    public static let selection = Color(nsColor: .veil(0.09, highContrast: 0.18))
    public static let hairline = Color(nsColor: .veil(0.08, highContrast: 0.35))
    /// Background of inline `código`.
    public static let inlineCode = Color(nsColor: .veil(0.09, highContrast: 0.16))
    public static let pass = Color.adaptive(dark: 0x5BC98A, light: 0x1A7A43, darkHC: 0x7DDCA4, lightHC: 0x0F5C30)
    public static let fail = Color.adaptive(dark: 0xFF847D, light: 0xC4302B, darkHC: 0xFFA19B, lightHC: 0x9E1F1A)
    public static let warn = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800, darkHC: 0xFFC97F, lightHC: 0x7A4500)
    /// Track of progress bars and pending dots with visible contrast in both themes.
    public static let progressTrack = Color.adaptive(dark: 0x3A3A3E, light: 0xC7C7CC, darkHC: 0x636366, lightHC: 0x8E8E93)
    /// Shared night-blue stage (pocket network, Parsers' Emitter and Bench).
    public static let stageBackground = Color(hex: 0x0F172A)
    public static let stageBorder = Color.white.opacity(0.14)
    public static let stageWire = Color.white.opacity(0.28)
    public static let stageMuted = Color(hex: 0xA8B5C8)

    /// Cards on the window background, at the macOS 26 radius. Boxes inside them use `innerRadius`,
    /// so the corners stay concentric with the padding.
    public static let cardRadius: CGFloat = 14
    public static let innerRadius: CGFloat = 10
    /// Selected rows, tags and bars: the app's smallest corner.
    public static let rowRadius: CGFloat = 6
    /// Small chips and compact badges.
    public static let chipRadius: CGFloat = 5

    /// Unified window column metrics (the same in the Library and every course).
    public static let sidebarMin: CGFloat = 230
    public static let sidebarIdeal: CGFloat = 270
    public static let sidebarMax: CGFloat = 340
    public static let inspectorMin: CGFloat = 280
    public static let inspectorIdeal: CGFloat = 330
    public static let inspectorMax: CGFloat = 440
    /// Unified horizontal cap for home screens and overviews.
    public static let overviewMaxWidth: CGFloat = 920
    /// Cap for home screens made of cards in a grid: in a wide window one more column fits.
    public static let overviewGridMaxWidth: CGFloat = 1320

    /// Standard tracking for all-caps labels.
    public static let sectionTracking: CGFloat = 1.2
    public static let columnTracking: CGFloat = 0.8

    /// A chapter's title and Welcome's, in the courses that scale it with the text. The cap is the
    /// largest size at which "communication" fits whole in the column of the smallest window.
    public static func display(_ scale: CGFloat = 1) -> Font { .system(size: max(32 * min(scale, 1.45), minimumSize), weight: .bold) }
    /// The title at the top of the right panel.
    public static let panelTitle = Font.system(size: 20, weight: .bold)
    public static func panelTitle(_ scale: CGFloat) -> Font { .system(size: max(20 * min(scale, 1.5), minimumSize), weight: .bold) }
    /// Page and section title in the system font, as in the reference app; the serif is left for
    /// running text.
    public static let pageTitle = Font.system(size: 32, weight: .bold)
    public static func pageTitle(_ scale: CGFloat) -> Font { .system(size: max(32 * min(scale, 1.5), minimumSize), weight: .bold) }
    public static let sectionTitle = Font.system(size: 21, weight: .bold)
    public static func sectionTitle(_ scale: CGFloat) -> Font { .system(size: max(21 * scale, minimumSize), weight: .bold) }
    /// A card's title.
    public static let cardTitle = Font.system(size: 13, weight: .semibold)
    public static func cardTitle(_ scale: CGFloat) -> Font { .system(size: max(13 * min(scale, 1.45), minimumSize), weight: .semibold) }
    /// Scalable interface font with a guaranteed floor of `minimumSize` (10 pt).
    public static func scaled(_ base: CGFloat, scale: CGFloat, maxFactor: CGFloat = 1.6, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        .system(size: max(base * min(scale, maxFactor), minimumSize), weight: weight, design: design)
    }
    /// Reading column: about 70 characters per line in the 17 pt serif.
    public static let measure: CGFloat = 600
    /// A chapter's wide block (code, table, figure) extends past the reading column up to here, and
    /// only goes beyond, up to `wideMaxWidth`, when its content doesn't fit.
    public static let wideWidth: CGFloat = 780
    public static let wideMaxWidth: CGFloat = 1240
    /// Cap for lab screens, which take up the window instead of staying in a column.
    public static let labMaxWidth: CGFloat = 1680
    /// The app's smallest text size: 10 pt is the macOS minimum.
    public static let minimumSize: CGFloat = 10

    /// All-caps monospace label ("CAMADAS", "RESULTADO", "TOKENS").
    public static func label(_ size: CGFloat = 10, scale: CGFloat = 1) -> Font {
        .system(size: max(size * min(scale, 1.4), minimumSize), weight: .semibold, design: .monospaced)
    }
}

/// Code colors calibrated for ≥ 5.2:1 in light (even on cards) and ≥ 7.6:1 in dark, with spread-out
/// luminances for colorblind reading and comments at full contrast.
public enum TokenPalette {
    public static let keyword = Color.adaptive(dark: 0xC7AEFF, light: 0x6B2FB8)
    public static let string = Color.adaptive(dark: 0x8ED99B, light: 0x1E7534)
    public static let number = Color.adaptive(dark: 0xF5B762, light: 0x945200)
    /// `|`, `>`, `&&`, `$(`, `+=`.
    public static let op = Color.adaptive(dark: 0xFF85BC, light: 0xB02767)
    /// Functions and programs: `grep`, `sed`, `awk` in the shell.
    public static let identifier = Color.adaptive(dark: 0x78B4FF, light: 0x0E60B5)
    public static let punctuation = Color.adaptive(dark: 0xAEB7C9, light: 0x555E70)
    /// Types, and the `-n`, `--count` options in the shell.
    public static let type = Color.adaptive(dark: 0x5CE0D0, light: 0x0A7065)
    /// Code comments with contrast >= 5.8:1 on light cards and >= 7.6:1 in dark.
    public static let comment = Color.adaptive(dark: 0xAEAAB5, light: 0x5E5E63, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
}
