import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum MarkupFigures: String, FigureGroup {
    case urlToPixel = "url-to-pixel"
    case forgivingTree = "forgiving-tree"

    var body: some View {
        switch self {
        case .urlToPixel: PipelineFigure()
        case .forgivingTree: ForgivingTreeFigure()
        }
    }
}

/// A página da leitura e o que cada etapa do motor de referência tira dela, numa janela de 800 px.
enum HelloPage {
    static let html = "<!doctype html>\n<style>p { color: navy }</style>\n<p>Hello, <b>world</b>!</p>"
    static let tokens = ["<p>", "\"Hello, \"", "<b>"]
    static let tree = ["<p>", "  \"Hello, \"", "  <b>"]
    static let css = "p { color: navy }"
    static let boxes = ["block p", "  text \"Hello, \"", "  inline b"]
    static let helloX = 8.0
    static let worldX = 51.546875
    static let baseline = 30
    static let click = (x: 70, y: 26)
}

/// A página com um `</p>` sobrando e a árvore dela, no formato dos testes das peças.
struct ForgivenPage {
    let html: String
    let tree: [String]

    init(_ lang: AppLanguage) {
        let one = lang.t("one", "um"), two = lang.t("two", "dois")
        html = "<p>\(one)<div>\(two)</div></p>"
        tree = ["<html>", "  <head>", "  <body>", "    <p>", "      \"\(one)\"", "    <div>", "      \"\(two)\"", "    <p>"]
    }
}

/// A cor de cada parte do motor. O que é da busca, que o curso não constrói, fica neutro.
private enum EngineInk {
    static let fetch = Theme.secondary
    static let html = TokenPalette.identifier
    static let css = TokenPalette.keyword
    static let layout = TokenPalette.type
    static let paint = TokenPalette.number
    static let click = TokenPalette.op
}

/// Uma etapa: o verbo, o que ela produz e como isso fica na página de exemplo.
private struct Stage: Identifiable {
    enum Sample {
        case lines([String])
        case note(String)
        case pixels
    }

    let id: Int
    let verb: String
    let product: String
    let sample: Sample
    let tint: Color
}

private struct PipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private var stages: [Stage] {
        let bytes = HelloPage.html.utf8.prefix(5).map { String(format: "%02X", $0) }.joined(separator: " ")
        let world = HelloPage.worldX.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: lang.t("en_US", "pt_BR"))))
        let steps: [(String, String, Stage.Sample, Color)] = [
            (lang.t("you type", "você digita"), "URL", .lines(["http://example.com/"]), EngineInk.fetch),
            (lang.t("fetch", "busca"), "bytes", .lines([bytes + " …"]), EngineInk.fetch),
            (lang.t("decode", "decodifica"), lang.t("characters", "caracteres"), .lines(["<!doctype html> …"]), EngineInk.html),
            (lang.t("tokenize", "tokeniza"), "tokens", .lines(HelloPage.tokens + ["…"]), EngineInk.html),
            (lang.t("build", "monta"), lang.t("DOM tree", "árvore DOM"), .lines(HelloPage.tree + ["  …"]), EngineInk.html),
            ("<style>", lang.t("CSS text", "texto CSS"), .lines([HelloPage.css]), EngineInk.css),
            (lang.t("parse", "analisa"), lang.t("rules", "regras"), .lines(["p", "  color: navy"]), EngineInk.css),
            (lang.t("match and cascade", "seletores e cascata"), lang.t("a style per element", "um estilo por elemento"),
             .lines(["b", "  color: navy", "  font-weight: 700"]), EngineInk.css),
            (lang.t("boxes", "caixas"), lang.t("box tree", "árvore de caixas"), .lines(HelloPage.boxes + ["  …"]), EngineInk.layout),
            ("layout", lang.t("positions and lines", "posições e linhas"),
             .lines(["\"Hello, \" x \(Int(HelloPage.helloX))", "\"world\"   x \(world)"]), EngineInk.layout),
            (lang.t("paint", "pinta"), lang.t("display list", "lista de pintura"),
             .lines([lang.t("draw", "desenhe") + " \"world\"", "x \(world)  y \(HelloPage.baseline)", lang.t("bold, navy", "negrito, navy")]), EngineInk.paint),
            (lang.t("draw", "desenha"), "pixels", .pixels, EngineInk.paint),
            (lang.t("hit test", "teste de clique"), lang.t("element", "elemento"), .lines(["<b>"]), EngineInk.click),
            ("link", lang.t("the next URL", "a próxima URL"),
             .note(lang.t("if the element is inside a link", "se o elemento está dentro de um link")), EngineInk.click),
        ]
        return steps.enumerated().map { Stage(id: $0.offset, verb: $0.element.0, product: $0.element.1, sample: $0.element.2, tint: $0.element.3) }
    }

    var body: some View {
        let stages = stages
        ViewThatFits(in: .horizontal) {
            rows(stages).fixedSize()
            column(stages)
        }
    }

    /// Três etapas por linha, como um texto: a seta que abre uma linha vem do fim da de cima. A árvore
    /// e as regras são as duas entradas do estilo, e por isso a árvore desce até ele.
    private func rows(_ stages: [Stage]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            row(stages[0..<3])
            row(stages[3..<5], join: true)
            row(stages[5..<8])
            row(stages[8..<11])
            row(stages[11..<14])
        }
    }

    private func row(_ stages: ArraySlice<Stage>, join: Bool = false) -> some View {
        let s = scale.figureScale
        return HStack(spacing: 0) {
            ForEach(stages) { stage in
                VStack(spacing: 3) {
                    verb(stage)
                    FigureArrow()
                }
                .multilineTextAlignment(.center)
                .frame(width: 74 * s)
                FigureTile(tint: stage.tint) {
                    VStack(alignment: .leading, spacing: 6) {
                        FigureTitle(stage.product, color: stage.tint)
                        sample(stage)
                    }
                }
                .frame(width: 172 * s)
                .accessibilityElement(children: .combine)
            }
            if join {
                TreeElbow(end: 160 * s)
                    .stroke(EngineInk.html, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .padding(.bottom, -8)
                    .frame(width: 246 * s)
                    .accessibilityHidden(true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func column(_ stages: [Stage]) -> some View {
        VStack(spacing: 5) {
            ForEach(stages) { stage in
                HStack(spacing: 6) {
                    FigureArrow(symbol: "arrow.down")
                    verb(stage)
                    if stage.id == 7 { FigureNote(lang.t("with the DOM tree", "com a árvore DOM")) }
                }
                FigureTile(tint: stage.tint) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        FigureTitle(stage.product, color: stage.tint)
                        Spacer(minLength: 0)
                        sample(stage).frame(width: 142 * scale.figureScale, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 420 * scale.figureScale)
    }

    private func verb(_ stage: Stage) -> some View {
        Text(stage.verb)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: stage.verb.hasPrefix("<") ? .monospaced : .default))
            .foregroundStyle(stage.tint)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func sample(_ stage: Stage) -> some View {
        switch stage.sample {
        case .lines(let lines):
            Text(lines.joined(separator: "\n"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize()
        case .note(let text):
            FigureNote(text)
        case .pixels:
            PagePixels()
        }
    }
}

/// A página pronta, nas cores dela, com o ponteiro sobre o `world`.
private struct PagePixels: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let size = 16 * scale.figureScale
        let navy = Color(hex: 0x000080)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Text("Hello, ").font(.custom("Times", fixedSize: size))
                Text("world").font(.custom("Times", fixedSize: size).bold())
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "cursorarrow")
                            .font(.system(size: size * 0.9))
                            .foregroundStyle(.black, .white)
                            .offset(x: -size * 0.8, y: size * 0.65)
                    }
                Text("!").font(.custom("Times", fixedSize: size))
            }
            .foregroundStyle(navy)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 12)
            .background(.white, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(Theme.hairline))
            FigureNote(lang.t("click", "clique") + " x \(HelloPage.click.x), y \(HelloPage.click.y)")
        }
    }
}

/// Da árvore DOM, à esquerda, até o estilo na linha de baixo.
private struct TreeElbow: Shape {
    let end: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + 5, y: rect.midY))
            path.addLine(to: CGPoint(x: end, y: rect.midY))
            path.addLine(to: CGPoint(x: end, y: rect.maxY))
            path.move(to: CGPoint(x: end - 4, y: rect.maxY - 6))
            path.addLine(to: CGPoint(x: end, y: rect.maxY))
            path.addLine(to: CGPoint(x: end + 4, y: rect.maxY - 6))
        }
    }
}

/// O que foi escrito e a árvore que saiu, com o porquê de cada nó que ninguém escreveu.
private struct ForgivingTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let page = ForgivenPage(lang)
        VStack(spacing: 14) {
            source(page.html)
            FigureArrow(symbol: "arrow.down")
            OutlineTree(page.tree.enumerated().map { index, line in
                let title = line.trimmingCharacters(in: .whitespaces)
                return OutlineNode(index, depth: (line.count - title.count) / 2, title, note: note(index), tint: tint(index, title))
            })
        }
    }

    private func source(_ html: String) -> some View {
        let end = "</p>"
        return Text("\(Text(html.dropLast(end.count)))\(Text(end).foregroundStyle(TokenPalette.op))")
            .foregroundStyle(Theme.text)
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .fixedSize()
    }

    private func note(_ index: Int) -> String? {
        switch index {
        case 0...2: lang.t("implied", "implícito")
        case 5: lang.t("closed the `<p>`: they are siblings", "fechou o `<p>`: são irmãos")
        case 7: lang.t("empty, made by the `</p>` at the end", "vazio, criado pelo `</p>` do fim")
        default: nil
        }
    }

    private func tint(_ index: Int, _ title: String) -> Color? {
        switch index {
        case 0...2: nil
        case 7: TokenPalette.op
        default: title.hasPrefix("\"") ? TokenPalette.string : TokenPalette.identifier
        }
    }
}
