import LearnCore
import LearnUI
import SwiftUI

extension Pane {
    /// A largura do conteúdo das páginas do app, entre as margens.
    var pageWidth: CGFloat { width(upTo: Theme.overviewGridMaxWidth - 56, margins: 56) }

    /// Numa janela larga as listas ficam em duas colunas: numa só, a nota da linha iria parar longe
    /// do título.
    func listColumns(_ scale: CGFloat) -> Int { pageWidth >= 1000 * min(scale, 1.4) ? 2 : 1 }
}

/// Linhas num cartão, com um fio entre elas, em uma ou mais colunas.
struct CardRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    var columns = 1
    /// Onde o fio entre as linhas começa.
    let inset: CGFloat
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        let columns = max(1, min(columns, items.count))
        let starts = Array(stride(from: 0, to: items.count, by: columns))
        VStack(spacing: 0) {
            ForEach(starts, id: \.self) { start in
                if start > 0 { Divider().padding(.leading, inset) }
                HStack(spacing: 0) {
                    ForEach(0..<columns, id: \.self) { column in
                        if column > 0 { Theme.hairline.frame(width: 1) }
                        Group {
                            if items.indices.contains(start + column) {
                                row(items[start + column])
                            } else {
                                Color.clear.frame(height: 0)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// Uma lista por curso, com o nome dele em cima; numa janela larga, em duas pilhas de altura
/// parecida.
struct CourseSections<Content: View>: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let counts: [(course: CourseID, count: Int)]
    @ViewBuilder let content: (CourseID) -> Content

    var body: some View {
        let stacks = Self.balanced(counts, into: min(pane.listColumns(scale), counts.count))
        HStack(alignment: .top, spacing: 24) {
            ForEach(Array(stacks.enumerated()), id: \.offset) { _, stack in
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(stack, id: \.course) { section($0.course, count: $0.count) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func section(_ course: CourseID, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CourseBadge(course, size: 20)
                Text(course.title(library.language))
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold))
                Text("\(count)")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
            content(course)
        }
    }

    /// Na ordem dos cursos, cada um vai para a pilha mais curta. O nome do curso vale por uma linha.
    private static func balanced(_ counts: [(course: CourseID, count: Int)], into columns: Int) -> [[(course: CourseID, count: Int)]] {
        var stacks = Array(repeating: [(course: CourseID, count: Int)](), count: max(columns, 1))
        for entry in counts {
            let heights = stacks.map { $0.reduce(0) { $0 + $1.count + 1 } }
            stacks[heights.firstIndex(of: heights.min()!)!].append(entry)
        }
        return stacks
    }
}

/// Linhas de curso num cartão: os pontos fracos, o fim da revisão e o histórico.
struct StudyItemList: View {
    let rows: [StudyItemRow]
    var columns = 1

    var body: some View {
        CardRows(items: rows, columns: columns, inset: rows.first?.showsCourse == true ? 46 : 16) { $0 }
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
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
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
        .help(opens ? title + "\n" + lang.t("Opens it in the \(course.title(lang)) course", "Abre no curso de \(course.title(lang))") : title)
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
