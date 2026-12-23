import Foundation

/// O que o aluno escreveu refazendo um exercício na revisão, enquanto ela não tem resultado. Fica no
/// progresso do curso, ao lado do código salvo e sem tocar nele.
public struct ReviewDraft: Codable, Equatable, Sendable {
    public var code: String
    public var hintsShown: Int
    /// Esconder as dicas não desfaz o "difícil".
    public var usedHints: Bool

    public init(code: String, hintsShown: Int, usedHints: Bool) {
        self.code = code
        self.hintsShown = hintsShown
        self.usedHints = usedHints
    }
}
