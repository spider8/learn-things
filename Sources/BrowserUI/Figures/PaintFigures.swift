import LearnCore
import LearnUI
import SwiftUI

/// A lista de pintura: a ordem em que ela sai, o empilhamento e o caminho de volta do clique.
enum PaintFigures: String, FigureGroup {
    case paintOrder = "paint-order"
    case stacking = "stacking-contexts"
    case hitTest = "hit-test-order"

    var body: some View {
        switch self {
        case .paintOrder: PaintOrderFigure()
        case .stacking: StackingFigure()
        case .hitTest: HitTestFigure()
        }
    }
}

/// Um pedaço pintado numa página de 300 px, nos lugares que o motor dá. Os itens de texto vizinhos do mesmo
/// elemento, um por palavra na lista do motor, aparecem juntos.
struct PaintedPiece: Identifiable, Equatable {
    enum Paint: Equatable {
        case background(UInt32)
        case text(String, bold: Bool = false, link: Bool = false)
        /// Um bloco que não pinta nada, mas recebe o clique.
        case nothing
    }

    let id: Int
    let paint: Paint
    let rect: CGRect
    /// Do elemento até a raiz.
    let path: [String]

    static let page = CGSize(width: 300, height: 52)
    static let ascent = 14.0
    var baseline: Double { rect.minY + Self.ascent }
}

/// A página em que o texto de um bloco baixo demais transborda para o bloco seguinte. O teste compara os itens e a
/// ordem com `paint` e com `hitTest`.
struct PaintedPage {
    let pieces: [PaintedPiece]
    let html: String

    private static let first = "<div style=\"height: 18px; background-color: #ddeeff\">%@<br>%@</div>"

    private static func text(_ id: Int, _ text: String, _ x: Double, _ width: Double, line: Int, _ path: [String], bold: Bool = false, link: Bool = false) -> PaintedPiece {
        PaintedPiece(id: id, paint: .text(text, bold: bold, link: link), rect: CGRect(x: x, y: 8 + Double(line) * 18, width: width, height: 18), path: path)
    }

    private static func block(_ id: Int, _ paint: PaintedPiece.Paint, line: Int, _ tag: String) -> PaintedPiece {
        PaintedPiece(id: id, paint: paint, rect: CGRect(x: 8, y: 8 + line * 18, width: 284, height: 18), path: [tag, "body", "html"])
    }

    private static let blocks = [block(0, .background(0xDDEEFF), line: 0, "div")]

    /// Dois blocos de texto, na ordem das duas passadas.
    static func overflow(_ lang: AppLanguage) -> PaintedPage {
        let div = ["div", "body", "html"]
        let texts = lang == .pt
            ? [text(2, "Uma linha", 8, 67.09375, line: 0, div), text(3, "que transborda", 8, 94.6328125, line: 1, div), text(4, "o bloco seguinte", 187.1328125, 104.8671875, line: 1, div)]
            : [text(2, "One line", 8, 54.6484375, line: 0, div), text(3, "that spills over", 8, 94.2109375, line: 1, div), text(4, "the next block", 201.359375, 90.640625, line: 1, div)]
        return PaintedPage(pieces: blocks + [block(1, .background(0xFFCC00), line: 1, "div")] + texts,
                           html: String(format: first, lang.t("One line", "Uma linha"), lang.t("that spills over", "que transborda"))
                               + "<div style=\"background-color: #ffcc00; text-align: right\">\(lang.t("the next block", "o bloco seguinte"))</div>")
    }

    /// Com um link no segundo bloco. Os dois primeiros são os blocos sem fundo, que não pintam e recebem o clique.
    static func link(_ lang: AppLanguage) -> PaintedPage {
        let div = ["div", "body", "html"], p = ["p", "body", "html"]
        let texts = lang == .pt
            ? [text(2, "Uma linha", 8, 67.09375, line: 0, div), text(3, "que transborda", 8, 94.6328125, line: 1, div), text(4, "veja ", 191.1171875, 30.6484375, line: 1, p),
               text(5, "o ", 221.765625, 12, line: 1, ["a"] + p, link: true), text(6, "link", 233.765625, 26.6875, line: 1, ["b", "a"] + p, bold: true, link: true),
               text(7, " aqui", 260.453125, 31.546875, line: 1, p)]
            : [text(2, "One line", 8, 54.6484375, line: 0, div), text(3, "that spills over", 8, 94.2109375, line: 1, div), text(4, "see ", 185.8046875, 24.4296875, line: 1, p),
               text(5, "the ", 210.234375, 23.546875, line: 1, ["a"] + p, link: true), text(6, "link", 233.78125, 26.6875, line: 1, ["b", "a"] + p, bold: true, link: true),
               text(7, " here", 260.46875, 31.53125, line: 1, p)]
        return PaintedPage(
            pieces: [PaintedPiece(id: -2, paint: .nothing, rect: CGRect(origin: .zero, size: PaintedPiece.page), path: ["html"]),
                     PaintedPiece(id: -1, paint: .nothing, rect: CGRect(x: 8, y: 8, width: 284, height: 36), path: ["body", "html"])]
                + blocks + [block(1, .background(0xFFCC00), line: 1, "p")] + texts,
            html: String(format: first, lang.t("One line", "Uma linha"), lang.t("that spills over", "que transborda"))
                + "<p style=\"background-color: #ffcc00; margin: 0; text-align: right\">\(lang.t("see", "veja")) <a href=\"b.html\">\(lang.t("the", "o")) <b>link</b></a> \(lang.t("here", "aqui"))</p>")
    }

    /// Cada bloco inteiro antes do seguinte, o que nenhum navegador faz.
    static let blockByBlock = [0, 2, 3, 1, 4]

    /// O índice do pedaço de cima sob o pixel, do último para o primeiro. O pixel é um quadrado de 1 por 1.
    func hit(_ x: Int, _ y: Int) -> Int {
        let pixel = CGRect(x: x, y: y, width: 1, height: 1)
        return pieces.lastIndex { $0.rect.minX < pixel.maxX && pixel.minX < $0.rect.maxX && $0.rect.minY < pixel.maxY && pixel.minY < $0.rect.maxY } ?? 0
    }
}

/// Um pedaço pintado, na escala do desenho.
private struct PieceInk: View {
    let piece: PaintedPiece
    let zoom: CGFloat

    var body: some View {
        switch piece.paint {
        case .background(let color): Rectangle().fill(Color(hex: color))
        case .nothing: Color.clear
        case .text(let text, let bold, let link):
            // O quadro é a altura da fonte, com a linha de base a 14 do topo.
            PageBoard(piece.rect.width * zoom, piece.rect.height * zoom) {
                PageText(text: text, size: 16 * zoom, bold: bold, color: link ? Color(hex: 0x0000EE) : .black)
                    .pinned(0, PaintedPiece.ascent * zoom, baseline: true)
            }
        }
    }
}

/// Um item da lista: o que ele é, com a amostra dele.
private struct PieceRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    enum Mark { case none, lit, hit, missed, covered }

    let number: Int?
    let piece: PaintedPiece
    var mark = Mark.none
    var title: String?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        HStack(spacing: 8) {
            if let number { PageLabel("\(number)", color: Theme.tertiary, size: 11, strong: true, mono: true).frame(width: 14 * scale.figureScale) }
            swatch.frame(width: 22 * scale.figureScale, height: 15 * scale.figureScale)
            Text(verbatim: title ?? name)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: bright ? .semibold : .regular))
                .foregroundStyle(mark == .missed || mark == .covered ? Theme.tertiary : Theme.text)
                .strikethrough(mark == .missed || mark == .covered, color: Theme.tertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            switch mark {
            case .hit: Image(systemName: "checkmark").foregroundStyle(EngineInk.click)
            case .covered: Image(systemName: "eye.slash").foregroundStyle(Theme.fail)
            default: EmptyView()
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background((bright ? EngineInk.click : Theme.text).opacity(bright ? 0.16 : 0.05), in: shape)
        .overlay(shape.strokeBorder(bright ? EngineInk.click : Theme.hairline, lineWidth: bright ? 1.5 : 1))
    }

    private var bright: Bool { mark == .lit || mark == .hit }

    @ViewBuilder private var swatch: some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        switch piece.paint {
        case .background(let color): shape.fill(Color(hex: color)).overlay(shape.strokeBorder(Color.black.opacity(0.25)))
        case .nothing: shape.strokeBorder(Theme.tertiary, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
        case .text: Text(verbatim: "T").font(.custom("Times-Bold", fixedSize: 14 * scale.figureScale)).foregroundStyle(EngineInk.paint)
        }
    }

    private var name: String {
        switch piece.paint {
        case .background: lang.t("\(piece.path[0]) background", "fundo do \(piece.path[0])")
        case .nothing: lang.t("\(piece.path[0]), no background", "\(piece.path[0]), sem fundo")
        case .text(let text, _, _): "“\(text.trimmingCharacters(in: .whitespaces))”"
        }
    }
}

/// A página de um lado e a lista do outro; em tela estreita, a lista embaixo.
private struct PageBesideList<Page: View, List: View>: View {
    @Environment(\.textScale) private var scale
    let columns: Int
    @ViewBuilder let page: (CGFloat) -> Page
    @ViewBuilder let list: () -> List

    var body: some View {
        FigureWidth { width in
            let side = 216 * scale.figureScale
            if width > side + 380 {
                HStack(alignment: .top, spacing: 24) {
                    page(min((width - side - 24) / 300, 1.6))
                    VStack(spacing: 4) { list() }.frame(width: side)
                }
            } else {
                VStack(spacing: 14) {
                    page(min(width / 300, 1.6))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 4) { list() }
                }
            }
        }
    }
}

// MARK: - A ordem da pintura

private struct PaintOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var twoPasses = true

    var body: some View {
        let page = PaintedPage.overflow(lang)
        let order = twoPasses ? page.pieces : PaintedPage.blockByBlock.map { page.pieces[$0] }
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Order", "Ordem"), selection: $twoPasses, options: [
                (true, lang.t("two passes", "duas passadas")), (false, lang.t("one block at a time", "um bloco de cada vez")),
            ])
            FigureSteps(notes: twoPasses ? passes : blocks, start: 4, pace: .milliseconds(1900)) { step in
                PageBesideList(columns: 1) { zoom in
                    PageBoard(300 * zoom, 52 * zoom) {
                        ForEach(order.prefix(step + 1)) { piece in
                            PieceInk(piece: piece, zoom: zoom)
                                .transition(.opacity.combined(with: .scale(scale: 1.08)))
                                .pinned(piece.rect.scaled(zoom))
                        }
                        Rectangle().strokeBorder(EngineInk.click, lineWidth: 2)
                            .pinned(order[step].rect.scaled(zoom).insetBy(dx: -3, dy: -2))
                    }
                    .pagePaper()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("The page with \(step + 1) of 5 items drawn", "A página com \(step + 1) dos 5 itens desenhados"))
                } list: {
                    ForEach(Array(order.enumerated()), id: \.element.id) { index, piece in
                        PieceRow(number: index + 1, piece: piece, mark: index == step ? .lit : covered(piece, step) ? .covered : .none,
                                 title: piece.id < 2 ? lang.t("background of block \(piece.id + 1)", "fundo do \(piece.id + 1)º bloco") : nil)
                            .opacity(index <= step ? 1 : 0.4)
                    }
                }
            }
            .id(twoPasses)
        }
    }

    /// O texto que o fundo do segundo bloco apaga quando vem depois dele.
    private func covered(_ piece: PaintedPiece, _ step: Int) -> Bool { !twoPasses && piece.id == 3 && step >= 3 }

    private var passes: [String] {
        [
            lang.t("**First pass**, backgrounds and borders: the first block.", "**Primeira passada**, fundos e bordas: o primeiro bloco."),
            lang.t("Still in the first pass, the background of the second block.", "Ainda na primeira passada, o fundo do segundo bloco."),
            lang.t("**Second pass**, the text: the first line of the first block.", "**Segunda passada**, os textos: a primeira linha do primeiro bloco."),
            lang.t("The line that does not fit in its block lands on top of the yellow background.", "A linha que não cabe no bloco dela cai por cima do fundo amarelo."),
            lang.t("The text of the second block. Everything can be read.", "O texto do segundo bloco. Dá para ler tudo."),
        ]
    }

    private var blocks: [String] {
        [
            lang.t("The background of the first block.", "O fundo do primeiro bloco."),
            lang.t("Its first line.", "A primeira linha dele."),
            lang.t("Its second line, which sticks out below.", "A segunda linha dele, que sobra para baixo."),
            lang.t("The background of the second block comes last and **covers** the line that was there.", "O fundo do segundo bloco vem depois e **cobre** a linha que já estava ali."),
            lang.t("The text of the second block. The line that overflowed is gone.", "O texto do segundo bloco. A linha que transbordava sumiu."),
        ]
    }
}

private extension CGRect {
    func scaled(_ k: CGFloat) -> CGRect { CGRect(x: minX * k, y: minY * k, width: width * k, height: height * k) }
}

// MARK: - O clique

private struct HitTestFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var point = CGPoint(x: 245, y: 36)

    var body: some View {
        let page = PaintedPage.link(lang)
        let hit = page.hit(Int(point.x), Int(point.y))
        let piece = page.pieces[hit]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Point", "Ponto"), selection: $point, options: [
                (CGPoint(x: 245, y: 36), "link"), (CGPoint(x: 70, y: 36), lang.t("spilled text", "texto que transborda")),
                (CGPoint(x: 150, y: 36), lang.t("yellow", "amarelo")), (CGPoint(x: 4, y: 4), lang.t("margin", "margem")),
            ])
            PageBesideList(columns: 2) { zoom in
                VStack(alignment: .leading, spacing: 12) {
                    paper(page, piece, zoom)
                    climb(piece)
                    FigureNote(note(page, hit), reserving: page.pieces.indices.map { note(page, $0) }).frame(width: 300 * zoom, alignment: .leading)
                }
            } list: {
                ForEach(page.pieces.indices.reversed(), id: \.self) { index in
                    PieceRow(number: nil, piece: page.pieces[index], mark: index == hit ? .hit : index > hit ? .missed : .none)
                        .opacity(index < hit ? 0.45 : 1)
                }
            }
            .animation(still ? nil : .smooth(duration: 0.25), value: hit)
        }
    }

    private func paper(_ page: PaintedPage, _ piece: PaintedPiece, _ zoom: CGFloat) -> some View {
        PageBoard(300 * zoom, 52 * zoom) {
            ForEach(page.pieces) { PieceInk(piece: $0, zoom: zoom).pinned($0.rect.scaled(zoom)) }
            Rectangle().strokeBorder(EngineInk.click, lineWidth: 2).pinned(piece.rect.scaled(zoom))
            Image(systemName: "cursorarrow").font(.system(size: 19, weight: .medium)).foregroundStyle(.black)
                .shadow(color: .white, radius: 1).shadow(color: .white, radius: 1)
                .pinned(point.x * zoom - 4, point.y * zoom - 3)
        }
        .pagePaper()
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
            point = CGPoint(x: min(max((drag.location.x / zoom).rounded(.down), 0), 299), y: min(max((drag.location.y / zoom).rounded(.down), 0), 51))
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The page, with the pointer at \(Int(point.x)), \(Int(point.y))", "A página, com o ponteiro em \(Int(point.x)), \(Int(point.y))"))
    }

    /// Do elemento acertado até a raiz, com a parada no primeiro `a`.
    private func climb(_ piece: PaintedPiece) -> some View {
        let stop = piece.path.firstIndex(of: "a")
        return HStack(spacing: 4) {
            ForEach(piece.path.indices, id: \.self) { index in
                if index > 0 { Image(systemName: "chevron.right").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(Theme.tertiary) }
                PageLabel(piece.path[index], color: index == stop ? EngineInk.click : Theme.text, size: 12.5, strong: true, mono: true)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background((index == stop ? EngineInk.click : EngineInk.html).opacity(0.16), in: Capsule())
                    .overlay(Capsule().strokeBorder(index == stop ? EngineInk.click : EngineInk.html.opacity(0.5)))
                    .opacity(stop.map { index <= $0 } ?? true ? 1 : 0.4)
            }
            PageLabel(stop == nil ? lang.t("no link", "nenhum link") : "b.html", color: stop == nil ? Theme.tertiary : EngineInk.click, size: 12, strong: true).padding(.leading, 6)
        }
        .frame(minHeight: 26 * scale.figureScale)
    }

    private func note(_ page: PaintedPage, _ hit: Int) -> String {
        let piece = page.pieces[hit], tries = page.pieces.count - hit
        let asked = lang.t("The walk stopped at item \(tries), and the click belongs to `\(piece.path[0])`.", "A busca parou no \(tries)º item, e o clique é do `\(piece.path[0])`.")
        switch piece.id {
        case 3: return asked + lang.t(" The text is above the yellow background, although it belongs to the block before.", " O texto está por cima do fundo amarelo, embora seja do bloco anterior.")
        case 5, 6: return asked + lang.t(" Climbing the parents, the first `a` gives the link.", " Subindo pelos pais, o primeiro `a` dá o link.")
        case -2: return asked + lang.t(" The margin of the `body` belongs to no box.", " A margem do `body` não é de caixa nenhuma.")
        default: return asked
        }
    }
}
