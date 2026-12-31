import Observation
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Um capítulo do guia: texto em serifa numa coluna de leitura, com exemplos executáveis,
/// exercícios, perguntas e laboratórios no meio. Cada seção e cada bloco é uma linha de uma
/// pilha preguiçosa: capítulos têm centenas de blocos e dezenas de editores.
struct ChapterView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A linha em que o aluno parou, até a tela rolar até ela.
    @State private var resume: String?
    @State private var position: ScrollPosition
    @State private var cards = ChapterCards()
    @State private var jump = SectionJump()
    @State private var place = PagePlace()
    /// A linha do meio do capítulo em que a página abre, até ela chegar ao alto.
    @State private var opening: String?
    let chapter: Chapter

    init(chapter: Chapter, places: ReadingPlaces, anchor: String?) {
        self.chapter = chapter
        let row = places[chapter.id].row
        _resume = State(initialValue: row)
        // Já abre no alvo: num capítulo longo o topo aparecia primeiro, e a página saltava depois.
        _position = State(initialValue: (anchor ?? row).map { ScrollPosition(id: $0, anchor: .top) } ?? ScrollPosition(idType: String.self))
        _opening = State(initialValue: anchor ?? row)
    }

    var body: some View {
        let rows = ReaderRow.rows(of: chapter)
        let color = app.catalog.color(for: .chapter(chapter.id))
        ScrollViewReader { proxy in
            ScrollView {
                // Coluna de leitura centrada; cartões, figuras, tabelas e código saem dela para os
                // dois lados, como no app de referência.
                LazyVStack(spacing: 20) {
                    ChapterHeader(chapter: chapter, color: color, isRead: app.isRead(chapter.id))
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                        .background { RowMarker(row: ReaderRow.top, place: place) }
                        .id(ReaderRow.top)
                    ForEach(rows) { row in
                        Group {
                            switch row.content {
                            case .section(let section, let number):
                                SectionTitle(number: number, title: section.title, anchor: section.id, color: color)
                                    .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                            case .block(let block, let figure):
                                BlockView(block: block, chapter: chapter, figureNumber: figure)
                                    .modifier(BlockWidth(wide: block.isWide))
                            }
                        }
                        .background { RowMarker(row: row.id, place: place) }
                        .modifier(LandingProbe(id: row.id, jump: jump))
                    }
                    ChapterFooter(chapter: chapter)
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                        .padding(.top, 32)
                        .background { RowMarker(row: ReaderRow.footer, place: place) }
                        .id(ReaderRow.footer)
                }
                .scrollTargetLayout()
                .frame(maxWidth: Theme.wideMaxWidth * scale)
                .padding(.horizontal, scale >= 1.5 ? 24 : 40)
                .padding(.top, 28)
                .padding(.bottom, 64)
                .frame(maxWidth: .infinity)
            }
            .scrollPosition($position)
            // A pilha abre pela altura estimada, e a linha só vai ao lugar uma ou duas passadas depois: nesse meio tempo
            // aparecia outro trecho do capítulo, e a página saltava.
            .opacity(opening == nil ? 1 : 0)
            .task {
                for _ in 0..<50 {
                    try? await Task.sleep(for: .milliseconds(16))
                    guard let opening, jump.target == opening, !jump.hasSettled, !place.isAtTop(opening) else { break }
                }
                opening = nil
            }
            .onAppear {
                place.changed = { see($0, in: rows) }
                place.bring = { proxy.scrollTo($0, anchor: .top) }
                place.isJumping = { jump.target != nil }
                place.refresh()
            }
            .onChange(of: scale) { place.resized() }
            .onChange(of: app.language) { place.resized() }
            // A coluna, sem a barra lateral e o painel: a rolagem tem sempre a largura da janela.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in place.resized() }
            .toolbar {
                ToolbarSpacer(.flexible, placement: .primaryAction)
                ToolbarItem(placement: .primaryAction) {
                    ReadToggle(isRead: app.isRead(chapter.id), language: app.language) { app.setChapterRead(chapter.id, $0) }
                }
            }
            .environment(cards)
            .environment(jump)
            .onChange(of: jump.target) { _, target in ReadingPosition.shared.heading = target }
            .onChange(of: app.db.generation) { cards.forgetExamples() }
            .onChange(of: app.guideReview?.run.item) { old, new in
                for id in [old, new].compactMap({ $0 }) { cards.restart(id) }
            }
            .environment(\.pageScroll, PageScroll(proxy: proxy, animation: reduceMotion ? nil : .smooth))
            .onChange(of: nav.anchor, initial: true) { _, anchor in
                guard nav.route == .chapter(chapter.id), let anchor = anchor ?? resume else { return }
                nav.anchor = nil
                resume = nil
                place.release()
                jump.start(anchor) {
                    if !place.isPinned { proxy.scrollTo(anchor, anchor: .top) }
                } settled: {
                    // Enquanto a posição guarda o alvo com que a tela abriu, qualquer relayout volta a ele se a
                    // rolagem não veio do trackpad: o cursor do editor rolava, e a página voltava ao título. E o que
                    // crescia acima do alvo era descontado duas vezes, por ela e pela pilha.
                    position = ScrollPosition(idType: String.self)
                    place.pin(anchor)
                } done: {
                    place.refresh()
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.top } action: { _, top in jump.inset = top }
            .onScrollPhaseChange { _, phase in
                guard phase == .tracking || phase == .interacting else { return }
                place.release()
                jump.stop()
            }
        }
        .environment(\.openURL, OpenURLAction { url in follow(url) })
        .onDisappear { place.stopWatching() }
    }

    private func see(_ visible: [String], in rows: [ReaderRow]) {
        let section = ReaderRow.topSection(of: visible, in: rows)
        ReadingPosition.shared.update(chapter: chapter.id, section: section)
        track(visible, in: rows)
    }

    /// Guarda onde a leitura está e marca o capítulo como lido no fim (`ReadingSpot`). As linhas têm
    /// o mesmo id nos dois idiomas.
    private func track(_ visible: [String], in rows: [ReaderRow]) {
        let ids = Set(visible)
        guard !ids.isEmpty else { return }
        let atEnd = ids.contains(ReaderRow.footer)
        let first = ids.contains(ReaderRow.top) ? 0 : rows.firstIndex { ids.contains($0.id) }
        let last = atEnd ? rows.count - 1 : rows.lastIndex { ids.contains($0.id) }
        let count = Double(max(rows.count, 1))
        var spot = app.study.readingPlaces[chapter.id]
        spot.row = ids.contains(ReaderRow.top) ? nil : first.map { rows[$0].id } ?? spot.row
        let seen = Double(first ?? last ?? 0) / count...Double(max(first ?? 0, last ?? 0) + 1) / count
        let isRead = spot.see(seen, atEnd: atEnd)
        app.study.readingPlaces[chapter.id] = spot
        if isRead { app.setChapterRead(chapter.id, true) }
    }

    /// Links internos do guia: "#c03" abre um capítulo, "#c04-5" uma seção.
    private func follow(_ url: URL) -> OpenURLAction.Result {
        let link = url.absoluteString
        guard link.hasPrefix("#") else { return .systemAction }
        let target = String(link.dropFirst())
        let chapterID = String(target.prefix { $0 != "-" })
        guard app.guide.chapter(id: chapterID) != nil else { return .discarded }
        if target != chapterID {
            nav.go(.chapter(chapterID), anchor: target)
        } else {
            nav.go(.chapter(chapterID), anchor: chapterID == chapter.id ? ReaderRow.top : nil)
        }
        return .handled
    }
}

/// O salto a uma seção ou exercício. A pilha preguiçosa estima a altura do que nunca foi desenhado, e a
/// primeira rolagem para perto; num Mac ocupado, a segunda, com hora marcada, chegava antes de as linhas
/// terem altura, e a página parava no exercício anterior. Aqui quem decide é a medida: rola de novo até o
/// alvo estar no topo, e ainda corrige o que crescer acima dele logo depois.
@MainActor
@Observable
final class SectionJump {
    /// O alvo, enquanto o salto não termina.
    fileprivate(set) var target: String?
    /// A página já parou uma vez onde o alvo pediu. O salto ainda a segura: o que crescer acima dele é corrigido.
    private(set) var hasSettled = true
    /// A distância do alvo ao topo da vista, ou `nil` se ele ainda não foi desenhado.
    @ObservationIgnored var y: CGFloat?
    /// O que a barra da janela cobre.
    @ObservationIgnored fileprivate var inset: CGFloat = 0
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var settled: (() -> Void)?
    @ObservationIgnored private var done: (() -> Void)?

    /// A linha do alvo anterior ainda pode medir depois de o alvo mudar. Ela costuma estar no topo, e o salto novo,
    /// achando que já tinha chegado, terminava sem rolar.
    func measure(_ row: String, _ y: CGFloat) {
        if row == target { self.y = y }
    }

    private var landed: Bool { y.map { $0 > -2 && $0 < inset + 2 } ?? false }

    /// `settled`, na primeira vez que a página para no alvo, ou no fim do salto se ela não parou; `done`, no fim.
    func start(_ anchor: String, scroll: @escaping () -> Void, settled: @escaping () -> Void = {}, done: @escaping () -> Void) {
        stop()
        y = nil
        hasSettled = false
        target = anchor
        self.settled = settled
        self.done = done
        task = Task { @MainActor in
            // Um quadro para o painel acender o item clicado antes do trabalho de desenhar o destino.
            try? await Task.sleep(for: .milliseconds(20))
            var still = 0, previous = y
            // `still` conta as medidas iguais em seguida. No fim do capítulo o alvo não chega ao topo, e é por
            // elas que o salto termina.
            for _ in 0..<100 where still < (landed ? 14 : 20) {
                guard !Task.isCancelled else { return }
                if !landed { scroll() }
                try? await Task.sleep(for: .milliseconds(50))
                still = y != nil && abs((previous ?? .infinity) - (y ?? 0)) < 1 ? still + 1 : 0
                previous = y
                // Agora os exemplos de cima podem rodar, e a contagem recomeça para corrigir o que o resultado deles empurrar.
                if !hasSettled, still == 4 {
                    settle()
                    still = 0
                }
            }
            guard !Task.isCancelled else { return }
            stop()
        }
    }

    private func settle() {
        let settled = settled
        self.settled = nil
        settled?()
        hasSettled = true
    }

    /// Termina onde estiver: o aluno começou a rolar, ou a página chegou.
    fileprivate func stop() {
        task?.cancel()
        task = nil
        target = nil
        settle()
        let done = done
        self.done = nil
        done?()
    }
}

/// Mede a linha que é o alvo do salto, e só ela.
private struct LandingProbe: ViewModifier {
    let id: String
    let jump: SectionJump

    func body(content: Content) -> some View {
        content.background {
            if jump.target == id {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { jump.measure(id, $0) }
            }
        }
    }
}

/// A rolagem do capítulo, para um cartão trazer à vista o que acabou de aparecer nele.
struct PageScroll {
    let proxy: ScrollViewProxy
    let animation: Animation?

    /// Sem âncora, anda só o que falta, e nada quando o alvo já aparece inteiro. É o `proxy`, e não o
    /// `ScrollPosition`, porque ele não guarda o alvo: um relayout depois não traz a página de volta.
    @MainActor func reveal(_ id: String) {
        withAnimation(animation) { proxy.scrollTo(id) }
    }


    /// Põe o começo de um bloco no alto, também quando ele não está desenhado.
    @MainActor func open(_ id: String) {
        withAnimation(animation) { proxy.scrollTo(id, anchor: .top) }
    }
}

extension EnvironmentValues {
    @Entry var pageScroll: PageScroll?
}

/// O texto fica na coluna de leitura; cartões, tabelas, figuras e código crescem até onde o
/// conteúdo pede.
private struct BlockWidth: ViewModifier {
    @Environment(\.textScale) private var scale
    let wide: Bool

    func body(content: Content) -> some View {
        if wide {
            content.wideBlock(minimum: Theme.wideWidth * scale)
        } else {
            content.frame(maxWidth: Theme.measure * scale, alignment: .leading)
        }
    }
}

/// Uma linha do leitor: o título de uma seção ou um bloco dela. O id é o que `nav.anchor` usa
/// para rolar: seção, âncora de título ou id do exemplo, exercício, pergunta ou laboratório.
struct ReaderRow: Identifiable {
    enum Content {
        case section(SQLCore.Section, number: String)
        case block(GuideBlock, figure: Int?)
    }

    static let top = "top"
    static let footer = "footer"

    let id: String
    let section: String
    let content: Content

    /// Guarda o capítulo junto: na troca de idioma a tela pode redesenhar uma vez com o capítulo do
    /// idioma anterior, e só o id deixava esse texto no cache da tela. Comparar
    /// o mesmo valor é barato (as strings e os arrays dividem a memória).
    @MainActor private static var cache: [String: (chapter: Chapter, rows: [ReaderRow])] = [:]

    @MainActor
    static func rows(of chapter: Chapter) -> [ReaderRow] {
        if let hit = cache[chapter.id], hit.chapter == chapter { return hit.rows }
        var rows: [ReaderRow] = []
        var figures = 0
        for (n, section) in chapter.sections.enumerated() {
            rows.append(ReaderRow(id: section.id, section: section.id, content: .section(section, number: "\(chapter.num).\(n + 1)")))
            for (i, block) in section.blocks.enumerated() {
                var figure: Int?
                switch block {
                case .figure, .drawing:
                    figures += 1
                    figure = figures
                default: break
                }
                let id = anchor(of: block) ?? "\(section.id)#\(i)"
                rows.append(ReaderRow(id: id, section: section.id, content: .block(block, figure: figure)))
            }
        }
        cache[chapter.id] = (chapter, rows)
        return rows
    }

    @MainActor
    static func clearCache() {
        cache.removeAll()
    }

    private static func anchor(of block: GuideBlock) -> String? {
        switch block {
        case .heading(_, _, let anchor): anchor
        case .example(let e): e.id
        case .exercise(let e): e.id
        case .quiz(let q): q.id
        case .lab(let id, _): id
        default: nil
        }
    }

    /// A seção da primeira linha visível; com o cabeçalho do capítulo à vista, nenhuma.
    static func topSection(of visible: [String], in rows: [ReaderRow]) -> String? {
        let ids = Set(visible)
        guard !ids.contains(top) else { return nil }
        return rows.first { ids.contains($0.id) }?.section
    }
}

/// Seção à vista no capítulo aberto, para o painel destacar no roteiro.
@MainActor
@Observable
final class ReadingPosition {
    static let shared = ReadingPosition()

    private(set) var chapter: String?
    private(set) var section: String?

    /// O item do painel que acabou de ser clicado, até a página chegar nele.
    var heading: String?

    func update(chapter: String, section: String?) {
        if self.chapter != chapter { self.chapter = chapter }
        if self.section != section { self.section = section }
    }

    func section(in chapter: String) -> String? {
        self.chapter == chapter ? section : nil
    }
}

private struct ChapterHeader: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let chapter: Chapter
    let color: Color
    let isRead: Bool

    var body: some View {
        let hasLede = !chapter.lede.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(lang.t("Chapter \(chapter.num)", "Capítulo \(chapter.num)"))
                    .textCase(.uppercase)
                    .font(Theme.label(11, scale: scale))
                    .tracking(Theme.sectionTracking)
                    .foregroundStyle(color)
                if isRead { ReadPill() }
            }
            .frame(minHeight: 22)
            HighlightedText(chapter.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10 * min(scale, 1.3))
                .accessibilityAddTraits(.isHeader)
            if hasLede {
                GuideText(blocks: BlockCache.rich(chapter.lede), size: 18, color: Theme.secondary, italic: true)
                    .padding(.top, 16 * min(scale, 1.3))
            }
            Text(chapter.summary(language: lang))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
                .padding(.top, hasLede ? 16 : 12)
            Divider().overlay(Theme.hairline).padding(.top, 18)
        }
    }
}

private struct SectionTitle: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
    let number: String
    let title: String
    let anchor: String
    let color: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(number)
                .font(Theme.scaled(15, scale: scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
            Text(AttributedString(title).highlighting(highlight))
                .font(Theme.sectionTitle(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sectionBookmark(anchor)
        .padding(.top, 36 * min(scale, 1.3))
        .padding(.bottom, 2)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Anterior e próximo na ordem de leitura (que termina nos laboratórios).
private struct ChapterFooter: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    let chapter: Chapter

    var body: some View {
        let sequence = app.catalog.sequence
        let index = sequence.firstIndex(of: .chapter(chapter.id))
        VStack(alignment: .leading, spacing: 18) {
            Divider().overlay(Theme.hairline)
            HStack(alignment: .top, spacing: 12) {
                if let index, index > 0 {
                    ChapterFooterCard(
                        label: app.language.t("Previous", "Anterior"),
                        title: app.title(of: sequence[index - 1]),
                        next: false
                    ) { nav.go(sequence[index - 1]) }
                }
                Spacer(minLength: 0)
                if let index, index + 1 < sequence.count {
                    ChapterFooterCard(
                        label: app.language.t("Next", "Próximo"),
                        title: app.title(of: sequence[index + 1]),
                        next: true
                    ) { nav.go(sequence[index + 1]) }
                }
            }
        }
    }
}

private struct ChapterFooterCard: View {
    @Environment(\.textScale) private var scale
    let label: String
    let title: String
    let next: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !next { Image(systemName: "chevron.left").foregroundStyle(Theme.secondary) }
                VStack(alignment: next ? .trailing : .leading, spacing: 3) {
                    LabelText(label)
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(next ? .trailing : .leading)
                }
                if next { Image(systemName: "chevron.right").foregroundStyle(Theme.secondary) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .card(radius: Theme.innerRadius, fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// O painel da direita num capítulo: o roteiro, o progresso nos exercícios e o próximo capítulo.
struct ChapterInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @State private var showSetup = false
    let chapter: Chapter

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Chapter \(chapter.num)", "Capítulo \(chapter.num)"), color: color)
                    Text(chapter.title)
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                outline
                if let failure = app.db.setupFailures[chapter.id] { setupNote(failure) }
                practice
                facts
                next
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private var color: Color { app.catalog.color(for: .chapter(chapter.id)) }

    private var outline: some View {
        let current = ReadingPosition.shared.section(in: chapter.id)
        let heading = ReadingPosition.shared.heading.flatMap { id in chapter.sections.first { $0.id == id }?.id }
        return VStack(alignment: .leading, spacing: 2) {
            LabelText(app.language.t("In this chapter", "Neste capítulo")).padding(.bottom, 8)
            ForEach(Array(chapter.sections.enumerated()), id: \.element.id) { i, section in
                let on = section.id == (heading ?? current)
                Button { nav.go(.chapter(chapter.id), anchor: section.id) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(chapter.num).\(i + 1)")
                            .font(Theme.scaled(11, scale: scale, design: .monospaced))
                            .foregroundStyle(on ? color : Theme.secondary)
                            .frame(minWidth: 34 * min(scale, 1.4), alignment: .leading)
                        Text(section.title)
                            .font(Theme.scaled(13, scale: scale, weight: on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.text : Theme.prose)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .motionSafeAnimation(.smooth(duration: 0.2), value: current)
    }

    @ViewBuilder private var practice: some View {
        let exercises = chapter.exercises
        if !exercises.isEmpty {
            let solved = exercises.filter { app.progress.progress($0.id).solved }.count
            let lang = app.language
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelText(lang.t("Exercises", "Exercícios"))
                    Spacer()
                    Text(lang.t("\(solved) of \(exercises.count)", "\(solved) de \(exercises.count)"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondary)
                }
                ZeroSafeProgressBar(value: Double(solved), total: Double(max(exercises.count, 1)), tint: Theme.pass)
                    .padding(.bottom, 4)
                ForEach(Array(exercises.enumerated()), id: \.element.id) { i, ex in
                    let done = app.progress.progress(ex.id).solved
                    Button { nav.go(.chapter(chapter.id), anchor: ex.id) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .font(Theme.scaled(11, scale: scale))
                                .foregroundStyle(done ? Theme.pass : Theme.tertiary)
                                .accessibilityHidden(true)
                            Text("\(i + 1)")
                                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .frame(width: 16 * min(scale, 1.4), alignment: .trailing)
                            let heading = ReadingPosition.shared.heading == ex.id
                            Text(ex.title)
                                .font(Theme.scaled(13, scale: scale, weight: heading ? .semibold : .regular))
                                .foregroundStyle(heading ? Theme.text : Theme.prose)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("\(ex.num): \(ex.title)")
                    // Dito à parte: o símbolo de ✓ faria o VoiceOver anunciar o botão como selecionado.
                    .accessibilityLabel("\(i + 1). \(ex.title)")
                    .accessibilityValue(done ? lang.t("solved", "resolvido") : lang.t("to do", "por fazer"))
                }
            }
        }
    }

    private var facts: some View {
        let lang = app.language
        let quizzes = chapter.quizzes
        let right = quizzes.filter { quiz in
            guard let key = app.progress.quizAnswer(quiz.id) else { return false }
            return quiz.options.contains { $0.key == key && $0.correct }
        }.count
        return VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("This chapter", "O capítulo")).padding(.bottom, 2)
            fact(lang.t("Runnable examples", "Exemplos executáveis"), "\(chapter.exampleCount)")
            if !quizzes.isEmpty { fact(lang.t("Questions answered", "Perguntas acertadas"), lang.t("\(right) of \(quizzes.count)", "\(right) de \(quizzes.count)")) }
            if chapter.labCount > 0 { fact(lang.t("Labs", "Laboratórios"), "\(chapter.labCount)") }
            fact(lang.t("Schema", "Esquema"), app.searchPath(forChapter: chapter.id))
            if let setup = app.info.setups[chapter.id] {
                Button(lang.t("See this chapter's tables", "Ver as tabelas do capítulo")) {
                    app.schemaBrowser.tab = .tables
                    app.schemaBrowser.show(chapter.id)
                    nav.go(.schema)
                }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale))
                Button(lang.t("See this chapter's setup", "Ver o setup do capítulo")) { showSetup = true }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale))
                    .help(lang.t("The script that creates and fills this chapter's tables.", "O script que cria e preenche as tabelas deste capítulo."))
                    .sheet(isPresented: $showSetup) { SetupSheet(chapter: chapter, sql: setup) }
            }
            fact(lang.t("Reading", "Leitura"), app.isRead(chapter.id) ? lang.t("read", "lido") : lang.t("in progress", "em andamento"))
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            Spacer()
            Text(value).font(Theme.scaled(12, scale: scale, design: .monospaced)).foregroundStyle(Theme.text)
        }
    }

    private func setupNote(_ failure: String) -> some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 6) {
            Label(lang.t("Chapter setup failed", "O setup do capítulo falhou"), systemImage: "exclamationmark.triangle.fill")
                .font(Theme.scaled(12, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.warn)
            Text(lang.t(
                "This chapter's tables could not be created; examples and exercises that depend on them will fail.",
                "As tabelas próprias deste capítulo não foram criadas; exemplos e exercícios que dependem delas vão dar erro."
            ))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(failure)
                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.warn.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    @ViewBuilder private var next: some View {
        let sequence = app.catalog.sequence
        if let i = sequence.firstIndex(of: .chapter(chapter.id)), i + 1 < sequence.count {
            let route = sequence[i + 1]
            VStack(alignment: .leading, spacing: 6) {
                LabelText(app.language.t("Up next", "A seguir"))
                Button { nav.go(route) } label: { Text(app.title(of: route)).multilineTextAlignment(.leading) }
                    .buttonStyle(.link)
                    .font(Theme.scaled(13, scale: scale))
            }
        }
    }
}

private extension Chapter {
    var labCount: Int {
        sections.reduce(0) { $0 + $1.blocks.filter { if case .lab = $0 { true } else { false } }.count }
    }

    /// "11 seções · 44 exemplos · 22 exercícios · 4 perguntas · 1 laboratório"
    func summary(language lang: AppLanguage) -> String {
        func count(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String? {
            n == 0 ? nil : lang.many(n, en, enMany, pt, ptMany)
        }
        return [
            count(sections.count, "section", "sections", "seção", "seções"),
            count(exampleCount, "runnable example", "runnable examples", "exemplo executável", "exemplos executáveis"),
            count(exercises.count, "exercise", "exercises", "exercício", "exercícios"),
            count(quizzes.count, "question", "questions", "pergunta", "perguntas"),
            count(labCount, "lab", "labs", "laboratório", "laboratórios"),
        ].compactMap { $0 }.joined(separator: " · ")
    }
}
