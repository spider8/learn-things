import LearnCore
import LearnUI
import SwiftUI

/// Linhas de curso num cartão, uma por linha: os pontos fracos, o fim da revisão e o histórico.
struct StudyItemList: View {
    let rows: [StudyItemRow]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider().padding(.leading, row.showsCourse ? 46 : 16) }
                row
            }
        }
        .padding(.vertical, 4)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// Uma linha de curso: o título, onde fica e uma nota. Abre o item ou a tela no curso; o que o
/// curso não conhece mais aparece em cinza e não abre nada.
struct StudyItemRow: View, @MainActor Identifiable {
    enum Target {
        case item(String)
        case route(String)
        case none
    }

    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false
    let id: String
    let course: CourseID
    let title: String
    let place: String?
    let note: String
    /// A nota em laranja: errou ou viu a solução.
    let warns: Bool
    let showsCourse: Bool
    let target: Target

    init(course: CourseID, item: StudyItem, note: String, warns: Bool, showsCourse: Bool) {
        self.init(id: StudyLog.key(course, item.id), course: course, title: item.title, place: item.place,
                  note: note, warns: warns, showsCourse: showsCourse, target: .item(item.id))
    }

    init(id: String, course: CourseID, title: String, place: String?, note: String, warns: Bool, showsCourse: Bool, target: Target) {
        self.id = id
        self.course = course
        self.title = title
        self.place = place
        self.note = note
        self.warns = warns
        self.showsCourse = showsCourse
        self.target = target
    }

    var body: some View {
        let lang = library.language
        let opens = if case .none = target { false } else { true }
        Button(action: open) {
            HStack(spacing: 12) {
                if showsCourse { CourseBadge(course, size: 22) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .medium))
                        .foregroundStyle(opens ? Theme.text : Theme.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let place {
                        Text(place)
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 12)
                Text(note)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(warns ? Theme.warn : Theme.secondary)
                    .fixedSize()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
                    .opacity(opens ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(hovered && opens ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!opens)
        .onHover { hovered = $0 }
        .help(opens ? lang.t("Opens it in the \(course.title(lang)) course", "Abre no curso de \(course.title(lang))") : "")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(opens ? .isButton : [])
    }

    private func open() {
        switch target {
        case .item(let id): library.reveal(course, item: id)
        case .route(let route): library.open(course, route: route)
        case .none: break
        }
    }
}
