import LearnCore
import LearnUI
import SwiftUI

/// A revisão do dia: um item por vez, respondido aqui mesmo, sem abrir o curso.
struct ReviewPage: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let review = library.review, let ref = review.current {
                        header(review)
                        ReviewItem(review: review, ref: ref)
                    } else if let review = library.review, !review.items.isEmpty {
                        ReviewSummary(review: review)
                    } else {
                        title
                        empty
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .id("top")
            }
            .onChange(of: library.review?.index) { proxy.scrollTo("top", anchor: .top) }
            .onChange(of: library.review?.choice) { _, choice in
                guard choice != nil else { return }
                withAnimation(.smooth) { proxy.scrollTo("verdict", anchor: .bottom) }
            }
        }
    }

    private var title: some View {
        Text(library.t("Review", "Revisão"))
            .font(Theme.pageTitle(scale))
            .foregroundStyle(Theme.text)
    }

    private func header(_ review: ReviewSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                title
                Spacer(minLength: 12)
                Text(library.t("\(review.index + 1) of \(review.items.count)", "\(review.index + 1) de \(review.items.count)"))
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
            ZeroSafeProgressBar(value: Double(review.index), total: Double(review.items.count), tint: .accentColor)
                .accessibilityLabel(library.t("Review progress", "Progresso da revisão"))
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label(library.t("Nothing to review today", "Nada para revisar hoje"), systemImage: "checkmark.circle")
        } description: {
            Text(nextReviewText ?? library.t(
                "Questions and predictions you answer in the courses come back here the next day, then at growing intervals.",
                "As perguntas e as previsões que você responde nos cursos voltam aqui no dia seguinte, e depois em intervalos cada vez maiores."))
        }
        .padding(.top, 40)
    }

    private var nextReviewText: String? {
        guard let next = library.nextReview else { return nil }
        return ReviewSummary.nextText(next, today: library.study.today, language: library.language)
    }
}

/// O item à mostra: de onde ele vem, o cartão do curso e, depois da resposta, o veredito.
private struct ReviewItem: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let review: ReviewSession
    let ref: ReviewRef

    var body: some View {
        let lang = library.language
        let deck = library.deck(ref.course)
        let options = deck?.options(item: ref.id) ?? []
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                CourseBadge(ref.course, size: 20)
                Text(origin)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button(lang.t("Open in Course", "Abrir no curso")) { library.reveal(ref.course, item: ref.id) }
                    .buttonStyle(.link)
                    .font(.subheadline)
                    .help(lang.t("Opens this item where it is in the course. The review keeps its place.",
                                 "Abre este item no lugar dele no curso. A revisão continua de onde parou."))
            }
            if let card = deck?.card(item: ref.id, choice: review.choice, choose: library.answerReview) {
                card
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.hairline))
                    .id(ref)
            }
            if review.choice == nil {
                Text(lang.t("Pick an answer, or press 1 to \(options.count).", "Escolha uma resposta, ou tecle de 1 a \(options.count)."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            } else {
                verdict.id("verdict")
            }
        }
        .background {
            // As teclas 1 a 4 escolhem a alternativa, como no cartão.
            ForEach(Array(options.prefix(9).enumerated()), id: \.offset) { index, option in
                Button("") { library.answerReview(option) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [])
                    .disabled(review.choice != nil)
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    private var origin: String {
        let course = ref.course.title(library.language)
        guard let place = library.item(ref)?.place else { return course }
        return "\(course) · \(place)"
    }

    private var verdict: some View {
        let lang = library.language
        let right = review.outcomes.last?.outcome == .right
        let last = review.index + 1 == review.items.count
        return HStack(spacing: 12) {
            Image(systemName: right ? "checkmark.seal.fill" : "xmark.circle.fill")
                .font(.system(size: max(20 * min(scale, 1.35), 18)))
                .foregroundStyle(right ? Theme.pass : Theme.fail)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(right ? lang.t("Right.", "Acertou.") : lang.t("Not this time.", "Não foi dessa vez."))
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(right ? lang.t("It comes back in \(days) days.", "Volta daqui a \(days) dias.")
                           : lang.t("It comes back tomorrow.", "Volta amanhã."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 8)
            Button { review.advance() } label: {
                Text(last ? lang.t("Finish", "Concluir") : lang.t("Next", "Próximo"))
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        .padding(12)
        .background((right ? Theme.pass : Theme.fail).opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var days: Int {
        let entry = library.study.entry(ref.course, ref.id)
        return entry?.due.map { review.day.days(until: $0) } ?? 1
    }
}

/// O fim da revisão: quanto acertou, o que errou e quando é a próxima.
private struct ReviewSummary: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let review: ReviewSession

    var body: some View {
        let lang = library.language
        let missed = review.missed.compactMap { ref in library.item(ref).map { (ref, $0) } }
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(lang.t("Done for today", "Revisão de hoje feita"))
                    .font(Theme.pageTitle(scale))
                    .foregroundStyle(Theme.text)
                Text(lang.t("\(review.rightCount) of \(review.outcomes.count) right.", "\(review.rightCount) de \(review.outcomes.count) certas.")
                     + " " + (nextText ?? ""))
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !missed.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    LabelText(lang.t("Come back tomorrow", "Voltam amanhã"))
                    StudyItemList(rows: missed.map { ref, item in
                        StudyItemRow(course: ref.course, item: item, note: lang.t("answered wrong", "respondeu errado"), warns: true, showsCourse: true)
                    })
                }
            }
            Button(lang.t("Back to All Courses", "Voltar a Todos os cursos")) { library.show(.courses) }
        }
    }

    private var nextText: String? {
        library.nextReview.map { Self.nextText($0, today: library.study.today, language: library.language) }
    }

    static func nextText(_ next: (day: StudyDay, count: Int), today: StudyDay, language: AppLanguage) -> String {
        let days = today.days(until: next.day)
        let items = language.t(next.count == 1 ? "1 item" : "\(next.count) items", next.count == 1 ? "1 item" : "\(next.count) itens")
        if days == 1 { return language.t("Next review tomorrow, with \(items).", "Próxima revisão amanhã, com \(items).") }
        return language.t("Next review in \(days) days, with \(items).", "Próxima revisão daqui a \(days) dias, com \(items).")
    }
}

/// Em Todos os cursos, quando há o que revisar hoje.
struct ReviewTodaySection: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let count: Int

    var body: some View {
        let lang = library.language
        let started = library.review.map { !$0.finished && $0.index > 0 && $0.day == library.study.today } ?? false
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        HStack(spacing: 14) {
            Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                .font(.system(size: 20 * min(scale, 1.4), weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(lang.t(count == 1 ? "1 item to review today" : "\(count) items to review today",
                            count == 1 ? "1 item para revisar hoje" : "\(count) itens para revisar hoje"))
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(lang.t("Questions and predictions from the courses, answered right here.",
                            "Perguntas e previsões dos cursos, respondidas aqui mesmo."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button(started ? lang.t("Continue Review", "Continuar revisão") : lang.t("Start Review", "Começar revisão")) {
                library.show(.review)
            }
            .buttonStyle(.borderedProminent)
            .help(lang.t("Review (⌃⌘R)", "Revisão (⌃⌘R)"))
        }
        .padding(16)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}
