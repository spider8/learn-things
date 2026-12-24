import Foundation

/// O que o modo vim precisa do editor. Tudo o que ele muda passa por aqui.
@MainActor public protocol VimText: AnyObject {
    var text: NSString { get }
    var selection: NSRange { get set }
    var clipboard: String? { get set }
    /// Quantas linhas `Ctrl-d` desce.
    var halfPage: Int { get }
    func replace(_ r: NSRange, with s: String)
    /// O Enter do editor, com o recuo da linguagem.
    func insertLineBreak()
    func shift(_ lines: NSRange, levels: Int)
    /// Encerra o passo do desfazer: o que vier depois é outro.
    func closeUndoGroup()
    /// Desfaz até o texto ser este; sem ele, um passo só.
    func undo(to: String?)
    func redo(to: String?)
}

public enum VimKey: Equatable, Sendable {
    case character(Character), ctrl(Character), esc, enter, delete, up, down, left, right, home, end
}

/// O que `d`, `c` e `y` guardam para o `p`.
@MainActor public final class VimRegister {
    /// Um só para todos os editores: copia-se num exercício e cola-se em outro.
    public static let shared = VimRegister()
    public init() {}
    var text = "", linewise = false
}

/// Um recado curto do motor, que a faixa do editor mostra no idioma do app.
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
