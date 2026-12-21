import Foundation

/// Uma linha da lista que o editor abre depois do ponto.
public struct CompletionItem: Equatable, Sendable, Identifiable {
    public enum Kind: Sendable { case method, property, function, variable, type }

    public let name: String
    public let kind: Kind
    /// A assinatura inteira, como no código: `match(p: Pattern): string | null`.
    public let signature: String
    /// A documentação, em texto corrido e sem as marcas `@param`; vazia quando não há.
    public let doc: String
    /// O que entra no lugar da palavra começada, com os parênteses quando é uma chamada.
    public let insertion: String
    /// Onde o cursor para, contado em UTF-16 do começo de `insertion`.
    public let caret: Int

    public var id: String { name }

    public init(name: String, kind: Kind, signature: String, doc: String = "", insertion: String? = nil, caret: Int? = nil) {
        self.name = name
        self.kind = kind
        self.signature = signature
        self.doc = doc
        self.insertion = insertion ?? name
        self.caret = caret ?? (self.insertion as NSString).length
    }
}

/// O que cabe numa posição do código. Nunca vem vazia: sem nada a sugerir, o completador devolve nil.
public struct CompletionList: Equatable, Sendable {
    /// A palavra já começada, que a escolha substitui. Logo depois do ponto, tem tamanho zero.
    public let range: NSRange
    public let items: [CompletionItem]

    public init(range: NSRange, items: [CompletionItem]) {
        self.range = range
        self.items = items
    }
}

/// Diz o que cabe em `caret` (UTF-16). `requested` é verdadeiro quando o aluno pediu com ⌃Espaço;
/// sem pedido, só há lista depois de um ponto. A filtragem pela palavra começada já vem feita.
public typealias Completer = @Sendable (_ text: String, _ caret: Int, _ requested: Bool) -> CompletionList?
