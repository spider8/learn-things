import AppKit
import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// What is specific to the TCP theme; the shared part is in LearnUI's `Theme`.
extension Theme {
    /// The pocket network's brand at the top of the sidebar.
    static let brand = CourseID.tcp.color
    static let panelRaised = Color.adaptive(dark: 0x2A2A2D, light: 0xF2F2F7)
    /// Opaque track of bars and meters, under the filled part.
    static let track = Theme.progressTrack
}

/// The network's stage: shared night blue with a grid.
enum Stage {
    static let background = Theme.stageBackground
    static let border = Theme.stageBorder
    static let grid = Color.white.opacity(0.04)
    static let node = Color(hex: 0x18233E)
    static let nodeBorder = Color(hex: 0x5D74B8)
    static let wire = Theme.stageWire
    static let text = Color(hex: 0xEEF1FB)
    static let muted = Theme.stageMuted
    static let address = Color(hex: 0xC3CBE6)
}

/// One color per frame family, the same in the network, the list and the inspector.
enum SegmentPalette {
    static func color(_ tag: FrameTag) -> Color {
        switch tag {
        case .arp: TokenPalette.keyword
        case .syn: TokenPalette.number
        case .ack: TokenPalette.type
        case .data: TokenPalette.identifier
        case .fin: TokenPalette.op
        case .rst: Theme.fail
        }
    }

    static let lost = Theme.fail
    static let retransmit = Color.adaptive(dark: 0xF5B964, light: 0x9A5800)
}

extension View {
    /// The network's night-blue stage. It stays dark in both appearances, and what is inside it
    /// resolves theme colors as in dark mode.
    func stage(radius: CGFloat = Theme.cardRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return environment(\.colorScheme, .dark)
            .background { StageBackground() }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Stage.border))
    }
}

struct StageBackground: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Stage.background))
            var grid = Path()
            for x in stride(from: 0, through: size.width, by: 24) {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: 0, through: size.height, by: 24) {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.stroke(grid, with: .color(Stage.grid), lineWidth: 1)
        }
    }
}

/// Localized number and duration formatting.
enum Numbers {
    static func integer(_ n: Int, language: AppLanguage = .en) -> String {
        language.number(n)
    }

    static func ms(_ n: Int, language: AppLanguage = .en) -> String {
        integer(n, language: language) + " ms"
    }

    /// Seconds for long durations, milliseconds for short ones.
    static func duration(_ ms: Int, language: AppLanguage = .en) -> String {
        ms >= 1000 ? Challenge.seconds(ms, language: language) : self.ms(ms, language: language)
    }

    /// Retransmission timer: "—" without a timer, "stopped"/"parado", or time remaining.
    static func timer(_ timer: RetransmissionTimer?, at clock: Int, language: AppLanguage = .en) -> String {
        guard let timer else { return "—" }
        return timer.remaining(at: clock).map { ms($0, language: language) } ?? language.t("stopped", "parado")
    }
}
