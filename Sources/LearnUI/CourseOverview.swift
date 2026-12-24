import LearnCore
import SwiftUI

/// A abertura da Visão geral: o nome e o tema do curso sobre a cor dele, e quanto já foi lido.
public struct CourseHero: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme
    let course: CourseID
    let read: Int
    let chapters: Int

    public init(_ course: CourseID, read: Int, of chapters: Int) {
        self.course = course
        self.read = read
        self.chapters = chapters
    }

    public var body: some View {
        let wash = scheme == .dark ? 0.22 : 0.14
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: course.color.opacity(wash), location: 0),
                    .init(color: course.color.opacity(wash * 0.45), location: 0.55),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()
            VStack(alignment: .leading, spacing: 10) {
                Text(course.title(lang))
                    .font(Theme.display(min(scale, 1.45)))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text(course.tagline(lang))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(value: Double(read), total: Double(max(chapters, 1)), tint: course.color, height: 6)
                        .frame(maxWidth: 220)
                        .accessibilityHidden(true)
                    Text(lang.t("\(read) of \(chapters) chapters read", "\(read) de \(chapters) capítulos lidos"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 28)
            .padding(.top, 74)
            .padding(.bottom, 22)
            .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

/// O mapa do curso na Visão geral, para os cursos com capítulos demais para um cartão cada: um
/// cartão por parte, que abre o primeiro capítulo não lido dela.
public struct PartMap: View {
    public struct Part: Identifiable {
        let title: String
        let color: Color
        let read: Int
        let chapters: Int
        let open: () -> Void
        public var id: String { title }

        public init(title: String, color: Color, read: Int, chapters: Int, open: @escaping () -> Void) {
            self.title = title
            self.color = color
            self.read = read
            self.chapters = chapters
            self.open = open
        }
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let parts: [Part]

    public init(_ parts: [Part]) {
        self.parts = parts
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(lang.t("The course", "O curso"))
                .font(Theme.sectionTitle(min(scale, 1.45)))
                .foregroundStyle(Theme.text)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230 * min(scale, 1.4)), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(parts) { PartCard(part: $0) }
            }
        }
    }
}

private struct PartCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let part: PartMap.Part

    var body: some View {
        Button(action: part.open) {
            VStack(alignment: .leading, spacing: 8) {
                Text(part.title)
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                ZeroSafeProgressBar(value: Double(part.read), total: Double(max(part.chapters, 1)), tint: part.color, height: 4)
                    .accessibilityHidden(true)
                Text(part.chapters == 1
                    ? lang.t("\(part.read) of 1 chapter read", "\(part.read) de 1 capítulo lido")
                    : lang.t("\(part.read) of \(part.chapters) chapters read", "\(part.read) de \(part.chapters) capítulos lidos"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(part.title)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
