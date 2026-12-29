import LearnCore
import LearnUI
import SwiftUI

/// A árvore de pastas de um bloco ```` ```pastas ````: as hastes de cada pasta ao que está nela, e as
/// notas numa coluna ao lado.
struct FolderTreeView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.searchHighlight) private var highlight
    let tree: FolderTree
    let size: CGFloat

    /// Os nomes não quebram: acima de 1,6 vez, uma árvore de três níveis passaria da coluna da menor janela.
    private var mono: CGFloat { min(max(size * 0.8, Theme.minimumSize), 22) }
    private var step: CGFloat { mono * 1.9 }

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: mono * 2, verticalSpacing: 0) {
            ForEach(tree.entries.indices, id: \.self) { index in
                let entry = tree.entries[index]
                GridRow {
                    HStack(spacing: 0) {
                        ForEach(0..<entry.depth, id: \.self) { level in
                            Rail(elbow: level == entry.depth - 1, goesOn: tree.goesOn(after: index, depth: level + 1))
                                .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: step)
                        }
                        name(entry)
                    }
                    .frame(maxHeight: .infinity)
                    Text(AttributedString(entry.note ?? "").highlighting(highlight))
                        .font(.system(size: max(size * 0.76, Theme.minimumSize)))
                        .foregroundStyle(Theme.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(index))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .card(radius: Theme.innerRadius)
    }

    private func name(_ entry: FolderTree.Entry) -> some View {
        HStack(spacing: mono * 0.5) {
            Image(systemName: entry.isFolder ? "folder.fill" : "doc.text")
                .font(.system(size: mono))
                .foregroundStyle(entry.isFolder ? TokenPalette.identifier : Theme.secondary)
                // Os dois símbolos têm larguras diferentes; a haste chega ao centro deste espaço.
                .frame(width: mono * 1.5)
            Text(AttributedString(entry.name).highlighting(highlight))
                .font(.system(size: mono, weight: entry.isFolder ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .fixedSize()
        }
        .padding(.vertical, 4)
    }

    /// "main.go, em loja, package main": o VoiceOver não vê o recuo.
    private func spoken(_ index: Int) -> String {
        let entry = tree.entries[index]
        let parent = tree.entries[..<index].last { $0.depth < entry.depth }
        let kind = entry.isFolder ? lang.t("folder \(entry.name.dropLast())", "pasta \(entry.name.dropLast())") : entry.name
        return [kind, parent.map { lang.t("in \($0.name.dropLast())", "em \($0.name.dropLast())") }, entry.note]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// Um nível de haste numa linha, debaixo do centro do ícone da pasta.
private struct Rail: Shape {
    let elbow: Bool
    let goesOn: Bool

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard goesOn || elbow else { return }
            let x = rect.width * 0.4
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: goesOn ? rect.maxY : rect.midY))
            if elbow {
                path.move(to: CGPoint(x: x, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.midY))
            }
        }
    }
}
