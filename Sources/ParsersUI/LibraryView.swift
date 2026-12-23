import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// A Biblioteca do Scanner: a aba Guia do playground original, que traduz gramática em código e
/// explica Scanner, TokenStream e ParseError método a método.
struct LibraryView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sourceKey: SourceKey?

    /// O trecho do scanner.ts que a folha de código abre.
    struct SourceKey: Identifiable {
        let key: String
        var id: String { key }
    }

    var body: some View {
        let lib = app.library
        let page = lib.page
        ScrollViewReader { proxy in
            ScrollView {
                // Como num capítulo, a coluna e a página crescem com o texto (⌘+).
                VStack(spacing: 20 * scale) {
                    header(page).id("top")

                    heading(.ebnf)
                    prose(page.ebnf)
                    CardGrid(minimum: cardWidth) {
                        ForEach(app.book.reference, id: \.name) { ReferenceCard(row: $0) }
                    }
                    prose(page.ebnfNote, note: true)

                    heading(.summary)
                    prose(page.summary)
                    LibraryTable(head: page.summaryTable.head, rows: page.summaryTable.rows)

                    heading(.pick)
                    prose(page.pick)
                    PickTable(rows: lib.pick)

                    heading(.lab)
                    prose(page.lab)
                    CursorLabView()
                        .frame(maxWidth: Theme.wideWidth * scale)

                    heading(.mistakes)
                    CardGrid(minimum: 380 * min(scale, 1.5)) {
                        ForEach(lib.mistakes, id: \.title) { MistakeCard(mistake: $0) }
                    }

                    heading(.scanner)
                    CardGrid(minimum: cardWidth) {
                        ForEach(lib.methods, id: \.key) { method in
                            MethodCard(method: method) { sourceKey = SourceKey(key: method.key) }
                        }
                    }

                    heading(.tokenStream)
                    prose(page.tokenStream)
                    LibraryTable(
                        head: page.tokenStreamHead,
                        rows: lib.tokenStream.map { row in
                            ["<code>\(escape(row.scanner))</code>" + (row.scannerReturns.isEmpty ? "" : "<br>" + row.scannerReturns), "<code>\(escape(row.tokenStream))</code>", row.difference]
                        }
                    )
                    CodeBlock(code: page.tokenStreamExample, language: .typeScript)
                        .wideBlock(minimum: Theme.wideWidth * scale)
                    Text("ParseError")
                        .font(.system(size: 16 * scale, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                    prose(page.parseError)
                    HStack(spacing: 14) {
                        Button(app.t("TokenStream source", "Código do TokenStream")) { sourceKey = SourceKey(key: "TokenStream") }
                        Button(app.t("ParseError source", "Código do ParseError")) { sourceKey = SourceKey(key: "ParseError") }
                    }
                    .buttonStyle(.link)
                    .frame(maxWidth: Theme.measure * scale, alignment: .leading)

                    heading(.editor)
                    EditorNotes(notes: page.editorNotes)
                        .frame(maxWidth: Theme.wideWidth * scale)
                }
                .frame(maxWidth: Theme.wideMaxWidth * scale)
                .padding(.horizontal, Theme.pageMargin(scale, pane))
                .padding(.top, 30)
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
        .sheet(item: $sourceKey) { item in
            LibrarySourceSheet(source: app.librarySource, selection: item.key)
                .frame(width: min(max(pane.size.width, 860), 1100), height: pane.height(0.8, atLeast: 580, upTo: 900))
        }
    }

    /// Dois cartões por linha quando cada um ainda tem a largura que teria sozinho numa janela pequena.
    private var cardWidth: CGFloat { 460 * min(scale, 1.5) }

    private func header(_ page: LibraryPage) -> some View {
        VStack(alignment: .leading, spacing: 10 * scale) {
            Eyebrow(app.t("Reference", "Referência"), color: Catalog.item(for: .library, language: app.language)?.section.color ?? Theme.link)
            Text(app.t("Scanner library", "Biblioteca do Scanner"))
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
            prose(page.intro)
            Button(app.t("View library source code", "Ver o código-fonte da biblioteca")) { sourceKey = SourceKey(key: "Scanner") }
                .buttonStyle(.link)
        }
        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
        .padding(.bottom, 8 * scale)
    }

    private func heading(_ section: LibraryPage.Section) -> some View {
        Text(app.library.page.titles[section])
            .font(.system(size: 21 * scale, weight: .bold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: Theme.measure * scale, alignment: .leading)
            .padding(.top, 18 * scale)
            .id(section.rawValue)
    }

    private func prose(_ html: String, note: Bool = false) -> some View {
        GuideText(html: html, size: note ? 13 : Theme.bodySize, color: note ? Theme.secondary : Theme.prose)
            .frame(maxWidth: Theme.measure * scale, alignment: .leading)
    }
}

private func escape(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}

private struct ReferenceCard: View {
    @Environment(\.textScale) private var scale
    let row: ReferenceRow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(row.name).font(.system(size: 13 * scale, weight: .semibold))
                Text(row.ebnf)
                    .font(.system(size: 12 * scale, design: .monospaced))
                    .foregroundStyle(TokenPalette.keyword)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) { diagram; code }
                VStack(alignment: .leading, spacing: 10) { diagram; code }
            }
            .padding(14)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
    }

    @ViewBuilder private var diagram: some View {
        // A tabela só tem EBNF válido; a mensagem de erro, em qualquer idioma, nunca aparece.
        if let rule = try? EBNF.parse("x = \(row.ebnf) ;", language: .en).first {
            FittedRailroad(diagram: Railroad.diagram(for: rule.expr, maxWidth: 340), limit: 1.15 * min(scale, 1.5))
                .frame(minWidth: 220 * min(scale, 1.5))
        }
    }

    private var code: some View {
        VStack(alignment: .leading, spacing: 6) {
            CodeBlock(code: row.code, language: .typeScript)
            Text(row.note).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tabela simples com células em HTML curto (código, negrito, quebras de linha).
private struct LibraryTable: View {
    @Environment(\.textScale) private var scale
    let head: [String]
    let rows: [[String]]

    var body: some View {
        FlexTable(
            header: head.map { title in
                FlexCell(minWidth: GuideText.minimumWidth(title.uppercased(), size: 12 * scale, bold: true)) {
                    LabelText(title, lines: 2, tracking: 1)
                }
            },
            rows: rows.map { row in
                row.map { html in
                    FlexCell(minWidth: GuideText.minimumWidth(html, size: 13 * scale)) { GuideText(html: html, size: 13) }
                }
            },
            maxColumn: 420 * scale,
            insets: EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        )
        .card()
        .wideBlock(minimum: Theme.wideWidth * scale)
    }
}

/// Gramática, situação e código. O código nunca rola dentro da célula: é a situação que quebra.
private struct PickTable: View {
    @Environment(\.textScale) private var scale
    let rows: [ScannerLibrary.Pick]

    var body: some View {
        let mono = NSFont.monospacedSystemFont(ofSize: 12.5 * scale, weight: .regular)
        FlexTable(
            header: [],
            rows: rows.map { row in
                [
                    FlexCell(minWidth: FlexColumns.longestWord(row.grammar.replacingOccurrences(of: " ", with: "_"), font: mono)) {
                        Text(row.grammar)
                            .font(.system(size: 12.5 * scale, design: .monospaced))
                            .foregroundStyle(TokenPalette.keyword)
                    },
                    FlexCell(minWidth: 120 * scale) { GuideText(html: row.situation, size: 13) },
                    FlexCell(minWidth: CodeBlock.width(of: row.code, scale: scale)) { CodeBlock(code: row.code, language: .typeScript) },
                ]
            },
            maxColumn: 420 * scale
        )
        .card()
        .wideBlock(minimum: Theme.wideWidth * scale)
    }
}

private struct MistakeCard: View {
    let mistake: ScannerLibrary.Mistake

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GuideText(html: "<b>\(mistake.title)</b>", size: 13.5, color: Theme.text)
            CodeBlock(code: mistake.code, language: .typeScript)
            GuideText(html: mistake.why, size: 13, color: Theme.prose)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "wrench.adjustable").foregroundStyle(Theme.pass)
                GuideText(html: mistake.fix, size: 13, color: Theme.pass)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }
}

/// A etiqueta de cada método: olha, consome, lança ou cria.
private struct KindTag: View {
    @Environment(\.textScale) private var scale
    let kind: String

    var body: some View {
        Text(kind)
            .font(.system(size: 10.5 * scale, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.14), in: Capsule())
    }

    private var color: Color {
        switch kind {
        case "olha", "peeks": TokenPalette.identifier
        case "lança", "throws": Theme.fail
        case "cria", "creates": TokenPalette.keyword
        default: Theme.pass
        }
    }
}

private struct MethodCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let method: ScannerLibrary.Method
    let showSource: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(method.signature)
                    .font(.system(size: 12.5 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                KindTag(kind: method.kind)
                Spacer()
                Button(app.t("view code", "ver código"), action: showSource).buttonStyle(.link).font(.system(size: 12))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 10) {
                row(app.t("What it does", "O que faz"), html: method.what)
                row(app.t("Returns", "Devolve"), html: method.returns)
                row(app.t("Use when", "Use quando"), html: method.use)
                GridRow {
                    LabelText(app.t("Example", "Exemplo"), tracking: 1).frame(width: 96, alignment: .leading)
                    CodeBlock(code: method.example, language: .typeScript)
                }
                row(app.t("Watch out", "Cuidado"), html: method.care)
            }
            .padding(14)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
    }

    private func row(_ title: String, html: String) -> some View {
        GridRow {
            LabelText(title, tracking: 1).frame(width: 96, alignment: .leading)
            GuideText(html: html, size: 13, color: Theme.prose)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct CursorLabView: View {
    @Environment(CourseModel.self) private var app
    @State private var lab = CursorLab()
    @State private var pattern = "-"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                LabelText(app.t("Text", "Texto"), tracking: 1).frame(width: 68, alignment: .leading)
                TextField(app.t("Text", "Texto"), text: $lab.source)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .autocorrectionDisabled()
            }
            tape
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    LabelText(app.t("Pattern", "Padrão"))
                    Text(app.t("text or /RegExp/", "texto ou /RegExp/")).font(.system(size: 10)).foregroundStyle(Theme.secondary)
                }
                .frame(width: 68, alignment: .leading)
                TextField(app.t("Pattern", "Padrão"), text: $pattern)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .autocorrectionDisabled()
            }
            FlowLayout(spacing: 6) {
                ForEach(CursorLab.Operation.allCases, id: \.self) { op in
                    Button(op.rawValue) { lab.run(op, pattern: pattern) }
                        .font(.system(size: 12, design: .monospaced))
                }
                Button { lab.reset() } label: { Label(app.t("Reset", "Recomeçar"), systemImage: "arrow.counterclockwise") }
            }
            .controlSize(.small)
            log
        }
        .padding(16)
        .card()
    }

    private var tape: some View {
        let chars = Array(lab.source)
        return FlowLayout(spacing: 3) {
            ForEach(0...chars.count, id: \.self) { i in
                let c = i < chars.count ? String(chars[i]) : ""
                let mark = lab.highlight.flatMap { $0.range.contains(i) ? $0.kind : nil }
                VStack(spacing: 2) {
                    Text(c.isEmpty ? "∎" : c == " " ? "·" : c)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(i < lab.pos ? Theme.tertiary : Theme.text)
                        .frame(width: 24, height: 28)
                        .background(fill(mark), in: RoundedRectangle(cornerRadius: 5))
                        .overlay {
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(i == lab.pos ? Theme.link : Theme.hairline, lineWidth: i == lab.pos ? 2 : 1)
                        }
                    Text("\(i)").font(.system(size: 10, design: .monospaced)).foregroundStyle(Theme.secondary)
                }
            }
            Text("pos = \(lab.pos)")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.link)
                .padding(.leading, 10)
                .frame(height: 28)
        }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: lab.pos)
    }

    private func fill(_ mark: CursorLab.Highlight?) -> Color {
        switch mark {
        case .look: TokenPalette.identifier.opacity(0.22)
        case .eat: Theme.pass.opacity(0.22)
        case nil: Theme.inlineCode
        }
    }

    private var log: some View {
        VStack(alignment: .leading, spacing: 5) {
            if lab.log.isEmpty {
                Text(app.t("Results appear here.", "Os resultados aparecem aqui.")).font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
            ForEach(lab.log) { entry in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(entry.call).foregroundStyle(Theme.text)
                    Text("→").foregroundStyle(Theme.tertiary)
                    // A mensagem do ParseError quebra a linha: ela é o ponto da demonstração.
                    Text(entry.result(app.language)).foregroundStyle(entry.isError ? Theme.fail : TokenPalette.string)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(entry.to != entry.from
                        ? "pos \(entry.from) → \(entry.to)"
                        : app.t("pos stays \(entry.from)", "pos continua \(entry.from)"))
                        .foregroundStyle(entry.to != entry.from ? Theme.warn : Theme.secondary)
                        .fixedSize()
                }
                .font(.system(size: 12, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
        .inset()
    }
}

private struct EditorNotes: View {
    @Environment(\.textScale) private var scale
    let notes: [LibraryPage.Note]

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 14) {
            ForEach(notes, id: \.title) { note in
                GridRow {
                    Text(note.title)
                        .font(.system(size: 13 * scale, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(width: 150 * scale, alignment: .leading)
                    GuideText(html: note.text, size: 14, color: Theme.prose)
                        .frame(maxWidth: 560 * scale, alignment: .leading)
                }
            }
        }
    }
}

/// scanner.ts with an index by class and method; opens on the chosen slice.
private struct LibrarySourceSheet: View {
    @Environment(CourseModel.self) private var app
    let source: LibrarySource
    @State var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let groupNames = ["Scanner", "TokenStream", "ParseError", app.t("Types", "Tipos"), app.t("Helpers", "Auxiliares")]
        let groups = groupNames.compactMap { name in
            let items = source.items.filter { $0.group == name }
            return items.isEmpty ? nil : (name, items)
        }
        VStack(spacing: 0) {
            HStack {
                Text(app.t("Library source code", "Código-fonte da biblioteca")).font(.headline)
                Spacer()
                Button(app.t("Copy all", "Copiar tudo")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(source.text, forType: .string)
                }
                Button(app.t("Close", "Fechar")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(14)
            Divider()
            HStack(spacing: 0) {
                List(selection: Binding(get: { selection }, set: { if let s = $0 { selection = s } })) {
                    ForEach(groups, id: \.0) { name, items in
                        Section(name) {
                            ForEach(items) { item in
                                Text(item.isHeader ? "class \(item.label)" : item.label)
                                    .font(.system(size: 12, design: .monospaced))
                                    .tag(item.key)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .frame(width: 210)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let item = source.item(selection) {
                            Text(app.t(
                                "lines \(item.lines.lowerBound)–\(item.lines.upperBound) of scanner.ts",
                                "linhas \(item.lines.lowerBound)–\(item.lines.upperBound) de scanner.ts"
                            ))
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.secondary)
                        }
                        CodeBlock(code: source.excerpt(selection) ?? source.text, language: .typeScript)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

struct LibraryInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Reference", "Referência"))
                    Text(app.t("Scanner library", "Biblioteca do Scanner"))
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                PageOutline(
                    title: app.t("Scanner library", "Biblioteca do Scanner"),
                    entries: LibraryPage.Section.allCases.map { (app.library.page.titles[$0], $0.rawValue) }
                ) { nav.anchor = $0 }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}
