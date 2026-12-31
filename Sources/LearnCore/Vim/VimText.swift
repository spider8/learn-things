import Foundation

/// What vim mode needs from the editor. Everything it changes goes through here.
@MainActor public protocol VimText: AnyObject {
    var text: NSString { get }
    var selection: NSRange { get set }
    var clipboard: String? { get set }
    /// How many lines `Ctrl-d` goes down.
    var halfPage: Int { get }
    func replace(_ r: NSRange, with s: String)
    /// The editor's Enter, with the language's indent.
    func insertLineBreak()
    func shift(_ lines: NSRange, levels: Int)
    /// Closes the undo step: what comes next is another one.
    func closeUndoGroup()
    /// Undoes until the text is this one; without it, a single step.
    func undo(to: String?)
    func redo(to: String?)
}

public enum VimKey: Equatable, Sendable {
    case character(Character), ctrl(Character), esc, enter, delete, up, down, left, right, home, end
}

/// What `d`, `c` and `y` keep for `p`.
@MainActor public final class VimRegister {
    /// A single one for all editors: you yank in one exercise and put in another.
    public static let shared = VimRegister()
    public init() {}
    var text = "", linewise = false
}

/// A short message from the engine, which the editor's strip shows in the app's language.
public enum VimNotice: Equatable, Sendable {
    case nothingToUndo, nothingToRedo, savesByItself, noSearchYet, noVisualBlock, noMacros, noMarks, noReplaceMode
    case unknownCommand(String), notFound(String), noOperator(String)

    public func text(_ lang: AppLanguage) -> String {
        switch self {
        case .nothingToUndo: lang.t("nothing to undo", "nada a desfazer")
        case .nothingToRedo: lang.t("nothing to redo", "nada a refazer")
        case .savesByItself: lang.t("the app saves by itself", "o app já salva sozinho")
        case .noSearchYet: lang.t("no search yet", "nenhuma busca ainda")
        case .noVisualBlock: lang.t("no visual block here", "o visual em bloco não existe aqui")
        case .noMacros: lang.t("no macros here", "macros não existem aqui")
        case .noMarks: lang.t("no marks here", "marcas não existem aqui")
        case .noReplaceMode: lang.t("no Replace mode here: Esc to go on", "o modo Substituir não existe aqui: Esc para continuar")
        case .noOperator(let s): lang.t("no \(s) here", "o \(s) não existe aqui")
        case .unknownCommand(let c): lang.t("no command :\(c)", "não há o comando :\(c)")
        case .notFound(let s): lang.t("not found: \(s)", "não achei: \(s)")
        }
    }
}
