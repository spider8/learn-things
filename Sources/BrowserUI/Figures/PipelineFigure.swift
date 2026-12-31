import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The reading's page and what each stage of the reference engine gets out of it, in an 800 px window.
nonisolated enum HelloPage {
    static let html = "<!doctype html>\n<style>p { color: navy }</style>\n<p>Hello, <b>world</b>!</p>"
    static let css = "p { color: navy }"
    static let helloX = 8.0
    static let helloWidth = 43.546875
    static let worldX = 51.546875
    static let baseline = 30
}

nonisolated enum HelloStage: Int, CaseIterable {
    case url, bytes, characters, tokens, tree, cssText, rules, style, boxes, layout, list, pixels, hit, link
}

/// A piece of the example page and what it is at each stage. Where it is nothing, there are no lines.
nonisolated enum HelloPiece: Int, CaseIterable {
    case style, paragraph, text, bold, html

    struct Line {
        let text: String
        /// Whether the line belongs to the piece, and not to what surrounds it.
        let own: Bool

        init(_ text: String, own: Bool = true) {
            self.text = text
            self.own = own
        }
    }

    /// How the piece is written in the page. `<html>` isn't.
    var source: String {
        switch self {
        case .style: "<style>"
        case .paragraph: "<p>"
        case .text: "Hello, "
        case .bold: "<b>"
        case .html: "<html>"
        }
    }

    var name: String { self == .text ? "\"Hello, \"" : source }

    /// Where to click to find the piece, when that is possible.
    var click: (x: Int, y: Int)? {
        switch self {
        case .paragraph: (20, 26)
        case .bold: (70, 26)
        case .html: (400, 300)
        case .style, .text: nil
        }
    }

    func lines(at stage: HelloStage, _ lang: AppLanguage) -> [Line] {
        func around(_ text: String) -> Line { Line(text, own: false) }
        switch stage {
        case .url, .link, .pixels: return []
        case .bytes: return self == .html ? [] : [Line(source.utf8.map { String(format: "%02X", $0) }.joined(separator: " "))]
        case .characters: return self == .html ? [] : [Line(self == .text ? name : source)]
        case .hit: return click.map { [around("x \($0.x)  y \($0.y)"), Line(source)] } ?? []
        case .cssText: return self == .style ? [Line(HelloPage.css)] : []
        default: break
        }
        let x = { (value: Double) in shortNumber(value, lang) }
        switch (self, stage) {
        case (.style, .tokens): return [Line("<style>"), Line("\"\(HelloPage.css)\""), Line("</style>")]
        case (.style, .tree): return [around("<html>"), around("  <head>"), Line("    <style>")]
        case (.style, .rules): return [Line("p"), Line("  color: navy")]
        case (.style, .style): return [Line("style"), Line("  display: none")]

        case (.paragraph, .tokens): return [Line("<p>"), around("…"), Line("</p>")]
        case (.paragraph, .tree): return [around("<html>"), around("  <body>"), Line("    <p>")]
        case (.paragraph, .rules): return [Line("p"), Line("  color: navy")]
        case (.paragraph, .style): return [Line("p"), Line("  color: navy"), Line("  margin-top: 16px")]
        case (.paragraph, .boxes): return [around("block body"), Line("  block p")]
        case (.paragraph, .layout): return [Line("x 8  y 16"), Line("784 × 18 px")]

        case (.text, .tokens): return [Line(name)]
        case (.text, .tree): return [around("<p>"), Line("  " + name)]
        case (.text, .boxes): return [around("block p"), Line("  text " + name)]
        case (.text, .layout): return [Line("x \(x(HelloPage.helloX))"), Line("\(x(HelloPage.helloWidth)) px")]
        case (.text, .list): return [Line(lang.t("draw", "desenhe") + " " + name), Line("x \(x(HelloPage.helloX))  y \(HelloPage.baseline)"), Line(lang.t("navy", "azul-marinho"))]

        case (.bold, .tokens): return [Line("<b>"), around("\"world\""), Line("</b>")]
        case (.bold, .tree): return [around("<p>"), Line("  <b>"), around("    \"world\"")]
        case (.bold, .rules): return [Line("b, strong"), Line(" font-weight: bolder")]
        case (.bold, .style): return [Line("b"), Line("  color: navy"), Line("  font-weight: 700")]
        case (.bold, .boxes): return [around("block p"), Line("  inline b")]
        case (.bold, .layout): return [Line("x \(x(HelloPage.worldX))  y 16"), Line("40 × 18 px")]
        case (.bold, .list): return [Line(lang.t("draw", "desenhe") + " \"world\""), Line("x \(x(HelloPage.worldX))  y \(HelloPage.baseline)"), Line(lang.t("bold navy", "negrito azul-marinho"))]

        case (.html, .tree): return [Line("<html>"), around("  <head>"), around("  <body>")]
        case (.html, .rules): return [Line("html, body, …"), Line("  display: block")]
        case (.html, .style): return [Line("html"), Line("  display: block"), Line("  font-size: 16px")]
        case (.html, .boxes): return [Line("block html"), around("  block body")]
        case (.html, .layout): return [Line("x 0  y 0"), Line("800 × 50 px")]
        default: return []
        }
    }

    func exists(at stage: HelloStage) -> Bool {
        stage == .pixels ? self == .text || self == .bold : !lines(at: stage, .en).isEmpty
    }

    /// The stops for someone following the piece: where it is something, and where it is missing
    /// for a reason worth telling.
    func stops(_ lang: AppLanguage) -> [(stage: HelloStage, note: String)] {
        switch self {
        case .style: [
            (.bytes, lang.t("`<style>` arrives from the network as seven numbers.", "O `<style>` chega da rede como sete números.")),
            (.characters, lang.t("Decoded, they are seven characters like any others.", "Decodificados, são sete caracteres como quaisquer outros.")),
            (.tokens, lang.t("A start tag, a text and an end tag. To the tokenizer, the CSS is only text.", "Uma tag de início, um texto e uma tag de fim. Para o tokenizador, o CSS é só texto.")),
            (.tree, lang.t("The element goes into the `head`, which nobody wrote.", "O elemento vai para o `head`, que ninguém escreveu.")),
            (.cssText, lang.t("The text inside it leaves the tree and starts down another path.", "O texto de dentro dele sai da árvore e começa outro caminho.")),
            (.rules, lang.t("It became a rule, with a selector and a declaration.", "Ele virou uma regra, com um seletor e uma declaração.")),
            (.style, lang.t("The browser's own sheet hides the element: `display: none`.", "A folha do navegador esconde o elemento: `display: none`.")),
            (.boxes, lang.t("It is not displayed, so it has no box, no position and no paint. All that is left of it is what its rule did to others.",
                            "Sem ser exibido, ele não tem caixa, nem posição, nem tinta. O que sobra dele é o que a regra fez nos outros.")),
        ]
        case .paragraph: [
            (.bytes, lang.t("`<p>` is three bytes.", "O `<p>` são três bytes.")),
            (.characters, lang.t("Decoded, they are `<`, `p` and `>`.", "Decodificados, são `<`, `p` e `>`.")),
            (.tokens, lang.t("A start tag and an end tag. The tokenizer does not know that one closes the other.", "Uma tag de início e uma de fim. O tokenizador não sabe que uma fecha a outra.")),
            (.tree, lang.t("The two tags became a single node, inside a `body` nobody wrote.", "As duas tags viraram um nó só, dentro de um `body` que ninguém escreveu.")),
            (.rules, lang.t("The page's rule is about it: the selector is `p`.", "A regra da página fala dele: o seletor é `p`.")),
            (.style, lang.t("The color comes from the page's sheet. The margin comes from the browser's: `1em` of a 16px font.", "A cor vem da folha da página. A margem, da folha do navegador: `1em` de uma fonte de 16px.")),
            (.boxes, lang.t("A block, inside the block of the `body`.", "Um bloco, dentro do bloco do `body`.")),
            (.layout, lang.t("It starts at x 8, the margin of the `body`, and is 784px wide: the window's 800 minus both margins.", "Ele começa em x 8, a margem do `body`, e tem 784px de largura: os 800 da janela menos as duas margens.")),
            (.list, lang.t("With no background and no border, the `p` adds nothing to the list. It is its texts that get painted.", "Sem fundo e sem borda, o `p` não põe nada na lista. Quem se pinta são os textos dele.")),
            (.hit, lang.t("A click on `Hello,` returns the `p`, the deepest element at that point.", "Um clique em cima de `Hello,` devolve o `p`, o elemento mais fundo daquele ponto.")),
        ]
        case .text: [
            (.bytes, lang.t("Seven bytes, counting the space at the end, which is `20`.", "Sete bytes, contando o espaço do fim, que é o `20`.")),
            (.characters, lang.t("Seven characters, and none of them is a `<`.", "Sete caracteres, e nenhum deles é um `<`.")),
            (.tokens, lang.t("One text token. It ends where the `<` of `<b>` shows up.", "Um token de texto. Ele termina onde aparece o `<` do `<b>`.")),
            (.tree, lang.t("A text node, child of the `p`. Texts never have children.", "Um nó de texto, filho do `p`. Um texto nunca tem filhos.")),
            (.style, lang.t("A text has no style of its own. It uses its parent's: navy, 16px Times.", "Um texto não tem estilo próprio. Ele usa o do pai: azul-marinho, Times de 16px.")),
            (.boxes, lang.t("A text box, inside the block of the `p`.", "Uma caixa de texto, dentro do bloco do `p`.")),
            (.layout, lang.t("It starts at the left edge of the `p`. Its width is measured in the font's table.", "Ele começa na borda esquerda do `p`. A largura é medida na tabela da fonte.")),
            (.list, lang.t("The first item of the display list. The y is the baseline, where the letters stand.", "O primeiro item da lista de pintura. O y é a linha de base, onde as letras se apoiam.")),
            (.pixels, lang.t("The letters reach the screen.", "As letras chegam à tela.")),
            (.hit, lang.t("A click here returns the `p`: the hit test only answers with elements.", "Um clique aqui devolve o `p`: o teste de clique só responde com elementos.")),
        ]
        case .bold: [
            (.bytes, lang.t("`<b>` is three bytes.", "O `<b>` são três bytes.")),
            (.characters, lang.t("Decoded, they are `<`, `b` and `>`.", "Decodificados, são `<`, `b` e `>`.")),
            (.tokens, lang.t("The start, the text and the end are three tokens in a row.", "O começo, o texto e o fim são três tokens em fila.")),
            (.tree, lang.t("Its node sits inside the `p`, between two texts, and holds `world`.", "O nó dele fica dentro do `p`, entre dois textos, e guarda o `world`.")),
            (.rules, lang.t("The page says nothing about `b`. The browser's own sheet does.", "A página não diz nada sobre o `b`. Quem diz é a folha do navegador.")),
            (.style, lang.t("The color is inherited from the `p`. Over a parent of weight 400, `bolder` becomes 700.", "A cor é herdada do `p`. O `bolder`, sobre um pai de peso 400, vira 700.")),
            (.boxes, lang.t("An inline box: it runs along the line of the `p` without breaking it.", "Uma caixa em linha: ela corre na linha do `p` sem quebrá-la.")),
            (.layout, lang.t("It starts where `Hello, ` ends, and is as wide as `world` in bold.", "Ele começa onde o `Hello, ` termina, e tem a largura do `world` em negrito.")),
            (.list, lang.t("The `b` does not paint itself. What goes on the list is `world`, with the weight and color of the `b`.", "O `b` não pinta a si mesmo. Quem entra na lista é o `world`, com o peso e a cor do `b`.")),
            (.pixels, lang.t("The bold reaches the screen.", "O negrito chega à tela.")),
            (.hit, lang.t("The click falls inside it. If it were in a link, the next URL would come from here.", "O clique cai dentro dele. Se ele estivesse num link, a próxima URL sairia daqui.")),
        ]
        case .html: [
            (.tokens, lang.t("Nobody wrote `<html>`. It is not in the bytes, nor in the characters, nor in the tokens.", "Ninguém escreveu `<html>`. Ele não está nos bytes, nem nos caracteres, nem nos tokens.")),
            (.tree, lang.t("The tree builder creates it on seeing the first token that needs it, the `<style>`.", "O construtor da árvore o cria ao ver o primeiro token que precisa dele, o `<style>`.")),
            (.rules, lang.t("The page says nothing about it. The browser's own sheet does.", "A página não diz nada sobre ele. Quem diz é a folha do navegador.")),
            (.style, lang.t("The font size is what everyone inherits when nobody asks for another.", "O tamanho da fonte é o que todos herdam quando ninguém pede outro.")),
            (.boxes, lang.t("It is the root: every other box is inside it.", "Ele é a raiz: todas as outras caixas ficam dentro dele.")),
            (.layout, lang.t("As wide as the window, and as tall as what is inside.", "Da largura da janela, e da altura do que tem dentro.")),
            (.list, lang.t("With no background and no border, it paints nothing.", "Sem fundo e sem borda, ele não pinta nada.")),
            (.hit, lang.t("A click on the empty part of the window returns the `html`: there is nothing deeper there.", "Um clique no vazio da janela devolve o `html`: não há nada mais fundo ali.")),
        ]
        }
    }
}

struct PipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var piece: HelloPiece?

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                PartLabel(lang.t("Follow", "Siga"))
                FigurePicker(label: lang.t("Follow", "Siga"), selection: $piece,
                             options: [(nil, lang.t("everything", "tudo"))] + HelloPiece.allCases.map { ($0, $0.name) })
            }
            if let piece {
                let stops = piece.stops(lang)
                FigureSteps(notes: stops.map(\.note), pace: .milliseconds(2200)) { step in
                    PipelineFollow(piece: piece, before: step > 0 ? stops[step - 1].stage : nil, now: stops[step].stage)
                }
                .id(piece)
            } else {
                PipelineStages()
            }
        }
    }
}

/// A stage: the verb, what it produces, and how that looks on the example page.
private struct Stage: Identifiable {
    let id: HelloStage
    let verb: String
    let product: String
    let tint: Color
    let overview: [String]

    static func all(_ lang: AppLanguage) -> [Stage] {
        let bytes = HelloPage.html.utf8.prefix(5).map { String(format: "%02X", $0) }.joined(separator: " ")
        let texts = { (piece: HelloPiece, stage: HelloStage) in piece.lines(at: stage, lang).map(\.text) }
        return [
            Stage(id: .url, verb: lang.t("you type", "você digita"), product: "URL", tint: EngineInk.fetch, overview: ["http://example.com/"]),
            Stage(id: .bytes, verb: lang.t("fetch", "busca"), product: "bytes", tint: EngineInk.fetch, overview: [bytes + " …"]),
            Stage(id: .characters, verb: lang.t("decode", "decodifica"), product: lang.t("characters", "caracteres"), tint: EngineInk.html, overview: ["<!doctype html> …"]),
            Stage(id: .tokens, verb: lang.t("tokenize", "tokeniza"), product: "tokens", tint: EngineInk.html, overview: ["<p>", "\"Hello, \"", "<b>", "…"]),
            Stage(id: .tree, verb: lang.t("build", "monta"), product: lang.t("DOM tree", "árvore DOM"), tint: EngineInk.html, overview: ["<p>", "  \"Hello, \"", "  <b>", "  …"]),
            Stage(id: .cssText, verb: "<style>", product: lang.t("CSS text", "texto CSS"), tint: EngineInk.css, overview: [HelloPage.css]),
            Stage(id: .rules, verb: lang.t("parse", "analisa"), product: lang.t("rules", "regras"), tint: EngineInk.css, overview: texts(.style, .rules)),
            Stage(id: .style, verb: lang.t("match and cascade", "seletores e cascata"), product: lang.t("a style per element", "um estilo por elemento"),
                  tint: EngineInk.css, overview: texts(.bold, .style)),
            Stage(id: .boxes, verb: lang.t("boxes", "caixas"), product: lang.t("box tree", "árvore de caixas"), tint: EngineInk.layout,
                  overview: ["block p", "  text \"Hello, \"", "  inline b", "  …"]),
            Stage(id: .layout, verb: "layout", product: lang.t("positions and lines", "posições e linhas"), tint: EngineInk.layout,
                  overview: ["\"Hello, \" x \(shortNumber(HelloPage.helloX, lang))", "\"world\"   x \(shortNumber(HelloPage.worldX, lang))"]),
            Stage(id: .list, verb: lang.t("paint", "pinta"), product: lang.t("display list", "lista de pintura"), tint: EngineInk.paint, overview: texts(.bold, .list)),
            Stage(id: .pixels, verb: lang.t("draw", "desenha"), product: "pixels", tint: EngineInk.paint, overview: []),
            Stage(id: .hit, verb: lang.t("hit test", "teste de clique"), product: lang.t("element", "elemento"), tint: EngineInk.click, overview: texts(.bold, .hit)),
            Stage(id: .link, verb: "link", product: lang.t("the next URL", "a próxima URL"), tint: EngineInk.click, overview: []),
        ]
    }
}

/// The whole path, with a sample at each stage.
private struct PipelineStages: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let stages = Stage.all(lang)
        ViewThatFits(in: .horizontal) {
            rows(stages).fixedSize()
            column(stages)
        }
    }

    /// Three stages per row, like text: the arrow that opens a row comes from the end of the one
    /// above. The tree and the rules are the two inputs of style, and so the tree goes down to it.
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
                    StageVerb(stage: stage)
                    FigureArrow()
                }
                .multilineTextAlignment(.center)
                .frame(width: 74 * s)
                tile(stage) {
                    VStack(alignment: .leading, spacing: 6) {
                        FigureTitle(stage.product, color: stage.tint)
                        StageSample(stage: stage, piece: nil)
                    }
                }
                .frame(width: 172 * s)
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
                    StageVerb(stage: stage)
                    if stage.id == .style { FigureNote(lang.t("with the DOM tree", "com a árvore DOM")) }
                }
                tile(stage) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        FigureTitle(stage.product, color: stage.tint)
                        Spacer(minLength: 0)
                        StageSample(stage: stage, piece: nil).frame(width: 148 * scale.figureScale, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 420 * scale.figureScale)
    }

    private func tile(_ stage: Stage, @ViewBuilder content: () -> some View) -> some View {
        FigureTile(tint: stage.tint, content: content).accessibilityElement(children: .combine)
    }
}

/// A piece being followed: the map of the stages, with the step's one highlighted, and what the
/// piece was before next to what it became. The whole path, with the samples, is over a thousand
/// points tall in the reading column, and the button that advances the step was far from the stage
/// it highlights.
private struct PipelineFollow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let piece: HelloPiece
    let before: HelloStage?
    let now: HelloStage

    var body: some View {
        let stages = Stage.all(lang)
        VStack(spacing: 16) {
            FlowLayout(spacing: 6) {
                ForEach(stages) { chip($0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.t("Stage \(now.rawValue + 1) of \(stages.count): \(stages[now.rawValue].product)",
                                       "Etapa \(now.rawValue + 1) de \(stages.count): \(stages[now.rawValue].product)"))
            HStack(spacing: 6) {
                if let before { tile(stages[before.rawValue]) } else { source }
                VStack(spacing: 3) {
                    StageVerb(stage: stages[now.rawValue])
                    FigureArrow()
                }
                .multilineTextAlignment(.center)
                .frame(width: 74 * scale.figureScale)
                tile(stages[now.rawValue], current: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 560 * scale.figureScale)
        }
    }

    private func chip(_ stage: Stage) -> some View {
        let here = stage.id == now, shape = Capsule()
        return Text(stage.product)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: here ? .bold : .medium))
            .foregroundStyle(here ? Theme.text : piece.exists(at: stage.id) ? stage.tint : Theme.tertiary)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(stage.tint.opacity(here ? 0.25 : 0), in: shape)
            .overlay(shape.strokeBorder(piece.exists(at: stage.id) || here ? stage.tint : Theme.hairline,
                                        style: StrokeStyle(lineWidth: here ? 2 : 1, dash: piece.exists(at: stage.id) ? [] : [3, 3])))
    }

    /// Before the first stage, the piece is what is written in the page.
    private var source: some View {
        box(Theme.secondary) {
            FigureTitle(lang.t("in the page", "na página"), color: Theme.secondary)
            StageLines(lines: piece == .html ? [] : [HelloPiece.Line(piece == .text ? piece.name : piece.source)], own: true)
        }
    }

    private func tile(_ stage: Stage, current: Bool = false) -> some View {
        box(stage.tint) {
            FigureTitle(stage.product, color: stage.tint)
            if piece.exists(at: stage.id) {
                StageSample(stage: stage, piece: piece)
            } else {
                FigureNote(lang.t("nothing of it", "nada dele"))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(stage.tint, lineWidth: 2.4)
                .opacity(current ? 1 : 0)
        }
        .opacity(current ? 1 : 0.75)
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    private func box(_ tint: Color, @ViewBuilder content: () -> some View) -> some View {
        FigureTile(tint: tint) {
            VStack(alignment: .leading, spacing: 6) { content() }
                // The largest piece has three lines: the height doesn't change from one step to the next.
                .frame(minHeight: 72 * scale.figureScale, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct StageVerb: View {
    @Environment(\.textScale) private var scale
    let stage: Stage

    var body: some View {
        Text(stage.verb)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: stage.verb.hasPrefix("<") ? .monospaced : .default))
            .foregroundStyle(stage.tint)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// How the example page, or a piece of it, looks at a stage.
private struct StageSample: View {
    @Environment(\.appLanguage) private var lang
    let stage: Stage
    let piece: HelloPiece?

    var body: some View {
        switch stage.id {
        case .pixels: PagePixels(piece: piece)
        case .link: FigureNote(lang.t("if the element is inside a link", "se o elemento está dentro de um link"))
        default: StageLines(lines: piece?.lines(at: stage.id, lang) ?? stage.overview.map { HelloPiece.Line($0) }, own: piece != nil)
        }
    }
}

private struct StageLines: View {
    @Environment(\.textScale) private var scale
    let lines: [HelloPiece.Line]
    /// Whether the piece's lines are in bold, set apart from those around them.
    let own: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line.text)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: own && line.own ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(line.own ? Theme.text : Theme.secondary)
                    .fixedSize()
            }
        }
    }
}

/// The finished page, in its own colors. With nothing to follow, the pointer rests on `world`.
private struct PagePixels: View {
    @Environment(\.textScale) private var scale
    let piece: HelloPiece?

    var body: some View {
        let size = 16 * scale.figureScale
        HStack(spacing: 0) {
            Text("Hello, ").font(.custom("Times", fixedSize: size)).opacity(piece == .bold ? 0.3 : 1)
            Text("world").font(.custom("Times", fixedSize: size).bold()).opacity(piece == .text ? 0.3 : 1)
                .overlay(alignment: .bottomTrailing) {
                    if piece == nil {
                        Image(systemName: "cursorarrow")
                            .font(.system(size: size * 0.9))
                            .foregroundStyle(.black, .white)
                            .offset(x: -size * 0.8, y: size * 0.65)
                    }
                }
            Text("!").font(.custom("Times", fixedSize: size)).opacity(piece == nil ? 1 : 0.3)
        }
        .foregroundStyle(Color(hex: 0x000080))
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .background(.white, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(Theme.hairline))
    }
}

/// From the DOM tree, on the left, down to style on the row below.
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
