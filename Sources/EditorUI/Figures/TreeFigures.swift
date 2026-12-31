import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Part 1, the trees reading: the one that finds a position by adding up what is on the left, the
// one that rotates to stay shallow and the one that never changes.

enum TreeFigure: String, FigureGroup {
    case pieceTree = "piece-tree", treeBalance = "tree-balance", ropeVersions = "rope-versions"

    var body: some View {
        switch self {
        case .pieceTree: PieceTreeFigure()
        case .treeBalance: TreeBalanceFigure()
        case .ropeVersions: RopeVersionsFigure()
        }
    }
}

/// A tree node inside a `NodeStage`: what it holds and, below, what it knows about the left.
private struct TreeNode: View {
    enum Look { case plain, lit, dim }

    let title: String
    var detail = ""
    let tint: Color
    var look = Look.plain
    let size: CGSize
    let zoom: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(spacing: 1) {
            Text(verbatim: title)
                .font(.system(size: max(13 * zoom, Theme.minimumSize), weight: .semibold).monospacedDigit())
                .foregroundStyle(look == .dim ? Theme.tertiary : Theme.text)
            if !detail.isEmpty {
                Text(verbatim: detail)
                    .font(.system(size: max(11.5 * zoom, Theme.minimumSize), weight: .medium).monospacedDigit())
                    .foregroundStyle(look == .dim ? Theme.tertiary : tint)
                    .contentTransition(.numericText())
            }
        }
        .lineLimit(1)
        .fixedSize()
        .frame(width: size.width * zoom, height: size.height * zoom)
        .background(tint.opacity(look == .lit ? 0.3 : look == .dim ? 0.03 : 0.12), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 1 : look == .dim ? 0.25 : 0.5), lineWidth: look == .lit ? 2 : 1))
    }
}

// MARK: - piece-tree

/// Seven pieces in a tree: find a position, find a line and edit, with the left sums.
private struct PieceTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = Mode.position
    @State private var position = 52
    @State private var line = 5
    @State private var edited = PieceTreeSketch()
    @State private var piece = 2
    @State private var added = false

    private enum Mode: Hashable { case position, line, edit }

    private static let column: CGFloat = 78
    private static let node = CGSize(width: 70, height: 42)
    private static let stage = CGSize(width: 7 * column, height: 206)
    private static let sum = TokenPalette.number

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 16) {
                FigurePicker(label: lang.t("Question", "Pergunta"), selection: $mode, options: [
                    (.position, lang.t("Find a position", "Achar uma posição")), (.line, lang.t("Find a line", "Achar uma linha")), (.edit, lang.t("Edit a piece", "Editar um pedaço")),
                ])
                switch mode {
                case .position:
                    NamedSlider(label: lang.t("Position", "Posição"), value: $position, range: 0...70, text: "\(position)", widest: "88").frame(maxWidth: 260)
                case .line:
                    NamedSlider(label: lang.t("Line", "Linha"), value: $line, range: 1...6, text: "\(line)", widest: "88").frame(maxWidth: 260)
                case .edit:
                    HStack(spacing: 8) {
                        FigurePicker(label: lang.t("Piece", "Pedaço"), selection: $piece, options: edited.pieces.indices.map { ($0, edited.pieces[$0].name) })
                        Button(lang.t("Add 2 letters", "Pôr 2 letras")) {
                            if edited.pieces[piece].letters > 30 { edited = PieceTreeSketch() }
                            edited.add(2, to: piece)
                            added = true
                        }
                    }
                    .figureControls()
                    .onChange(of: piece) { added = false }
                }
            }
            if mode == .edit { editing } else { search.id("\(mode) \(position) \(line)") }
        }
    }

    // MARK: Find

    private var search: some View {
        let tree = PieceTreeSketch()
        let path = mode == .line ? tree.path(toLine: line) : tree.path(toPosition: position)
        return FigureSteps(notes: path.map { note(tree, $0, nodes: path.count) }, pace: .milliseconds(2600)) { step in
            let seen = path[...step].map(\.piece), here = path[step]
            VStack(spacing: 12) {
                drawing(tree, visited: Set(seen), lit: [here.piece])
                strip(tree, lit: here.step == .inside ? here.piece : nil, mark: mode == .position ? position : nil)
                FlowLayout(spacing: 8) {
                    ValueChip(name: mode == .line ? lang.t("newline to find", "quebra procurada") : lang.t("still to find", "falta andar"), value: "\(here.looking)", tint: FigureInk.verb)
                    ValueChip(name: lang.t("nodes read", "nós lidos"), value: "\(step + 1)", tint: FigureInk.motion)
                    ValueChip(name: lang.t("walking the list", "andando pela lista"), value: lang.many(path.last!.piece + 1, "piece", "pieces", "pedaço", "pedaços"), tint: Theme.warn)
                }
            }
        }
    }

    private func note(_ tree: PieceTreeSketch, _ visit: PieceTreeSketch.Visit, nodes: Int) -> String {
        let node = tree.pieces[visit.piece], name = node.name, looking = visit.looking
        if mode == .line {
            let left = tree.leftOf(visit.piece).breaks, own = node.breaks.count
            switch visit.step {
            case .left:
                return lang.t("In \(name): there \(left == 1 ? "is" : "are") \(lang.many(left, "newline", "newlines", "quebra", "quebras")) to the left, and number \(looking) is \(left == 1 ? "that one" : "one of them"). Go down to the left, still after number \(looking).",
                              "Em \(name): há \(lang.many(left, "newline", "newlines", "quebra", "quebras")) à esquerda, e a de número \(looking) é \(left == 1 ? "essa" : "uma delas"). Desce à esquerda, ainda atrás da \(looking).")
            case .right:
                return lang.t("In \(name): \(left) to the left and \(own) in it make \(left + own), and number \(looking) comes later. Take \(left + own) off and go down to the right, after number \(looking - left - own).",
                              "Em \(name): \(left) à esquerda e \(own) nele somam \(left + own), e a de número \(looking) vem depois. Desconta \(left + own) e desce à direita, atrás da \(looking - left - own).")
            case .inside:
                let own = node.breaks[looking - left - 1], start = tree.start(visit.piece)
                return lang.t("The newline is inside **\(name)**, in cell \(own). Line \(line) starts right after it, at position \(start) + \(own) + 1 = **\(start + own + 1)**.",
                              "A quebra está dentro de **\(name)**, na célula \(own). A linha \(line) começa logo depois dela, na posição \(start) + \(own) + 1 = **\(start + own + 1)**.")
            }
        }
        let left = tree.leftOf(visit.piece).letters
        switch visit.step {
        case .left:
            return lang.t("In \(name): there \(left == 1 ? "is" : "are") \(lang.many(left, "letter", "letters", "letra", "letras")) to the left, and \(looking) is less than \(left). Go down to the left, still looking for \(looking).",
                          "Em \(name): há \(lang.many(left, "letter", "letters", "letra", "letras")) à esquerda, e \(looking) é menor que \(left). Desce à esquerda, ainda procurando \(looking).")
        case .right:
            return lang.t("In \(name): \(lang.many(left, "letter", "letters", "letra", "letras")) to the left and \(node.letters) in it make \(left + node.letters), and \(looking) is not below that. Take \(left + node.letters) off and go down to the right, looking for \(looking - left - node.letters).",
                          "Em \(name): \(lang.many(left, "letter", "letters", "letra", "letras")) à esquerda e \(node.letters) nele somam \(left + node.letters), e \(looking) não é menor que isso. Desconta \(left + node.letters) e desce à direita, procurando \(looking - left - node.letters).")
        case .inside:
            return lang.t("In \(name): \(looking) falls inside it, because \(lang.many(left, "letter comes", "letters come", "letra vem", "letras vêm")) before and it has \(node.letters). Position \(position) is cell **\(looking - left)** of **\(name)**, found in \(nodes == 1 ? "1 node" : "\(nodes) nodes").",
                          "Em \(name): \(looking) cai dentro dele, porque \(lang.many(left, "letter comes", "letters come", "letra vem", "letras vêm")) antes e ele tem \(node.letters). A posição \(position) é a célula **\(looking - left)** de **\(name)**, achada em \(nodes == 1 ? "1 nó" : "\(nodes) nós").")
        }
    }

    // MARK: Edit

    private var editing: some View {
        let climb = edited.ancestors(piece)
        let changed = added ? climb.dropFirst().filter { isLeft(of: $0) } : []
        return VStack(spacing: 14) {
            drawing(edited, visited: added ? Set(climb) : [piece], lit: Set(changed + [piece]))
            strip(edited, lit: piece, mark: nil)
            FigureNote(editNote(climb: climb, changed: changed), reserving: [longestEdit], lines: .center).frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: edited.pieces)
        .motionSafeAnimation(.snappy, value: piece)
    }

    /// Whether the edited piece is in the node's left subtree.
    private func isLeft(of node: Int) -> Bool { piece < node }

    private func editNote(climb: [Int], changed: [Int]) -> String {
        let name = edited.pieces[piece].name
        guard added else {
            return lang.t("Pick a piece and add letters to it: only the nodes between it and the root can change.",
                          "Escolha um pedaço e ponha letras nele: só os nós entre ele e a raiz podem mudar.")
        }
        let above = climb.count - 1, others = 7 - climb.count
        let sums = changed.map { "**\(edited.pieces[$0].name)**: \(edited.leftOf($0).letters - 2) → \(edited.leftOf($0).letters)" }.joined(separator: ", ")
        if above == 0 { return lang.t("**\(name)** is the root: it got longer, and no sum changed.", "**\(name)** é a raiz: ficou mais comprido, e nenhuma soma mudou.") }
        let first = lang.t("From \(name) up to the root there \(above == 1 ? "is 1 node" : "are \(above) nodes"). ", "De \(name) até a raiz há \(above == 1 ? "1 nó" : "\(above) nós"). ")
        let second = changed.isEmpty
            ? lang.t("\(name) is to the right of \(above == 1 ? "it" : "them"), so no sum changed. ", "\(name) está à direita \(above == 1 ? "dele" : "deles"), então nenhuma soma mudou. ")
            : lang.t("Those with \(name) on their left change: \(sums). ", "Muda quem tem \(name) à esquerda: \(sums). ")
        return first + second + lang.t("The other \(others) nodes were not even read.", "Os outros \(others) nós nem foram lidos.")
    }

    private var longestEdit: String {
        lang.t("From A up to the root there are 2 nodes. Those with A on their left change: **B**: 88 → 88, **D**: 88 → 88. The other 4 nodes were not even read.",
               "De A até a raiz há 2 nós. Muda quem tem A à esquerda: **B**: 88 → 88, **D**: 88 → 88. Os outros 4 nós nem foram lidos.")
    }

    // MARK: The drawing

    private func center(_ i: Int, depth: Int) -> CGPoint { CGPoint(x: (CGFloat(i) + 0.5) * Self.column, y: 24 + CGFloat(depth) * 78) }

    private func drawing(_ tree: PieceTreeSketch, visited: Set<Int>, lit: Set<Int>) -> some View {
        NodeStage(size: Self.stage, spoken: spoken(tree)) { zoom in
            ForEach(tree.pieces.indices, id: \.self) { i in
                ForEach([tree.pieces[i].left, tree.pieces[i].right].compactMap { $0 }, id: \.self) { child in
                    let on = visited.contains(i) && visited.contains(child)
                    let a = center(i, depth: tree.pieces[i].depth), b = center(child, depth: tree.pieces[child].depth)
                    Wire(from: CGPoint(x: a.x * zoom, y: (a.y + Self.node.height / 2) * zoom), to: CGPoint(x: b.x * zoom, y: (b.y - Self.node.height / 2) * zoom))
                        .stroke(on ? FigureInk.verb : Theme.progressTrack, lineWidth: on ? 2.5 : 1.25)
                }
            }
            ForEach(tree.pieces.indices, id: \.self) { i in
                let place = center(i, depth: tree.pieces[i].depth), left = tree.leftOf(i)
                let own = mode == .line ? "\(tree.pieces[i].breaks.count)↵" : "\(tree.pieces[i].letters)"
                TreeNode(title: "\(tree.pieces[i].name) · \(own)", detail: "← \(mode == .line ? "\(left.breaks)↵" : "\(left.letters)")",
                         tint: lit.contains(i) ? FigureInk.verb : visited.contains(i) ? FigureInk.motion : FigureInk.original,
                         look: lit.contains(i) ? .lit : visited.contains(i) || mode == .edit ? .plain : .dim, size: Self.node, zoom: zoom)
                    .position(x: place.x * zoom, y: place.y * zoom)
            }
        }
    }

    private func spoken(_ tree: PieceTreeSketch) -> String {
        tree.pieces.indices.map { i in
            let left = tree.leftOf(i)
            return lang.t("\(tree.pieces[i].name): \(lang.many(tree.pieces[i].letters, "letter", "letters", "letra", "letras")), \(lang.many(left.letters, "letter", "letters", "letra", "letras")) and \(lang.many(left.breaks, "newline", "newlines", "quebra", "quebras")) to the left",
                          "\(tree.pieces[i].name): \(lang.many(tree.pieces[i].letters, "letter", "letters", "letra", "letras")), \(lang.many(left.letters, "letter", "letters", "letra", "letras")) e \(lang.many(left.breaks, "newline", "newlines", "quebra", "quebras")) à esquerda")
        }.joined(separator: ". ")
    }

    /// The text the pieces form, in order, each the size of its letters, with the breaks.
    private func strip(_ tree: PieceTreeSketch, lit: Int?, mark: Int?) -> some View {
        let total = CGFloat(tree.total.letters), height = 24 * scale.figureScale
        return VStack(alignment: .leading, spacing: 5) {
            LabelText(lang.t("The text, in order", "O texto, em ordem"))
            GeometryReader { proxy in
                let unit = proxy.size.width / total
                ZStack(alignment: .topLeading) {
                    ForEach(tree.pieces.indices, id: \.self) { i in
                        let x = CGFloat(tree.start(i)) * unit, width = CGFloat(tree.pieces[i].letters) * unit
                        let tint = lit == i ? FigureInk.verb : FigureInk.original
                        RoundedRectangle(cornerRadius: 3).fill(tint.opacity(lit == i ? 0.35 : 0.16))
                            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint.opacity(lit == i ? 0.9 : 0.4)))
                            .overlay { Tag(tree.pieces[i].name, color: Theme.text, weight: .semibold) }
                            .frame(width: max(width - 1.5, 1), height: height)
                            .offset(x: x)
                        ForEach(tree.pieces[i].breaks, id: \.self) { at in
                            Rectangle().fill(Self.sum).frame(width: 2, height: 7 * scale.figureScale).offset(x: x + CGFloat(at) * unit, y: height - 7 * scale.figureScale)
                        }
                    }
                    if let mark {
                        Image(systemName: "arrowtriangle.up.fill").font(.system(size: 9)).foregroundStyle(FigureInk.verb)
                            .frame(width: 1).offset(x: (CGFloat(mark) + 0.5) * unit, y: height + 3)
                    }
                }
            }
            .frame(height: height + 14)
            HStack(spacing: 6) {
                Rectangle().fill(Self.sum).frame(width: 2, height: 9)
                FigureNote(lang.t("a newline", "uma quebra de linha"))
            }
        }
        .frame(maxWidth: Self.stage.width * 1.2 * scale.figureScale)
        .accessibilityHidden(true)
    }
}

// MARK: - tree-balance

/// Seven pieces typed at the end, into a tree that doesn't rotate and one that does.
private struct TreeBalanceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private static let straight = TreeGrowthSketch(turning: false)
    private static let turning = TreeGrowthSketch(turning: true)
    private static let gap: CGFloat = 34
    private static let level: CGFloat = 38
    private static let stage = CGSize(width: 7 * gap, height: 7 * level)

    var body: some View {
        FigureSteps(notes: Self.turning.frames.map(note), start: Self.turning.frames.count - 1, pace: .milliseconds(1700)) { step in
            let right = Self.turning.frames[step], left = Self.straight.frames[right.nodes.count - 1]
            HStack(alignment: .top, spacing: 20) {
                side(lang.t("No turning", "Sem girar"), left, tint: Theme.warn)
                Rectangle().fill(Theme.hairline).frame(width: 1)
                side(lang.t("Turning", "Girando"), right, tint: FigureInk.motion)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func side(_ title: String, _ frame: TreeGrowthSketch.Frame, tint: Color) -> some View {
        VStack(spacing: 10) {
            FlowLayout(spacing: 8) {
                FigureTitle(title)
                ValueChip(name: lang.t("height", "altura"), value: "\(frame.height)", tint: tint).contentTransition(.numericText())
            }
            NodeStage(size: Self.stage, spoken: lang.t("\(title): \(lang.many(frame.nodes.count, "piece", "pieces", "pedaço", "pedaços")), height \(frame.height)", "\(title): \(lang.many(frame.nodes.count, "piece", "pieces", "pedaço", "pedaços")), altura \(frame.height)")) { zoom in
                tree(frame, tint: tint, zoom: zoom)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func tree(_ frame: TreeGrowthSketch.Frame, tint: Color, zoom: CGFloat) -> some View {
        let depths = frame.depths()
        let place = { (i: Int) in CGPoint(x: (CGFloat(i) + 0.5) * Self.gap * zoom, y: (CGFloat(depths[i]) + 0.5) * Self.level * zoom) }
        // The link belongs to the child: in a rotation it changes parent and slides along.
        ForEach(frame.nodes.indices, id: \.self) { child in
            if let parent = frame.nodes.firstIndex(where: { $0.left == child || $0.right == child }) {
                Wire(from: place(parent), to: place(child)).stroke(tint.opacity(0.55), lineWidth: 1.5)
            }
        }
        ForEach(frame.nodes.indices, id: \.self) { i in
            let hot = switch frame.event {
            case .start: true
            case .added(let new): new == i
            case .turned(let up, let down): up == i || down == i
            }
            Circle().fill(Theme.panel)
                .overlay(Circle().fill(tint.opacity(hot ? 0.45 : 0.16)))
                .overlay(Circle().strokeBorder(tint.opacity(hot ? 1 : 0.55), lineWidth: hot ? 2 : 1))
                .overlay {
                    Text(verbatim: "\(i + 1)").font(.system(size: max(12 * zoom, Theme.minimumSize), weight: .semibold).monospacedDigit()).foregroundStyle(Theme.text)
                }
                .frame(width: 26 * zoom, height: 26 * zoom)
                .position(place(i))
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        }
    }

    private func note(_ frame: TreeGrowthSketch.Frame) -> String {
        switch frame.event {
        case .start: return lang.t("One piece, one node.", "Um pedaço, um nó.")
        case .added(let new):
            let waits = Self.turning.frames.contains { if case .turned = $0.event { $0.nodes.count == frame.nodes.count } else { false } }
            return lang.t("Piece \(new + 1) comes after all the others: it goes to the far right of both trees.", "O pedaço \(new + 1) vem depois de todos: entra na ponta direita das duas árvores.")
                + (waits ? lang.t(" One side is now two levels deeper than the other.", " Um lado ficou dois níveis mais fundo que o outro.") : "")
        case .turned(let up, let down):
            let before = frame.nodes[up].before
            return lang.t("Node **\(up + 1)** takes the place of **\(down + 1)**, which goes down to its left. The order of the text is the same, and one sum changed: \(up + 1) now has \(lang.many(before, "letter", "letters", "letra", "letras")) to its left.",
                          "O nó **\(up + 1)** toma o lugar do **\(down + 1)**, que desce para a esquerda dele. A ordem do texto é a mesma, e uma soma mudou: o \(up + 1) agora tem \(lang.many(before, "letter", "letters", "letra", "letras")) à esquerda.")
        }
    }
}

// MARK: - rope-versions

/// Replacing a leaf of a rope: the path to the root is created anew, and the rest stays in both versions.
private struct RopeVersionsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var changed = 1

    private static let slot: CGFloat = 112
    private static let stage = CGSize(width: 5 * slot, height: 250)
    private static let fresh = FigureInk.added
    private static let old = FigureInk.original

    var body: some View {
        let rope = RopeSketch(changing: changed)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Leaf to change", "Folha a mudar"), selection: $changed, options: RopeSketch.words.indices.map { i in
                (i, lang.t("after “\(RopeSketch.words[i].trimmingCharacters(in: .whitespaces))”", "depois de “\(RopeSketch.words[i].trimmingCharacters(in: .whitespaces))”"))
            })
            FigureSteps(notes: notes, start: 3, pace: .milliseconds(2400)) { step in
                let reading = step == 4 ? RopeSketch.after : step == 5 ? RopeSketch.before : nil
                VStack(spacing: 10) {
                    drawing(rope, step: step, reading: reading)
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("before", "antes"), value: visibleText(rope.text(from: RopeSketch.before)), tint: Self.old).opacity(step == 4 ? 0.35 : 1)
                        ValueChip(name: lang.t("after", "depois"), value: visibleText(rope.text(from: RopeSketch.after)), tint: Self.fresh).opacity(step < 3 ? 0 : step == 5 ? 0.35 : 1)
                    }
                }
            }
            .id(changed)
        }
    }

    private var notes: [String] {
        let word = RopeSketch.words[changed].trimmingCharacters(in: .whitespaces)
        return [
            lang.t("Four leaves hold the text, and each node above says how many letters are to its left.",
                   "Quatro folhas têm o texto, e cada nó de cima diz quantas letras há à esquerda dele."),
            lang.t("Inserting after `\(word)` writes a **new leaf**. The old one is not touched.", "Inserir depois de `\(word)` escreve uma **folha nova**. Ninguém toca na velha."),
            lang.t("The node above pointed to the old leaf, so a new one is born, pointing to the new leaf and to the **same neighbor**.",
                   "O nó de cima apontava para a folha velha, então nasce outro, que aponta para a folha nova e para a **mesma vizinha**."),
            lang.t("The same goes for the root. **3 new nodes**, and 4 of the 7 are shared by the two versions.",
                   "O mesmo vale para a raiz. **3 nós novos**, e 4 dos 7 ficam nas duas versões."),
            lang.t("Reading from the new root gives the text after the change.", "Lendo a partir da raiz nova, sai o texto depois da mudança."),
            lang.t("Reading from the old root gives the text before it, whole. Undoing is going back to this pointer.",
                   "Lendo a partir da raiz velha, sai o texto de antes, inteiro. Desfazer é voltar a este ponteiro."),
        ]
    }

    /// Each part's place: the new leaf sits to the right of the one it replaces.
    private func place(_ part: Int) -> CGPoint {
        let slot = { (leaf: Int) in CGFloat(leaf == 7 ? changed + 1 : leaf + (leaf > changed ? 1 : 0)) + 0.5 }
        let isLeft = changed < 2, crowded = (slot(isLeft ? 0 : 2) + slot(isLeft ? 1 : 3) + slot(7)) / 3
        let (x, y): (CGFloat, CGFloat) = switch part {
        case 0...3, 7: (slot(part), 222)
        case 4: (isLeft ? crowded - 0.35 : (slot(0) + slot(1)) / 2, 128)
        case 5: (isLeft ? (slot(2) + slot(3)) / 2 : crowded - 0.35, 128)
        case 8: (crowded + 0.55, 128)
        case RopeSketch.before: (1.6, 42)
        default: (3.4, 42)
        }
        return CGPoint(x: x * Self.slot, y: y)
    }

    private func drawing(_ rope: RopeSketch, step: Int, reading: Int?) -> some View {
        let born = [7: 1, 8: 2, 9: 3]
        let parts = rope.parts.indices.filter { (born[$0] ?? 0) <= step }
        let reached = reading.map(rope.reached)
        let box = CGSize(width: Self.slot - 6, height: 34), knot = CGSize(width: 62, height: 34)
        return NodeStage(size: Self.stage, spoken: spoken(rope, parts: parts)) { zoom in
            ForEach(parts, id: \.self) { part in
                if case .branch(let left, let right, _) = rope.parts[part] {
                    let on = reached.map { $0.contains(part) } ?? true
                    ForEach([left, right], id: \.self) { child in
                        let a = place(part), b = place(child)
                        Wire(from: CGPoint(x: a.x * zoom, y: (a.y + 17) * zoom), to: CGPoint(x: b.x * zoom, y: (b.y - 17) * zoom))
                            .stroke((part > 6 ? Self.fresh : Self.old).opacity(on ? 0.75 : 0.15), lineWidth: on ? 1.75 : 1)
                    }
                    .transition(.opacity)
                }
            }
            ForEach(parts, id: \.self) { part in
                let on = reached.map { $0.contains(part) } ?? true, spot = place(part)
                TreeNode(title: title(rope.parts[part]), tint: part > 6 ? Self.fresh : Self.old,
                         look: on ? reading != nil || born[part] == step ? .lit : .plain : .dim, size: part < 4 || part == 7 ? box : knot, zoom: zoom)
                    .position(x: spot.x * zoom, y: spot.y * zoom)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
            ForEach([RopeSketch.before, RopeSketch.after].filter(parts.contains), id: \.self) { root in
                Text(root == RopeSketch.before ? lang.t("before", "antes") : lang.t("after", "depois"))
                    .font(.system(size: max(12 * zoom, Theme.minimumSize), weight: .semibold))
                    .foregroundStyle(root == RopeSketch.before ? Self.old : Self.fresh)
                    .fixedSize()
                    .position(x: place(root).x * zoom, y: 10 * zoom)
            }
        }
    }

    private func spoken(_ rope: RopeSketch, parts: [Int]) -> String {
        parts.compactMap { part in
            guard case .branch(let left, let right, let weight) = rope.parts[part] else { return nil }
            let letters = lang.many(weight, "letter", "letters", "letra", "letras")
            return lang.t("\(name(part, in: rope)): \(letters) to the left, points to \(name(left, in: rope)) and \(name(right, in: rope))",
                          "\(name(part, in: rope)): \(letters) à esquerda, aponta para \(name(left, in: rope)) e \(name(right, in: rope))")
        }.joined(separator: ". ")
    }

    private func name(_ part: Int, in rope: RopeSketch) -> String {
        if case .leaf(let text) = rope.parts[part] { return part == 7 ? lang.t("the new leaf “\(text)”", "a folha nova “\(text)”") : lang.t("the leaf “\(text)”", "a folha “\(text)”") }
        return switch part {
        case 4: lang.t("the left node", "o nó da esquerda")
        case 5: lang.t("the right node", "o nó da direita")
        case 8: lang.t("the new node", "o nó novo")
        case RopeSketch.before: lang.t("the root before", "a raiz de antes")
        default: lang.t("the root after", "a raiz de depois")
        }
    }

    private func title(_ part: RopeSketch.Part) -> String {
        switch part {
        case .leaf(let text): visibleText(text)
        case .branch(_, _, let weight): "← \(weight)"
        }
    }
}
