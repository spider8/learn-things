import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Um capítulo do guia: texto em serifa numa coluna de leitura, com figuras e diagramas
/// interativos no meio, como no original.
struct ChapterView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// O idioma com que esta tela abriu: o app já está no outro quando ela sai de cena.
    @State private var language: AppLanguage
    @State private var place = ReadingPlace()
    let chapter: Chapter

    init(chapter: Chapter, language: AppLanguage) {
        self.chapter = chapter
        _language = State(initialValue: language)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // Coluna de leitura centrada; figuras, código e diagramas saem dela para os dois lados.
                // A coluna e a página crescem com o texto (⌘+), para a linha manter o comprimento.
                VStack(spacing: 20 * scale) {
                    header.id("top")
                    ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                        ChapterBlockView(block: block)
                            .id(anchor(of: block))
                    }
                    NextChapterButton(current: chapter.id)
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                        .padding(.top, 24 * scale)
                    // O VStack não é preguiçoso: para o histórico, lido é quem chegou ao fim. Uma
                    // linha vazia, porque o último capítulo não tem botão de próximo.
                    Color.clear.frame(height: 1)
                        .onScrollVisibilityChange { visible in
                            if visible { app.study.read(Route.chapter(chapter.id).key) }
                        }
                }
                .frame(maxWidth: Theme.wideMaxWidth * scale)
                .padding(.horizontal, Theme.pageMargin(scale, pane))
                .padding(.top, 34)
                .padding(.bottom, 60)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .onChange(of: nav.anchor) { _, anchor in
                guard let anchor else { return }
                if reduceMotion {
                    proxy.scrollTo(anchor, anchor: .top)
                } else {
                    withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(anchor, anchor: .top) }
                }
                nav.anchor = nil
            }
            .task {
                // Um pedido feito antes de a página existir (`-anchor`, a busca global vinda de
                // outro curso): o ScrollView recém-criado ainda não tem layout, e o `scrollTo`
                // imediato se perde. Espera o texto montar e rola.
                guard let anchor = nav.anchor else { return }
                try? await Task.sleep(for: .milliseconds(250))
                proxy.scrollTo(anchor, anchor: .top)
                nav.anchor = nil
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "parsers", url.host == "chapter" {
                nav.go(.chapter(url.lastPathComponent))
                return .handled
            }
            return .systemAction
        })
        .environment(\.readingPlace, place)
        .onAppear { app.progress.markVisited(chapter.id) }
        .onDisappear {
            guard app.language != language, nav.anchor == nil, let translated = app.guide.chapter(id: chapter.id) else { return }
            nav.anchor = place.heading(of: chapter.headings.map(\.anchor), in: translated.headings.map(\.anchor))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10 * scale) {
            Eyebrow(chapter.eyebrow, color: Catalog.item(for: .chapter(chapter.id), language: app.language)?.section.color ?? Theme.link)
            Text(chapter.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Theme.hairline).padding(.top, 10 * scale)
        }
        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
        .padding(.bottom, 6 * scale)
    }

    private func anchor(of block: ChapterBlock) -> String? {
        switch block {
        case .heading(_, _, let anchor): anchor
        case .demo(let demo): demo.id
        default: nil
        }
    }
}

struct ChapterBlockView: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
    @Environment(\.readingPlace) private var readingPlace
    let block: ChapterBlock

    /// Figuras, tabelas, código e diagramas saem da coluna de leitura; os diagramas interativos
    /// recebem a página toda.
    var body: some View {
        switch block {
        case .prose, .heading, .uses, .refs:
            content.frame(maxWidth: Theme.measure * scale, alignment: .leading)
        case .glossary, .prosCons, .columns, .facts:
            content.frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
        case .code, .table, .grammarPair:
            content.wideBlock(minimum: Theme.wideWidth * scale)
        case .figure, .demo:
            content
        }
    }

    @ViewBuilder private var content: some View {
        switch block {
        case .prose(let html, let note):
            GuideText(html: html, size: note ? 13 : Theme.bodySize, color: note ? Theme.secondary : Theme.prose)
        case .heading(let level, let text, let anchor):
            if level <= 3 {
                // As seções que se marcam são as de nível 3, as mesmas do sumário (`Chapter.headings`).
                Text(AttributedString(text).highlighting(highlight))
                    .font(Theme.sectionTitle(scale))
                    .foregroundStyle(Theme.text)
                    .sectionBookmark(level == 3 ? anchor : nil)
                    .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY < 80 } action: { readingPlace?.mark(anchor, passed: $0) }
                    .padding(.top, 20 * scale)
            } else {
                LabelText(text, color: Theme.text).padding(.top, 8 * scale)
            }
        case .uses(let label, let html):
            HStack(alignment: .top, spacing: 14) {
                Rectangle().fill(Theme.tertiary).frame(width: 2)
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(label)
                    GuideText(html: html, size: 14, color: Theme.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        case .code(let snippet):
            CodeBlock(snippet: snippet, size: 12.5)
        case .facts(let items):
            FactsGrid(items: items)
        case .glossary(let items):
            GlossaryList(items: items)
        case .prosCons(let pc):
            ProsConsView(value: pc)
        case .table(let table):
            GuideTableView(table: table)
        case .columns(let columns):
            ColumnsView(columns: columns)
        case .grammarPair(let pair):
            GrammarPairView(pair: pair)
        case .refs(let refs):
            ReferencesView(refs: refs)
        case .figure(let figure):
            StaticFigure(figure: figure)
        case .demo(let demo):
            DemoView(demo: demo)
        }
    }
}

// MARK: - Peças

/// Moldura comum a figuras e diagramas: título em cima, legenda embaixo.
struct FigureCard<Content: View>: View {
    @Environment(\.textScale) private var scale
    let title: String?
    let caption: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title)
                    .font(Theme.scaled(13, scale: scale, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                Divider().overlay(Theme.hairline)
            }
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let caption {
                Divider().overlay(Theme.hairline)
                GuideText(html: caption, size: 12, color: Theme.secondary, design: .default)
                    .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
            }
        }
        .card()
    }
}

/// Uma figura do guia no cartão, que para de crescer junto com o desenho.
private struct StaticFigure: View {
    @Environment(\.appearanceName) private var appearance
    @Environment(\.textScale) private var scale
    let figure: GuideFigure

    var body: some View {
        FigureCard(title: figure.title, caption: figure.caption) {
            SVGFigure(svg: figure.svg, label: figure.label)
        }
        .frame(maxWidth: max((SVGCache.image(figure.svg, appearance: appearance)?.size.width ?? 0) * SVGFigure.limit(scale) + 32, Theme.wideWidth * scale))
    }
}

/// As figuras estáticas do guia. O SVG traz nomes no lugar das cores; aqui eles viram as cores
/// do tema na aparência atual, e o NSImage desenha. A figura acompanha a largura da página; numa
/// janela estreita encolhe até o menor texto dela ter 10 pt, depois se dobra em duas linhas, se
/// tiver onde, e só então rola de lado.
struct SVGFigure: View {
    @Environment(\.appearanceName) private var appearance
    @Environment(\.textScale) private var scale
    let svg: String
    var label: String?
    @State private var width: CGFloat = 0

    /// Onde as duas figuras compridas se dobram, pela largura delas: o caminho do texto à saída
    /// depois da AST, que se repete na linha de baixo, e a linha do tempo no vão dos anos 1990.
    private static let folds: [CGFloat: [ClosedRange<CGFloat>]] = [900: [0...491, 410...900], 1000: [18...506, 506...994]]

    /// A ampliação em que o texto de 11 a 13 pt das figuras ainda fica abaixo do corpo do capítulo.
    static func limit(_ scale: CGFloat) -> CGFloat { 1.35 * min(scale, 1.5) }

    var body: some View {
        if let image = SVGCache.image(svg, appearance: appearance) {
            // 2% de folga: as dobras ficam a um fio de caber no detalhe da janela de 1160 pt.
            let readable = 0.98 * Theme.minimumSize / SVGCache.smallestText(svg) * min(scale, 1.5)
            let whole = [0...image.size.width]
            let parts = width > 0 && width < image.size.width * readable ? Self.folds[image.size.width] ?? whole : whole
            let gap: CGFloat = parts.count > 1 ? 14 : 0
            let natural = CGSize(
                width: parts.map { $0.upperBound - $0.lowerBound }.max() ?? 0,
                height: (image.size.height + gap) * CGFloat(parts.count) - gap
            )
            VStack(spacing: 0) {
                Color.clear.frame(maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                FitDiagram(natural: natural, readable: readable, upTo: Self.limit(scale)) { zoom in
                    VStack(alignment: .leading, spacing: gap * zoom) {
                        ForEach(parts, id: \.self) { part in
                            Image(nsImage: image).resizable()
                                .frame(width: image.size.width * zoom, height: image.size.height * zoom)
                                .offset(x: -part.lowerBound * zoom)
                                .frame(width: (part.upperBound - part.lowerBound) * zoom, alignment: .leading)
                                .clipped()
                        }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel(label ?? "")
        }
    }
}

extension EnvironmentValues {
    /// A aparência do AppKit que corresponde ao esquema de cores e ao contraste desta view.
    var appearanceName: NSAppearance.Name {
        switch (colorScheme, colorSchemeContrast) {
        case (.dark, .increased): .accessibilityHighContrastDarkAqua
        case (.dark, _): .darkAqua
        case (_, .increased): .accessibilityHighContrastAqua
        default: .aqua
        }
    }
}

@MainActor
enum SVGCache {
    private struct Key: Hashable {
        let svg: String
        let appearance: NSAppearance.Name
    }

    private static var images: [Key: NSImage] = [:]

    static func image(_ svg: String, appearance: NSAppearance.Name) -> NSImage? {
        let key = Key(svg: svg, appearance: appearance)
        if let hit = images[key] { return hit }
        let colors = palette(appearance)
        let image = NSImage(data: Data(FigureColor.resolve(svg) { colors[$0] ?? "#808080" }.utf8))
        images[key] = image
        return image
    }

    private static var smallest: [String: CGFloat] = [:]

    /// O menor corpo de texto do desenho, no tamanho natural.
    static func smallestText(_ svg: String) -> CGFloat {
        if let hit = smallest[svg] { return hit }
        let size = svg.matches(of: /font-size="([0-9.]+)/).compactMap { Double($0.1) }.min().map { CGFloat($0) } ?? Theme.minimumSize
        smallest[svg] = size
        return size
    }

    /// Cada cor das figuras sai do tema, resolvida na aparência pedida.
    private static func palette(_ name: NSAppearance.Name) -> [FigureColor: String] {
        var colors: [FigureColor: NSColor] = [:]
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            let base: [FigureColor: Color] = [
                .surface: Theme.node, .ink: Theme.text, .ink2: Theme.figureLine, .muted: Theme.secondary,
                .rule: Theme.edge, .ruleStrong: Theme.edge, .accent: Theme.link, .accentInk: Theme.onLink,
                .err: Theme.fail, .nt: TokenPalette.nonterminal,
            ]
            colors = base.compactMapValues { NSColor($0).usingColorSpace(.sRGB) }
        }
        if let surface = colors[.surface] {
            colors[.accentFill] = colors[.accent]?.blended(withFraction: 0.87, of: surface)
            colors[.errFill] = colors[.err]?.blended(withFraction: 0.91, of: surface)
            colors[.ntEdge] = colors[.nt]?.blended(withFraction: 0.4, of: surface)
        }
        return colors.mapValues { c in
            String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
        }
    }
}

private struct FactsGrid: View {
    @Environment(\.textScale) private var scale
    let items: [Definition]
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        let singleRow = scale < 1.35 && (availableWidth == 0 || availableWidth >= 145 * CGFloat(items.count))
        VStack(spacing: 0) {
            Color.clear.frame(height: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
            if singleRow {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                        cell(item)
                        if i < items.count - 1 { Divider().overlay(Theme.hairline) }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: max(150, 150 * min(scale, 1.35))), spacing: 0, alignment: .top)],
                    alignment: .leading,
                    spacing: 0
                ) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        cell(item)
                            .overlay(alignment: .bottom) { Divider().overlay(Theme.hairline) }
                    }
                }
            }
        }
        .card()
    }

    private func cell(_ item: Definition) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Duas linhas: na janela mínima a coluna fica estreita para
            // "How it’s built" e "Como se obtém".
            LabelText(item.term, lines: 2)
                .fixedSize(horizontal: false, vertical: true)
            Text(RichText.plain(item.html))
                .font(Theme.scaled(13, scale: scale, weight: .medium))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct GlossaryList: View {
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let items: [Definition]

    var body: some View {
        // Na coluna estreita o termo vai para cima da definição, que fica com a linha inteira.
        let layout = pane.size.width < 640 * scale
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 24))
        VStack(alignment: .leading, spacing: 14 * scale) {
            ForEach(items, id: \.self) { item in
                layout {
                    Text(item.term)
                        .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TokenPalette.nonterminal)
                        .frame(width: 170 * scale, alignment: .leading)
                    GuideText(html: item.html, size: 15)
                }
                Divider().overlay(Theme.hairline)
            }
        }
    }
}

private struct ProsConsView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let value: ProsCons

    var body: some View {
        let layout = pane.size.width < 560 * scale ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 28))
        layout {
            side(app.t("Pros", "Vantagens"), items: value.pros, color: Theme.pass, symbol: "plus")
            side(app.t("Cons", "Desvantagens"), items: value.cons, color: Theme.fail, symbol: "minus")
        }
        .padding(.vertical, 6)
    }

    private func side(_ title: String, items: [String], color: Color, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title, color: color)
            Divider().overlay(Theme.hairline)
            ForEach(items, id: \.self) { html in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: symbol)
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                        .foregroundStyle(color)
                    GuideText(html: html, size: 14)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct GuideTableView: View {
    @Environment(\.textScale) private var scale
    let table: GuideTable
    /// Linhas em destaque (pelas chaves); as demais ficam apagadas. Vazio destaca todas.
    var highlighted: Set<String> = []
    @State private var width: CGFloat = 0

    var body: some View {
        let needed = neededWidth
        VStack(spacing: 0) {
            // A largura ideal é a da tabela, para o bloco voltar a ela quando a janela cresce.
            Color.clear.frame(minWidth: 0, idealWidth: needed, maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0, needed > width + 1 {
                stacked
            } else {
                FlexTable(
                    header: table.head.map(header),
                    rows: table.rows.map { row in row.cells.map { cell($0, dimmed: dimmed(row)) } },
                    maxColumn: 420 * scale,
                    insets: insets
                )
                .padding(Self.margin)
            }
        }
        .card()
        .motionSafeAnimation(.easeOut(duration: 0.2), value: highlighted)
    }

    private static let margin: CGFloat = 5

    /// Com muitas colunas, menos respiro em cada uma antes de desmontar a tabela.
    private var insets: EdgeInsets {
        let side: CGFloat = table.head.count > 5 ? 7 : 12
        return EdgeInsets(top: 8, leading: side, bottom: 8, trailing: side)
    }

    private var neededWidth: CGFloat {
        let columns = table.head.indices.map { column in
            let cells = table.rows.compactMap { column < $0.cells.count ? minimum($0.cells[column]) : nil }
            return max(minimum(title: table.head[column]), cells.max() ?? 0) + insets.leading + insets.trailing
        }
        return columns.reduce(0, +) + 2 * Self.margin
    }

    /// Onde nem as maiores palavras cabem lado a lado, cada linha vira um bloco com os títulos das
    /// colunas junto dos valores, em vez de uma tabela que rola de lado.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(table.rows.enumerated()), id: \.offset) { i, row in
                if i > 0 { Divider().overlay(Theme.hairline) }
                VStack(alignment: .leading, spacing: 8) {
                    if let first = row.cells.first { TableCell(cell: first) }
                    CardGrid(minimum: 170 * scale) {
                        ForEach(Array(zip(table.head, row.cells).dropFirst().enumerated()), id: \.offset) { _, pair in
                            VStack(alignment: .leading, spacing: 3) {
                                LabelText(RichText.plain(pair.0), lines: 2, tracking: Theme.columnTracking)
                                TableCell(cell: pair.1)
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                }
                .padding(14)
                .opacity(dimmed(row) ? 0.3 : 1)
            }
        }
    }

    private func minimum(title html: String) -> CGFloat {
        let title = RichText.plain(html).uppercased()
        let longest = title.split(whereSeparator: \.isWhitespace).map(\.count).max() ?? 0
        let font = NSFont.monospacedSystemFont(ofSize: max(10 * min(scale, 1.4), Theme.minimumSize), weight: .semibold)
        return FlexColumns.longestWord(title, font: font) + Theme.columnTracking * CGFloat(longest)
    }

    private func minimum(_ cell: GuideTable.Cell) -> CGFloat {
        GuideText.minimumWidth(cell.html, size: 13 * scale, bold: cell.header) + (cell.tone == nil ? 0 : 12)
    }

    private func header(_ html: String) -> FlexCell {
        FlexCell(minWidth: minimum(title: html)) {
            LabelText(RichText.plain(html), lines: 3, tracking: Theme.columnTracking)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func cell(_ cell: GuideTable.Cell, dimmed: Bool) -> FlexCell {
        FlexCell(minWidth: minimum(cell)) { TableCell(cell: cell).opacity(dimmed ? 0.3 : 1) }
    }

    private func dimmed(_ row: GuideTable.Row) -> Bool {
        guard !highlighted.isEmpty, let key = row.key else { return false }
        return !highlighted.contains(key)
    }
}

private struct TableCell: View {
    @Environment(\.textScale) private var scale
    let cell: GuideTable.Cell

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let tone = cell.tone {
                Circle().fill(color(tone)).frame(width: 6, height: 6).offset(y: -1)
            }
            if cell.header {
                Text(RichText.plain(cell.html))
                    .font(Theme.scaled(13, scale: scale, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                GuideText(html: cell.html, size: 13, design: .default)
            }
        }
    }

    private func color(_ tone: GuideTable.Cell.Tone) -> Color {
        switch tone {
        case .good: Theme.pass
        case .fair: Theme.warn
        case .bad: Theme.fail
        }
    }
}

private struct ColumnsView: View {
    @Environment(\.textScale) private var scale
    let columns: [GuideColumn]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(columns.enumerated()), id: \.offset) { i, col in
                VStack(alignment: .leading, spacing: 8) {
                    Text(col.title)
                        .font(.system(size: 15 * scale, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    GuideText(html: col.html, size: 13.5, color: Theme.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(col.links, id: \.self) { link in
                            if let url = URL(string: link[1]) {
                                Link(link[0], destination: url)
                                    .font(.system(size: 12 * scale, design: .monospaced))
                                    .foregroundStyle(Theme.link)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                if i < columns.count - 1 { Divider().overlay(Theme.hairline) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { Divider().overlay(Theme.hairline) }
        .overlay(alignment: .bottom) { Divider().overlay(Theme.hairline) }
    }
}

private struct GrammarPairView: View {
    @Environment(\.textScale) private var scale
    let pair: GrammarPair

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                side(pair.before)
                arrow.multilineTextAlignment(.center).frame(width: 90 * scale)
                side(pair.after)
            }
            VStack(alignment: .leading, spacing: 12) {
                side(pair.before)
                arrow
                side(pair.after)
            }
        }
    }

    private var arrow: some View {
        Text(pair.arrow)
            .font(.system(size: 11 * scale, design: .monospaced))
            .foregroundStyle(Theme.secondary)
    }

    private func side(_ side: GrammarPair.Side) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(side.caption, tracking: 1)
            CodeBlock(snippet: side.code, size: 12.5)
        }
    }
}

private struct ReferencesView: View {
    @Environment(\.textScale) private var scale
    let refs: [GuideReference]

    var body: some View {
        VStack(alignment: .leading, spacing: 12 * scale) {
            ForEach(refs, id: \.self) { ref in
                VStack(alignment: .leading, spacing: 2) {
                    if let url = URL(string: ref.url) {
                        Link(destination: url) {
                            HStack(spacing: 4) {
                                Text(ref.title)
                                Image(systemName: "arrow.up.right").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold))
                            }
                        }
                        .font(.system(size: 15 * scale, weight: .medium, design: .serif))
                        .foregroundStyle(Theme.link)
                    }
                    Text(ref.note)
                        .font(.system(size: 13 * scale, design: .serif))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
    }
}

private struct NextChapterButton: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let current: String

    var body: some View {
        let chapters = Catalog.chapters(for: app.language)
        if let i = chapters.firstIndex(where: { $0.route == .chapter(current) }), i + 1 < chapters.count {
            let next = chapters[i + 1]
            Button { nav.go(next.route) } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        LabelText(app.t("Next", "Próximo"), tracking: 1)
                        Text(next.title)
                            .font(.system(size: 15 * scale, weight: .semibold))
                            .foregroundStyle(Theme.text)
                    }
                    Spacer()
                    Image(systemName: "arrow.right").foregroundStyle(Theme.secondary)
                }
                .padding(14)
                .frame(maxWidth: 360 * scale)
                .contentShape(Rectangle())
                .card()
            }
            .buttonStyle(.plain)
        }
    }
}

/// O painel da direita num capítulo: o roteiro da página e onde praticar.
struct ChapterInspector: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let chapter: Chapter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Chapter", "Capítulo"))
                    Text(chapter.title)
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }

                PageOutline(title: chapter.title, entries: chapter.headings.map { ($0.text, $0.anchor) }) { nav.anchor = $0 }

                let demos = chapter.blocks.compactMap { if case .demo(let d) = $0 { d } else { nil } }
                if !demos.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        LabelText(app.t("Interactive", "Para mexer"))
                        ForEach(demos, id: \.id) { demo in
                            Button { nav.anchor = demo.id } label: {
                                Label(DemoView.name(of: demo, language: app.language), systemImage: "hand.tap")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(Theme.prose)
                        }
                    }
                }

                let practice = (Catalog.practice[chapter.id] ?? []).compactMap(app.book.exercise(id:))
                if !practice.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        LabelText(app.t("Practice", "Pratique"))
                        ForEach(practice) { ex in
                            Button { nav.go(.exercise(ex.id)) } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: app.progress.progress(ex.id).solved ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(app.progress.progress(ex.id).solved ? Theme.pass : Theme.secondary)
                                    Text(ex.title).foregroundStyle(Theme.prose)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .font(Theme.scaled(13, scale: scale))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}
