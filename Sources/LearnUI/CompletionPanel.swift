import AppKit
import LearnCore
import SwiftUI

/// The small autocomplete window. It is a child of the editor's window and never gets the keyboard:
/// a popover would take focus from the code.
final class CompletionPanel: NSPanel {
    let content: CompletionView
    private var line = NSRect.zero
    private var isAbove = false

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(onAccept: @escaping (Int) -> Void) {
        content = CompletionView(onAccept: onAccept)
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = true
        animationBehavior = .none
        contentView = content
    }

    /// `line` is the cursor's line on screen, from the word being completed.
    func show(_ items: [CompletionItem], at line: NSRect, pointSize: CGFloat, opening: Bool, over editor: NSView, language: AppLanguage) {
        appearanceSource = editor
        content.show(items, pointSize: pointSize, keepingWidth: !opening, language: language)
        self.line = line
        // The side is chosen on opening: while filtering, the list shrinks, but doesn't jump to the
        // other one.
        if opening {
            let room = room()
            isAbove = room.below < content.tallestHeight && room.above > room.below
        }
        fit()
        // A window that isn't on screen, like the tests' one, doesn't show the child.
        if parent == nil, let window = editor.window, window.isVisible { window.addChildWindow(self, ordered: .above) }
    }

    func select(_ index: Int) {
        content.select(index)
        fit()
    }

    func move(to line: NSRect) {
        self.line = line
        fit()
    }

    func dismiss() {
        parent?.removeChildWindow(self)
        orderOut(nil)
    }

    private static let gap: CGFloat = 3

    private var screenArea: NSRect {
        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: line.minX, y: line.midY)) } ?? NSScreen.main
        return screen?.visibleFrame.insetBy(dx: 4, dy: 4) ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
    }

    private func room() -> (below: CGFloat, above: CGFloat) {
        let area = screenArea
        return (line.minY - Self.gap - area.minY, area.maxY - line.maxY - Self.gap)
    }

    private func fit() {
        let room = room()
        content.isDocOnTop = isAbove
        let size = content.fittingSize(maxHeight: isAbove ? room.above : room.below)
        setFrame(Self.frame(size, line: line, nameOffset: content.nameOffset, above: isAbove, in: screenArea), display: true)
        content.layoutSubtreeIfNeeded()
        content.revealSelection()
        invalidateShadow()
    }

    /// The names stay in the column of the typed word, and the whole window, inside the screen.
    static func frame(_ size: NSSize, line: NSRect, nameOffset: CGFloat, above: Bool, in visible: NSRect) -> NSRect {
        let x = min(max(line.minX - nameOffset, visible.minX), visible.maxX - size.width)
        let y = above ? line.maxY + gap : line.minY - gap - size.height
        return NSRect(x: x.rounded(), y: min(max(y, visible.minY), visible.maxY - size.height).rounded(), width: size.width, height: size.height)
    }
}

/// What you see in the small window: the rows and, separated by a hairline, the chosen one's documentation.
final class CompletionView: NSView, NSTableViewDataSource, NSTableViewDelegate {
    private static let margin: CGFloat = 5
    private static let docPadding = NSSize(width: 11, height: 8)
    private static let widths: ClosedRange<CGFloat> = 320...560
    private static let visibleRows = 8

    private let background = NSVisualEffectView()
    private let scroll = NSScrollView()
    let table: CompletionTable
    let doc = NSTextField(wrappingLabelWithString: "")
    private let edges = CompletionEdges()

    private(set) var items: [CompletionItem] = []
    private var language = AppLanguage.en
    private var pointSize: CGFloat = 13
    private var width: CGFloat = 0
    private var docHeight: CGFloat = 0
    /// With the window above the line, the documentation goes on top and the rows stay next to the cursor.
    var isDocOnTop = false

    init(onAccept: @escaping (Int) -> Void) {
        table = CompletionTable(onAccept: onAccept)
        super.init(frame: .zero)
        background.material = .popover
        background.state = .active
        background.maskImage = Self.mask
        table.addTableColumn(NSTableColumn(identifier: .init("item")))
        table.headerView = nil
        table.style = .plain
        table.backgroundColor = .clear
        table.intercellSpacing = .zero
        table.refusesFirstResponder = true
        table.allowsEmptySelection = false
        table.dataSource = self
        table.delegate = self
        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        // The fixed scroll bar would cover the end of the signatures.
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        doc.isSelectable = false
        doc.lineBreakMode = .byWordWrapping
        doc.cell?.truncatesLastVisibleLine = true
        for view in [background, scroll, doc, edges] { addSubview(view) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override var isFlipped: Bool { true }

    static let radius = Theme.rowRadius + margin

    private static let mask: NSImage = {
        let image = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2 + 1), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }()

    func show(_ items: [CompletionItem], pointSize: CGFloat, keepingWidth: Bool, language: AppLanguage) {
        self.items = items
        self.pointSize = pointSize
        self.language = language
        table.setAccessibilityLabel(language.t("Suggestions", "Sugestões"))
        let font = EditorPalette.font(pointSize)
        table.rowHeight = ceil(font.ascender - font.descender) + 6
        let longest = items.map { ($0.signature as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        let wanted = min(max(rowWidth(longest), Self.widths.lowerBound), Self.widths.upperBound)
        // While filtering, the width doesn't shrink: the window would dance on every letter.
        width = keepingWidth ? max(width, wanted) : wanted
        table.reloadData()
        select(0)
    }

    func select(_ index: Int) {
        table.selectRowIndexes([index], byExtendingSelection: false)
        doc.attributedStringValue = details(items[index])
    }

    func revealSelection() { table.scrollRowToVisible(table.selectedRow) }

    /// From the window's corner to where the names start.
    var nameOffset: CGFloat { Self.margin + CompletionCell.labelOffset(pointSize) }

    /// When there is more than fits, the last row shows halfway: the scroll bar stays hidden.
    private var listHeight: CGFloat {
        let rows = items.count > Self.visibleRows ? CGFloat(Self.visibleRows) + 0.5 : CGFloat(items.count)
        return table.rowHeight * rows + 2 * Self.margin
    }

    /// The height with the longest documentation, to choose the side that works for all.
    var tallestHeight: CGFloat {
        listHeight + (items.map { height(of: details($0), maxHeight: .greatestFiniteMagnitude) }.max() ?? 0)
    }

    func fittingSize(maxHeight: CGFloat) -> NSSize {
        docHeight = height(of: doc.attributedStringValue, maxHeight: maxHeight - listHeight)
        needsLayout = true
        return NSSize(width: width, height: listHeight + docHeight)
    }

    private var proseFont: NSFont { .systemFont(ofSize: max(11, pointSize * 12 / 13)) }

    private func rowWidth(_ signature: CGFloat) -> CGFloat { ceil(nameOffset + signature) + Self.margin + 12 }

    /// The documentation and, above it, the whole signature when the row cuts it off.
    private func details(_ item: CompletionItem) -> NSAttributedString {
        let text = prose(item.doc)
        let signature = (item.signature as NSString).size(withAttributes: [.font: EditorPalette.font(pointSize)]).width
        guard rowWidth(signature) > width else { return text }
        let result = NSMutableAttributedString(string: item.signature, attributes: [
            .font: EditorPalette.font(proseFont.pointSize), .foregroundColor: NSColor(Theme.text),
        ])
        if text.length > 0 { result.append(NSAttributedString(string: "\n")) }
        result.append(text)
        return result
    }

    /// What is between backticks comes out in the code font, without the backticks.
    private func prose(_ text: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for (i, part) in text.components(separatedBy: "`").enumerated() {
            let font = i.isMultiple(of: 2) ? proseFont : EditorPalette.font(proseFont.pointSize)
            result.append(NSAttributedString(string: part, attributes: [.font: font, .foregroundColor: NSColor(Theme.prose)]))
        }
        return result
    }

    private func height(of text: NSAttributedString, maxHeight: CGFloat) -> CGFloat {
        guard text.length > 0 else { return 0 }
        let box = NSSize(width: width - 2 * Self.docPadding.width, height: .greatestFiniteMagnitude)
        let measure = NSTextField(wrappingLabelWithString: "")
        measure.attributedStringValue = text
        let whole = ceil(measure.sizeThatFits(box).height), padding = 2 * Self.docPadding.height
        guard whole + padding > maxHeight else { return whole + padding }
        // Only the whole lines that fit on screen.
        let line = ceil(NSLayoutManager().defaultLineHeight(for: proseFont))
        return max(1, floor((maxHeight - padding) / line)) * line + padding
    }

    override func layout() {
        super.layout()
        background.frame = bounds
        edges.frame = bounds
        let listTop = isDocOnTop ? docHeight : 0
        scroll.frame = NSRect(x: Self.margin, y: listTop + Self.margin, width: bounds.width - 2 * Self.margin, height: listHeight - 2 * Self.margin)
        table.sizeLastColumnToFit()
        doc.isHidden = docHeight == 0
        let docTop = isDocOnTop ? 0 : listHeight
        doc.frame = NSRect(x: 0, y: docTop, width: bounds.width, height: docHeight).insetBy(dx: Self.docPadding.width, dy: Self.docPadding.height)
        edges.divider = docHeight == 0 ? nil : isDocOnTop ? docHeight : listHeight
    }

    // MARK: as linhas

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = CompletionRow()
        view.setAccessibilityLabel("\(items[row].signature), \(items[row].kind.title(language))")
        return view
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        CompletionCell(items[row], pointSize: pointSize)
    }
}

/// A click accepts right away. The window is never the key window, and without `acceptsFirstMouse`
/// the first click would be lost.
final class CompletionTable: NSTableView {
    private let onAccept: (Int) -> Void

    init(onAccept: @escaping (Int) -> Void) {
        self.onAccept = onAccept
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        let row = row(at: convert(event.locationInWindow, from: nil))
        if row >= 0 { onAccept(row) }
    }
}

private final class CompletionRow: NSTableRowView {
    // Outside the key window the choice would be gray, as in an unfocused list.
    override var isEmphasized: Bool {
        get { true }
        set {}
    }

    // The table puts the cell in the tree even with `setAccessibilityElement(false)`: only a row
    // without children is read once.
    override func accessibilityChildren() -> [Any]? { [] }

    override func drawSelection(in dirtyRect: NSRect) {
        NSColor.selectedContentBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: Theme.rowRadius, yRadius: Theme.rowRadius).fill()
    }
}

private final class CompletionCell: NSTableCellView {
    private static let padding: CGFloat = 6
    private static func iconSize(_ pointSize: CGFloat) -> CGFloat { ceil(pointSize * 1.25) }
    static func labelOffset(_ pointSize: CGFloat) -> CGFloat { padding + iconSize(pointSize) + 6 }

    private let item: CompletionItem
    private let pointSize: CGFloat
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")

    init(_ item: CompletionItem, pointSize: CGFloat) {
        self.item = item
        self.pointSize = pointSize
        super.init(frame: .zero)
        icon.image = NSImage(systemSymbolName: item.kind.symbol, accessibilityDescription: nil)
        icon.symbolConfiguration = .init(pointSize: pointSize, weight: .regular)
        addSubview(icon)
        addSubview(label)
        // The row (`CompletionRow`) is what gets read. In an NSControl the accessibility element is
        // the cell, and hiding only the view left the icon and the signature exposed.
        for part in [icon, label] {
            part.setAccessibilityElement(false)
            part.cell?.setAccessibilityElement(false)
        }
        setAccessibilityElement(false)
        paint()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { paint() }
    }

    private func paint() {
        let isSelected = backgroundStyle == .emphasized
        let main = isSelected ? NSColor.alternateSelectedControlTextColor : NSColor(Theme.text)
        let rest = isSelected ? main.withAlphaComponent(0.85) : NSColor(Theme.secondary)
        icon.contentTintColor = isSelected ? main : item.kind.color
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        let text = NSMutableAttributedString(string: item.signature, attributes: [.font: EditorPalette.font(pointSize), .foregroundColor: rest, .paragraphStyle: style])
        let name = (item.signature as NSString).range(of: item.name)
        if name.location != NSNotFound { text.addAttribute(.foregroundColor, value: main, range: name) }
        label.attributedStringValue = text
    }

    override func layout() {
        super.layout()
        let side = Self.iconSize(pointSize), height = label.intrinsicContentSize.height
        icon.frame = NSRect(x: Self.padding, y: (bounds.height - side) / 2, width: side, height: side)
        // The label has 2 pt of space before the text.
        let x = Self.labelOffset(pointSize) - 2
        label.frame = NSRect(x: x, y: ((bounds.height - height) / 2).rounded(), width: bounds.width - x - 4, height: height)
    }
}

/// The outline and the line between the rows and the documentation, on top of the material.
private final class CompletionEdges: NSView {
    var divider: CGFloat? {
        didSet { needsDisplay = true }
    }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(Theme.hairline).set()
        if let divider { NSRect(x: 0, y: divider - 0.5, width: bounds.width, height: 1).fill(using: .sourceOver) }
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: CompletionView.radius - 0.5, yRadius: CompletionView.radius - 0.5).stroke()
    }
}

extension CompletionItem.Kind {
    /// The initial works in both languages.
    var symbol: String {
        switch self {
        case .method: "m.square.fill"
        case .property: "p.square.fill"
        case .function: "f.square.fill"
        case .variable: "v.square.fill"
        case .type: "t.square.fill"
        }
    }

    var color: NSColor {
        switch self {
        case .method, .function: NSColor(TokenPalette.identifier)
        case .property: NSColor(TokenPalette.keyword)
        case .variable: NSColor(TokenPalette.number)
        case .type: NSColor(TokenPalette.type)
        }
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .method: language.t("method", "método")
        case .property: language.t("property", "propriedade")
        case .function: language.t("function", "função")
        case .variable: language.t("variable", "variável")
        case .type: language.t("type", "tipo")
        }
    }
}
