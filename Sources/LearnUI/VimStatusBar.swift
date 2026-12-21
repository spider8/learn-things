import AppKit
import LearnCore

/// O cursor dos modos Normal e visual: cheio quando o editor tem o foco, só o contorno quando não.
final class BlockCaret: NSView {
    private let color: NSColor
    var glyph = "", font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular), baseline: CGFloat = 0, isFilled = true

    init(color: NSColor) {
        self.color = color
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override var isFlipped: Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }

    override func draw(_ r: NSRect) {
        color.set()
        guard isFilled else {
            NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 2, yRadius: 2).stroke()
            return
        }
        NSBezierPath(roundedRect: bounds, xRadius: 2, yRadius: 2).fill()
        (glyph as NSString).draw(at: NSPoint(x: 0, y: baseline - font.ascender), withAttributes: [.font: font, .foregroundColor: NSColor.textBackgroundColor])
    }
}

/// A faixa de baixo do editor: o modo, a busca sendo digitada, um recado, o comando pela metade.
final class VimStatusBar: NSView {
    /// Numa página com vários editores, só o que tem o foco mostra a faixa e o cursor. O espaço
    /// dela fica reservado em todos, para nada pular quando o foco muda.
    let isQuiet: Bool
    var language: AppLanguage = .en
    private let mode = NSTextField(labelWithString: ""), message = NSTextField(labelWithString: ""), pending = NSTextField(labelWithString: "")
    private lazy var height = heightAnchor.constraint(equalToConstant: 0)
    private let edge: NSColor, background: NSColor?
    private var isBlank = false {
        didSet { if isBlank != oldValue { needsDisplay = true } }
    }

    init(palette: EditorPalette, isQuiet: Bool) {
        self.isQuiet = isQuiet
        edge = palette.gutterEdge ?? .separatorColor
        background = palette.background
        super.init(frame: .zero)
        clipsToBounds = true
        isHidden = true
        height.isActive = true
        mode.textColor = palette.accent
        message.textColor = palette.text
        pending.textColor = palette.lineNumber
        message.lineBreakMode = .byTruncatingHead
        message.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        message.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [mode, message, pending])
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    /// O corpo da faixa, um pouco menor que o do código, como os números da margem.
    private static func bodySize(_ textSize: CGFloat) -> CGFloat { max(10, textSize * 11 / 13) }
    static func height(textSize: CGFloat) -> CGFloat { ceil(bodySize(textSize) * 1.3) + 10 }

    /// O corpo do código, que cresce com o ⌘+.
    var textSize: CGFloat = 13 {
        didSet {
            let size = Self.bodySize(textSize)
            mode.font = .systemFont(ofSize: size, weight: .semibold)
            message.font = .monospacedSystemFont(ofSize: size, weight: .regular)
            pending.font = .monospacedSystemFont(ofSize: size, weight: .regular)
            show(!isHidden)
        }
    }

    func show(_ visible: Bool) {
        isHidden = !visible
        height.constant = visible ? Self.height(textSize: textSize) : 0
    }

    func show(_ engine: VimEngine, focused: Bool) {
        isBlank = isQuiet && !focused
        mode.stringValue = isBlank ? "" : title(engine.mode)
        message.stringValue = isBlank ? "" : engine.commandLine ?? engine.notice?.text(language) ?? ""
        pending.stringValue = isBlank || engine.commandLine != nil ? "" : engine.pending
        mode.setAccessibilityLabel(isBlank ? "" : language.t("Vim mode: ", "Modo vim: ") + mode.stringValue)
    }

    private func title(_ mode: VimEngine.Mode) -> String {
        switch mode {
        case .normal: "Normal"
        case .insert: language.t("Insert", "Inserir")
        case .visual: "Visual"
        case .visualLine: language.t("Visual Line", "Visual de linha")
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        // O fundo é o do código: sem foco, o espaço reservado parece uma linha vazia do editor.
        if let background {
            background.setFill()
            bounds.fill()
        }
        guard !isBlank else { return }
        edge.setFill()
        NSRect(x: 0, y: bounds.maxY - 1, width: bounds.width, height: 1).fill()
    }
}
