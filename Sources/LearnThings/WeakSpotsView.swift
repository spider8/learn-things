import LearnCore
import LearnUI
import SwiftUI

/// Os primeiros pontos fracos, em Todos os cursos, com o caminho para a lista inteira.
struct WeakSpotsSection: View {
    @Environment(Library.self) private var library
    let spots: [WeakSpot]

    private static let shown = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(library.t("Weak spots", "Pontos fracos"))
                Spacer(minLength: 8)
                if spots.count > Self.shown {
                    Button(library.t("See all \(spots.count)", "Ver os \(spots.count)")) { library.show(.weakSpots) }
                        .buttonStyle(.link)
                        .font(.subheadline)
                }
            }
            WeakSpotList(spots: Array(spots.prefix(Self.shown)), showsCourse: true)
        }
    }
}

/// Todos os pontos fracos, agrupados por curso.
struct WeakSpotsPage: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale

    var body: some View {
        let spots = library.weakSpots
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(library.t("Weak spots", "Pontos fracos"))
                        .font(Theme.pageTitle(scale))
                        .foregroundStyle(Theme.text)
                    Text(library.t(
                        "What you solved after opening the solution or hints, and the answers you got wrong. An item leaves the list once you get it right twice in a row in review.",
                        "O que você resolveu depois de abrir a solução ou as dicas, e as respostas que errou. Um item sai da lista quando você acerta duas vezes seguidas na revisão."))
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if spots.isEmpty {
                    ContentUnavailableView(
                        library.t("No weak spots", "Nenhum ponto fraco"),
                        systemImage: "checkmark.seal",
                        description: Text(library.t(
                            "Everything you solved so far, you solved on your own.",
                            "Tudo o que você resolveu até agora, resolveu sozinho."))
                    )
                    .padding(.top, 40)
                } else {
                    ForEach(Courses.ids) { course in
                        let mine = spots.filter { $0.course == course }
                        if !mine.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    CourseBadge(course, size: 20)
                                    Text(course.title(library.language))
                                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold))
                                    Text("\(mine.count)")
                                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                                        .monospacedDigit()
                                        .foregroundStyle(Theme.secondary)
                                }
                                WeakSpotList(spots: mine, showsCourse: false)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: Theme.overviewMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

/// Pontos fracos num cartão, um por linha. Cada linha abre o item no curso.
private struct WeakSpotList: View {
    @Environment(Library.self) private var library
    let spots: [WeakSpot]
    let showsCourse: Bool

    var body: some View {
        StudyItemList(rows: spots.map { spot in
            StudyItemRow(course: spot.course, item: spot.item, note: spot.reason(library.language),
                         warns: spot.entry.missed > 0 || spot.entry.help == .solution, showsCourse: showsCourse)
        })
    }
}
