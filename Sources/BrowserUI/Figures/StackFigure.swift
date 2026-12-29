import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O construtor da árvore em passos: a fila de tokens, o modo, a pilha e a árvore que cresce.
struct StackFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = 1
    @State private var typed = ""

    nonisolated static func examples(_ lang: AppLanguage) -> [String] {
        let one = lang.t("one", "um"), two = lang.t("two", "dois")
        return [lang.t("Hello", "Olá"), "<p>\(one)<div>\(two)</div></p>", "<li>a<li>b", "<div><p><span>a</div>b", "<span>a<div>b</span>c", "<title>T</title>x"]
    }

    var body: some View {
        let examples = Self.examples(lang)
        let own = !typed.isEmpty
        let page = own ? typed : examples[example]
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                FigurePicker(label: lang.t("Page", "Página"), selection: Binding { own ? -1 : example } set: { example = $0; typed = "" },
                             options: examples.indices.map { ($0, examples[$0]) } + (own ? [(-1, lang.t("yours", "a sua"))] : []))
                SketchField(prompt: lang.t("or type your own", "ou escreva a sua"), text: $typed, limit: 40)
            }
            BuilderSteps(sketch: TreeSketch(page)).id(page)
        }
    }
}

private struct BuilderSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Namespace private var space
    let sketch: TreeSketch

    var body: some View {
        let s = scale.figureScale
        let deepest = sketch.steps.map(\.stack.count).max() ?? 0
        let widest = sketch.steps.indices.max { sketch.steps[$0].nodes.count < sketch.steps[$1].nodes.count } ?? 0
        FigureSteps(notes: sketch.steps.map { $0.note(sketch.tokens, lang) }, tallest: [widest], pace: .milliseconds(1700)) { index in
            let step = sketch.steps[index]
            VStack(spacing: 16) {
                queue(step)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 26) {
                        modes(step)
                        stack(step, deepest: deepest)
                        tree(step).frame(minWidth: 250 * s, alignment: .leading)
                    }
                    .fixedSize()
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top, spacing: 26) {
                            modes(step)
                            stack(step, deepest: deepest)
                        }
                        tree(step)
                    }
                }
            }
        }
    }

    // MARK: a fila de tokens

    private func queue(_ step: TreeSketch.Step) -> some View {
        FlowLayout(spacing: 5) {
            ForEach(0...sketch.tokens.count, id: \.self) { i in
                let here = i == step.token
                Group {
                    if i < sketch.tokens.count {
                        CodeChip(sketch.tokens[i].shown, tint: here ? accent : EngineInk.html, lit: i >= step.token, strong: here)
                    } else {
                        PartLabel(lang.t("end of the page", "fim da página"), tint: here ? accent : Theme.secondary).padding(.vertical, 5)
                    }
                }
                .opacity(i < step.token ? 0.45 : 1)
                .overlay(alignment: .topTrailing) {
                    if here, step.triesAgain {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold))
                            .foregroundStyle(accent, Theme.panel)
                            .offset(x: 6, y: -7)
                            .accessibilityLabel(lang.t("tried again", "tentado de novo"))
                    }
                }
            }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }

    // MARK: o modo

    private func modes(_ step: TreeSketch.Step) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PartLabel(lang.t("Mode", "Modo"))
            VStack(alignment: .leading, spacing: 2) {
                ForEach(TreeSketch.Mode.allCases, id: \.self) { mode in
                    let here = mode == step.mode
                    Text(mode.rawValue)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: here ? .bold : .regular, design: .monospaced))
                        .foregroundStyle(here ? Theme.text : Theme.secondary)
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background {
                            if here {
                                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                                    .fill(accent.opacity(0.26))
                                    .strokeBorder(accent)
                                    .matchedGeometryEffect(id: "mode", in: space)
                            }
                        }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Mode: \(step.mode.rawValue)", "Modo: \(step.mode.rawValue)"))
    }

    // MARK: a pilha

    private func stack(_ step: TreeSketch.Step, deepest: Int) -> some View {
        let s = scale.figureScale
        let row = 27 * s
        return VStack(alignment: .leading, spacing: 6) {
            PartLabel(lang.t("Stack of open elements", "Pilha de abertos"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(step.stack.reversed(), id: \.self) { id in
                    let looked = id == step.cursor
                    let top = id == step.stack.last
                    HStack(spacing: 6) {
                        Text(step.nodes[id]?.shown ?? "")
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                            .frame(width: 92 * s, height: row - 3)
                            .background(tint(id, step).opacity(looked ? 0.32 : 0.15), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(tint(id, step).opacity(looked ? 1 : 0.55), lineWidth: looked ? 1.8 : 1))
                        if looked {
                            Image(systemName: step.barrier ? "shield.fill" : "arrow.down")
                                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold))
                                .foregroundStyle(step.barrier ? Theme.fail : accent)
                                .matchedGeometryEffect(id: "cursor", in: space)
                        } else if top {
                            PartLabel(lang.t("top", "topo"))
                        }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .frame(height: row * CGFloat(max(deepest, 1)), alignment: .bottomLeading)
            Rectangle().fill(Theme.tertiary).frame(width: 92 * s, height: 2)
        }
        .frame(width: 142 * s, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Stack, from the bottom: ", "Pilha, de baixo para cima: ") + step.stack.compactMap { step.nodes[$0]?.tag }.joined(separator: ", "))
    }

    private func tint(_ id: Int, _ step: TreeSketch.Step) -> Color {
        guard id == step.cursor else { return EngineInk.html }
        return step.barrier ? Theme.fail : accent
    }

    // MARK: a árvore

    private func tree(_ step: TreeSketch.Step) -> some View {
        let open = Set(step.stack)
        return VStack(alignment: .leading, spacing: 6) {
            PartLabel(lang.t("Tree: the lit elements are open", "Árvore: os elementos acesos estão abertos"))
            DomTree(TreeSketch.outline(step.nodes).map { node, depth in
                let text = node.tag.isEmpty
                return DomNode(id: node.id, depth: depth, title: node.shown, tint: text ? TokenPalette.string : EngineInk.html,
                               lit: text ? node.id == step.touched : open.contains(node.id), dashed: node.implied, strong: node.id == step.touched)
            }) { node in
                if step.nodes[node.id]?.implied == true { FigureNote(lang.t("implied", "implícito")).fixedSize() }
            }
        }
    }
}

extension TreeSketch.Step {
    func note(_ tokens: [TreeSketch.Token], _ lang: AppLanguage) -> String {
        let now = token < tokens.count ? "`\(tokens[token].shown)`" : lang.t("the end", "o fim")
        let again = lang.t(" The same token is tried again.", " O mesmo token é tentado de novo.")
        switch reason {
        case .makes(let tag):
            return lang.t("In `\(mode.rawValue)`, \(now) needs a `\(tag)` that nobody wrote: the tree makes one.", "Em `\(mode.rawValue)`, \(now) precisa de um `\(tag)` que ninguém escreveu: a árvore cria um.") + (triesAgain ? again : "")
        case .leavesHead: return lang.t("\(now) does not belong in the head: the `head` closes.", "\(now) não é do head: o `head` se fecha.") + again
        case .lateHead(let tag): return lang.t("`<\(tag)>` came late, but it is a head element: it goes into the `head`.", "`<\(tag)>` chegou tarde, mas é elemento de head: vai para o `head`.")
        case .opens(let tag): return lang.t("`<\(tag)>` becomes a child of the top of the stack and goes on top of it.", "`<\(tag)>` vira filho do topo da pilha e sobe para cima dele.")
        case .void(let tag): return lang.t("`<\(tag)>` has no content: it enters the tree and leaves the stack at once.", "`<\(tag)>` não tem conteúdo: entra na árvore e sai da pilha na hora.")
        case .closesParagraph(let tag):
            return tag == "p" ? lang.t("A new `p` does not fit inside a `p`: the open one leaves the stack.", "Um `p` novo não cabe dentro de um `p`: o aberto sai da pilha.")
                : lang.t("A `\(tag)` does not fit inside a `p`: the open `p` leaves the stack.", "Um `\(tag)` não cabe dentro de um `p`: o `p` aberto sai da pilha.")
        case .closesHeading: return lang.t("A heading does not fit inside another: the open one leaves the stack.", "Um título não cabe dentro de outro: o aberto sai da pilha.")
        case .closesItem: return lang.t("A new item closes the open one: the `li` leaves the stack.", "Um item novo fecha o aberto: o `li` sai da pilha.")
        case .text: return lang.t("Text goes into the top of the stack.", "O texto vai para o topo da pilha.")
        case .spaceDropped: return lang.t("Spaces before the `html` and the `head` are dropped.", "Espaços antes do `html` e do `head` são descartados.")
        case .comment: return lang.t("A comment enters the tree and changes nothing in the stack.", "Um comentário entra na árvore e não muda a pilha.")
        case .doctype: return lang.t("The doctype adds nothing to the tree.", "O doctype não acrescenta nada à árvore.")
        case .attributesOnly(let tag): return lang.t("There is already a `\(tag)`: only the attributes it lacks go to it.", "Já existe um `\(tag)`: só os atributos que faltam vão para ele.")
        case .ignored: return lang.t("In `\(mode.rawValue)`, \(now) means nothing: it is ignored.", "Em `\(mode.rawValue)`, \(now) não quer dizer nada: é ignorado.")
        case .looksPast(let tag, let name): return lang.t("\(now) looks for a `\(name)` from the top down. This is a `\(tag)`: one lower.", "\(now) procura um `\(name)` do topo para baixo. Este é um `\(tag)`: um abaixo.")
        case .barrier(let tag, _): return lang.t("The `\(tag)` is a **barrier**: \(now) cannot reach past it, and is ignored.", "O `\(tag)` é uma **barreira**: \(now) não enxerga além dele, e é ignorada.")
        case .notOpen(let name): return lang.t("No `\(name)` is open: \(now) is ignored.", "Não há `\(name)` aberto: \(now) é ignorada.")
        case .closes(let tag, let above):
            return above == 0 ? lang.t("\(now) finds the `\(tag)` and takes it off the stack. It stays in the tree.", "\(now) acha o `\(tag)` e o tira da pilha. Na árvore ele fica.")
                : above == 1 ? lang.t("Found: the `\(tag)` leaves the stack, and the element above it goes along.", "Achou: o `\(tag)` sai da pilha, e o elemento em cima dele vai junto.")
                : lang.t("Found: the `\(tag)` leaves the stack, and the \(above) elements above it go along.", "Achou: o `\(tag)` sai da pilha, e os \(above) elementos em cima dele vão juntos.")
        case .emptyParagraph: return lang.t("No `p` is open. For `</p>` the rule is to make an empty one and close it at once.", "Não há `p` aberto. Para o `</p>`, a regra é criar um vazio e fechá-lo na hora.")
        case .lineBreak: return lang.t("`</br>` is read as `<br>`.", "`</br>` é lido como `<br>`.")
        case .bodyEnds: return lang.t("`</body>` changes only the mode: the `body` stays open for whatever still comes.", "`</body>` só muda o modo: o `body` continua aberto para o que ainda vier.")
        case .htmlEnds: return lang.t("`</html>` changes only the mode.", "`</html>` só muda o modo.")
        case .backToBody: return lang.t("There is still content after the end: back to `in-body`.", "Ainda há conteúdo depois do fim: de volta a `in-body`.") + again
        case .end: return lang.t("The page ended, and the tree is whole. Nothing that stayed open needs closing.", "A página acabou, e a árvore está inteira. O que ficou aberto não precisa ser fechado.")
        }
    }
}
