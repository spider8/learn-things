import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The pocket database panel: the chosen page from the inside, or the file header and the schema.
struct PocketInspector: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let page = lab.pageDetail {
                    PageDetailView(page: page)
                } else {
                    FileDetail()
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}

private struct FileDetail: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let o = lab.overview
        VStack(alignment: .leading, spacing: 16) {
            LabelText(lang.t("The file", "O arquivo"))
            Text(lang.t("Pick a page on the map or in the tree to see it inside.",
                        "Escolha uma página no mapa ou na árvore para ver por dentro."))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                row(lang.t("Pages", "Páginas"), lang.number(o.pageCount), lang.t("offset 28", "byte 28"))
                row(lang.t("Free pages", "Páginas livres"), lang.number(o.freeCount), lang.t("offset 36", "byte 36"))
                row(lang.t("Change counter", "Contador de mudanças"), lang.number(o.changeCounter), lang.t("offset 24", "byte 24"))
                row(lang.t("Schema cookie", "Versão do esquema"), lang.number(o.schemaCookie), lang.t("offset 40", "byte 40"))
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
            if !o.schema.isEmpty {
                LabelText("sqlite_schema")
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(o.schema) { entry in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(entry.name).fontWeight(.semibold)
                                Text(entry.isIndex ? lang.t("index", "índice") : lang.t("table", "tabela"))
                                    .foregroundStyle(Theme.secondary)
                                Spacer(minLength: 4)
                                Button(lang.t("root \(entry.root)", "raiz \(entry.root)")) { lab.selectedPage = entry.root }
                                    .buttonStyle(.link)
                                    .help(lang.t("Show the root page", "Mostrar a página raiz"))
                            }
                            Text(entry.sql)
                                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                                .foregroundStyle(Theme.secondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            }
        }
    }

    private func row(_ name: String, _ value: String, _ place: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value).fontWeight(.semibold)
            Text(place).foregroundStyle(Theme.tertiary)
        }
    }
}

private struct PageDetailView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: PageDetail

    var body: some View {
        let owner = lab.overview.pages.first { $0.n == page.n }?.owner
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(lang.t("Page \(page.n)", "Página \(page.n)"))
                        .font(Theme.panelTitle(scale))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Theme.text)
                    Text([page.pageKind.name(lang), owner].compactMap { $0 }.joined(separator: " · "))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(PagePalette.color(page.pageKind))
                }
                Spacer()
                Button {
                    lab.selectedPage = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.tertiary)
                .help(lang.t("Back to the file", "Voltar ao arquivo"))
                .accessibilityLabel(lang.t("Back to the file", "Voltar ao arquivo"))
            }
            if page.pageKind == .free {
                Text(page.trunk == true
                     ? lang.t("A trunk of the free list: it holds the numbers of other free pages.",
                              "Um tronco da lista de livres: guarda os números de outras páginas livres.")
                     : lang.t("A free page, waiting in the free list to be reused.",
                              "Uma página livre, esperando na lista para ser reaproveitada."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                PageLayoutBar(layout: PageLayout(page))
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    row(lang.t("Cells", "Células"), lang.number(page.cellCount))
                    row(lang.t("Content starts at", "Conteúdo começa em"), lang.number(page.contentStart))
                    row(lang.t("Free bytes", "Bytes livres"), lang.number(page.free))
                    if let right = page.rightChild {
                        GridRow {
                            Text(lang.t("Right child", "Filho da direita")).foregroundStyle(Theme.secondary)
                            Button(lang.t("page \(right)", "página \(right)")) { lab.selectedPage = right }
                                .buttonStyle(.link)
                        }
                    }
                }
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                if !page.cells.isEmpty { cells }
            }
            LabelText(lang.t("Bytes", "Bytes"))
            HexDump(page: page)
        }
    }

    private var cells: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Cells, in key order", "Células, na ordem das chaves"))
            ForEach(page.cells.prefix(40)) { cell in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(cell.i)")
                        .foregroundStyle(Theme.tertiary)
                        .frame(minWidth: 22, alignment: .trailing)
                    if let child = cell.child {
                        Button("→ \(child)") { lab.selectedPage = child }
                            .buttonStyle(.link)
                            .help(lang.t("Open the left child, page \(child)", "Abrir o filho à esquerda, página \(child)"))
                    }
                    Text(cell.text)
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .textSelection(.enabled)
                    Spacer(minLength: 4)
                    Text("@\(lang.number(cell.offset)) · \(lang.number(cell.size)) B")
                        .foregroundStyle(Theme.tertiary)
                        .fixedSize()
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
            }
            if page.cells.count > 40 {
                Text(lang.t("and \(page.cells.count - 40) more", "e mais \(page.cells.count - 40)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.tertiary)
            }
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary)
            Text(value).fontWeight(.semibold)
        }
    }
}

/// The page's bytes, 8 per row, colored by the area they belong to. It shows the start (the headers
/// and the pointers) and the end (the cells); the free middle becomes a single row.
private struct HexDump: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: PageDetail
    @State private var everything = false

    var body: some View {
        let bytes = page.bytes
        let headEnd = min(max(page.pointersEnd, 16), bytes.count)
        let tailStart = max(page.contentStart, headEnd)
        let rows = everything ? Array(stride(from: 0, to: bytes.count, by: 8)) : visibleRows(headEnd: headEnd, tailStart: tailStart, count: bytes.count)
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, start in
                if !everything, index > 0, start - rows[index - 1] > 8 {
                    Text(lang.t("… \(lang.number(start - rows[index - 1] - 8)) free bytes …", "… \(lang.number(start - rows[index - 1] - 8)) bytes livres …"))
                        .foregroundStyle(Theme.tertiary)
                        .padding(.vertical, 2)
                }
                HStack(spacing: 8) {
                    Text(String(format: "%04d", start)).foregroundStyle(Theme.tertiary)
                    HStack(spacing: 4) {
                        ForEach(start..<min(start + 8, bytes.count), id: \.self) { i in
                            Text(String(format: "%02x", bytes[i])).foregroundStyle(color(i, headEnd: headEnd))
                        }
                    }
                }
            }
            Button(everything ? lang.t("Show less", "Mostrar menos") : lang.t("Show all 4,096 bytes", "Mostrar os 4.096 bytes")) {
                everything.toggle()
            }
            .buttonStyle(.link)
            .padding(.top, 6)
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
        .textSelection(.enabled)
    }

    private func visibleRows(headEnd: Int, tailStart: Int, count: Int) -> [Int] {
        let head = Array(stride(from: 0, to: min(headEnd, 400), by: 8))
        let firstTail = max(tailStart / 8 * 8, head.last.map { $0 + 8 } ?? 0)
        let tail = Array(stride(from: firstTail, to: min(firstTail + 160, count), by: 8))
        return head + tail
    }

    private func color(_ i: Int, headEnd: Int) -> Color {
        if i < page.start { return PagePalette.fileHeader }
        if i < page.start + page.headerSize { return PagePalette.header }
        if i < page.pointersEnd { return PagePalette.pointers }
        if i >= page.contentStart { return PagePalette.cells }
        return Theme.tertiary.opacity(0.6)
    }
}
