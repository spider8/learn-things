import AppKit
import LearnCore
import SwiftUI

/// A cor de cada curso, nos selos e nas barras de progresso.
public extension CourseID {
    var color: Color {
        switch self {
        case .tcp: Color(hex: 0x17907E)
        case .sql: Color(hex: 0x3567E0)
        case .parsers: Color(hex: 0x4A8CF7)
        case .rust: Color(hex: 0xC4522A)
        case .go: Color(hex: 0x007D9C)
        case .shell: Color(hex: 0x237A4B)
        case .database: Color(hex: 0x8A4FD1)
        case .editor: Color(hex: 0xB8336A)
        case .browser: Color(hex: 0xB7791F)
        case .projection: Color(hex: 0x5854C7)
        }
    }

    /// Versão adaptável com contraste >= 5,1:1 para rótulos sobre cartões claros e escuros.
    var accessibleColor: Color {
        switch self {
        case .tcp: .adaptive(dark: 0x45D0BB, light: 0x0E7364)
        case .sql: .adaptive(dark: 0x7DA8FF, light: 0x2252C8)
        case .parsers: .adaptive(dark: 0x7AB2FF, light: 0x1D5ED6)
        case .rust: .adaptive(dark: 0xFF8F66, light: 0xB3401B)
        case .go: .adaptive(dark: 0x5CC8E6, light: 0x006A85)
        case .shell: .adaptive(dark: 0x5CD08C, light: 0x1B6D41)
        case .database: .adaptive(dark: 0xC2A0FF, light: 0x6E35B8)
        case .editor: .adaptive(dark: 0xFF8FB8, light: 0x9E2459)
        case .browser: .adaptive(dark: 0xF2BD5E, light: 0x8A5508)
        case .projection: .adaptive(dark: 0xAAA9FF, light: 0x4945AF)
        }
    }

    /// Selo colorido de 16×16 pt para itens de menu nativos (seletor de curso).
    @MainActor var menuBadgeImage: NSImage {
        let size: CGFloat = 16
        let bgHex: UInt32 = switch self {
        case .tcp: 0x17907E
        case .sql: 0x3567E0
        case .parsers: 0x4A8CF7
        case .rust: 0xC4522A
        case .go: 0x007D9C
        case .shell: 0x237A4B
        case .database: 0x8A4FD1
        case .editor: 0xB8336A
        case .browser: 0xB7791F
        case .projection: 0x5854C7
        }
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
            NSColor(hex: bgHex).setFill()
            path.fill()
            let text = self.monogram as NSString
            let isThree = self.monogram.count > 2
            let font = NSFont.monospacedSystemFont(ofSize: isThree ? 5.8 : 8.2, weight: .bold)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
            let s = text.size(withAttributes: attrs)
            text.draw(at: NSPoint(x: (rect.width - s.width) / 2, y: (rect.height - s.height) / 2), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }
}

/// O selo do curso: o monograma em branco sobre a cor dele.
public struct CourseBadge: View {
    let course: CourseID
    var size: CGFloat = 28

    public init(_ course: CourseID, size: CGFloat = 28) {
        self.course = course
        self.size = size
    }

    public var body: some View {
        let isThree = course.monogram.count > 2
        let fontSize: CGFloat = size <= 20
            ? (isThree ? 7.5 : 10.5)
            : size * (isThree ? 0.36 : 0.5)
        Text(course.monogram)
            .font(.system(size: fontSize, weight: size <= 20 ? .bold : .heavy, design: isThree ? .rounded : .monospaced))
            .tracking(isThree && size <= 20 ? -0.4 : 0)
            .foregroundStyle(.white)
            .minimumScaleFactor(0.8)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(course.color.gradient, in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// O topo da barra lateral de cada curso: o selo e o nome do curso, num menu que troca de curso
/// ou volta às Boas-vindas. Embaixo do nome, o que o curso quiser dizer (o compilador achado, o
/// servidor ligado).
public struct CourseSwitcher: View {
    @Environment(\.library) private var library
    @Environment(\.appLanguage) private var lang
    let course: CourseID
    let subtitle: String?
    let subtitleWarns: Bool

    public init(_ course: CourseID, subtitle: String? = nil, warns: Bool = false) {
        self.course = course
        self.subtitle = subtitle
        subtitleWarns = warns
    }

    public var body: some View {
        Menu {
            Button {
                library.open(nil)
            } label: {
                Label(lang.t("All Courses", "Todos os cursos"), systemImage: "square.grid.2x2")
            }
            Divider()
            Picker(lang.t("Course", "Curso"), selection: Binding(
                get: { course },
                set: { if $0 != course { library.open($0) } }
            )) {
                ForEach(CourseID.allCases) { other in
                    Label {
                        Text(other.title(lang))
                    } icon: {
                        Image(nsImage: other.menuBadgeImage)
                    }
                    .tag(other)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 10) {
                CourseBadge(course)
                VStack(alignment: .leading, spacing: 1) {
                    Text(course.title(lang)).font(.body.weight(.semibold))
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(subtitleWarns ? AnyShapeStyle(Theme.warn) : AnyShapeStyle(Theme.secondary))
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .help(lang.t("Switch course", "Trocar de curso"))
        .accessibilityLabel(lang.t("Course: ", "Curso: ") + course.title(lang))
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
    }
}
