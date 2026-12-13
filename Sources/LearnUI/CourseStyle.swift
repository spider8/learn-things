import AppKit
import LearnCore
import SwiftUI

/// A cor de cada curso, a mesma do ícone do app avulso, nos selos e nas barras de progresso.
public extension CourseID {
    var color: Color {
        switch self {
        case .tcp: Color(hex: 0x17907E)
        case .sql: Color(hex: 0x3567E0)
        case .parsers: Color(hex: 0x4A8CF7)
        case .rust: Color(hex: 0xC4522A)
        case .go: Color(hex: 0x007D9C)
        case .shell: Color(hex: 0x237A4B)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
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
        Text(course.monogram)
            .font(.system(size: size * (course.monogram.count > 2 ? 0.36 : 0.5), weight: .heavy, design: .monospaced))
            .foregroundStyle(.white)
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
    let course: CourseID
    let subtitle: String?
    let subtitleWarns: Bool

    public init(_ course: CourseID, subtitle: String? = nil, warns: Bool = false) {
        self.course = course
        self.subtitle = subtitle
        subtitleWarns = warns
    }

    public var body: some View {
        let lang = library.language
        Menu {
            Button {
                library.open(nil)
            } label: {
                Label(lang.t("All Courses", "Todos os cursos"), systemImage: "square.grid.2x2")
            }
            Divider()
            ForEach(CourseID.allCases) { other in
                Button {
                    library.open(other)
                } label: {
                    if other == course {
                        Label(other.title(lang), systemImage: "checkmark")
                    } else {
                        Text(other.title(lang))
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                CourseBadge(course)
                VStack(alignment: .leading, spacing: 1) {
                    Text(course.title(lang)).font(.body.weight(.semibold))
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(subtitleWarns ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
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
