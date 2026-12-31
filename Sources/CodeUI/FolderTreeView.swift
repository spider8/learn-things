import LearnCore
import LearnUI
import SwiftUI

/// The folder tree of a ```` ```pastas ```` block: the rails from each folder to what is in it, and
/// the notes in a column beside, or under the name when the column would split a word.
struct FolderTreeView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.searchHighlight) private var highlight
    let tree: FolderTree
    let size: CGFloat
    @State private var width: CGFloat = 0

    /// The names don't wrap: above 1.6 times, a three-level tree would go past the column of the
    /// smallest window.
    private var mono: CGFloat { min(max(size * 0.8, Theme.minimumSize), 22) }
    private var step: CGFloat { mono * 1.9 }
    private var small: CGFloat { max(size * 0.76, Theme.minimumSize) }

    /// The width at which the longest name and the longest word of the notes fit side by side.
    private var needed: CGFloat {
        let code = NSFont.monospacedSystemFont(ofSize: mono, weight: .semibold), prose = NSFont.systemFont(ofSize: small)
        func measure(_ text: some StringProtocol, _ font: NSFont) -> CGFloat { (String(text) as NSString).size(withAttributes: [.font: font]).width }
        let names = tree.entries.map { CGFloat($0.depth) * step + mono * 2 + measure($0.name, code) }
        let words = tree.entries.flatMap { ($0.note ?? "").split(separator: " ") }.map { measure($0, prose) }
        return (names.max() ?? 0) + mono * 2 + (words.max() ?? 0).rounded(.up)
    }

    var body: some View {
        let beside = width == 0 || needed <= width
        Grid(alignment: .leading, horizontalSpacing: mono * 2, verticalSpacing: 0) {
            ForEach(tree.entries.indices, id: \.self) { index in
                let entry = tree.entries[index]
                GridRow {
                    HStack(spacing: 0) {
                        ForEach(0..<entry.depth, id: \.self) { level in
                            Rail(elbow: level == entry.depth - 1, goesOn: tree.goesOn(after: index, depth: level + 1), middle: beside ? nil : mono * 0.6 + 4)
                                .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: step)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            name(entry)
                            if !beside, entry.note != nil { note(entry).padding(.leading, mono * 2).padding(.top, -4) }
                        }
                    }
                    .frame(maxHeight: .infinity)
                    if beside { note(entry) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(index))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .card(radius: Theme.innerRadius)
    }

    private func note(_ entry: FolderTree.Entry) -> some View {
        Text(AttributedString(entry.note ?? "").highlighting(highlight))
            .font(.system(size: small))
            .foregroundStyle(Theme.secondary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)
    }

    private func name(_ entry: FolderTree.Entry) -> some View {
        HStack(spacing: mono * 0.5) {
            Image(systemName: entry.isFolder ? "folder.fill" : "doc.text")
                .font(.system(size: mono))
                .foregroundStyle(entry.isFolder ? TokenPalette.identifier : Theme.secondary)
                // The two symbols have different widths; the rail reaches the center of this space.
                .frame(width: mono * 1.5)
            Text(AttributedString(entry.name).highlighting(highlight))
                .font(.system(size: mono, weight: entry.isFolder ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .fixedSize()
        }
        .padding(.vertical, 4)
    }

    /// "main.go, em loja, package main": VoiceOver doesn't see the indent.
    private func spoken(_ index: Int) -> String {
        let entry = tree.entries[index]
        let parent = tree.entries[..<index].last { $0.depth < entry.depth }
        let kind = entry.isFolder ? lang.t("folder \(entry.name.dropLast())", "pasta \(entry.name.dropLast())") : entry.name
        return [kind, parent.map { lang.t("in \($0.name.dropLast())", "em \($0.name.dropLast())") }, entry.note]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// One rail level on a row, under the center of the folder icon.
private struct Rail: Shape {
    let elbow: Bool
    let goesOn: Bool
    /// The icon's height on the row, when the note moves below the name.
    var middle: CGFloat?

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard goesOn || elbow else { return }
            let x = rect.width * 0.4, y = middle ?? rect.midY
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: goesOn ? rect.maxY : y))
            if elbow {
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: rect.maxX - 2, y: y))
            }
        }
    }
}
