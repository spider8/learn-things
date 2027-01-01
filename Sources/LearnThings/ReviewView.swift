import LearnCore
import LearnUI
import SwiftUI

/// The day's review: one item at a time, answered right here, without opening the course.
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
                // The title starts where the one on the other pages, which are wider, starts.
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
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
                "What you answer and solve in the courses comes back here the next day, then at growing intervals. The pieces of the TCP, Database, Editor, Browser, and 3D Projection courses do not come back in review.",
                "O que você responde e resolve nos cursos volta aqui no dia seguinte, e depois em intervalos cada vez maiores. As peças dos cursos de TCP, Banco de dados, Editor de texto, Navegador e Projeção 3D não voltam na revisão."))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var nextReviewText: String? {
        guard let next = library.nextReview else { return nil }
        return ReviewSummary.nextText(next, today: library.study.today, language: library.language)
    }
}

/// This window's 1 to 9 keys, ahead of whatever has focus: a `keyboardShortcut` without a modifier
/// only applies after it, and the sidebar spends the 3 looking for "3D" in the list. Whoever is
/// typing (search, a note) keeps the key.
private struct DigitKeys: NSViewRepresentable {
    /// Returns whether the key was used.
    let press: (Int) -> Bool

    func makeNSView(context: Context) -> KeyView { KeyView() }
    func updateNSView(_ view: KeyView, context: Context) { view.press = press }
    static func dismantleNSView(_ view: KeyView, coordinator: ()) { view.stop() }

    final class KeyView: NSView {
        var press: (Int) -> Bool = { _ in false }
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, event.window === window, !(window?.firstResponder is NSText),
                      event.modifierFlags.isDisjoint(with: [.command, .control, .option]),
                      let digit = event.characters.flatMap(Int.init), press(digit) else { return event }
                return nil
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}

/// The item on display: where it comes from, the course card and, after the answer, the verdict.
private struct ReviewItem: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let review: ReviewSession
    let ref: ReviewRef

    var body: some View {
        let lang = library.language
        let item = library.item(ref)
        let redo = item?.review == .redo
        let deck = redo ? nil : library.deck(ref.course)
        let options = deck?.options(item: ref.id) ?? []
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                CourseBadge(ref.course, size: 20)
                Text(origin)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                // In the course the item shows as answered, with the right answer: only after answering here.
                if !redo, review.choice != nil {
                    Button(lang.t("Open in Course", "Abrir no curso")) { library.reveal(ref.course, item: ref.id) }
                        .buttonStyle(.link)
                        .font(.subheadline)
                        .help(lang.t("Opens this item where it is in the course. The review keeps its place.",
                                     "Abre este item no lugar dele no curso. A revisão continua de onde parou."))
                }
            }
            Group {
                if redo, let item {
                    RedoCard(item: item, done: review.choice != nil, start: { library.redo(ref) }, skip: review.skip)
                } else if let card = deck?.card(item: ref.id, choice: review.choice, choose: library.answerReview) {
                    card
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.hairline))
            .id(ref)
            if redo, review.choice == nil {
                EmptyView()
            } else if review.choice == nil {
                Text(lang.t("Pick an answer, or press 1 to \(options.count).", "Escolha uma resposta, ou tecle de 1 a \(options.count)."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            } else {
                verdict.id("verdict")
            }
        }
        .announcesResult(review.choice == nil ? nil : review.outcomes.last.map { title($0.outcome) })
        .background {
            // After the answer the key does nothing, but doesn't reach the sidebar either.
            DigitKeys { digit in
                guard (1...max(options.count, 1)).contains(digit), !options.isEmpty else { return false }
                library.answerReview(options[digit - 1])
                return true
            }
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
        let outcome = review.outcomes.last?.outcome ?? .wrong
        let color = switch outcome {
        case .right: Theme.pass
        case .hard: Theme.warn
        case .wrong: Theme.fail
        }
        let last = review.index + 1 == review.items.count
        return HStack(spacing: 12) {
            Image(systemName: outcome == .wrong ? "xmark.circle.fill" : outcome == .hard ? "checkmark.circle" : "checkmark.seal.fill")
                .font(.system(size: max(20 * min(scale, 1.35), 18)))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title(outcome))
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(outcome == .wrong || days == 1 ? lang.t("It comes back tomorrow.", "Volta amanhã.")
                                                    : lang.t("It comes back in \(days) days.", "Volta daqui a \(days) dias."))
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
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func title(_ outcome: ReviewOutcome) -> String {
        let lang = library.language
        return switch outcome {
        case .right: lang.t("Right.", "Acertou.")
        case .hard: lang.t("Right, with hints.", "Acertou, com dicas.")
        case .wrong: lang.t("Not this time.", "Não foi dessa vez.")
        }
    }

    private var days: Int {
        let entry = library.study.entry(ref.course, ref.id)
        return entry?.due.map { review.day.days(until: $0) } ?? 1
    }
}

/// An exercise to redo: it is done in the course, in a separate draft.
private struct RedoCard: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let item: StudyItem
    let done: Bool
    let start: () -> Void
    let skip: () -> Void

    var body: some View {
        let lang = library.language
        VStack(alignment: .leading, spacing: 12) {
            LabelText(lang.t("Redo the exercise", "Refaça o exercício"))
            Text(item.title)
                .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(lang.t("It opens in the course with the starter code. Your saved code stays as it was. Solving it without hints moves it up; with hints it stays at the same interval; seeing the solution or giving up brings it back tomorrow.",
                        "Ele abre no curso com o código inicial. O código que você salvou continua como estava. Resolver sem dicas faz ele subir; com dicas, ele fica no mesmo intervalo; ver a solução ou desistir traz ele de volta amanhã."))
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !done {
                HStack(spacing: 10) {
                    Button(action: start) {
                        Label(lang.t("Redo in Course", "Refazer no curso"), systemImage: "arrow.up.forward.app")
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    Button(lang.t("Skip", "Pular"), action: skip)
                        .help(lang.t("Leaves it for later: it stays in today's review", "Deixa para depois: ele continua na revisão de hoje"))
                }
                .padding(.top, 4)
            }
        }
    }
}

/// The end of the review: how many were right, what was missed and when the next one is.
private struct ReviewSummary: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let review: ReviewSession

    var body: some View {
        let lang = library.language
        let missed = review.missed.compactMap { ref in library.item(ref).map { (ref, $0) } }
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(review.skipped > 0 ? lang.t("Some left for later", "Alguns ficaram para depois") : lang.t("Done for today", "Revisão de hoje feita"))
                    .font(Theme.pageTitle(scale))
                    .foregroundStyle(Theme.text)
                Text([review.outcomes.isEmpty ? nil : lang.t("\(review.rightCount) of \(review.outcomes.count) right.", "\(review.rightCount) de \(review.outcomes.count) certas."),
                      skippedText, review.skipped > 0 ? nil : nextText].compactMap { $0 }.joined(separator: " "))
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !missed.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    LabelText(lang.t("Come back tomorrow", "Voltam amanhã"))
                    StudyItemList(rows: missed.map { ref, item in
                        StudyItemRow(course: ref.course, item: item,
                                     note: item.review == .redo ? lang.t("not solved", "não resolveu") : lang.t("answered wrong", "respondeu errado"),
                                     warns: true, showsCourse: true)
                    })
                }
            }
            HStack(spacing: 10) {
                if review.skipped > 0 {
                    Button(lang.t("Review the Skipped Ones", "Revisar os pulados")) { library.restartReview() }
                        .buttonStyle(.borderedProminent)
                }
                Button(lang.t("Back to All Courses", "Voltar a Todos os cursos")) { library.show(.courses) }
            }
        }
    }

    private var skippedText: String? {
        guard review.skipped > 0 else { return nil }
        let lang = library.language
        return review.skipped == 1
            ? lang.t("1 skipped item is still waiting today.", "1 item pulado continua esperando hoje.")
            : lang.t("\(review.skipped) skipped items are still waiting today.", "\(review.skipped) itens pulados continuam esperando hoje.")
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

/// In All courses, when there is something to review today.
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
                Text(lang.t("Questions, predictions and exercises from the courses, back at growing intervals.",
                            "Perguntas, previsões e exercícios dos cursos, de volta em intervalos cada vez maiores."))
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
