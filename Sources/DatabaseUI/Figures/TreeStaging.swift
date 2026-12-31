import LearnCore
import LearnUI
import SwiftUI

/// Where each page, row and key of a `TreeFrame` goes in the scene. The leaves always stay at the
/// bottom: when the tree gains a level, it is the root that goes up.
struct TreeStaging {
    /// The width of a row inside the leaf.
    var slot: CGFloat = 19
    var leafSlots = ToyTree.rowsPerLeaf
    var keySlots = ToyTree.keysPerInterior
    /// How many levels the scene reserves.
    var levels = 3
    /// How many pages fit in the freelist tray; 0 hides it.
    var tray = 0
    var pitch: CGFloat = 70
    /// In a narrow leaf the link would run over the page number.
    var numbersBelow = false
    /// In an index the key is the entry itself: it goes up with the same `id`, leaving no copy.
    var entries = false
    var leafTint = PagePalette.color(.tableLeaf)
    var interiorTint = PagePalette.color(.tableInterior)
    var text: (Int) -> String = { "\($0)" }
    let words: Words

    struct Words {
        let root: String
        let copy: String
        let up: String
        let free: String

        init(_ lang: AppLanguage) {
            root = lang.t("root", "raiz")
            copy = lang.t("copy", "cópia")
            up = lang.t("goes up", "sobe")
            free = lang.t("free list", "lista de livres")
        }
    }

    private static let gap: CGFloat = 11
    private static let inset: CGFloat = 4
    private static let port: CGFloat = 7
    private static let chip: CGFloat = 23
    private static let title: CGFloat = 16
    private static let trayWidth: CGFloat = 30
    private var box: CGFloat { Self.chip + 2 * Self.inset }

    private func leafWidth(_ rows: Int) -> CGFloat { CGFloat(max(rows, leafSlots)) * slot + 2 * Self.inset }
    private func interiorWidth(_ keys: Int) -> CGFloat {
        let count = CGFloat(max(keys, keySlots))
        return count * slot + (count + 1) * Self.port + 2 * Self.inset
    }

    /// The size that serves all the steps.
    func size(_ frames: [TreeFrame]) -> CGSize {
        let widest = frames.map { frame in span(frame.tree.leaves.map { leafWidth(frame.tree.pages[$0]!.keys.count) }) }.max() ?? 0
        let free = tray > 0 ? span(Array(repeating: Self.trayWidth, count: tray)) + 2 * Self.inset : 0
        return CGSize(width: max(widest, free, interiorWidth(0) * 1.4), height: Self.title + CGFloat(levels - 1) * pitch + box + 2 + (tray > 0 ? 62 : 0) + (numbersBelow ? 14 : 0))
    }

    private func span(_ widths: [CGFloat]) -> CGFloat { widths.reduce(0, +) + Self.gap * CGFloat(max(widths.count - 1, 0)) }

    func scene(_ frame: TreeFrame, in size: CGSize) -> StageScene {
        let tree = frame.tree
        var scene = StageScene(), boxes: [Int: CGRect] = [:]
        let levels = tree.levels
        func top(_ level: Int) -> CGFloat { Self.title + CGFloat(self.levels - levels.count + level) * pitch }

        var x = (size.width - span(tree.leaves.map { leafWidth(tree.pages[$0]!.keys.count) })) / 2
        for leaf in tree.leaves {
            let width = leafWidth(tree.pages[leaf]!.keys.count)
            boxes[leaf] = CGRect(x: x, y: top(levels.count - 1), width: width, height: box)
            x += width + Self.gap
        }
        for (level, numbers) in levels.enumerated().dropLast().reversed() {
            var row = numbers.map { number in
                let page = tree.pages[number]!, width = interiorWidth(page.keys.count)
                let middle = (boxes[page.children.first!]!.midX + boxes[page.children.last!]!.midX) / 2
                return CGRect(x: middle - width / 2, y: top(level), width: width, height: box)
            }
            // A page with a single child is wider than it: the neighbors make room, without leaving
            // the scene.
            for i in row.indices.dropFirst() { row[i].origin.x = max(row[i].minX, row[i - 1].maxX + Self.gap) }
            var edge = size.width
            for i in row.indices.reversed() {
                row[i].origin.x = min(row[i].minX, edge - row[i].width)
                edge = row[i].minX - Self.gap
            }
            for (number, rect) in zip(numbers, row) { boxes[number] = rect }
        }

        for number in levels.joined() {
            let page = tree.pages[number]!, rect = boxes[number]!
            let look: StageScene.Box.Look = frame.crowded == number ? .crowded : page.keys.isEmpty && number != ToyTree.root || page.keys.isEmpty && !page.isLeaf ? .empty : .plain
            var box = StageScene.Box(id: "p\(number)", rect: rect, tint: page.isLeaf ? leafTint : interiorTint, look: look)
            box.titleBelow = numbersBelow && page.isLeaf
            box.title = number == ToyTree.root ? "\(number) · \(words.root)" : "\(number)"
            if page.isLeaf {
                box.vacancies = (page.keys.count..<max(leafSlots, page.keys.count)).map { row(rect, $0) }
                for (i, key) in page.keys.enumerated() {
                    let source = frame.copiedFrom == key || frame.lifting == key || entries && frame.moved.contains(key)
                    scene.chips.append(.init(id: "r\(key)", text: text(key), rect: row(rect, i), tint: leafTint, look: source ? .lit : frame.fresh.contains(key) ? .fresh : .plain))
                    // The copy starts on top of the row, and in the next step goes up from there.
                    if frame.lifting == key, !entries { scene.chips.append(.init(id: "k\(key)", text: text(key), rect: row(rect, i), tint: interiorTint, look: .lit)) }
                }
            } else {
                for (i, key) in page.keys.enumerated() {
                    let rises = frame.crowded == number && frame.cut == i
                    scene.chips.append(.init(id: entries ? "r\(key)" : "k\(key)", text: text(key), rect: keyRect(rect, i), tint: interiorTint, look: rises || frame.moved.contains(key) ? .lit : .plain))
                }
                // Child i leaves from the gap before key i; the last one, from the gap after the last key.
                let known = page.children.filter { !frame.waiting.contains($0) }
                for (i, child) in known.enumerated() {
                    let to = boxes[child]!
                    scene.links.append(.init(id: "e\(child)", from: CGPoint(x: port(rect, i), y: rect.maxY), to: CGPoint(x: to.midX, y: to.minY)))
                }
            }
            scene.boxes.append(box)
            if page.isLeaf, frame.crowded == number, let cut = frame.cut {
                let x = rect.minX + Self.inset + CGFloat(cut) * slot
                scene.links.append(.init(id: "cut", from: CGPoint(x: x, y: rect.minY - 7), to: CGPoint(x: x, y: rect.maxY + 7), look: .cut))
            }
        }

        // The entry that stayed in neither half waits between them, on its way to the parent.
        if entries, let key = frame.lifting, let pair = levels.last, let left = boxes[pair[0]], let right = boxes[pair[1]] {
            let middle = CGRect(x: (left.maxX + right.minX - slot) / 2, y: left.minY - Self.chip - 17, width: slot, height: Self.chip)
            scene.chips.append(.init(id: "r\(key)", text: text(key), rect: middle, tint: interiorTint, look: .lit))
        }
        trail(frame, &scene)
        if tray > 0 { addTray(tree, size, &scene) }
        return scene
    }

    private func row(_ box: CGRect, _ i: Int) -> CGRect {
        CGRect(x: box.minX + Self.inset + CGFloat(i) * slot + 0.75, y: box.minY + Self.inset, width: slot - 1.5, height: Self.chip)
    }

    private func keyRect(_ box: CGRect, _ i: Int) -> CGRect {
        CGRect(x: box.minX + Self.inset + Self.port + CGFloat(i) * (slot + Self.port), y: box.minY + Self.inset, width: slot, height: Self.chip)
    }

    private func port(_ box: CGRect, _ i: Int) -> CGFloat { box.minX + Self.inset + Self.port / 2 + CGFloat(i) * (slot + Self.port) }

    /// The path the key went up by, with what happened to it written beside it.
    private func trail(_ frame: TreeFrame, _ scene: inout StageScene) {
        let from: CGPoint, to: CGRect, text: String
        if let key = frame.copiedFrom, let source = scene.chips.first(where: { $0.id == "r\(key)" }), let target = scene.chips.first(where: { $0.id == "k\(key)" }) {
            (from, to, text) = (CGPoint(x: source.rect.midX, y: source.rect.minY), target.rect, words.copy)
        } else if case .rose(let key, _, _) = frame.event, let target = scene.chips.first(where: { $0.id == (entries ? "r\(key)" : "k\(key)") }) {
            (from, to, text) = (CGPoint(x: target.rect.midX, y: target.rect.midY + pitch), target.rect, words.up)
        } else { return }
        scene.links.append(.init(id: "trail", from: from, to: CGPoint(x: to.midX, y: to.maxY + 2), look: .trail))
        // Beside the parent's page: its number is on top, and the links run through the middle of the way.
        guard let parent = scene.boxes.first(where: { $0.rect.contains(CGPoint(x: to.midX, y: to.midY)) }) else { return }
        scene.labels.append(.init(id: "trail", text: text, at: CGPoint(x: parent.rect.maxX + 24, y: parent.rect.midY), tint: Theme.warn))
    }

    private func addTray(_ tree: ToyTree, _ size: CGSize, _ scene: inout StageScene) {
        let top = Self.title + CGFloat(levels - 1) * pitch + box + 24 + (numbersBelow ? 14 : 0)
        let width = span(Array(repeating: Self.trayWidth, count: tray)) + 2 * Self.inset
        let frame = CGRect(x: (size.width - width) / 2, y: top, width: width, height: 38)
        scene.boxes.insert(.init(id: "tray", rect: frame, tint: Theme.tertiary, look: .empty, title: words.free), at: 0)
        for (i, number) in tree.free.enumerated() {
            let rect = CGRect(x: frame.minX + Self.inset + CGFloat(i) * (Self.trayWidth + Self.gap), y: frame.minY + 7, width: Self.trayWidth, height: 24)
            scene.boxes.append(.init(id: "p\(number)", rect: rect, tint: Theme.tertiary))
            scene.chips.append(.init(id: "f\(number)", text: "\(number)", rect: rect, tint: .clear))
        }
    }

    /// The tree read from top to bottom.
    static func spoken(_ tree: ToyTree, _ lang: AppLanguage, text: (Int) -> String = { "\($0)" }) -> String {
        tree.levels.map { level in
            level.map { number in
                let keys = tree.pages[number]!.keys.map(text).joined(separator: " ")
                return lang.t("page \(number): ", "página \(number): ") + (keys.isEmpty ? lang.t("empty", "vazia") : keys)
            }.joined(separator: ", ")
        }.joined(separator: "; ")
    }
}
