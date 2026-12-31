import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The same program in the five forms it goes through: characters, tokens, tree, typed tree and
/// code. A chosen piece stays highlighted in all of them.
struct PipelineFigure: View {
    enum Station: Int, CaseIterable { case characters, tokens, tree, types, code }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var station = Station.characters
    /// The start of the chosen token.
    @State var piece = 15

    var body: some View {
        let now = photographed.flatMap(Station.init) ?? station
        VStack(alignment: .leading, spacing: 16) {
            line(now)
            StepMessage(html: message(now), reserving: Station.allCases.flatMap { place in [message(place, 12), message(place, 15)] })
            Group {
                switch now {
                case .characters: characters
                case .tokens: tokens
                case .tree: tree(typed: false)
                case .types: types
                case .code: code
                }
            }
            .frame(maxWidth: .infinity, minHeight: 236 * min(scale, 1.4))
            .motionSafeAnimation(.smooth(duration: 0.3), value: piece)
        }
    }

    // MARK: The stations

    private func line(_ now: Station) -> some View {
        HStack(spacing: 0) {
            ForEach(Station.allCases, id: \.self) { place in
                if place != .characters {
                    Rectangle().fill(place.rawValue <= now.rawValue ? Theme.link : Theme.edge).frame(height: 2).frame(maxWidth: .infinity).padding(.bottom, room < 480 ? 0 : 20)
                }
                Button { withAnimation(.smooth(duration: 0.35)) { station = place } } label: {
                    VStack(spacing: 5) {
                        Image(systemName: symbol(place))
                            .font(.system(size: 15 * min(scale, 1.4), weight: .semibold))
                            .foregroundStyle(place == now ? Theme.onLink : place.rawValue < now.rawValue ? Theme.link : Theme.secondary)
                            .frame(width: 40 * min(scale, 1.4), height: 40 * min(scale, 1.4))
                            .background(place == now ? Theme.link : place.rawValue < now.rawValue ? Theme.link.opacity(0.16) : Theme.fill, in: Circle())
                        if room >= 480 {
                            Text(title(place)).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: place == now ? .semibold : .regular)).foregroundStyle(place == now ? Theme.text : Theme.secondary)
                        }
                    }
                    .fixedSize()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(place))
                .accessibilityAddTraits(place == now ? .isSelected : [])
            }
        }
        .frame(maxWidth: 620 * scale)
        .frame(maxWidth: .infinity)
        // Dragging along the line moves from one station to another.
        .gesture(DragGesture(minimumDistance: 12).onChanged { drag in
            let index = Int((drag.location.x / max(room * scale, 1) * 5).rounded(.down))
            if let place = Station(rawValue: min(max(index, 0), 4)), place != station { withAnimation(.smooth(duration: 0.35)) { station = place } }
        })
    }

    private func title(_ place: Station) -> String {
        switch place {
        case .characters: app.t("characters", "caracteres")
        case .tokens: "tokens"
        case .tree: app.t("tree", "árvore")
        case .types: app.t("types", "tipos")
        case .code: app.t("code", "código")
        }
    }

    private func symbol(_ place: Station) -> String {
        switch place {
        case .characters: "character.cursor.ibeam"
        case .tokens: "rectangle.split.3x1"
        case .tree: "point.3.connected.trianglepath.dotted"
        case .types: "tag"
        case .code: "list.number"
        }
    }

    // MARK: The data of each one

    private var characters: some View {
        let chars = Array(SourceStages.source), side: CGFloat = 34
        let columns = room >= 620 ? chars.count : 10
        return FitDiagram(natural: CGSize(width: side * CGFloat(columns) + 4, height: CGFloat((chars.count + columns - 1) / columns) * 62), readable: 0.9, upTo: scale * 1.3) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(chars.indices, id: \.self) { i in
                    let token = SourceStages.token(at: i), lit = token?.id == piece
                    let color = token.map { KindColor.of($0.kind) } ?? Theme.edge
                    Button { if let token { piece = token.id } } label: {
                        VStack(spacing: 2 * zoom) {
                            Text(String(chars[i]))
                                .font(.system(size: 16 * zoom, weight: .semibold, design: .monospaced))
                                .foregroundStyle(token == nil ? Theme.secondary : color)
                                .frame(width: (side - 4) * zoom, height: (side - 2) * zoom)
                                .background(color.opacity(lit ? 0.32 : token == nil ? 0 : 0.08), in: RoundedRectangle(cornerRadius: 5 * zoom))
                                .overlay(RoundedRectangle(cornerRadius: 5 * zoom).strokeBorder(color.opacity(lit ? 1 : 0.5), style: StrokeStyle(lineWidth: (lit ? 2 : 1) * zoom, dash: token == nil ? [3 * zoom, 3 * zoom] : [])))
                            Text("\(i)").font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(Theme.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(chars[i] == " " ? app.t("space", "espaço") : String(chars[i]))
                    .position(x: (side * (CGFloat(i % columns) + 0.5) + 2) * zoom, y: (CGFloat(i / columns) * 62 + 28) * zoom)
                }
            }
        }
    }

    private var tokens: some View {
        FlowLayout(spacing: 9) {
            ForEach(SourceStages.tokens) { token in
                Button { piece = token.id } label: {
                    TokenChip(text: token.text, caption: "\(token.range.lowerBound)–\(token.range.upperBound)", color: KindColor.of(token.kind), state: token.id == piece ? .current : .normal)
                }
                .buttonStyle(.plain)
            }
        }
        .environment(\.textScale, scale * 1.15)
    }

    private func tree(typed: Bool) -> some View {
        TreeView(roots: [SourceStages.tree(typed: typed)], fresh: [piece], name: app.t("Tree of the program", "Árvore do programa"), reserving: TreeView.size(of: [[SourceStages.tree(typed: true)]])) {
            if let id = $0 { piece = id }
        }
    }

    private var types: some View {
        Columns(split: .fraction(0.68), stacked: room < 520) {
            tree(typed: true)
            VStack(alignment: .leading, spacing: 8) {
                LabelText(app.t("table of names", "tabela de nomes"))
                HStack(spacing: 8) {
                    SymbolChip(text: "total", kind: "id", strong: piece == 0)
                    Text("int").font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                }
            }
            .padding(.top, 14)
        }
    }

    private var code: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(SourceStages.instructions.enumerated()), id: \.offset) { i, line in
                let lit = line.node == piece || line.node == 6 && piece == 0
                Button { piece = line.node } label: {
                    HStack(spacing: 12) {
                        Text("\(i)").foregroundStyle(Theme.secondary)
                        Text(line.text).foregroundStyle(Theme.text)
                        Spacer(minLength: 0)
                    }
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: lit ? .bold : .medium, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(lit ? Theme.link.opacity(0.28) : Theme.fill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: 240 * min(scale, 1.4))
    }

    // MARK: What happened to the piece

    private func message(_ place: Station, _ start: Int? = nil) -> String {
        let token = SourceStages.token(at: start ?? piece)!
        let name = "<code>\(token.text)</code>", kept = token.node != nil
        let size = token.range.count
        switch place {
        case .characters: return app.t(
            "19 characters in a row. \(name) is \(size == 1 ? "one of them" : "five of them"), and nobody knows yet what it’s for.",
            "19 caracteres em fila. \(name) \(size == 1 ? "é um deles" : "são cinco deles"), e ninguém sabe ainda para que serve.")
        case .tokens: return app.t(
            "9 tokens: the spaces are gone, and each piece knows its class and where it came from. \(name) covers positions \(token.range.lowerBound) to \(token.range.upperBound).",
            "9 tokens: os espaços saíram, e cada pedaço sabe a classe dele e de onde veio. \(name) cobre da posição \(token.range.lowerBound) à \(token.range.upperBound).")
        case .tree: return kept
            ? app.t("7 nodes: now it’s clear what operates on what. \(name) is one of them.", "7 nós: agora está claro o que opera sobre o quê. \(name) é um deles.")
            : app.t("7 nodes, and \(name) isn’t one of them: the sum sitting under the product already says it comes first.", "7 nós, e \(name) não é um deles: a soma estar embaixo do produto já diz que ela vem primeiro.")
        case .types: return kept
            ? app.t("The same tree, with the type of each node. For \(name), that’s <code>int</code>.", "A mesma árvore, com o tipo de cada nó. O de \(name) é <code>int</code>.")
            : app.t("The same tree, with the type of each node. \(name) is no longer here.", "A mesma árvore, com o tipo de cada nó. \(name) já não está aqui.")
        case .code: return kept
            ? app.t("6 instructions for a stack machine: operands first, then the operation. The lit one came from \(name).", "6 instruções para uma máquina de pilha: os operandos antes, a operação depois. A acesa veio de \(name).")
            : app.t("6 instructions, and none came from \(name): it only served to shape the tree.", "6 instruções, e nenhuma veio de \(name): ele só serviu para dar forma à árvore.")
        }
    }
}
