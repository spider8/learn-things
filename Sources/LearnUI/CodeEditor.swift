import AppKit
import LearnCore
import SwiftUI

/// O que o editor sabe de uma linguagem: como pintar o código e como editá-lo.
public struct EditorLanguage: Sendable {
    public let editing: EditingStyle
    public let highlight: @Sendable (String) -> [HighlightSpan]
    /// O autocomplete; nil nas linguagens que não têm.
    public let complete: Completer?

    public init(editing: EditingStyle, complete: Completer? = nil, highlight: @escaping @Sendable (String) -> [HighlightSpan]) {
        self.editing = editing
        self.complete = complete
        self.highlight = highlight
    }
}

/// Uma marca numa linha do editor: um erro de compilação ou de sintaxe, a linha que lançou a
/// exceção ou o pânico, um aviso.
public struct LineMark: Equatable, Sendable {
    public enum Severity: Sendable { case error, warning }

    public let line: Int
    public let message: String
    public let severity: Severity

    public init(line: Int, message: String, severity: Severity = .error) {
        self.line = line
        self.message = message
        self.severity = severity
    }
}

/// Pedido para levar o cursor até uma linha. Cada pedido é novo, mesmo para a mesma linha.
public struct LineReveal: Equatable, Sendable {
    public let line: Int
    private let id = UUID()

    public init(line: Int) { self.line = line }
}

/// Editor de código dos cursos: realce e recuo da linguagem, números de linha com as marcas,
/// ⌘/ comenta e ⌘↩ chama `onRun`. O corpo é `fontSize` vezes a escala de Visualizar ▸
/// Aumentar o texto.
public struct CodeEditor: NSViewRepresentable {
    @Binding var text: String
    let language: EditorLanguage
    let palette: EditorPalette
    var marks: [LineMark]
    /// Linha a destacar, por exemplo o comando selecionado no resultado ou a chamada no trace.
    var focusLine: Int?
    var revealLine: LineReveal?
    /// O arquivo à mostra, quando o mesmo editor passa por vários: trocar de arquivo não entra
    /// no desfazer, e cada um guarda o seu.
    var document: AnyHashable?
    /// Margem com números de linha; editores pequenos dentro do texto podem dispensar.
    var lineNumbers: Bool
    var fontSize: CGFloat
    /// Falso para mostrar um programa que só se lê, como nos exercícios de previsão.
    var editable: Bool
    /// Quebra linhas longas na largura visível para evitar cortes em janelas estreitas.
    var wrapsLines: Bool
    /// Um de vários editores na mesma página: a faixa do modo vim só aparece no que tem o foco.
    var sharesPage: Bool
    /// O que o VoiceOver diz do editor além do tipo: o nome do arquivo, a sessão.
    var name: String?
    var onRun: (() -> Void)?
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    @AppStorage(SettingsKey.relativeLineNumbers) private var relativeLineNumbers = true

    public init(text: Binding<String>, language: EditorLanguage, palette: EditorPalette, marks: [LineMark] = [],
                focusLine: Int? = nil, revealLine: LineReveal? = nil, document: AnyHashable? = nil,
                lineNumbers: Bool = true, fontSize: CGFloat = 13, editable: Bool = true, wrapsLines: Bool = true, sharesPage: Bool = false,
                name: String? = nil, onRun: (() -> Void)? = nil) {
        _text = text
        self.language = language
        self.palette = palette
        self.marks = marks
        self.focusLine = focusLine
        self.revealLine = revealLine
        self.document = document
        self.lineNumbers = lineNumbers
        self.fontSize = fontSize
        self.editable = editable
        self.wrapsLines = wrapsLines
        self.sharesPage = sharesPage
        self.name = name
        self.onRun = onRun
    }

    /// Quanto a faixa do modo vim ocupa embaixo do código, para quem calcula a altura do editor.
    public static func vimBarHeight(fontSize: CGFloat) -> CGFloat { VimStatusBar.height(textSize: fontSize) }

    private func accessibilityLabel(_ language: AppLanguage) -> String {
        let kind = editable ? language.t("Code editor", "Editor de código") : language.t("Code", "Código")
        return [kind, name].compactMap { $0 }.joined(separator: ", ")
    }

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    public func makeNSView(context: Context) -> NSView {
        let scroll = PassthroughScrollView()
        scroll.automaticallyAdjustsContentInsets = false
        scroll.drawsBackground = palette.background != nil
        if let background = palette.background { scroll.backgroundColor = background }
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = !wrapsLines
        scroll.autohidesScrollers = true

        // TextKit 1 montado à mão: a margem e as marcas de linha usam o NSLayoutManager, e pedir
        // o layoutManager a um editor TextKit 2 o rebaixaria no meio do caminho.
        let storage = CodeStorage.make()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let unlimited = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        let container = NSTextContainer(size: wrapsLines ? NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude) : unlimited)
        container.widthTracksTextView = wrapsLines
        layout.addTextContainer(container)

        let editor = EditorTextView(frame: .zero, textContainer: container)
        editor.autoresizingMask = [.width, .height]
        editor.minSize = .zero
        editor.maxSize = unlimited
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = !wrapsLines
        editor.backgroundColor = .clear
        editor.drawsBackground = false
        editor.insertionPointColor = palette.accent
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.smartInsertDeleteEnabled = false
        editor.allowsUndo = true
        editor.usesFindBar = true
        editor.isIncrementalSearchingEnabled = true
        editor.textContainerInset = NSSize(width: 6, height: 10)
        editor.isEditable = editable
        editor.setAccessibilityLabel(accessibilityLabel(context.environment.appLanguage))
        editor.style = language.editing
        editor.completion.complete = language.complete
        editor.completion.language = context.environment.appLanguage
        editor.delegate = context.coordinator
        editor.onRun = { [weak coordinator = context.coordinator] in coordinator?.parent.onRun?() }
        editor.onWidthChange = { [weak coordinator = context.coordinator] in coordinator?.widthChanged() }
        editor.onAppearanceChange = { [weak coordinator = context.coordinator] in coordinator?.rehighlight() }
        scroll.documentView = editor

        let host = NSView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(scroll)
        let statusBar = VimStatusBar(palette: palette, isQuiet: sharesPage)
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(statusBar)
        var constraints = [
            scroll.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: host.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            statusBar.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ]
        // A margem fica ao lado da rolagem, e não como NSRulerView: no macOS 26 a régua vertical
        // ganha uma borda rígida que o sistema estica até o topo da janela, um fio por cima de
        // tudo. De quebra, o texto rolado para o lado não passa por baixo dos números.
        if lineNumbers {
            let gutter = LineNumberGutter(textView: editor, palette: palette)
            gutter.translatesAutoresizingMaskIntoConstraints = false
            host.addSubview(gutter)
            constraints += [
                gutter.leadingAnchor.constraint(equalTo: host.leadingAnchor),
                gutter.topAnchor.constraint(equalTo: host.topAnchor),
                gutter.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
                scroll.leadingAnchor.constraint(equalTo: gutter.trailingAnchor),
            ]
            scroll.contentView.postsBoundsChangedNotifications = true
            gutter.observe(scroll.contentView)
            gutter.isRelative = relativeLineNumbers
            context.coordinator.gutter = gutter
        } else {
            constraints.append(scroll.leadingAnchor.constraint(equalTo: host.leadingAnchor))
        }
        NSLayoutConstraint.activate(constraints)

        let c = context.coordinator
        c.textView = editor
        c.statusBar = statusBar
        statusBar.language = context.environment.appLanguage
        c.document = document
        c.pointSize = fontSize * context.environment.textScale
        editor.string = text
        c.applyFont()
        // O arquivo abre no começo, e não com o cursor no fim do texto.
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        c.setVim(vimMode && editable)
        return host
    }

    public func updateNSView(_ host: NSView, context: Context) {
        let c = context.coordinator
        c.parent = self
        guard let tv = c.textView else { return }
        tv.isEditable = editable
        tv.style = language.editing
        tv.completion.complete = language.complete
        if !editable || language.complete == nil { tv.completion.close() }
        if c.document != document {
            c.load(text, as: document)
        } else if tv.string != text {
            c.replace(with: text)
        }
        c.setVim(vimMode && editable)
        c.gutter?.isRelative = relativeLineNumbers
        let language = context.environment.appLanguage
        tv.completion.language = language
        tv.setAccessibilityLabel(accessibilityLabel(language))
        if c.statusBar?.language != language {
            c.statusBar?.language = language
            tv.vim?.refresh()
        }
        let size = fontSize * context.environment.textScale
        if c.pointSize != size {
            c.pointSize = size
            c.applyFont()
        }
        if c.appliedMarks != marks || c.appliedFocus != focusLine {
            c.appliedMarks = marks
            c.appliedFocus = focusLine
            c.paintLines()
        }
        if let request = revealLine, c.revealed != request {
            c.revealed = request
            c.reveal(line: request.line)
        }
    }

    @MainActor
    public final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        weak var textView: EditorTextView?
        weak var gutter: LineNumberGutter?
        weak var statusBar: VimStatusBar?
        var document: AnyHashable?
        var pointSize: CGFloat = 13
        var appliedMarks: [LineMark] = []
        var appliedFocus: Int?
        var revealed: LineReveal?
        /// A largura, em letras, com que os recuos foram postos.
        private var wrapped = 0

        /// O desfazer deste editor. Sem ele valeria o da janela, um só para todos: numa página com
        /// vários cartões, o ⌘Z de um desfazia o que foi digitado em outro.
        private var undoManager = UndoManager()
        /// O desfazer dos outros arquivos que passaram por aqui, com o texto em que cada um ficou.
        private var parked: [AnyHashable?: (undo: UndoManager, text: String)] = [:]

        init(_ parent: CodeEditor) { self.parent = parent }

        public func undoManager(for view: NSTextView) -> UndoManager? { undoManager }

        public func textDidChange(_ notification: Notification) {
            guard let tv = textView else { return }
            if parent.text != tv.string { parent.text = tv.string }
            rehighlight()
            tv.vim?.textChanged()
        }

        func setVim(_ on: Bool) {
            guard let tv = textView, let statusBar, (tv.vim != nil) != on else { return }
            tv.vim?.detach()
            tv.vim = on ? VimController(tv, statusBar: statusBar, gutter: gutter, palette: parent.palette) : nil
        }

        /// Texto novo vindo de fora, como uma edição e não `tv.string = …`: assim "Recomeçar" e
        /// "Carregar no editor" entram no desfazer e ⌘Z devolve o código de antes.
        func replace(with text: String) {
            guard let tv = textView else { return }
            tv.vim?.leaveInsert()
            let caret = tv.selectedRange().location
            let all = NSRange(location: 0, length: (tv.string as NSString).length)
            if tv.shouldChangeText(in: all, replacementString: text) {
                tv.replaceCharacters(in: all, with: text)
                tv.didChangeText()
            } else {
                tv.completion.close()
                tv.string = text
                rehighlight()
            }
            tv.setSelectedRange(NSRange(location: min(caret, (text as NSString).length), length: 0))
        }

        /// Outro arquivo no mesmo editor, com o desfazer dele. Se o texto mudou enquanto o arquivo
        /// estava fora, os passos guardados não servem mais.
        func load(_ text: String, as next: AnyHashable?) {
            guard let tv = textView else { return }
            tv.completion.close()
            tv.breakUndoCoalescing()
            parked[document] = (undoManager, tv.string)
            document = next
            let saved = parked.removeValue(forKey: next)
            undoManager = saved?.text == text ? saved!.undo : UndoManager()
            tv.string = text
            tv.setSelectedRange(NSRange(location: 0, length: 0))
            tv.scrollRangeToVisible(NSRange(location: 0, length: 0))
            rehighlight()
            tv.vim?.reset()
        }

        /// Troca o corpo do editor e da margem, por exemplo depois de ⌘+.
        func applyFont() {
            guard let tv = textView else { return }
            let font = EditorPalette.font(pointSize)
            tv.font = font
            tv.typingAttributes = [.font: font, .foregroundColor: parent.palette.text]
            gutter?.textSize = pointSize
            statusBar?.textSize = pointSize
            rehighlight()
            tv.vim?.refresh()
        }

        /// Quantas letras cabem numa linha da tela. Antes do primeiro layout o editor ainda não tem largura.
        private func wrapColumns(_ font: NSFont) -> Int {
            guard let container = textView?.textContainer else { return 0 }
            let room = container.size.width - 2 * container.lineFragmentPadding
            return max(Int(room / (" " as NSString).size(withAttributes: [.font: font]).width), 0)
        }

        /// O recuo depende da largura, e a coluna mudou.
        func widthChanged() {
            guard parent.wrapsLines, let storage = textView?.textStorage, wrapColumns(EditorPalette.font(pointSize)) != wrapped else { return }
            storage.beginEditing()
            indentContinuations(of: storage, font: EditorPalette.font(pointSize))
            storage.endEditing()
        }

        /// A continuação de uma linha longa fica dois espaços à direita do recuo dela. Numa coluna estreita o recuo de
        /// todas as linhas encolhe, ou, onde ele também alinha, a continuação para num terço da largura.
        private func indentContinuations(of storage: NSTextStorage, font: NSFont) {
            let text = storage.string as NSString, all = NSRange(location: 0, length: text.length)
            let column = (" " as NSString).size(withAttributes: [.font: font]).width
            let width = wrapColumns(font)
            wrapped = width
            var lines: [(range: NSRange, blanks: Int, columns: Int)] = []
            var start = 0
            while start < text.length {
                let range = text.lineRange(for: NSRange(location: start, length: 0))
                var columns = 0, end = range.location
                while end < NSMaxRange(range) {
                    let c = text.character(at: end)
                    if c == 0x20 { columns += 1 } else if c == 0x09 { columns = (columns / 4 + 1) * 4 } else { break }
                    end += 1
                }
                lines.append((range, end - range.location, columns))
                start = NSMaxRange(range)
            }
            let editing = parent.language.editing
            let shown = editing.indentsByLevel
                ? CodeWrap.indentScale(deepest: lines.map(\.columns).max() ?? 0, level: editing.indent == "\t" ? 4 : editing.indent.count, width: width) : 1
            storage.removeAttribute(.kern, range: all)
            var styles: [Int: NSParagraphStyle] = [:]
            for line in lines {
                if styles[line.columns] == nil, let style = EditorPalette.paragraph(font).mutableCopy() as? NSMutableParagraphStyle {
                    style.defaultTabInterval *= shown
                    style.headIndent = column * (editing.indentsByLevel ? CGFloat(line.columns) * shown + CGFloat(CodeWrap.hanging)
                        : CGFloat(CodeWrap.continuation(indent: line.columns, width: width)))
                    styles[line.columns] = style
                }
                if let style = styles[line.columns] { storage.addAttribute(.paragraphStyle, value: style, range: line.range) }
                if shown < 1, line.blanks > 0 { storage.addAttribute(.kern, value: column * (shown - 1), range: NSRange(location: line.range.location, length: line.blanks)) }
            }
        }

        func rehighlight() {
            guard let tv = textView, let storage = tv.textStorage else { return }
            let palette = parent.palette
            let full = NSRange(location: 0, length: storage.length)
            let font = EditorPalette.font(pointSize)
            let keywordFont = EditorPalette.font(pointSize, weight: .semibold)
            let commentFont = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            storage.beginEditing()
            storage.setAttributes([.font: font, .foregroundColor: palette.text, .paragraphStyle: EditorPalette.paragraph(font)], range: full)
            if parent.wrapsLines { indentContinuations(of: storage, font: font) }
            for span in parent.language.highlight(tv.string) where NSMaxRange(span.range) <= storage.length {
                storage.addAttribute(.foregroundColor, value: palette.token(span.kind), range: span.range)
                if span.kind == .keyword {
                    storage.addAttribute(.font, value: keywordFont, range: span.range)
                } else if span.kind == .comment {
                    storage.addAttribute(.font, value: commentFont, range: span.range)
                }
            }
            storage.endEditing()
            paintLines()
        }

        /// Fundo nas linhas marcadas, como atributo temporário: não entra no desfazer.
        func paintLines() {
            guard let tv = textView, let lm = tv.layoutManager else { return }
            let palette = parent.palette
            let ns = tv.string as NSString
            lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: ns.length))
            // Erro por cima de aviso quando os dois caem na mesma linha.
            var byLine: [Int: LineMark.Severity] = [:]
            for mark in parent.marks where byLine[mark.line] != .error { byLine[mark.line] = mark.severity }
            for (line, severity) in byLine {
                if let r = ns.rangeOfLine(line) {
                    lm.addTemporaryAttribute(.backgroundColor, value: palette.wash(severity), forCharacterRange: r)
                }
            }
            if let line = parent.focusLine, let r = ns.rangeOfLine(line) {
                lm.addTemporaryAttribute(.backgroundColor, value: palette.focusWash, forCharacterRange: r)
            }
            gutter?.marks = byLine
            gutter?.focusLine = parent.focusLine
            gutter?.needsDisplay = true
        }

        func reveal(line: Int) {
            guard let tv = textView, let r = (tv.string as NSString).rangeOfLine(line) else { return }
            tv.window?.makeFirstResponder(tv)
            tv.setSelectedRange(NSRange(location: r.location, length: 0))
            tv.scrollRangeToVisible(r)
            tv.showFindIndicator(for: r)
        }
    }
}
