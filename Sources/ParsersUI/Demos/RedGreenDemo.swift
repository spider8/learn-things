import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Larguras em cima, posições embaixo": as duas árvores do Roslyn para `a + a`. Um espaço no
/// começo anda com todas as posições da vermelha; a soma da verde continua o mesmo objeto.
struct RedGreenDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var spaces = 0
    /// O id do nó vermelho escolhido.
    @State private var picked: Int?

    var body: some View {
        let file = RedGreen.file(leadingSpaces: spaces)
        let red = RedGreen.red(file)
        let green = picked.map { red[$0].green }
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 22, centered: true) {
                HStack(spacing: 8) {
                    Text(app.t("Spaces before the sum", "Espaços antes da soma")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                    Stepper(value: $spaces, in: 0...4) {
                        Text("\(spaces)").font(.system(size: 13 * scale, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                    }
                    .controlSize(.demo(scale))
                    .accessibilityLabel(app.t("Spaces before the sum", "Espaços antes da soma"))
                    .accessibilityValue("\(spaces)")
                }
                .fixedSize()
                tape
            }
            Columns(spacing: 14, stacked: room < 600) {
                DemoPanel {
                    PanelLabel(app.t("green tree", "árvore verde"), note: app.t("stores widths", "guarda larguras"))
                    greenTree(file, lit: green)
                }
                DemoPanel {
                    PanelLabel(app.t("red tree", "árvore vermelha"), note: app.t("positions, worked out on the way down", "posições, calculadas ao descer"))
                    redTree(red, lit: green)
                }
            }
            Text(note(red))
                .font(.system(size: 12.5 * scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: (room < 560 ? 50 : 34) * scale, alignment: .topLeading)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: spaces)
        .animation(still ? nil : .easeOut(duration: 0.15), value: picked)
        .onChange(of: spaces) { picked = nil }
    }

    /// O texto com a posição de cada caractere.
    private var tape: some View {
        HStack(spacing: 0) {
            ForEach(Array((String(repeating: " ", count: spaces) + "a + a").enumerated()), id: \.offset) { i, character in
                VStack(spacing: 0) {
                    Text(character == " " ? "␣" : String(character))
                        .font(.system(size: 14 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(character == " " ? Theme.secondary : Theme.text)
                    Text("\(i)").font(.system(size: 10 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                }
                .frame(width: 20 * scale)
            }
        }
        .accessibilityHidden(true)
    }

    private func note(_ red: [RedNode]) -> String {
        guard let picked else {
            return spaces == 0
                ? app.t("Click a leaf of the red tree to find the object it comes from.", "Clique numa folha da vermelha para achar o objeto de onde ela vem.")
                : app.t("The sum is the same green object as before. Only the file node and the leading space are new, and every red position moved.", "A soma é o mesmo objeto verde de antes. Só o nó do arquivo e o espaço do começo são novos, e todas as posições da vermelha andaram.")
        }
        let node = red[picked]
        let twins = red.filter { $0.green === node.green }
        let places = TraceText.list(twins.map { "\($0.start)" }, language: app.language)
        return twins.count > 1
            ? app.t("One green object of width \(node.green.width), at positions \(places). It can't store a position, because it has two.", "Um objeto verde só, de largura \(node.green.width), nas posições \(places). Ele não pode guardar posição, porque tem duas.")
            : app.t("A green object of width \(node.green.width), used once, at position \(places).", "Um objeto verde de largura \(node.green.width), usado uma vez, na posição \(places).")
    }

    private func name(_ green: GreenNode) -> String {
        switch green.kind {
        case .file: app.t("file", "arquivo")
        case .sum: app.t("sum", "soma")
        case .space: String(repeating: "␣", count: green.width)
        case .name, .op: green.text
        }
    }

    // MARK: - A verde: cada objeto uma vez

    private func greenTree(_ file: GreenNode, lit: GreenNode?) -> some View {
        FillWidth(limit: 330 * scale) { width in
            let row = 62 * scale
            let sum = RedGreen.sum
            let sumWidth = min(width * 0.62, 180 * scale)
            let sumCenter = CGPoint(x: width * (spaces > 0 ? 0.6 : 0.5), y: row * 1.5)
            let leaves = [sum.children[0], sum.children[1], sum.children[2]]
            let place = { (i: Int) in CGPoint(x: width * (0.2 + 0.3 * CGFloat(i)), y: row * 2.75) }
            ZStack(alignment: .topLeading) {
                link(CGPoint(x: width / 2, y: row * 0.5), sumCenter)
                if let lead = file.children.first, lead !== sum {
                    let there = CGPoint(x: width * 0.12, y: row * 1.5)
                    link(CGPoint(x: width / 2, y: row * 0.5), there).transition(.opacity)
                    greenBox(name(lead), lead.width, isLit: lit === lead).position(there).transition(.scale.combined(with: .opacity))
                }
                // Cinco vagas, três objetos: as duas pontas e os dois espaços apontam para o mesmo.
                ForEach(sum.children.indices, id: \.self) { slot in
                    let index = leaves.firstIndex { $0 === sum.children[slot] } ?? 0
                    let from = CGPoint(x: sumCenter.x + (CGFloat(slot) - 2) * sumWidth / 5, y: sumCenter.y + 20 * scale)
                    TraceArrow(from: from, to: CGPoint(x: place(index).x, y: place(index).y - 17 * scale), head: 6)
                        .stroke(lit === sum.children[slot] ? TokenPalette.number : Theme.pass.opacity(0.7), lineWidth: lit === sum.children[slot] ? 2.6 : 1.4)
                }
                greenBox(name(file), file.width, isLit: lit === file).position(x: width / 2, y: row * 0.5)
                sumBox(width: sumWidth, isLit: lit === sum).position(sumCenter)
                ForEach(leaves.indices, id: \.self) { i in
                    greenBox(name(leaves[i]), leaves[i].width, isLit: lit === leaves[i]).position(place(i))
                }
            }
            .frame(width: width, height: row * 3.3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Green tree: a sum of width 5 with five slots and only three objects", "Árvore verde: uma soma de largura 5 com cinco vagas e só três objetos"))
    }

    private func link(_ from: CGPoint, _ to: CGPoint, color: Color = Theme.pass) -> some View {
        TraceArrow(from: from, to: to, head: 0).stroke(color.opacity(0.7), lineWidth: 1.4)
    }

    private func greenBox(_ name: String, _ width: Int, isLit: Bool) -> some View {
        label(name, app.t("width \(width)", "largura \(width)"), color: Theme.pass, isLit: isLit)
    }

    private func sumBox(width: CGFloat, isLit: Bool) -> some View {
        VStack(spacing: 2) {
            Text("\(name(RedGreen.sum)) · \(app.t("width 5", "largura 5"))")
                .font(.system(size: 11 * scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            HStack(spacing: 0) {
                ForEach(RedGreen.sum.children.indices, id: \.self) { i in
                    Text("\(RedGreen.sum.children[i].width)")
                        .font(.system(size: 10 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity)
                        .overlay(Rectangle().strokeBorder(Theme.pass.opacity(0.35), lineWidth: 0.7))
                }
            }
        }
        .padding(.top, 4)
        .frame(width: width, height: 40 * scale)
        .background(Theme.pass.opacity(isLit ? 0.3 : 0.12), in: RoundedRectangle(cornerRadius: 6))
        .background(Theme.node, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isLit ? TokenPalette.number : Theme.pass, lineWidth: isLit ? 2.5 : 1.3))
    }

    private func label(_ name: String, _ detail: String, color: Color, isLit: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        return VStack(spacing: 0) {
            Text(name).font(.system(size: 12.5 * scale, weight: .bold, design: .monospaced)).foregroundStyle(Theme.text)
            Text(detail).font(.system(size: 10 * scale)).foregroundStyle(Theme.secondary).contentTransition(.numericText())
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(color.opacity(isLit ? 0.3 : 0.12), in: shape)
        .background(Theme.node, in: shape)
        .overlay(shape.strokeBorder(isLit ? TokenPalette.number : color, lineWidth: isLit ? 2.5 : 1.3))
    }

    // MARK: - A vermelha: um nó por lugar

    private func redTree(_ red: [RedNode], lit: GreenNode?) -> some View {
        FillWidth(limit: 360 * scale) { width in
            let row = 62 * scale
            let lead = red.first { $0.parent == 0 && $0.green.kind == .space }
            let place = { (node: RedNode) -> CGPoint in
                switch node.green.kind {
                case .file: return CGPoint(x: width / 2, y: row * 0.5)
                case .sum: return CGPoint(x: width * (lead == nil ? 0.5 : 0.6), y: row * 1.5)
                default:
                    if node.parent == 0 { return CGPoint(x: width * 0.12, y: row * 1.5) }
                    let slot = node.id - (red.first { $0.green.kind == .sum }?.id ?? 0) - 1
                    return CGPoint(x: width * (0.1 + 0.2 * CGFloat(slot)), y: row * 2.75)
                }
            }
            ZStack(alignment: .topLeading) {
                ForEach(red) { node in
                    if let parent = node.parent {
                        let from = place(red[parent]), to = place(node)
                        TraceArrow(from: CGPoint(x: to.x, y: to.y - 15 * scale), to: CGPoint(x: from.x + (to.x - from.x) * 0.1, y: from.y + 18 * scale), head: 5)
                            .stroke(Theme.fail.opacity(0.7), lineWidth: 1.4)
                    }
                }
                ForEach(red) { node in
                    Button { picked = picked == node.id ? nil : node.id } label: {
                        label(name(node.green), "@ \(node.start)", color: Theme.fail, isLit: lit === node.green)
                    }
                    .buttonStyle(.plain)
                    .position(place(node))
                    .accessibilityLabel(app.t("\(name(node.green)) at position \(node.start)", "\(name(node.green)) na posição \(node.start)"))
                }
            }
            .frame(width: width, height: row * 3.3)
        }
    }
}
